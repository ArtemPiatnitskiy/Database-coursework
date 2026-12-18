CREATE OR REPLACE VIEW v_pending_role_requests AS
SELECT
    rr.request_id,
    pm.project_id,
    pm.employee_id,
    rr.role_id,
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
WHERE rr.status = 'pending';
