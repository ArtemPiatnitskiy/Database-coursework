-- В этой транзакции предварительно выполнить ../actor.sql.
INSERT INTO admin_assignments (employee_id, admin_role_id)
SELECT 1, admin_role_id FROM admin_roles WHERE code = 'superadmin'
UNION ALL
SELECT 2, admin_role_id FROM admin_roles WHERE code = 'system_admin';
