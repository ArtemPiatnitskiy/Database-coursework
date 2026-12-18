-- 40000 сотрудников основного набора.
INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
SELECT n, 'Сотрудник ' || lpad(n::text, 5, '0')
FROM generate_series(1, 40000) AS n;
