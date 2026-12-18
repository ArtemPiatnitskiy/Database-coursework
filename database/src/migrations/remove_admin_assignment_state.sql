-- Для существующей базы. Сначала сохраните резервную копию журнала.
-- Запуск через psql с параметром -v ON_ERROR_STOP=1.
BEGIN;
SET LOCAL lock_timeout = '5s';
\ir ../administration/triggers/audit/audit_admin_assignment.sql
ALTER TABLE admin_assignment_audit DROP COLUMN IF EXISTS assignment_state;
COMMIT;
