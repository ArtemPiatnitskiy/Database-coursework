-- Только прежняя функция без постраничного ограничения, до её замены.
EXPLAIN (ANALYZE, BUFFERS, WAL, TIMING OFF, FORMAT JSON)
SELECT count(*) FROM public.get_admin_assignment_history(1);
