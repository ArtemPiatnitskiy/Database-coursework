CREATE OR REPLACE FUNCTION has_role_assignment(
    p_member_id bigint,
    p_role_id bigint
)
RETURNS boolean
LANGUAGE plpgsql
AS $$
    BEGIN
    RETURN EXISTS (
            SELECT 1
            FROM role_assignments
            WHERE role_id = p_role_id AND member_id = p_member_id
        );
    end;
$$;

CREATE OR REPLACE FUNCTION can_manage_role_assignments(
    p_employee_id bigint,
    p_project_id bigint
)
RETURNS boolean
LANGUAGE plpgsql
AS $$
    BEGIN
        RETURN EXISTS(
                SELECT 1
                FROM admin_assignments AS ad
                JOIN admin_roles AS r
                USING(admin_role_id)
                WHERE ad.employee_id = p_employee_id AND (
                    (ad.project_id = p_project_id AND r.code = 'project_admin') OR (r.code IN
                    ('system_admin', 'superadmin') AND ad.project_id IS NULL)
                )
            );
    end;
$$;

