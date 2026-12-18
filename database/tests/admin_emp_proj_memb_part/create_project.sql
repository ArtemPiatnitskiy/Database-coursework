BEGIN;

SELECT create_project(1, 'Проверка создания проекта: суперадминистратор');
SELECT create_project(2, 'Проверка создания проекта: системный администратор');

SELECT project_id, name
FROM projects
WHERE name IN (
    'Проверка создания проекта: суперадминистратор',
    'Проверка создания проекта: системный администратор'
)
ORDER BY project_id;

SELECT count(*)
FROM project_members m
JOIN projects p USING (project_id)
WHERE p.name IN (
    'Проверка создания проекта: суперадминистратор',
    'Проверка создания проекта: системный администратор'
);

SELECT count(*)
FROM admin_assignments a
JOIN projects p USING (project_id)
WHERE p.name IN (
    'Проверка создания проекта: суперадминистратор',
    'Проверка создания проекта: системный администратор'
);

SELECT count(*)
FROM admin_assignment_audit a
JOIN projects p USING (project_id)
WHERE p.name IN (
    'Проверка создания проекта: суперадминистратор',
    'Проверка создания проекта: системный администратор'
);

ROLLBACK;

SELECT count(*)
FROM projects
WHERE name IN (
    'Проверка создания проекта: суперадминистратор',
    'Проверка создания проекта: системный администратор'
);

BEGIN;

SELECT create_project(1, 'Проверка создания проекта: одинаковое название');

SELECT count(*) AS projects_1
FROM projects
WHERE name = 'Проверка создания проекта: одинаковое название';

SELECT create_project(1, 'Проверка создания проекта: одинаковое название');

ROLLBACK;

SELECT count(*) AS projects_0 FROM projects
WHERE name = 'Проверка создания проекта: одинаковое название';

BEGIN;

SELECT create_project(1, 'П');
SELECT create_project(1, repeat('Ж', 256));

SELECT project_id, char_length(name) AS name_length
FROM projects
WHERE name = repeat('Ж', 256);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Проверка создания проекта: проектный администратор');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Проверка создания проекта: исходный проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-701, -701, -701);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-701, -701, 1, -701);

SELECT create_project(-701, 'Проверка создания проекта: запрещённое создание');

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Проверка создания проекта: обычный автор');

SELECT create_project(-701, 'Проверка создания проекта: запрещённая операция');

ROLLBACK;

BEGIN;

SELECT create_project(-999999, 'Проверка создания проекта: неизвестный автор');

ROLLBACK;

BEGIN;

SELECT create_project(NULL, 'Проверка создания проекта: автор NULL');

ROLLBACK;

BEGIN;

SELECT create_project(1, '');

ROLLBACK;

BEGIN;

SELECT create_project(1, '   ');

ROLLBACK;

BEGIN;

SELECT create_project(1, NULL);

ROLLBACK;

BEGIN;

SELECT create_project(1, repeat('Ж', 257));

ROLLBACK;

BEGIN;

SELECT create_project(1, 'Проверка создания проекта: полный откат');

SELECT count(*) FROM projects
WHERE name = 'Проверка создания проекта: полный откат';

SELECT create_project(1, '');

ROLLBACK;

SELECT count(*) FROM projects
WHERE name = 'Проверка создания проекта: полный откат';
