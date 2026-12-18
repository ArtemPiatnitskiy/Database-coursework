CREATE OR REPLACE FUNCTION audit_role_assignment_grant()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
    DECLARE
        v_employee_id bigint;
        v_member_id bigint;
        v_role_id bigint;
        v_actor_employee_id bigint;
        v_actor_text text;
        v_submitted_at timestamptz;
        v_decided_at timestamptz;
        v_status role_requests.status%TYPE;
        v_comment text;

        v_basis text;
    BEGIN
        IF NEW.source_request_id IS NOT NULL
            THEN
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

            ELSE
                v_actor_text := current_setting('app.actor_employee_id', true);
                v_basis := current_setting('app.role_assignment_basis', true);

                IF v_actor_text IS NULL OR BTRIM(v_actor_text) = '' THEN
                    RAISE EXCEPTION
                        'v_actor_text не может быть пустым или NULL';
                end if;

                IF v_basis IS NULL THEN
                    RAISE EXCEPTION
                        'Причина не может быть NULL';
                end if;

                CALL check_text(v_basis, 'Основание выдачи роли');

                v_actor_employee_id := v_actor_text::bigint;

                SELECT
                    pm.employee_id
                INTO v_employee_id
                FROM project_members AS pm
                WHERE pm.member_id = NEW.member_id;

                IF NOT FOUND THEN
                    RAISE EXCEPTION
                        'Участник проекта % не найден', NEW.member_id;
                end if;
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

CREATE OR REPLACE FUNCTION audit_role_assignment_revoke()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
    DECLARE
        v_employee_id bigint;
        v_actor_employee_id bigint;
        v_actor_text text;

        v_basis text;
    BEGIN
        v_actor_text := current_setting('app.actor_employee_id', true);
        v_basis := current_setting('app.role_assignment_basis', true);

        IF v_actor_text IS NULL OR BTRIM(v_actor_text) = '' THEN
            RAISE EXCEPTION
                'v_actor_text не может быть пустым или NULL';
            end if;

        IF v_basis IS NULL THEN
                RAISE EXCEPTION
                    'Причина не может быть NULL';
            end if;

            CALL check_text(v_basis, 'Основание отзыва роли');

            v_actor_employee_id := v_actor_text::bigint;

            SELECT
                pm.employee_id
            INTO v_employee_id
            FROM project_members AS pm
            WHERE pm.member_id = OLD.member_id;

            IF NOT FOUND THEN
                RAISE EXCEPTION
                    'Участник проекта % не найден', OLD.member_id;
            end if;

        INSERT INTO role_assignment_audit
            (changed_at, actor_employee_id, action, employee_id, role_id, basis_request_id, basis)
        VALUES(
               clock_timestamp(),
               v_actor_employee_id,
               'revoke',
               v_employee_id,
               OLD.role_id,
               NULL,
               v_basis
        );
        RETURN OLD;
    end;
$$;


CREATE OR REPLACE TRIGGER trg_role_assignment_grant_audit
AFTER INSERT ON role_assignments
FOR EACH ROW
EXECUTE FUNCTION audit_role_assignment_grant();


CREATE OR REPLACE TRIGGER trg_role_assignment_revoke_audit
AFTER DELETE ON role_assignments
FOR EACH ROW
EXECUTE FUNCTION audit_role_assignment_revoke();

-- При каскаде от сотрудника или проекта участие ещё доступно только до его удаления.
-- Обычный AFTER DELETE на назначениях запишет каждый отзыв ровно один раз.
CREATE OR REPLACE FUNCTION revoke_roles_before_member_delete()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    DELETE FROM role_assignments WHERE member_id = OLD.member_id;
    RETURN OLD;
END;
$$;

CREATE OR REPLACE TRIGGER trg_revoke_roles_before_member_delete
BEFORE DELETE ON project_members
FOR EACH ROW
EXECUTE FUNCTION revoke_roles_before_member_delete();
