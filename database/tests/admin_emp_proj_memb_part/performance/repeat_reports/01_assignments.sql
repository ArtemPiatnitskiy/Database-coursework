-- Выполняет функцию целиком, включая полномочия и формирование всех строк.
EXPLAIN (ANALYZE, BUFFERS, WAL, TIMING OFF, FORMAT JSON)
SELECT count(*) FROM public.get_admin_assignments(1);
