-- Только настройки нового измерительного подключения.
SET application_name = 'vlad_report_repeats';
SET client_min_messages = warning;
SET statement_timeout = '60s';
SET auto_explain.log_min_duration = -1;
SET log_statement = 'none';
SET log_min_duration_statement = -1;
SET log_duration = off;
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
