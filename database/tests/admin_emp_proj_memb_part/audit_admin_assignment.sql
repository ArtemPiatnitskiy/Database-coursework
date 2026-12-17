-- Функции выдачи и отзыва и триггер аудита должны быть заранее созданы в БД.
-- Каждый блок BEGIN ... ROLLBACK выполнять отдельно; после ошибки выполнить ROLLBACK.
-- Счётчики identity при откате не возвращаются назад.

-- 1. Выдача и отзыв через функции: ожидаются grant от автора 2 и revoke от автора 1.
-- В начальных данных: 1 — superadmin, 2 — system_admin.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: получатель');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита административных назначений');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-101, -101, -101);

SELECT grant_admin_role(2, -101, 'project_admin', -101);

SELECT revoke_admin_role(1, admin_assignment_id)
FROM admin_assignments
WHERE employee_id = -101 AND project_id = -101;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -101
ORDER BY audit_id;

-- Ожидается 0: назначение отозвано.
SELECT count(*) FROM admin_assignments WHERE employee_id = -101;

ROLLBACK;

-- После отката обе проверки должны вернуть 0.
SELECT count(*) FROM employees WHERE employee_id = -101;
SELECT count(*) FROM admin_assignment_audit WHERE employee_id = -101;

-- 2. Прямые INSERT и DELETE: два grant и два revoke с автором 1.
-- Глобальные роли должны сохраниться в журнале с project_id = NULL.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: system_admin'),
       (-102, 'Проверка аудита: superadmin');

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-101, -101, 2, NULL), (-102, -102, 3, NULL);

DELETE FROM admin_assignments WHERE admin_assignment_id IN (-101, -102);

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id IN (-101, -102)
ORDER BY employee_id, audit_id;

ROLLBACK;

-- 3. Исключение из проекта: каскадный отзыв с автором 2.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: исключаемый участник');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита каскадного отзыва');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-101, -101, -101);

SELECT grant_admin_role(1, -101, 'project_admin', -101);

SET LOCAL app.actor_employee_id = '2';
DELETE FROM project_members WHERE member_id = -101;

-- Ожидаются grant от автора 1, revoke от автора 2 и 0 действующих назначений.
SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -101
ORDER BY audit_id;
SELECT count(*) FROM admin_assignments WHERE employee_id = -101;

ROLLBACK;

-- 4. Без автора INSERT завершается ошибкой, назначение не сохраняется.
-- Ожидаемый SQLSTATE: 55000.
BEGIN;
SET LOCAL app.actor_employee_id = '';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: автор не указан');

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-101, -101, 2, NULL);

ROLLBACK;

-- После отката ожидается 0.
SELECT count(*) FROM admin_assignments WHERE admin_assignment_id = -101;

-- 5. Без автора DELETE завершается ошибкой; существующее назначение сохраняется.
-- Ожидаемый SQLSTATE: 55000.
BEGIN;
SET LOCAL app.actor_employee_id = '';

DELETE FROM admin_assignments WHERE admin_assignment_id = 4;

ROLLBACK;

-- После отката ожидается 1.
SELECT count(*) FROM admin_assignments WHERE admin_assignment_id = 4;

-- 6. Удаление сотрудника: исторические ID и код роли сохраняются после каскада.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: удаляемый сотрудник');

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-101, -101, 2, NULL);

DELETE FROM employees WHERE employee_id = -101;

-- Ожидаются grant и revoke от автора 1; сотрудник уже отсутствует.
SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -101
ORDER BY audit_id;
SELECT count(*) FROM employees WHERE employee_id = -101;

ROLLBACK;

-- После завершения транзакции установленный в ней автор не должен сохраняться: ожидается NULL.
SELECT NULLIF(current_setting('app.actor_employee_id', true), '') AS actor_after_rollback;

-- 7. Функции заменяют прежнего автора контекста своим проверенным параметром.
-- Ожидаются grant от автора 1 и revoke от автора 2, а не от 999999.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;
SET LOCAL app.actor_employee_id = '999999';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: смена автора');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка смены автора');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-101, -101, -101);

