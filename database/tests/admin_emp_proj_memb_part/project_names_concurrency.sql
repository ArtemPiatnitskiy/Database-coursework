SELECT count(*) FROM projects
WHERE name = 'Проверка уникальности названия проекта: конкуренция';

BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT create_project(1, 'Проверка уникальности названия проекта: конкуренция');

BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT create_project(2, 'Проверка уникальности названия проекта: конкуренция');

COMMIT;

ROLLBACK;

SELECT count(*) FROM projects
WHERE name = 'Проверка уникальности названия проекта: конкуренция';

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL delete_project(1, project_id) FROM projects
WHERE name = 'Проверка уникальности названия проекта: конкуренция';
COMMIT;

SELECT count(*) FROM projects
WHERE name = 'Проверка уникальности названия проекта: конкуренция';
