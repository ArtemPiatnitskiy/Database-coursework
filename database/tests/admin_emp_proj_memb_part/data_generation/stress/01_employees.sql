INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
SELECT n, 'Нагрузочный сотрудник ' || lpad(n::text, 5, '0')
FROM generate_series(1, 10000) AS n;
