CREATE OR REPLACE FUNCTION submit_role_request(
    p_employee_id bigint,
    p_project_id bigint,
    p_role_id bigint,
    p_reason text
)
RETURNS bigint
LANGUAGE plpgsql
As $$
    DECLARE
        v_request_id bigint;
        v_member_id bigint;
    BEGIN
        CALL check_text(p_reason, 'Обоснование заявки');

        SELECT
            pm.member_id
            INTO v_member_id
            FROM project_members AS pm
            WHERE project_id = p_project_id AND employee_id = p_employee_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Сотрудник % не найден в проекте %', p_employee_id, p_project_id;
        end if;

        IF NOT EXISTS (
            SELECT 1
            FROM project_roles AS pr
            WHERE pr.role_id = p_role_id
              AND pr.project_id = p_project_id
        ) THEN
            RAISE EXCEPTION
                'Роль % не найдена в проекте %',
                p_role_id, p_project_id;
        end if;

        IF has_role_assignment(v_member_id, p_role_id) THEN
            RAISE EXCEPTION 'Роль уже выдана участнику %', v_member_id;
        END IF;

        INSERT INTO role_requests (member_id, role_id, submitted_at, reason)
        VALUES (
                v_member_id,
                p_role_id,
                clock_timestamp(),
                p_reason
        )
        RETURNING request_id into v_request_id;

        RETURN v_request_id;
    end;
$$;
