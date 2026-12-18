-- Нужны две SQL-консоли с подключением к одной access_control_dev.
-- По исходным данным: сотрудник 1 — superadmin, сотрудник 2 — system_admin.
-- Выполнять по шагам в указанных консолях, а не весь файл подряд.
-- Используем READ COMMITTED, отдельные тестовые строки и настоящие COMMIT.
-- После всех сценариев выполнить очистку в конце файла.
-- Счётчики identity после проверки не возвращаются назад.

-- ПОДГОТОВКА: выполнить один раз в любой консоли.
-- Тестовые ID -501 ... -504 должны быть свободны.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-501, 'Проверка конкуренции выдачи: первый получатель'),
       (-502, 'Проверка конкуренции выдачи: второй получатель'),
       (-503, 'Проверка конкуренции выдачи: конфликт с COMMIT'),
       (-504, 'Проверка конкуренции выдачи: конфликт с ROLLBACK');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-501, 'Проверка конкуренции административных выдач');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-501, -501, -501), (-502, -502, -501),
       (-503, -503, -501), (-504, -504, -501);

COMMIT;


-- СЦЕНАРИЙ 1: разные назначения и аудит добавляются без ожидания завершения друг друга.
-- КОНСОЛЬ A: выполнить BEGIN и SELECT, оставив транзакцию открытой.
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT grant_admin_role(1, -501, 'project_admin', -501);

-- КОНСОЛЬ B: выполнить BEGIN и SELECT, пока A ещё не завершена.
-- Вызов должен вернуть ID сразу, без ожидания COMMIT в A.
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT grant_admin_role(2, -502, 'project_admin', -501);

-- КОНСОЛЬ B: сначала зафиксировать вторую выдачу.
COMMIT;

-- КОНСОЛЬ B: пока A открыта, видна только запись аудита для сотрудника -502 с автором 2.
-- Её audit_id больше номера пока незафиксированной записи A.
SELECT audit_id, actor_employee_id, action, employee_id
FROM admin_assignment_audit
WHERE employee_id IN (-501, -502)
ORDER BY audit_id;

-- КОНСОЛЬ A: теперь зафиксировать первую выдачу.
COMMIT;

-- ПРОВЕРКА: две записи grant с разными ID и авторами 1 и 2 соответственно.
-- Порядок выдачи audit_id здесь не совпал с порядком COMMIT.
SELECT audit_id, actor_employee_id, action, employee_id
FROM admin_assignment_audit
WHERE employee_id IN (-501, -502)
ORDER BY audit_id;


-- СЦЕНАРИЙ 2: одна и та же пара сотрудник–проект, первый вызов делает COMMIT.
-- КОНСОЛЬ A: выполнить BEGIN и SELECT, оставив транзакцию открытой.
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT grant_admin_role(1, -503, 'project_admin', -501);

-- КОНСОЛЬ B: выполнить BEGIN и SELECT; вызов должен ждать завершения A.
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT grant_admin_role(2, -503, 'project_admin', -501);

-- КОНСОЛЬ A: после того как B начал ждать, зафиксировать выдачу.
COMMIT;

-- КОНСОЛЬ B: ожидается ошибка UNIQUE admin_assignments_pair.
ROLLBACK;

-- ПРОВЕРКА: одно назначение и ровно один grant от автора 1.
SELECT count(*) FROM admin_assignments
WHERE employee_id = -503 AND project_id = -501;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -503
ORDER BY audit_id;


-- СЦЕНАРИЙ 3: одна и та же пара сотрудник–проект, первый вызов делает ROLLBACK.
-- КОНСОЛЬ A: выполнить BEGIN и SELECT, оставив транзакцию открытой.
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT grant_admin_role(1, -504, 'project_admin', -501);

-- КОНСОЛЬ B: выполнить BEGIN и SELECT; вызов должен ждать завершения A.
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT grant_admin_role(2, -504, 'project_admin', -501);

-- КОНСОЛЬ A: после того как B начал ждать, отменить первую выдачу.
ROLLBACK;

-- КОНСОЛЬ B: вызов успешно возвращает ID; зафиксировать вторую выдачу.
COMMIT;

-- ПРОВЕРКА: одно назначение и ровно один grant от автора 2.
-- Отменённая выдача автора 1 не должна остаться в аудите.
SELECT count(*) FROM admin_assignments
WHERE employee_id = -504 AND project_id = -501;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -504
ORDER BY audit_id;


-- ОЧИСТКА: выполнять после завершения обеих транзакций.
-- Удаляются только назначения, участники, проект, сотрудники и аудит данного теста.
BEGIN;
SET LOCAL app.actor_employee_id = '1';

DELETE FROM admin_assignments
WHERE employee_id IN (-501, -502, -503, -504) AND project_id = -501;

DELETE FROM employees WHERE employee_id IN (-501, -502, -503, -504);
DELETE FROM projects WHERE project_id = -501;
DELETE FROM admin_assignment_audit WHERE employee_id IN (-501, -502, -503, -504);

COMMIT;
