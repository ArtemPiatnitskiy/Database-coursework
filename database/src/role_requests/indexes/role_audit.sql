CREATE INDEX role_audit_by_recipient ON role_assignment_audit
    (employee_id, changed_at DESC, audit_id DESC);

CREATE INDEX role_audit_by_date ON role_assignment_audit (changed_at);
