-- Только первоначальный сотрудник и суперадминистратор создаются вручную:
-- до их появления некому вызвать предметные функции.
INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
SELECT employee_id, full_name FROM seed_employees WHERE employee_id = 1;
SELECT setval(pg_get_serial_sequence('employees', 'employee_id'), 1);
SELECT set_config('app.actor_employee_id', '1', true);
INSERT INTO admin_assignments (employee_id, admin_role_id)
SELECT 1, admin_role_id FROM admin_roles WHERE code = 'superadmin';

DO $$
DECLARE
    item record;
    new_id bigint;
BEGIN
    FOR item IN SELECT * FROM seed_employees WHERE employee_id > 1 ORDER BY employee_id LOOP
        new_id := create_employee(1, item.full_name);
        IF new_id <> item.employee_id THEN RAISE EXCEPTION 'Неожиданный ID сотрудника'; END IF;
    END LOOP;

    FOR item IN SELECT * FROM seed_projects ORDER BY project_id LOOP
        new_id := create_project(1, item.name);
        IF new_id <> item.project_id THEN RAISE EXCEPTION 'Неожиданный ID проекта'; END IF;
    END LOOP;

    FOR item IN SELECT * FROM seed_members ORDER BY member_id LOOP
        new_id := add_project_member(1, item.employee_id, item.project_id);
        IF new_id <> item.member_id THEN RAISE EXCEPTION 'Неожиданный ID участия'; END IF;
    END LOOP;

    FOR item IN SELECT * FROM seed_admin_lifecycle WHERE assignment_id > 1 ORDER BY assignment_id LOOP
        new_id := grant_admin_role(1, item.employee_id, item.code, item.project_id);
        IF new_id <> item.assignment_id THEN RAISE EXCEPTION 'Неожиданный ID назначения'; END IF;
        IF item.revoked_at IS NOT NULL THEN PERFORM revoke_admin_role(1, new_id); END IF;
    END LOOP;
END;
$$;
