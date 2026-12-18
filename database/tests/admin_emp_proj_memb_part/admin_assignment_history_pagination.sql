BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
SELECT -1900 - n, 'Проверка страниц истории ' || n
FROM generate_series(1, 60) n;

INSERT INTO admin_assignments (employee_id, admin_role_id)
SELECT e.employee_id, r.admin_role_id
FROM employees e CROSS JOIN admin_roles r
WHERE e.employee_id BETWEEN -1960 AND -1901 AND r.code = 'system_admin';

SELECT ARRAY(
    SELECT h.audit_id FROM get_admin_assignment_history(1) WITH ORDINALITY h
    ORDER BY h.ordinality
) = ARRAY(
    SELECT a.audit_id FROM admin_assignment_audit a ORDER BY a.audit_id LIMIT 50
) AS default_page_matches_true;

SELECT ARRAY(
    SELECT h.audit_id FROM get_admin_assignment_history(1, 50, 50) WITH ORDINALITY h
    ORDER BY h.ordinality
) = ARRAY(
    SELECT a.audit_id FROM admin_assignment_audit a ORDER BY a.audit_id LIMIT 50 OFFSET 50
) AS second_page_matches_true;

SELECT count(*) = 1 AS limit_1_true
FROM get_admin_assignment_history(p_actor_employee_id => 1, p_limit => 1, p_offset => 1);

SELECT count(*) = least(100, (SELECT count(*) FROM admin_assignment_audit)) AS limit_100_true
FROM get_admin_assignment_history(1, 100, 0);

SELECT count(*) = 0 AS end_page_empty_true
FROM get_admin_assignment_history(1, 50, (SELECT count(*)::integer FROM admin_assignment_audit));

SELECT count(*) = 0 AS large_offset_empty_true
FROM get_admin_assignment_history(1, 50, 2147483647);

ROLLBACK;

BEGIN;
SELECT * FROM get_admin_assignment_history(1, 0, 0);
ROLLBACK;

BEGIN;
SELECT * FROM get_admin_assignment_history(1, -1, 0);
ROLLBACK;

BEGIN;
SELECT * FROM get_admin_assignment_history(1, 101, 0);
ROLLBACK;

BEGIN;
SELECT * FROM get_admin_assignment_history(1, NULL, 0);
ROLLBACK;

BEGIN;
SELECT * FROM get_admin_assignment_history(1, 50, -1);
ROLLBACK;

BEGIN;
SELECT * FROM get_admin_assignment_history(1, 50, NULL);
ROLLBACK;
