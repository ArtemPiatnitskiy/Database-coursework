-- 285 действующих проектных администраторов.
-- Проекты 186..190 с участниками, но без своего администратора.
WITH candidates AS (
    SELECT employee_id, project_id,
           row_number() OVER (PARTITION BY project_id ORDER BY member_id) AS position
    FROM project_members
)
INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
SELECT c.employee_id, r.admin_role_id, c.project_id
FROM candidates c CROSS JOIN admin_roles r
WHERE r.code = 'project_admin'
  AND c.position <= CASE WHEN c.project_id <= 5 THEN 5
                         WHEN c.project_id <= 20 THEN 3
                         WHEN c.project_id <= 70 THEN 2
                         WHEN c.project_id <= 185 THEN 1 ELSE 0 END
ORDER BY c.project_id, c.position;
