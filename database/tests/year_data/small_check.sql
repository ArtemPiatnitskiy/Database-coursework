-- Проверяем все готовые предметные функции. Строки этого сценария затем откатываются.
SAVEPOINT function_check;

DO $$
DECLARE
    employee bigint;
    project bigint;
    member bigint;
    assignment bigint;
BEGIN
    employee := create_employee(1, 'Проверка функций: сотрудник');
    PERFORM rename_employee(1, employee, 'Проверка функций: новое ФИО');
    IF NOT EXISTS (SELECT 1 FROM employees WHERE employee_id = employee AND full_name = 'Проверка функций: новое ФИО') THEN
        RAISE EXCEPTION 'Не сработало переименование сотрудника';
    END IF;

    project := create_project(1, 'Проверка функций: проект');
    PERFORM rename_project(1, project, 'Проверка функций: новое название');
    IF NOT EXISTS (SELECT 1 FROM projects WHERE project_id = project AND name = 'Проверка функций: новое название') THEN
        RAISE EXCEPTION 'Не сработало переименование проекта';
    END IF;

    member := add_project_member(1, employee, project);
    assignment := grant_admin_role(1, employee, 'project_admin', project);
    IF NOT EXISTS (SELECT 1 FROM admin_assignment_audit WHERE admin_assignment_id = assignment AND action = 'grant') THEN
        RAISE EXCEPTION 'Не записан аудит выдачи';
    END IF;
    PERFORM revoke_admin_role(1, assignment);
    IF EXISTS (SELECT 1 FROM admin_assignments WHERE admin_assignment_id = assignment)
       OR NOT EXISTS (SELECT 1 FROM admin_assignment_audit WHERE admin_assignment_id = assignment AND action = 'revoke') THEN
        RAISE EXCEPTION 'Не сработал отзыв с аудитом';
    END IF;

    BEGIN
        PERFORM revoke_admin_role(1, assignment);
        RAISE EXCEPTION 'Повторный отзыв должен завершиться отказом';
    EXCEPTION WHEN no_data_found THEN NULL;
    END;
    BEGIN
        PERFORM create_project(4, 'Не должно быть создано');
        RAISE EXCEPTION 'Сотрудник без полномочий создал проект';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;

    PERFORM remove_project_member(1, project, member);
    PERFORM delete_project(1, project);
    PERFORM delete_employee(1, employee);
    IF EXISTS (SELECT 1 FROM project_members WHERE member_id = member)
       OR EXISTS (SELECT 1 FROM projects WHERE project_id = project)
       OR EXISTS (SELECT 1 FROM employees WHERE employee_id = employee) THEN
        RAISE EXCEPTION 'Не сработало удаление';
    END IF;

    IF (SELECT count(*) FROM get_project_administration_report(1)) <> (SELECT count(*) FROM projects)
       OR (SELECT count(*) FROM get_admin_assignments(1)) <> (SELECT count(*) FROM admin_assignments)
       OR (SELECT count(*) FROM get_admin_assignment_history(1)) = 0 THEN
        RAISE EXCEPTION 'Не сработали функции чтения';
    END IF;
END;
$$;

ROLLBACK TO SAVEPOINT function_check;
RELEASE SAVEPOINT function_check;
