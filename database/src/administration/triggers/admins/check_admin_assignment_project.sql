CREATE OR REPLACE FUNCTION check_admin_assignment_project()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_admin_role_code varchar(20);
BEGIN
    SELECT code
    INTO v_admin_role_code
    FROM admin_roles
    WHERE admin_role_id = NEW.admin_role_id;

    IF v_admin_role_code = 'project_admin' AND NEW.project_id IS NULL THEN
        RAISE EXCEPTION
            'Для администратора проекта необходимо указать проект'
            USING ERRCODE = 'check_violation', TABLE = 'admin_assignments';
    END IF;

    IF v_admin_role_code IN ('system_admin', 'superadmin') AND NEW.project_id IS NOT NULL THEN
        RAISE EXCEPTION
            'Для глобальной административной роли проект не указывается'
            USING ERRCODE = 'check_violation', TABLE = 'admin_assignments';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_admin_assignment_project
BEFORE INSERT OR UPDATE ON admin_assignments
FOR EACH ROW
EXECUTE FUNCTION check_admin_assignment_project();
