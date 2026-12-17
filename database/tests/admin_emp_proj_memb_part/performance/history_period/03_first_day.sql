-- Первые сутки журнала в UTC. Границы подставляет измеритель.
EXPLAIN (ANALYZE, BUFFERS, WAL, TIMING OFF, FORMAT JSON)
SELECT count(*) FROM public.get_admin_assignment_history(1, 50, 0, :history_from, :history_to);
