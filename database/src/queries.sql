-- Пример для psql после установки views/roles/*.sql
\set project_id 1
\set page_size 20
\set employee_id 8
\set recipient_id 8
-- Для всех получателей используйте \set recipient_id NULL
\set date_from '2026-01-01 00:00:00+03'
\set date_to '2027-01-01 00:00:00+03'
\ir queries/roles/examples/pending.sql
\ir queries/roles/examples/current.sql
\ir reports/roles/history.sql
\ir reports/roles/slow_reviews.sql
\ir queries/roles/examples/monthly.sql
