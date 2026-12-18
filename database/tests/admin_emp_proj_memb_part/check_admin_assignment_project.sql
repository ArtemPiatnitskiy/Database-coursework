-- Сначала создать функцию и триггер из основного файла.
-- Каждый блок BEGIN ... ROLLBACK выполнять отдельно.
-- В случаях 2–8 ожидается ошибка; после неё выполнить ROLLBACK.

-- 1. Допустимые назначения: три строки должны добавиться.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка проектной роли'),
       (-2, 'Проверка системной роли'),
       (-3, 'Проверка суперадминистратора');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1), (-2, -2, -1), (-3, -3, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 1, -1), (-2, -2, 2, NULL), (-3, -3, 3, NULL);

SELECT * FROM admin_assignments
WHERE admin_assignment_id IN (-1, -2, -3);

ROLLBACK;

-- 2. Проектная роль без проекта: ожидается ошибка.

-- Ожидаемый SQLSTATE: 23514.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 1, NULL);

ROLLBACK;

-- 3. Системная роль с проектом: ожидается ошибка.

-- Ожидаемый SQLSTATE: 23514.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 2, -1);

ROLLBACK;

-- 4. Суперадминистратор с проектом: ожидается ошибка.

-- Ожидаемый SQLSTATE: 23514.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, -1);

ROLLBACK;

-- 5. Убрать проект у проектной роли через UPDATE: ожидается ошибка.

-- Ожидаемый SQLSTATE: 23514.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 1, -1);

UPDATE admin_assignments SET project_id = NULL
WHERE admin_assignment_id = -1;

ROLLBACK;

-- 6. Добавить проект системной роли через UPDATE: ожидается ошибка.

-- Ожидаемый SQLSTATE: 23514.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 2, NULL);

UPDATE admin_assignments SET project_id = -1
WHERE admin_assignment_id = -1;

ROLLBACK;

-- 7. Добавить проект суперадминистратору через UPDATE: ожидается ошибка.

-- Ожидаемый SQLSTATE: 23514.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, NULL);

UPDATE admin_assignments SET project_id = -1
WHERE admin_assignment_id = -1;

ROLLBACK;
-- 8. Неизвестный код административной роли: ошибка CHECK admin_roles_code_valid.
-- Ожидаемый SQLSTATE: 23514.
BEGIN;

INSERT INTO admin_roles (code) VALUES ('unknown_admin');

ROLLBACK;

