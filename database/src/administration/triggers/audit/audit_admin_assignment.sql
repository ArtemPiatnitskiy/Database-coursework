CREATE OR REPLACE FUNCTION audit_admin_assignment()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_actor_employee_id bigint;
    v_actor_name text;
    v_assignment admin_assignments%ROWTYPE;
    v_action text;
    v_admin_role_code text;
    v_assignment_state jsonb;
BEGIN
    v_actor_employee_id :=
        NULLIF(current_setting('app.actor_employee_id', true), '')::bigint;

    IF v_actor_employee_id IS NULL THEN
        RAISE EXCEPTION 'Не указан автор изменения административного назначения'
            USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;

    IF TG_OP = 'INSERT' THEN
        v_assignment := NEW;
        v_action := 'grant';
    ELSE
        v_assignment := OLD;
        v_action := 'revoke';
    END IF;

    SELECT code INTO STRICT v_admin_role_code
    FROM admin_roles WHERE admin_role_id = v_assignment.admin_role_id;

    SELECT full_name INTO v_actor_name
    FROM employees WHERE employee_id = v_actor_employee_id;
    v_assignment_state := to_jsonb(v_assignment) || jsonb_build_object(
        'admin_role', v_admin_role_code,
        'employee_name', (SELECT full_name FROM employees WHERE employee_id = v_assignment.employee_id),
        'project_name', (SELECT name FROM projects WHERE project_id = v_assignment.project_id)
    );

    INSERT INTO admin_assignment_audit (
        actor_employee_id, action, employee_id, admin_role_code, project_id,
        admin_assignment_id, actor_name, assignment_state
    )
    VALUES (
        v_actor_employee_id, v_action, v_assignment.employee_id, v_admin_role_code, v_assignment.project_id,
        v_assignment.admin_assignment_id, v_actor_name, v_assignment_state
    );

    RETURN NULL;
END;
$$;

CREATE OR REPLACE TRIGGER trg_admin_assignment_audit
AFTER INSERT OR DELETE ON admin_assignments
FOR EACH ROW
EXECUTE FUNCTION audit_admin_assignment();
