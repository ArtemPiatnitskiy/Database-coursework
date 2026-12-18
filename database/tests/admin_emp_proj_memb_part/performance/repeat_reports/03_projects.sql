EXPLAIN (ANALYZE, BUFFERS, WAL, TIMING OFF, FORMAT JSON)
SELECT count(*) FROM public.get_project_administration_report(1);
