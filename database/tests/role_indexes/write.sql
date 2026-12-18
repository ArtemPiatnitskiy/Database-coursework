CREATE TEMP TABLE audit_copy (LIKE role_assignment_audit INCLUDING ALL);
CREATE TEMP TABLE batch AS SELECT * FROM role_assignment_audit ORDER BY audit_id LIMIT 20000;
