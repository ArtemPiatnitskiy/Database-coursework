-- Две SQL-консоли одной БД. Выполнять шаги по очереди, не весь файл сразу.
-- Процедура delete_project и административные триггеры уже установлены.
-- Здесь COMMIT нужен для проверки конкуренции. После теста выполнить шаг 8.

-- 1. Консоль A: подготовка.
-- Сначала ожидаются нули. Если ID заняты, тест не запускать.
SELECT count(*) AS employees_0 FROM employees WHERE employee_id IN (-801, -802);
SELECT count(*) AS project_0 FROM projects WHERE project_id = -801;

BEGIN;
SET LOCAL app.actor_employee_id = '-801';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Тест конкуренции: автор'), (-802, 'Тест конкуренции: участник');
INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Тест конкуренции: проект');
INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-801, -802, -801);

-- Роли из data/reference.sql: 2 = system_admin, 1 = project_admin.
INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
VALUES (-801, 2, NULL), (-802, 1, -801);

COMMIT;

-- 2. Консоль A: удалить проект, но пока не завершать транзакцию.
BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL delete_project(-801, -801);

-- 3. Консоль B: этот вызов должен ждать завершения A.
BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL delete_project(-801, -801);

-- 4. Консоль A: подтвердить первое удаление.
COMMIT;

-- 5. Консоль B: после COMMIT в A ожидается serialization_failure (40001).
-- Откатить всю транзакцию.
ROLLBACK;

-- 6. Консоль B: повтор в новой транзакции — no_data_found (P0002).
BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL delete_project(-801, -801);
ROLLBACK;

-- 7. Любая консоль: проекта нет, административный отзыв ровно один.
SELECT count(*) AS project_0 FROM projects WHERE project_id = -801;
SELECT count(*) AS revoke_1 FROM admin_assignment_audit
WHERE employee_id = -802 AND action = 'revoke' AND actor_employee_id = -801;

-- 8. Любая консоль: удалить только тестовые строки и их аудит.
BEGIN;
SET LOCAL app.actor_employee_id = '-801';

DELETE FROM projects WHERE project_id = -801;
DELETE FROM employees WHERE employee_id IN (-801, -802);
DELETE FROM admin_assignment_audit
WHERE actor_employee_id = -801 AND employee_id IN (-801, -802);

COMMIT;

-- После очистки ожидаются нули.
SELECT count(*) AS employees_0 FROM employees WHERE employee_id IN (-801, -802);
SELECT count(*) AS project_0 FROM projects WHERE project_id = -801;
SELECT count(*) AS audit_0 FROM admin_assignment_audit
WHERE actor_employee_id = -801 AND employee_id IN (-801, -802);
