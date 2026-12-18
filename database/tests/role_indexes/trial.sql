-- Optional experiment after measure. Compare against role_requests_by_decision.
BEGIN;
CREATE INDEX trial_review ON role_requests(decided_at)
    INCLUDE (member_id, submitted_at, request_id, decided_by_name)
    WHERE status <> 'pending';
SELECT pg_size_pretty(pg_relation_size('trial_review'));
