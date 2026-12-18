CREATE OR REPLACE FUNCTION get_admin_assignments(p_actor_employee_id bigint)
RETURNS TABLE (
    admin_assignment_id bigint,
    employee_id bigint,
    full_name varchar(256),
    admin_role_code varchar(20),
    project_id bigint,
    project_name varchar(256),
    assigned_at timestamptz
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM admin_assignments a
        JOIN admin_roles r ON r.admin_role_id = a.admin_role_id
        WHERE a.employee_id = p_actor_employee_id
          AND a.project_id IS NULL
          AND r.code IN ('system_admin', 'superadmin')
    ) THEN
        RAISE EXCEPTION 'Недостаточно полномочий для просмотра административных назначений'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    RETURN QUERY
    SELECT a.admin_assignment_id, a.employee_id, e.full_name,
           r.code, a.project_id, p.name, a.assigned_at
    FROM admin_assignments a
    JOIN employees e ON e.employee_id = a.employee_id
    JOIN admin_roles r ON r.admin_role_id = a.admin_role_id
    LEFT JOIN projects p ON p.project_id = a.project_id
    ORDER BY a.admin_assignment_id;
END;
$$;
