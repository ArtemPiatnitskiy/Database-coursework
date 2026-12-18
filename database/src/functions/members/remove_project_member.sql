-- Вызывать в SERIALIZABLE; при SQLSTATE 40001 повторять всю транзакцию.
CREATE OR REPLACE FUNCTION remove_project_member(
    p_actor_employee_id bigint,
    p_project_id bigint,
    p_member_id bigint
)
RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
    v_employee_id bigint;
    v_global_admin boolean;
BEGIN
    SELECT EXISTS (
        SELECT 1
        FROM admin_assignments a
        JOIN admin_roles r USING (admin_role_id)
        WHERE a.employee_id = p_actor_employee_id
          AND a.project_id IS NULL
          AND r.code IN ('system_admin', 'superadmin')
    ) INTO v_global_admin;

    IF NOT v_global_admin AND NOT EXISTS (
        SELECT 1
        FROM admin_assignments a
        JOIN admin_roles r USING (admin_role_id)
        WHERE a.employee_id = p_actor_employee_id
          AND a.project_id = p_project_id
          AND r.code = 'project_admin'
    ) THEN
        RAISE EXCEPTION 'Недостаточно полномочий для исключения участника'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    SELECT employee_id
    INTO v_employee_id
    FROM project_members
    WHERE member_id = p_member_id
      AND project_id = p_project_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Участник проекта не найден'
            USING ERRCODE = 'no_data_found';
    END IF;

    IF NOT v_global_admin AND EXISTS (
        SELECT 1
        FROM admin_assignments
        WHERE employee_id = v_employee_id
          AND project_id = p_project_id
    ) THEN
        RAISE EXCEPTION 'Исключение администратора проекта требует полномочий его отзыва'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    PERFORM set_config('app.actor_employee_id', p_actor_employee_id::text, true);

    DELETE FROM project_members
    WHERE member_id = p_member_id
      AND project_id = p_project_id;
END;
$$;
