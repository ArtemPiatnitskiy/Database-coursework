BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: участник');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: исходное название'),
       (-802, 'Проверка переименования проекта: одинаковое название');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-801, -801, -801);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-801, -801, 1, -801);

CALL rename_project(1, -801, 'Проверка переименования проекта: от суперадминистратора');
SELECT project_id, name FROM projects WHERE project_id = -801;

CALL rename_project(2, -801, 'Проверка переименования проекта: от системного администратора');
SELECT project_id, name FROM projects WHERE project_id = -801;

CALL rename_project(2, -801, 'Проверка переименования проекта: от системного администратора');

SELECT project_id, name FROM projects
WHERE project_id IN (-801, -802)
ORDER BY project_id;

SELECT p.project_id, m.member_id, a.admin_assignment_id
FROM projects p
JOIN project_members m USING (project_id)
JOIN admin_assignments a
    ON a.employee_id = m.employee_id AND a.project_id = m.project_id
WHERE p.project_id = -801;

SELECT count(*) FROM admin_assignment_audit WHERE project_id = -801;

ROLLBACK;

SELECT count(*) FROM projects WHERE project_id IN (-801, -802);
SELECT count(*) FROM admin_assignment_audit WHERE project_id = -801;

BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: границы длины');

CALL rename_project(1, -801, 'П');
SELECT char_length(name) AS name_length FROM projects WHERE project_id = -801;

CALL rename_project(1, -801, repeat('Ж', 256));
SELECT char_length(name) AS name_length FROM projects WHERE project_id = -801;

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: проектный администратор');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: свой проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-801, -801, -801);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-801, -801, 1, -801);

CALL rename_project(-801, -801, 'Проверка переименования проекта: запрещённое изменение');

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: обычный участник');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: проект обычного участника');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-801, -801, -801);

CALL rename_project(-801, -801, 'Проверка переименования проекта: запрещённое изменение');

ROLLBACK;

BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: неизвестный автор');

CALL rename_project(-999999, -801, 'Проверка переименования проекта: новое название');

ROLLBACK;

BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: автор NULL');

CALL rename_project(NULL, -801, 'Проверка переименования проекта: новое название');

ROLLBACK;

BEGIN;

CALL rename_project(1, -999999, 'Проверка переименования проекта: неизвестный проект');

ROLLBACK;

BEGIN;

CALL rename_project(1, NULL, 'Проверка переименования проекта: проект NULL');

ROLLBACK;

BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: пустое значение');

CALL rename_project(1, -801, '');

ROLLBACK;

BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: пробелы');

CALL rename_project(1, -801, '   ');

ROLLBACK;

BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: название NULL');

CALL rename_project(1, -801, NULL);

ROLLBACK;

BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: превышение длины');

CALL rename_project(1, -801, repeat('Ж', 257));

ROLLBACK;

BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: исходное название');

CALL rename_project(1, -801, 'Проверка переименования проекта: успешное изменение до ошибки');

SELECT project_id, name FROM projects WHERE project_id = -801;

CALL rename_project(1, -801, '');

ROLLBACK;

SELECT count(*) FROM projects WHERE project_id = -801;

BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: исходное название'),
       (-802, 'Проверка переименования проекта: занятое название');

CALL rename_project(1, -801, 'Проверка переименования проекта: занятое название');

ROLLBACK;

SELECT count(*) FROM projects WHERE project_id IN (-801, -802);
