-- Сначала отдельно установить database/src/administration/queries/audit/get_admin_assignment_history.sql.
-- Малый учебный набор: сотрудник 1 — superadmin. Каждый блок выполнять отдельно.
-- После ожидаемой ошибки выполнить ROLLBACK. Все тестовые строки откатываются.
-- Identity назначений и аудита может продвинуться.

-- 1. Создаём 60 настоящих событий через установленный триггер аудита.
-- Ожидаемый SQLSTATE: 00000. Во всех SELECT ожидается true.
BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
SELECT -1900 - n, 'Проверка страниц истории ' || n
FROM generate_series(1, 60) n;

INSERT INTO admin_assignments (employee_id, admin_role_id)
SELECT e.employee_id, r.admin_role_id
FROM employees e CROSS JOIN admin_roles r
WHERE e.employee_id BETWEEN -1960 AND -1901 AND r.code = 'system_admin';

-- По умолчанию первые 50 событий по audit_id; учитывается и исходная история.
SELECT ARRAY(
    SELECT h.audit_id FROM get_admin_assignment_history(1) WITH ORDINALITY h
    ORDER BY h.ordinality
) = ARRAY(
    SELECT a.audit_id FROM admin_assignment_audit a ORDER BY a.audit_id LIMIT 50
) AS default_page_matches_true;

-- Следующая страница: те же порядок и события, что в прямой выборке.
SELECT ARRAY(
    SELECT h.audit_id FROM get_admin_assignment_history(1, 50, 50) WITH ORDINALITY h
    ORDER BY h.ordinality
) = ARRAY(
    SELECT a.audit_id FROM admin_assignment_audit a ORDER BY a.audit_id LIMIT 50 OFFSET 50
) AS second_page_matches_true;

-- Обе допустимые границы размера страницы и именованные параметры.
SELECT count(*) = 1 AS limit_1_true
FROM get_admin_assignment_history(p_actor_employee_id => 1, p_limit => 1, p_offset => 1);

SELECT count(*) = least(100, (SELECT count(*) FROM admin_assignment_audit)) AS limit_100_true
FROM get_admin_assignment_history(1, 100, 0);

-- Смещение в конец и большое допустимое смещение дают пустую страницу.
SELECT count(*) = 0 AS end_page_empty_true
FROM get_admin_assignment_history(1, 50, (SELECT count(*)::integer FROM admin_assignment_audit));

SELECT count(*) = 0 AS large_offset_empty_true
FROM get_admin_assignment_history(1, 50, 2147483647);

ROLLBACK;

-- 2. Нулевой размер страницы: invalid_parameter_value (22023).
BEGIN;
SELECT * FROM get_admin_assignment_history(1, 0, 0);
ROLLBACK;

-- 3. Отрицательный размер: invalid_parameter_value (22023).
BEGIN;
SELECT * FROM get_admin_assignment_history(1, -1, 0);
ROLLBACK;

-- 4. Размер больше 100: invalid_parameter_value (22023).
BEGIN;
SELECT * FROM get_admin_assignment_history(1, 101, 0);
ROLLBACK;

-- 5. NULL-размер нельзя использовать для снятия ограничения: 22023.
BEGIN;
SELECT * FROM get_admin_assignment_history(1, NULL, 0);
ROLLBACK;

-- 6. Отрицательное смещение: invalid_parameter_value (22023).
BEGIN;
SELECT * FROM get_admin_assignment_history(1, 50, -1);
ROLLBACK;

-- 7. NULL-смещение: invalid_parameter_value (22023).
BEGIN;
SELECT * FROM get_admin_assignment_history(1, 50, NULL);
ROLLBACK;
