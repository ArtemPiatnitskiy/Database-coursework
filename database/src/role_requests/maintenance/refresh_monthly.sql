-- Run after importing requests. Requires the unique index in indexes/monthly_requests.sql.
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_monthly_role_request_stats;
