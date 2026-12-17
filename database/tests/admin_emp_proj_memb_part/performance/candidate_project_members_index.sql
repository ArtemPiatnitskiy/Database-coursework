-- Только сохранённый вариант завершённого эксперимента; сейчас не применять.
-- В обеих рабочих БД индекс снят; начальный DDL его не создаёт.
-- COUNT(*) по проекту может читаться из этого индекса без строк таблицы.
CREATE INDEX project_members_project_idx ON project_members (project_id);
ANALYZE project_members;
