CREATE OR REPLACE FUNCTION can_review_role_requests(
    p_employee_id bigint,
    p_project_id bigint
)
RETURNS boolean
LANGUAGE plpgsql
AS $$
    DECLARE
        can_review boolean;
    BEGIN
        SELECT
            EXISTS(
                SELECT 1
                FROM admin_assignments AS ad
                JOIN admin_roles AS r
                USING(admin_role_id)
                WHERE ad.employee_id = p_employee_id AND (
                    (ad.project_id = p_project_id AND r.code = 'project_admin') OR (r.code IN
                    ('system_admin', 'superadmin') AND ad.project_id IS NULL)
                )
            )
        INTO can_review;

        RETURN can_review;
    end;
$$;

CREATE OR REPLACE PROCEDURE reject_role_request(
    p_request_id bigint,
    p_actor_employee_id bigint,
    p_comment text
)
LANGUAGE plpgsql
AS $$
    DECLARE
        v_status varchar(8);
        v_member_project_id bigint;
        v_role_project_id bigint;
        v_actor_name varchar(256);
    BEGIN

    IF BTRIM(p_comment) = '' THEN
        RAISE EXCEPTION 'Причина не может быть пустой строкой';
    end if;

    IF (char_length(p_comment) > 2000) THEN
        RAISE EXCEPTION 'Слишком большая длина %/2000', char_length(p_comment);
    end if;

    SELECT e.full_name INTO v_actor_name FROM employees AS e
    WHERE employee_id = p_actor_employee_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Сотрудник % не найден', p_actor_employee_id;
    end if;

    SELECT
        rr.status,
        pm.project_id AS member_project_id,
        pr.project_id AS role_project_id
    INTO STRICT v_status, v_member_project_id, v_role_project_id
    FROM role_requests AS rr
    JOIN project_members AS pm USING (member_id)
    JOIN project_roles AS pr USING (role_id)
    WHERE rr.request_id = p_request_id
    FOR UPDATE OF rr;

    IF (v_status <> 'pending') THEN
        RAISE EXCEPTION 'Заявка % уже обработана', p_request_id;
    end if;

    IF (v_member_project_id <> v_role_project_id) THEN
        RAISE EXCEPTION
        'ID проекта участника % и ID проекта роли % не совпадают',
        v_member_project_id, v_role_project_id;
    end if;

    IF NOT can_review_role_requests(p_actor_employee_id, v_member_project_id)
    THEN RAISE EXCEPTION 'Сотрудник % не имеет полномочий рассматривать заявки для проекта %',
        p_actor_employee_id, v_member_project_id;
    end if;

    UPDATE role_requests
        SET
        status = 'rejected',
        decided_at = clock_timestamp(),
        decided_by_employee_id = p_actor_employee_id,
        decided_by_name = v_actor_name,
        comment = p_comment
        WHERE request_id = p_request_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE NOTICE 'Нет заявки с номером %', p_request_id;
            RAISE;
    end;
$$;


