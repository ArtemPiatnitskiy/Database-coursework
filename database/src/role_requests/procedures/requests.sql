CREATE OR REPLACE PROCEDURE reject_role_request(
    p_request_id bigint,
    p_actor_employee_id bigint,
    p_comment text
)
LANGUAGE plpgsql
AS $$
    DECLARE
        v_status role_requests.status%TYPE;
        v_member_project_id bigint;
        v_role_project_id bigint;
        v_actor_name varchar(256);
    BEGIN

    If p_comment IS NULL THEN
        RAISE EXCEPTION
            'Причина отказа не может быть NULL';
    end if;

    CALL check_text(p_comment, 'Причина отказа');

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

    IF NOT can_manage_role_assignments(p_actor_employee_id, v_member_project_id) THEN
        RAISE EXCEPTION 'Сотрудник % не имеет полномочий рассматривать заявки для проекта %',
            p_actor_employee_id, v_member_project_id USING ERRCODE = '42501';
    end if;

    IF (v_status <> 'pending') THEN
        RAISE EXCEPTION 'Заявка % уже обработана', p_request_id;
    end if;

    IF (v_member_project_id <> v_role_project_id) THEN
        RAISE EXCEPTION
        'ID проекта участника % и ID проекта роли % не совпадают',
        v_member_project_id, v_role_project_id;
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
        v_status role_requests.status%TYPE;
        v_member_project_id bigint;
        v_role_request_member_id bigint;
        v_role_request_role_id bigint;
        v_project_member_employee_id bigint;
        v_role_project_id bigint;
        v_actor_name varchar(256);
        v_clock_time timestamptz;
    BEGIN

    CALL check_text(p_comment, 'Комментарий решения');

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

    IF NOT can_manage_role_assignments(p_actor_employee_id, v_member_project_id) THEN
        RAISE EXCEPTION 'Сотрудник % не имеет полномочий рассматривать заявки для проекта %',
            p_actor_employee_id, v_member_project_id USING ERRCODE = '42501';
    end if;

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


-- Обе операции заявителя блокируют ту же строку, что approve и reject.
CREATE OR REPLACE PROCEDURE lock_own_pending_request(
    p_request_id bigint,
    p_actor_employee_id bigint
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_owner bigint;
    v_status role_requests.status%TYPE;
BEGIN
    SELECT pm.employee_id, rr.status
    INTO STRICT v_owner, v_status
    FROM role_requests AS rr
    JOIN project_members AS pm USING (member_id)
    WHERE rr.request_id = p_request_id
    FOR UPDATE OF rr;

    IF v_owner IS DISTINCT FROM p_actor_employee_id THEN
        RAISE EXCEPTION 'Изменять заявку может только её автор'
            USING ERRCODE = '42501';
    END IF;
    IF v_status <> 'pending' THEN
        RAISE EXCEPTION 'Заявка уже рассмотрена или отменена'
            USING ERRCODE = 'P1001';
    END IF;
END;
$$;

CREATE OR REPLACE PROCEDURE cancel_role_request(
    p_request_id bigint,
    p_actor_employee_id bigint
)
LANGUAGE plpgsql
AS $$
BEGIN
    CALL lock_own_pending_request(p_request_id, p_actor_employee_id);

    UPDATE role_requests
    SET status = 'cancelled', cancelled_at = clock_timestamp()
    WHERE request_id = p_request_id;
END;
$$;

CREATE OR REPLACE PROCEDURE edit_role_request(
    p_request_id bigint,
    p_actor_employee_id bigint,
    p_reason text
)
LANGUAGE plpgsql
AS $$
BEGIN
    CALL lock_own_pending_request(p_request_id, p_actor_employee_id);

    -- Как при подаче, NULL означает отсутствие необязательного обоснования.
    IF p_reason ~ '^[[:space:]]*$' OR char_length(p_reason) > 2000 THEN
        RAISE EXCEPTION 'Обоснование должно содержать от 1 до 2000 символов'
            USING ERRCODE = '22023';
    END IF;

    UPDATE role_requests
    SET reason = p_reason, updated_at = clock_timestamp()
    WHERE request_id = p_request_id AND reason IS DISTINCT FROM p_reason;
END;
$$;
