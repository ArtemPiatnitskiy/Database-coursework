-- Без фильтра: последние 50 событий. Смещение подставляет измеритель.
EXPLAIN (ANALYZE, BUFFERS, WAL, TIMING OFF, FORMAT JSON)
SELECT count(*) FROM public.get_admin_assignment_history(1, 50, :history_offset);
