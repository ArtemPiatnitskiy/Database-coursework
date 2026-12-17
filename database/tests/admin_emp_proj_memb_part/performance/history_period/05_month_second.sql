-- Следующая страница того же месяца.
EXPLAIN (ANALYZE, BUFFERS, WAL, TIMING OFF, FORMAT JSON)
SELECT count(*) FROM public.get_admin_assignment_history(1, 50, 50, :history_from, :history_to);
