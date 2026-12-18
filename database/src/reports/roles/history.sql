SELECT
    raa.audit_id,
    raa.changed_at,
    raa.action,
    raa.actor_employee_id,
    actor.full_name AS actor_name,
    raa.role_id,
    pr.name AS role_name,
    raa.employee_id,
    target.full_name AS employee_name,
    raa.basis_request_id,
    raa.basis
FROM role_assignment_audit AS raa
LEFT JOIN employees AS actor
    ON raa.actor_employee_id = actor.employee_id
LEFT JOIN employees AS target
    ON raa.employee_id = target.employee_id
LEFT JOIN project_roles AS pr
USING (role_id)
WHERE raa.changed_at >= :'date_from'::timestamptz
  AND raa.changed_at < :'date_to'::timestamptz
  AND (:recipient_id::bigint IS NULL OR raa.employee_id = :recipient_id::bigint)
ORDER BY changed_at DESC, audit_id DESC;
