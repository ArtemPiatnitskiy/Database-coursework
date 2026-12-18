CREATE OR REPLACE FUNCTION revoke_admin_role(
    p_actor_employee_id bigint,
    p_admin_assignment_id bigint
)
RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
    v_admin_role_code text;
BEGIN
    SELECT r.code
    INTO v_admin_role_code
    FROM admin_assignments a
    JOIN admin_roles r
        USING (admin_role_id)
    WHERE a.admin_assignment_id = p_admin_assignment_id
    FOR UPDATE OF a;

    IF v_admin_role_code IS NULL THEN
        RAISE EXCEPTION
            'Административное назначение % не найдено',
            p_admin_assignment_id
            USING ERRCODE = 'no_data_found';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM admin_assignments a
        JOIN admin_roles r USING (admin_role_id)
        WHERE a.employee_id = p_actor_employee_id
          AND a.project_id IS NULL
          AND (
              r.code = 'superadmin'
              OR (
                  r.code = 'system_admin'
                  AND v_admin_role_code = 'project_admin'
              )
          )
    ) THEN
        RAISE EXCEPTION
            'Недостаточно полномочий для отзыва административной роли'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    PERFORM set_config('app.actor_employee_id', p_actor_employee_id::text, true);

    DELETE FROM admin_assignments
    WHERE admin_assignment_id = p_admin_assignment_id;

    RETURN;
END;
$$;
