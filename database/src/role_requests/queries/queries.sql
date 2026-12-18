-- Пример для psql после установки представлений из ../views
\set project_id 1
\set page_size 20
\set employee_id 8
\set recipient_id 8
-- Для всех получателей используйте \set recipient_id NULL
\set date_from '2026-01-01 00:00:00+03'
\set date_to '2027-01-01 00:00:00+03'
\ir examples/pending.sql
\ir examples/current.sql
\ir ../reports/history.sql
\ir ../reports/slow_reviews.sql
\ir examples/monthly.sql
