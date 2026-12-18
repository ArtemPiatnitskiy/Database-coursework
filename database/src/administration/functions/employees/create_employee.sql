CREATE OR REPLACE FUNCTION create_employee(
    p_actor_employee_id bigint,
    p_full_name text
)
RETURNS bigint
LANGUAGE plpgsql
AS $$
DECLARE
    v_employee_id bigint;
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
            'Недостаточно полномочий для создания сотрудника'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    INSERT INTO employees (full_name)
    VALUES (p_full_name)
    RETURNING employee_id INTO v_employee_id;

    RETURN v_employee_id;
END;
$$;
