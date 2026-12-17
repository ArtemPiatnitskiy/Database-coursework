-- Последняя страница месяца. Смещение считается среди событий периода.
EXPLAIN (ANALYZE, BUFFERS, WAL, TIMING OFF, FORMAT JSON)
SELECT count(*) FROM public.get_admin_assignment_history(1, 50, :history_offset, :history_from, :history_to);
