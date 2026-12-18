-- Run after importing requests. Requires the unique index in indexes/roles.sql.
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_monthly_role_request_stats;
