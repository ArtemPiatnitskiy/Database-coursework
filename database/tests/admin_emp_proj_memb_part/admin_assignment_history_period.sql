-- Отдельно установить актуальную функцию get_admin_assignment_history до тестов.
-- Малый учебный набор: сотрудник 1 — superadmin, 120 — обычный сотрудник, аудит пуст.
-- Каждый BEGIN ... ROLLBACK выполнять отдельно. После ошибки выполнить ROLLBACK.
-- События создаёт настоящий триггер; тестовые строки откатываются, identity продвигается.

-- 1. В одной транзакции триггер пишет 60 событий с changed_at=CURRENT_TIMESTAMP.
-- Ожидаемый SQLSTATE: 00000. Во всех семи SELECT ожидается true.
BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
SELECT -2100 - n, 'Проверка периода истории ' || n
FROM generate_series(1, 60) n;

INSERT INTO admin_assignments (employee_id, admin_role_id)
SELECT e.employee_id, r.admin_role_id
FROM employees e CROSS JOIN admin_roles r
WHERE e.employee_id BETWEEN -2160 AND -2101 AND r.code = 'system_admin';

-- Начало включается: первая страница совпадает с прямой выборкой периода.
SELECT ARRAY(
    SELECT h.audit_id
    FROM get_admin_assignment_history(1, 50, 0, CURRENT_TIMESTAMP,
                                      CURRENT_TIMESTAMP + interval '1 microsecond') WITH ORDINALITY h
    ORDER BY h.ordinality
) = ARRAY(
    SELECT a.audit_id FROM admin_assignment_audit a
    WHERE a.changed_at >= CURRENT_TIMESTAMP
      AND a.changed_at < CURRENT_TIMESTAMP + interval '1 microsecond'
    ORDER BY a.audit_id LIMIT 50
) AS period_first_page_matches_true;

-- OFFSET применяется после отбора периода: на второй странице остаётся 10 событий.
SELECT count(*) = 10 AS period_second_page_10_true
FROM get_admin_assignment_history(1, 50, 50, CURRENT_TIMESTAMP,
                                  CURRENT_TIMESTAMP + interval '1 microsecond');

-- Только нижняя граница; именованные параметры, offset по умолчанию равен 0.
SELECT count(*) = 60 AS from_only_60_true
FROM get_admin_assignment_history(p_actor_employee_id => 1, p_limit => 100,
                                  p_from => CURRENT_TIMESTAMP);

-- Только верхняя граница, включающая тестовые события.
SELECT count(*) = 60 AS to_only_60_true
FROM get_admin_assignment_history(p_actor_employee_id => 1, p_limit => 100,
                                  p_to => CURRENT_TIMESTAMP + interval '1 microsecond');

-- Конец исключается: ни одно событие на точной верхней границе не попало в ответ.
SELECT count(*) = 0 AS upper_boundary_excluded_true
FROM get_admin_assignment_history(1, 100, 0, CURRENT_TIMESTAMP - interval '1 microsecond',
                                  CURRENT_TIMESTAMP);

-- Пустой период после тестовых событий.
SELECT count(*) = 0 AS future_period_empty_true
FROM get_admin_assignment_history(1, 50, 0, CURRENT_TIMESTAMP + interval '1 microsecond',
                                  CURRENT_TIMESTAMP + interval '2 microseconds');

-- Две NULL-границы означают отсутствие фильтра. Старый вызов с тремя аргументами работает.
SELECT ARRAY(
    SELECT h.audit_id FROM get_admin_assignment_history(1, 50, 50, NULL, NULL) WITH ORDINALITY h
    ORDER BY h.ordinality
) = ARRAY(
    SELECT h.audit_id FROM get_admin_assignment_history(1, 50, 50) WITH ORDINALITY h
    ORDER BY h.ordinality
) AS null_period_matches_old_call_true;

ROLLBACK;

-- 2. Пустой интервал с равными границами запрещён: invalid_parameter_value (22023).
BEGIN;
SELECT * FROM get_admin_assignment_history(1, 50, 0, '2026-01-01 00:00:00+00',
                                           '2026-01-01 00:00:00+00');
ROLLBACK;

-- 3. Начало позже конца: invalid_parameter_value (22023).
BEGIN;
SELECT * FROM get_admin_assignment_history(1, 50, 0, '2026-02-01 00:00:00+00',
                                           '2026-01-01 00:00:00+00');
ROLLBACK;

-- 4. Период не даёт обычному сотруднику права читать историю: insufficient_privilege (42501).
BEGIN;
SELECT * FROM get_admin_assignment_history(120, 50, 0, '2026-01-01 00:00:00+00',
                                           '2027-01-01 00:00:00+00');
ROLLBACK;
