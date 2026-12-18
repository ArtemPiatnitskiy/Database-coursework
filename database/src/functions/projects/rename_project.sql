CREATE OR REPLACE FUNCTION rename_project(
    p_actor_employee_id bigint,
    p_project_id bigint,
    p_name text
)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM admin_assignments a
        JOIN admin_roles r USING (admin_role_id)
        WHERE a.employee_id = p_actor_employee_id
          AND a.project_id IS NULL
          AND r.code IN ('system_admin', 'superadmin')
    ) THEN
        RAISE EXCEPTION
            'Недостаточно полномочий для изменения названия проекта'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    UPDATE projects
    SET name = p_name
    WHERE project_id = p_project_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Проект % не найден', p_project_id
            USING ERRCODE = 'no_data_found';
    END IF;

    RETURN;
END;
$$;
