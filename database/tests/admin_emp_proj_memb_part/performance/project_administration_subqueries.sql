-- Без CTE, но с тем же порядком вычислений: сначала подсчёты, потом JOIN.
SELECT p.project_id, p.name,
       coalesce(m.member_count, 0), coalesce(a.project_admin_count, 0),
       round(coalesce(m.member_count, 0)::numeric
             / nullif(coalesce(a.project_admin_count, 0), 0), 2)
FROM projects p
LEFT JOIN (
    SELECT project_id, count(*) AS member_count
    FROM project_members
    GROUP BY project_id
) m ON m.project_id = p.project_id
LEFT JOIN (
    SELECT assignments.project_id, count(*) AS project_admin_count
    FROM admin_assignments assignments
    JOIN admin_roles roles USING (admin_role_id)
    WHERE roles.code = 'project_admin'
    GROUP BY assignments.project_id
) a ON a.project_id = p.project_id
ORDER BY p.project_id;
