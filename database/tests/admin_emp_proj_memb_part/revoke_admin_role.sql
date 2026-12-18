-- Функция revoke_admin_role должна быть заранее создана в БД.
-- ID ролей из начального набора: 1 — project_admin, 2 — system_admin, 3 — superadmin.
-- Каждый блок BEGIN ... ROLLBACK выполнять отдельно; после ожидаемой ошибки выполнить ROLLBACK.
-- Проверочные назначения имеют отрицательные ID; счётчик аудита при откате не возвращается.

-- 1. Успешный отзыв: суперадминистратор отзывает все виды ролей;
-- системный администратор — проектную роль, включая собственную.
-- После пяти вызовов остаются только два исходных глобальных назначения авторов.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: суперадминистратор'),
       (-2, 'Проверка: системный администратор'),
       (-3, 'Проверка: получатель проектной роли'),
       (-4, 'Проверка: получатель системной роли'),
       (-5, 'Проверка: получатель роли суперадминистратора'),
       (-6, 'Проверка: второй получатель проектной роли');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -3, -1), (-2, -6, -1), (-3, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, NULL), (-2, -2, 2, NULL),
       (-3, -3, 1, -1), (-4, -4, 2, NULL),
       (-5, -5, 3, NULL), (-6, -6, 1, -1), (-7, -2, 1, -1);

SELECT revoke_admin_role(-1, -3);
SELECT revoke_admin_role(-1, -4);
SELECT revoke_admin_role(-1, -5);
SELECT revoke_admin_role(-2, -6);
SELECT revoke_admin_role(-2, -7);

SELECT * FROM admin_assignments
WHERE admin_assignment_id BETWEEN -7 AND -1
ORDER BY admin_assignment_id;

ROLLBACK;

-- 2. Суперадминистратор может отозвать собственное назначение.
-- После вызова SELECT должен вернуть ноль строк.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: суперадминистратор');

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, NULL);

SELECT revoke_admin_role(-1, -1);
SELECT * FROM admin_assignments WHERE admin_assignment_id = -1;

ROLLBACK;

-- 3. Системный администратор отзывает системную роль: ожидается ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 2, NULL), (-2, -2, 2, NULL);

SELECT revoke_admin_role(-1, -2);

ROLLBACK;

-- 4. Системный администратор отзывает superadmin: ожидается ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 2, NULL), (-2, -2, 3, NULL);

SELECT revoke_admin_role(-1, -2);

ROLLBACK;

-- 5. Администратор проекта отзывает чужое проектное административное назначение: ожидается ошибка.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1), (-2, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 1, -1), (-2, -2, 1, -1);

SELECT revoke_admin_role(-1, -2);

ROLLBACK;

-- 6. Администратор проекта отзывает собственное административное назначение: ожидается ошибка.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1), (-2, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 1, -1), (-2, -2, 1, -1);

SELECT revoke_admin_role(-1, -1);

ROLLBACK;

-- 7. Автор без административных назначений: ожидается ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-2, -2, 1, -1);

SELECT revoke_admin_role(-1, -2);

ROLLBACK;

-- 8. Несуществующий автор: ожидается ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-2, -2, 1, -1);

SELECT revoke_admin_role(-6, -2);

ROLLBACK;

-- 9. Несуществующее назначение: ожидается сообщение «назначение не найдено».
-- Ожидаемый SQLSTATE: P0002.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, NULL);

SELECT revoke_admin_role(-1, -8);

ROLLBACK;

-- 10. Повторный отзыв: первый вызов успешен, второй сообщает об отсутствии назначения.
-- Ожидаемый SQLSTATE: P0002.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, NULL), (-2, -2, 1, -1);

SELECT revoke_admin_role(-1, -2);
SELECT revoke_admin_role(-1, -2);

ROLLBACK;

-- 11. NULL вместо ID назначения: ожидается сообщение «назначение не найдено».
-- Ожидаемый SQLSTATE: P0002.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, NULL);

SELECT revoke_admin_role(-1, NULL);

ROLLBACK;

-- 12. NULL вместо ID автора: ожидается ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-2, -2, 1, -1);

SELECT revoke_admin_role(NULL, -2);

ROLLBACK;

-- 13. Системный администратор отзывает собственный глобальный уровень: ожидается ошибка.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 2, NULL), (-2, -2, 2, NULL);

SELECT revoke_admin_role(-1, -1);

ROLLBACK;
