-- Последний календарный месяц, представленный в журнале, в UTC.
EXPLAIN (ANALYZE, BUFFERS, WAL, TIMING OFF, FORMAT JSON)
SELECT count(*) FROM public.get_admin_assignment_history(1, 50, 0, :history_from, :history_to);
