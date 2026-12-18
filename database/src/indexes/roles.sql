CREATE INDEX project_roles_by_project ON project_roles (project_id);
CREATE INDEX role_requests_pending_by_role ON role_requests (role_id)
    WHERE status = 'pending';
CREATE INDEX role_audit_by_recipient ON role_assignment_audit
    (employee_id, changed_at DESC, audit_id DESC);
CREATE INDEX role_requests_by_decision ON role_requests (decided_at)
    WHERE status <> 'pending';
CREATE UNIQUE INDEX monthly_role_requests_by_project
    ON mv_monthly_role_request_stats (project_id, month_start);
-- Period report without a recipient constraint.
CREATE INDEX role_audit_by_date ON role_assignment_audit (changed_at);
