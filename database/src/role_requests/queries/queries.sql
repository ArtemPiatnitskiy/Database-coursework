SELECT
    rr.request_id,
    e.full_name,
    pr.name AS role_name,
    rr.submitted_at,
    rr.reason
FROM role_requests AS rr
JOIN project_members AS pm
USING (member_id)
JOIN employees AS e
USING (employee_id)
JOIN project_roles AS pr
USING (role_id, project_id)
WHERE status = 'pending' AND project_id = 1
ORDER BY submitted_at, request_id
LIMIT 20;


SELECT
    ra.assignment_id,
    e.full_name,
    pr.name AS role_name,
    ra.assigned_at,
    COALESCE(CAST(ra.source_request_id AS text), 'Прямая выдача')
FROM role_assignments AS ra
JOIN project_roles AS pr
    USING (role_id)
JOIN project_members
    USING (member_id)
JOIN employees AS e
USING (employee_id)
ORDER BY assigned_at, assignment_id