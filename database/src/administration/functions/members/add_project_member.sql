CREATE OR REPLACE FUNCTION add_project_member(
    p_actor_employee_id bigint,
    p_employee_id bigint,
    p_project_id bigint
)
RETURNS bigint
LANGUAGE plpgsql
AS $$
DECLARE
    v_member_id bigint;
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM admin_assignments a
        JOIN admin_roles r USING (admin_role_id)
        WHERE a.employee_id = p_actor_employee_id
          AND (
              (
                  r.code IN ('system_admin', 'superadmin')
                  AND a.project_id IS NULL
              )
              OR (
                  r.code = 'project_admin'
                  AND a.project_id = p_project_id
              )
          )
    ) THEN
        RAISE EXCEPTION
            'Недостаточно полномочий для добавления участника проекта'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    INSERT INTO project_members (employee_id, project_id)
    VALUES (p_employee_id, p_project_id)
    RETURNING member_id INTO v_member_id;

    RETURN v_member_id;
END;
$$;
