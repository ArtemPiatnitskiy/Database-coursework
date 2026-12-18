LOAD 'auto_explain';
SET application_name = 'vlad_auto_explain';
SET client_min_messages = log;
SET log_error_verbosity = verbose;
SET log_statement = 'all';
SET log_min_duration_statement = 0;
SET lock_timeout = '3s';
SET statement_timeout = '2min';
SET auto_explain.log_min_duration = -1;
SET auto_explain.log_analyze = on;
SET auto_explain.log_nested_statements = on;
SET auto_explain.log_buffers = on;
SET auto_explain.log_wal = on;
SET auto_explain.log_triggers = on;
SET auto_explain.log_verbose = on;
SET auto_explain.log_settings = on;
SET auto_explain.log_timing = on;
SET auto_explain.log_parameter_max_length = -1;
SET auto_explain.sample_rate = 1;
SET auto_explain.log_format = text;
SET auto_explain.log_level = log;

SELECT 'TRACE_BACKEND_PID=' || pg_backend_pid();
SELECT 'TRACE_DATABASE=' || current_database();
SET auto_explain.log_min_duration = 0;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT create_employee(2, 'Трассировка auto_explain: сотрудник');
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL rename_employee(2, 10000, 'Трассировка auto_explain: новое ФИО');
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL delete_employee(2, 5210);
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL delete_employee(1, 2);
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT create_project(2, 'Трассировка auto_explain: проект');
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL rename_project(2, 1, 'Трассировка auto_explain: новое название');
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL delete_project(2, 1);
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL delete_project(2, 191);
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT add_project_member(5210, 5209, 1);
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT grant_admin_role(2, 5220, 'project_admin', 1);
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT grant_admin_role(1, 10000, 'system_admin');
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL revoke_admin_role(2, 180003);
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL revoke_admin_role(1, 2);
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL remove_project_member(5210, 1, 11);
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL remove_project_member(2, 1, 1);
ROLLBACK;

BEGIN READ ONLY;
SELECT count(*) FROM get_admin_assignments(1);
ROLLBACK;

BEGIN READ ONLY;
SELECT count(*) FROM get_admin_assignment_history(1);
ROLLBACK;

BEGIN READ ONLY;
SELECT * FROM get_project_administration_report(1);
ROLLBACK;

SET auto_explain.log_min_duration = -1;
RESET log_statement;
RESET log_min_duration_statement;
RESET log_error_verbosity;
RESET client_min_messages;
RESET lock_timeout;
RESET statement_timeout;
RESET application_name;
