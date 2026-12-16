CREATE OR REPLACE PROCEDURE check_text(
    p_text text,
    p_arg text
)
LANGUAGE plpgsql
AS $$
    BEGIN
        IF BTRIM(p_text) = '' THEN
            RAISE EXCEPTION '% не может быть пустой строкой', p_arg;
        end if;

        IF (char_length(p_text) > 2000) THEN
            RAISE EXCEPTION 'Слишком большая длина %/2000', char_length(p_text);
        end if;
    end;
$$;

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

