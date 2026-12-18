CREATE OR REPLACE FUNCTION rename_employee(
    p_actor_employee_id bigint,
    p_employee_id bigint,
    p_full_name text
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
            'Недостаточно полномочий для изменения ФИО сотрудника'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    UPDATE employees
    SET full_name = p_full_name
    WHERE employee_id = p_employee_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Сотрудник % не найден', p_employee_id
            USING ERRCODE = 'no_data_found';
    END IF;

    RETURN;
END;
$$;
