-- Без фильтра: первая страница. Выполняется до и после добавления периода.
EXPLAIN (ANALYZE, BUFFERS, WAL, TIMING OFF, FORMAT JSON)
SELECT count(*) FROM public.get_admin_assignment_history(1);
