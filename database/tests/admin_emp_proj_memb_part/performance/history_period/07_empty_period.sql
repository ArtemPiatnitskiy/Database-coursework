-- Сутки перед началом журнала: подходящих событий нет.
EXPLAIN (ANALYZE, BUFFERS, WAL, TIMING OFF, FORMAT JSON)
SELECT count(*) FROM public.get_admin_assignment_history(1, 50, 0, :history_from, :history_to);
