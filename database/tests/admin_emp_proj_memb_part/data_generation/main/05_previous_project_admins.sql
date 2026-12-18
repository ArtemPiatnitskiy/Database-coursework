-- 100 прошлых назначений; grant автоматически записывает настоящий триггер.
INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
SELECT m.employee_id, r.admin_role_id, m.project_id
FROM project_members m
JOIN (
    SELECT project_id, max(member_id) AS member_id
    FROM project_members WHERE project_id <= 100 GROUP BY project_id
) previous USING (project_id, member_id)
CROSS JOIN admin_roles r
WHERE r.code = 'project_admin'
ORDER BY m.project_id;
