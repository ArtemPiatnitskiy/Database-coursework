-- Альтернатива для сравнения с текущим RETURN QUERY; исходный вариант не заменяется автоматически.
SELECT p.project_id, p.name,
       count(m.member_id) AS member_count,
       count(a.admin_assignment_id) AS project_admin_count,
       round(count(m.member_id)::numeric
             / nullif(count(a.admin_assignment_id), 0), 2) AS members_per_project_admin
FROM projects p
LEFT JOIN project_members m ON m.project_id = p.project_id
LEFT JOIN admin_assignments a
    ON a.employee_id = m.employee_id AND a.project_id = m.project_id
GROUP BY p.project_id, p.name
ORDER BY p.project_id;
