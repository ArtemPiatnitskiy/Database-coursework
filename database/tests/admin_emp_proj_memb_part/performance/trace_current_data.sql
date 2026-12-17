-- Трассировка существующего набора access_control_perf_vlad, без генератора данных.
-- Выполнять целиком в одном подключении от vlad (локальный суперпользователь).
-- Если выполнять вручную: после ошибки выполнить ROLLBACK.
-- Все изменения откатываются; значения identity при этом могут продвинуться.
-- Стресс-профиль. Запуск с сохранением логов: python scripts/trace_vlad.py --profile stress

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

-- TRACE 01 create_employee
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT create_employee(2, 'Трассировка auto_explain: сотрудник');
ROLLBACK;

-- TRACE 02 rename_employee
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT rename_employee(2, 10000, 'Трассировка auto_explain: новое ФИО');
ROLLBACK;

-- TRACE 03 delete_employee: проектный администратор
-- Сотрудник 5210 администрирует проект 1.
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT delete_employee(2, 5210);
ROLLBACK;

-- TRACE 04 delete_employee: глобальный администратор
-- Сотрудник 2: действующий системный администратор.
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT delete_employee(1, 2);
ROLLBACK;

-- TRACE 05 create_project
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT create_project(2, 'Трассировка auto_explain: проект');
ROLLBACK;

-- TRACE 06 rename_project
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT rename_project(2, 1, 'Трассировка auto_explain: новое название');
ROLLBACK;

-- TRACE 07 delete_project: заполненный проект
-- Проект 1: 5000 участий и десять проектных административных назначений.
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT delete_project(2, 1);
ROLLBACK;

-- TRACE 08 delete_project: пустой проект
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT delete_project(2, 191);
ROLLBACK;

-- TRACE 09 add_project_member
-- Администратор проекта 5210 добавляет существующего сотрудника 5209 в проект 1.
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT add_project_member(5210, 5209, 1);
ROLLBACK;

-- TRACE 10 grant_admin_role: проектное назначение
-- Сотрудник 5220 уже состоит в проекте 1, но не администрирует его.
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT grant_admin_role(2, 5220, 'project_admin', 1);
ROLLBACK;

-- TRACE 11 grant_admin_role: глобальное назначение
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT grant_admin_role(1, 10000, 'system_admin');
ROLLBACK;

-- TRACE 12 revoke_admin_role: проектное назначение
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT revoke_admin_role(2, 180003);
ROLLBACK;

-- TRACE 13 revoke_admin_role: глобальное назначение
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT revoke_admin_role(1, 2);
ROLLBACK;

-- TRACE 14 remove_project_member: обычный участник
-- Участие 11: сотрудник 5220 в проекте 1; исключает администратор этого проекта.
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT remove_project_member(5210, 1, 11);
ROLLBACK;

-- TRACE 15 remove_project_member: администратор проекта
-- Участие 1: сотрудник 5210 в проекте 1; исключает системный администратор.
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT remove_project_member(2, 1, 1);
ROLLBACK;

-- TRACE 16 get_admin_assignments
BEGIN READ ONLY;
SELECT count(*) FROM get_admin_assignments(1);
ROLLBACK;

-- TRACE 17 get_admin_assignment_history
-- После добавления limit/offset возвращается первая страница, до 50 событий.
-- count(*) полностью выполняет функцию; 361802 строки не печатаются в консоль.
BEGIN READ ONLY;
SELECT count(*) FROM get_admin_assignment_history(1);
ROLLBACK;

-- TRACE 18 get_project_administration_report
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
-- Остальные параметры auto_explain исчезнут при закрытии этого подключения.
