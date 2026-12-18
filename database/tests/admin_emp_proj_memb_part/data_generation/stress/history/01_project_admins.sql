-- 1800 проектных назначений. В истории этот INSERT повторяется 100 раз с отзывом,
-- затем ещё один раз для действующих назначений.
INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
SELECT 3 + ((p.project_id * 37 + n - 1 + 20261118) % 9998), r.admin_role_id, p.project_id
FROM projects p CROSS JOIN generate_series(1, 10) AS n
CROSS JOIN admin_roles r
WHERE p.project_id <= 180 AND r.code = 'project_admin';