SELECT grant_admin_role(1, -101, 'project_admin', -101);
SELECT revoke_admin_role(2, admin_assignment_id)
FROM admin_assignments
WHERE employee_id = -101 AND project_id = -101;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -101
ORDER BY audit_id;

ROLLBACK;

-- 8. Суперадминистратор отзывает собственную роль.
-- В аудите остаются grant от автора 1 и revoke от автора -101.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: самостоятельный отзыв');

SELECT grant_admin_role(1, -101, 'superadmin');
SELECT revoke_admin_role(-101, admin_assignment_id)
FROM admin_assignments
WHERE employee_id = -101 AND project_id IS NULL;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -101
ORDER BY audit_id;

-- Ожидается 0: у автора больше нет административного назначения.
SELECT count(*) FROM admin_assignments WHERE employee_id = -101;

ROLLBACK;

-- 9. Удаление проекта отзывает два его назначения, сохраняя назначение в другом проекте.
-- Ожидаются три grant от автора 1 и два revoke от автора 2.
-- В истории отзыва project_id = -101 сохраняется после удаления проекта.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: первый администратор'),
       (-102, 'Проверка аудита: второй администратор');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: удаляемый проект'),
       (-102, 'Проверка аудита: сохраняемый проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-101, -101, -101), (-102, -102, -101), (-103, -101, -102);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-101, -101, 1, -101), (-102, -102, 1, -101), (-103, -101, 1, -102);

SET LOCAL app.actor_employee_id = '2';
DELETE FROM projects WHERE project_id = -101;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id IN (-101, -102)
ORDER BY audit_id;

-- Ожидается только назначение -103 в проекте -102.
SELECT admin_assignment_id, employee_id, project_id
FROM admin_assignments
WHERE employee_id IN (-101, -102)
ORDER BY admin_assignment_id;

ROLLBACK;

-- 10. Массовое добавление и удаление всех трёх видов ролей.
-- Повторный DELETE удаляет 0 строк и не создаёт лишних событий.
-- Ожидаются шесть событий: три grant и три revoke с правильными кодами ролей.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: project_admin'),
       (-102, 'Проверка аудита: system_admin'),
       (-103, 'Проверка аудита: superadmin');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка массовых событий аудита');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-101, -101, -101);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-101, -101, 1, -101), (-102, -102, 2, NULL), (-103, -103, 3, NULL);

DELETE FROM admin_assignments WHERE admin_assignment_id IN (-101, -102, -103);
DELETE FROM admin_assignments WHERE admin_assignment_id IN (-101, -102, -103);

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id IN (-101, -102, -103)
ORDER BY employee_id, audit_id;

SELECT action, count(*)
FROM admin_assignment_audit
WHERE employee_id IN (-101, -102, -103)
GROUP BY action
ORDER BY action;

ROLLBACK;

-- 11. Автор задан не числом: ожидается ошибка преобразования в bigint.
-- После ROLLBACK назначение и аудит для тестового сотрудника отсутствуют.
-- Ожидаемый SQLSTATE: 22P02.
BEGIN;
SET LOCAL app.actor_employee_id = 'not-an-id';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: неверный формат автора');

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-101, -101, 2, NULL);

ROLLBACK;

SELECT count(*) FROM admin_assignments WHERE employee_id = -101;
SELECT count(*) FROM admin_assignment_audit WHERE employee_id = -101;

-- 12. Успешная выдача с аудитом, затем ошибка и полный откат транзакции.
-- Перед ошибкой виден один grant. Вторая выдача нарушает уникальность глобального назначения.
-- Ожидаемый SQLSTATE: 23505.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: полный откат');

SELECT grant_admin_role(1, -101, 'system_admin');

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -101
ORDER BY audit_id;

SELECT grant_admin_role(1, -101, 'superadmin');

ROLLBACK;

-- После отката все три проверки должны вернуть 0, включая аудит первой успешной выдачи.
SELECT count(*) FROM employees WHERE employee_id = -101;
SELECT count(*) FROM admin_assignments WHERE employee_id = -101;
SELECT count(*) FROM admin_assignment_audit WHERE employee_id = -101;
