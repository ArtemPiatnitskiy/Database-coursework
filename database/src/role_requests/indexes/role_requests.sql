CREATE INDEX role_requests_pending_by_role ON role_requests (role_id)
    WHERE status = 'pending';

CREATE INDEX role_requests_by_decision ON role_requests (decided_at)
    WHERE status IN ('approved', 'rejected');
