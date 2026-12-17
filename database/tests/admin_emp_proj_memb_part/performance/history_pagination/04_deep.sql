-- Измеритель подставляет число событий минус 50 вместо :history_offset.
EXPLAIN (ANALYZE, BUFFERS, WAL, TIMING OFF, FORMAT JSON)
SELECT count(*) FROM public.get_admin_assignment_history(1, 50, :history_offset);