CREATE OR REPLACE PROCEDURE approve_role_request(
    p_request_id bigint,
    p_actor_employee_id bigint,
    p_comment text
)
LANGUAGE plpgsql
AS $$
    DECLARE
        v_status varchar(8);
        v_member_project_id bigint;
        v_role_request_member_id bigint;
        v_role_request_role_id bigint;
        v_project_member_employee_id bigint;
        v_role_project_id bigint;
        v_actor_name varchar(256);
        v_clock_time timestamptz;
    BEGIN

    IF BTRIM(p_comment) = '' THEN
        RAISE EXCEPTION 'Причина не может быть пустой строкой';
    end if;

    IF (char_length(p_comment) > 2000) THEN
        RAISE EXCEPTION 'Слишком большая длина %/2000', char_length(p_comment);
    end if;

    SELECT e.full_name INTO v_actor_name FROM employees AS e
    WHERE employee_id = p_actor_employee_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Сотрудник % не найден', p_actor_employee_id;
    end if;

    SELECT
        rr.status,
        rr.member_id AS role_request_member_id,
        rr.role_id AS role_request_role_id,
        pm.project_id AS member_project_id,
        pm.employee_id AS member_employee_id,
        pr.project_id AS role_project_id
    INTO STRICT
        v_status, v_role_request_member_id, v_role_request_role_id,
        v_member_project_id, v_project_member_employee_id, v_role_project_id
    FROM role_requests AS rr
    JOIN project_members AS pm USING (member_id)
    JOIN project_roles AS pr USING (role_id)
    WHERE rr.request_id = p_request_id
    FOR UPDATE OF rr;

    IF (v_status <> 'pending') THEN
        RAISE EXCEPTION 'Заявка % уже обработана', p_request_id;
    end if;

    IF EXISTS(SELECT 1 FROM role_assignments
        WHERE member_id = v_role_request_member_id AND role_id = v_role_request_role_id
    ) THEN
        RAISE EXCEPTION 'Роль % уже выдана участнику проекта %', v_role_request_role_id, v_role_request_member_id;
    end if;

    IF (v_member_project_id <> v_role_project_id) THEN
        RAISE EXCEPTION
        'ID проекта участника % и ID проекта роли % не совпадают',
        v_member_project_id, v_role_project_id;
    end if;

    IF NOT can_review_role_requests(p_actor_employee_id, v_member_project_id)
    THEN RAISE EXCEPTION 'Сотрудник % не имеет полномочий рассматривать заявки для проекта %',
        p_actor_employee_id, v_member_project_id;
    end if;

    v_clock_time := clock_timestamp();

    UPDATE role_requests
        SET
        status = 'approved',
        decided_at = v_clock_time,
        decided_by_employee_id = p_actor_employee_id,
        decided_by_name = v_actor_name,
        comment = p_comment
        WHERE request_id = p_request_id;

    INSERT INTO role_assignments
    (member_id, role_id, assigned_at, source_request_id)
    VALUES (
            v_role_request_member_id,
            v_role_request_role_id,
            v_clock_time,
            p_request_id
    );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE NOTICE 'Нет заявки с номером %', p_request_id;
            RAISE;
    end;
$$;


CREATE OR REPLACE FUNCTION audit_role_assignment_grant()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
    DECLARE
        v_employee_id bigint;
        v_member_id bigint;
        v_role_id bigint;
        v_actor_employee_id bigint;
        v_submitted_at timestamptz;
        v_decided_at timestamptz;
        v_status varchar(8);
        v_comment text;

        v_basis text;
    BEGIN
        IF NEW.source_request_id IS NULL THEN
            RAISE EXCEPTION
                'Заявка % не существует', NEW.source_request_id;
        end if;
        SELECT
            pm.employee_id,
            rr.member_id,
            rr.role_id,
            rr.decided_by_employee_id AS actor_employee_id,
            rr.submitted_at,
            rr.decided_at,
            rr.status,
            rr.comment
        INTO
            v_employee_id, v_member_id, v_role_id, v_actor_employee_id,
            v_submitted_at, v_decided_at, v_status, v_comment
        FROM role_requests AS rr
        JOIN project_members AS pm
        USING (member_id)
        WHERE rr.request_id = NEW.source_request_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Заявка % не найдена', NEW.source_request_id;
        end if;

        IF (v_status <> 'approved') THEN
            RAISE EXCEPTION
                'Статус решения в заявке % не соответствует решению', v_status;
        end if;

        IF (v_member_id <> NEW.member_id) THEN
            RAISE EXCEPTION
                'ID % участника заявки не совпадает с ID % участника в решении',
                v_member_id, NEW.member_id;
        end if;

        IF (v_role_id <> NEW.role_id) THEN
            RAISE EXCEPTION
                'ID роли не совпадает';
        end if;

        IF (v_decided_at <> NEW.assigned_at) THEN
            RAISE EXCEPTION 'Время решения не совпадает';
        end if;

        IF v_comment IS NULL THEN
            v_basis := 'Одобрение заявки №' || NEW.source_request_id;
        ELSE v_basis := v_comment;
        end if;


        INSERT INTO role_assignment_audit
            (changed_at, actor_employee_id, action, employee_id, role_id, basis_request_id, basis)
        VALUES(
               NEW.assigned_at,
               v_actor_employee_id,
               'grant',
               v_employee_id,
               NEW.role_id,
               NEW.source_request_id,
               v_basis
        );

        RETURN NEW;


    end;
$$;


CREATE OR REPLACE TRIGGER trg_role_assignment_grant_audit
AFTER INSERT ON role_assignments
FOR EACH ROW
EXECUTE FUNCTION audit_role_assignment_grant();