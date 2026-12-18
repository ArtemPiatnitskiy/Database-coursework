BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
SELECT -2100 - n, 'Проверка периода истории ' || n
FROM generate_series(1, 60) n;

INSERT INTO admin_assignments (employee_id, admin_role_id)
SELECT e.employee_id, r.admin_role_id
FROM employees e CROSS JOIN admin_roles r
WHERE e.employee_id BETWEEN -2160 AND -2101 AND r.code = 'system_admin';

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

SELECT count(*) = 10 AS period_second_page_10_true
FROM get_admin_assignment_history(1, 50, 50, CURRENT_TIMESTAMP,
                                  CURRENT_TIMESTAMP + interval '1 microsecond');

SELECT count(*) = 60 AS from_only_60_true
FROM get_admin_assignment_history(p_actor_employee_id => 1, p_limit => 100,
                                  p_from => CURRENT_TIMESTAMP);

SELECT count(*) = 60 AS to_only_60_true
FROM get_admin_assignment_history(p_actor_employee_id => 1, p_limit => 100,
                                  p_to => CURRENT_TIMESTAMP + interval '1 microsecond');

SELECT count(*) = 0 AS upper_boundary_excluded_true
FROM get_admin_assignment_history(1, 100, 0, CURRENT_TIMESTAMP - interval '1 microsecond',
                                  CURRENT_TIMESTAMP);

SELECT count(*) = 0 AS future_period_empty_true
FROM get_admin_assignment_history(1, 50, 0, CURRENT_TIMESTAMP + interval '1 microsecond',
                                  CURRENT_TIMESTAMP + interval '2 microseconds');

SELECT ARRAY(
    SELECT h.audit_id FROM get_admin_assignment_history(1, 50, 50, NULL, NULL) WITH ORDINALITY h
    ORDER BY h.ordinality
) = ARRAY(
    SELECT h.audit_id FROM get_admin_assignment_history(1, 50, 50) WITH ORDINALITY h
    ORDER BY h.ordinality
) AS null_period_matches_old_call_true;

ROLLBACK;

BEGIN;
SELECT * FROM get_admin_assignment_history(1, 50, 0, '2026-01-01 00:00:00+00',
                                           '2026-01-01 00:00:00+00');
ROLLBACK;

BEGIN;
SELECT * FROM get_admin_assignment_history(1, 50, 0, '2026-02-01 00:00:00+00',
                                           '2026-01-01 00:00:00+00');
ROLLBACK;

BEGIN;
SELECT * FROM get_admin_assignment_history(120, 50, 0, '2026-01-01 00:00:00+00',
                                           '2027-01-01 00:00:00+00');
ROLLBACK;
