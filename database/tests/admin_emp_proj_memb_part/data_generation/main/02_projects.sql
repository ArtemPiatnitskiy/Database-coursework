INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
SELECT n, 'Проект ' || lpad(n::text, 3, '0')
FROM generate_series(1, 200) AS n;
