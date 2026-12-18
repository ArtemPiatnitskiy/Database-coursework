\set ON_ERROR_STOP on
\o /dev/null
SET TIME ZONE 'UTC';
\i /coursework/src/migrations/schema.sql
BEGIN;
SET seed.profile = 'main';
SET seed.years = '5';
SET seed.as_of = '2026-12-17';
\i /coursework/src/data/reference.sql
\i /coursework/src/administration/views/admins/v_admin_assignments_display.sql
\i /coursework/src/administration/views/members/v_project_members_display.sql
\i /coursework/src/administration/indexes/members.sql
\i /coursework/src/document_access/indexes/documents.sql
\i /coursework/src/administration/functions/admins/grant_admin_role.sql
\i /coursework/src/administration/functions/employees/create_employee.sql
\i /coursework/src/administration/functions/members/add_project_member.sql
\i /coursework/src/administration/functions/projects/create_project.sql
\i /coursework/src/administration/procedures/admins/revoke_admin_role.sql
\i /coursework/src/administration/procedures/employees/delete_employee.sql
\i /coursework/src/administration/procedures/employees/rename_employee.sql
\i /coursework/src/administration/procedures/members/remove_project_member.sql
\i /coursework/src/administration/procedures/projects/delete_project.sql
\i /coursework/src/administration/procedures/projects/rename_project.sql
\i /coursework/src/administration/queries/admins/get_admin_assignments.sql
\i /coursework/src/administration/queries/audit/get_admin_assignment_history.sql
\i /coursework/src/administration/queries/projects/get_project_administration_report.sql
\i /coursework/src/administration/triggers/admins/check_admin_assignment_project.sql
\i /coursework/src/administration/triggers/audit/audit_admin_assignment.sql
-- История уже содержит аудит. Триггеры ролей и документов устанавливаем после импорта.
\echo 00_profile.sql
\i /coursework/year_data/00_profile.sql
\echo 01_organization.sql
\i /coursework/year_data/01_organization.sql
\echo 02_administration.sql
\i /coursework/year_data/02_administration.sql
\echo 03_catalog.sql
\i /coursework/year_data/03_catalog.sql
\echo 04_requests.sql
\i /coursework/year_data/04_requests.sql
\echo 05_assignments_and_history.sql
\i /coursework/year_data/05_assignments_and_history.sql
\echo 06_validate.sql
\i /coursework/year_data/06_validate.sql
\i /coursework/src/document_access/views/mv.sql
\i /coursework/src/document_access/views/view1.sql
\i /coursework/src/document_access/views/view2.sql
\i /coursework/src/document_access/indexes/monthly_permissions.sql
\i /coursework/src/document_access/functions/01_access_functions.sql
\i /coursework/src/document_access/triggers/02_validation_trigger.sql
\i /coursework/src/document_access/triggers/03_audit.sql
\i /coursework/src/document_access/procedures/04_change_role_permission.sql
\i /coursework/src/role_requests/install.psql
\i /coursework/src/role_requests/views/current.sql
\i /coursework/src/role_requests/views/monthly.sql
\i /coursework/src/role_requests/views/pending.sql
\i /coursework/src/role_requests/indexes/monthly_requests.sql
\i /coursework/src/role_requests/indexes/role_audit.sql
\i /coursework/src/role_requests/indexes/role_requests.sql
\i /coursework/src/role_requests/indexes/roles.sql
ANALYZE;
COMMIT;
\o
\echo Ready
