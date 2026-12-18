SELECT request_id, full_name, role_name, submitted_at, reason
FROM v_pending_role_requests
WHERE project_id = :project_id
ORDER BY submitted_at, request_id
LIMIT :page_size;
