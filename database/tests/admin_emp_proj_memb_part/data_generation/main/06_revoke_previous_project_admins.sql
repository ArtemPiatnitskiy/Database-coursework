-- Отзываются только прошлые назначения шага 05; текущие ещё не созданы.
-- Триггер пишет 100 событий revoke.
DELETE FROM admin_assignments WHERE project_id BETWEEN 1 AND 100;
