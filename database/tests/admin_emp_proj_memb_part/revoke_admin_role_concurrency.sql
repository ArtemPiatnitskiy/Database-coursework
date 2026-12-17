-- Нужны две SQL-консоли с подключением к одной access_control_dev.
-- Из исходных данных: сотрудник 1 — superadmin, назначение 4 — project_admin.
-- В сценарии 1 используем существующее назначение и в обеих консолях завершаем ROLLBACK.
-- Сценарий 2 ниже проверяет COMMIT на отдельных тестовых строках с последующей очисткой.
-- Счётчик identity аудита после проверок может продвинуться.

-- КОНСОЛЬ A: выполнить BEGIN и SELECT, но пока не выполнять ROLLBACK.
-- Назначение удалится внутри транзакции A и останется заблокированным.
BEGIN;

SELECT revoke_admin_role(1, 4);

-- Выполнить этот ROLLBACK только после запуска SELECT в консоли B.
ROLLBACK;

-- КОНСОЛЬ B: выполнить BEGIN и SELECT, пока транзакция A ещё открыта.
-- SELECT будет ждать освобождения строки.
BEGIN;
SELECT revoke_admin_role(1, 4);

-- После ROLLBACK в A строка снова доступна, и вызов в B успешно завершится.
-- Теперь выполнить ROLLBACK в B: исходное назначение сохранится.
ROLLBACK;

-- После обоих откатов исходная строка должна существовать.
SELECT * FROM admin_assignments WHERE admin_assignment_id = 4;


-- СЦЕНАРИЙ 2: первый отзыв делает COMMIT, второй получает «назначение не найдено».
-- Выполнять по шагам в двух консолях, а не весь файл подряд.
-- Здесь COMMIT необходим для проверки; используем отдельные тестовые строки.
-- После проверки обязательно выполнить очистку в конце сценария.

-- ПОДГОТОВКА: выполнить в любой консоли до запуска обоих отзывов.
-- ID -201 должны быть свободны; исходные строки проекта не затрагиваются.
BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-201, 'Проверка конкуренции: отзыв с COMMIT');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-201, 'Проверка конкуренции административных отзывов');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-201, -201, -201);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-201, -201, 1, -201);

COMMIT;

-- КОНСОЛЬ A: выполнить BEGIN и SELECT, оставив транзакцию открытой.
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT revoke_admin_role(1, -201);

-- КОНСОЛЬ B: выполнить BEGIN и SELECT, пока A ещё не завершена.
-- SELECT должен ждать блокировку; ROLLBACK пока не выполнять.
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT revoke_admin_role(2, -201);

-- КОНСОЛЬ A: после того как вызов B начал ждать, зафиксировать отзыв.
COMMIT;

-- КОНСОЛЬ B: после COMMIT в A ожидается no_data_found (P0002):
-- «Административное назначение -201 не найдено».
ROLLBACK;

-- ПРОВЕРКА: назначений 0; в аудите ровно один grant и один revoke, оба от автора 1.
SELECT count(*) FROM admin_assignments WHERE admin_assignment_id = -201;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -201
ORDER BY audit_id;

-- ОЧИСТКА: выполнять после завершения обеих транзакций.
-- Удаляются только строки данного теста, включая его события аудита.
BEGIN;
SET LOCAL app.actor_employee_id = '1';

DELETE FROM admin_assignments WHERE admin_assignment_id = -201;
DELETE FROM employees WHERE employee_id = -201;
DELETE FROM projects WHERE project_id = -201;
DELETE FROM admin_assignment_audit WHERE employee_id = -201;

COMMIT;
