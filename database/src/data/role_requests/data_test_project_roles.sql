-- Вспомогательные роли для проверки блока 1, пока нет наполнения блока 2.
-- Предпосылка: проекты 1 и 2 из data/administration в origin/dev.
-- ID 10001–10004 относятся только к этому учебному набору.
BEGIN;

INSERT INTO project_roles (role_id, project_id, name)
OVERRIDING SYSTEM VALUE
VALUES
    (10001, 1, 'Учебный читатель (блок 1)'),
    (10002, 1, 'Учебный редактор (блок 1)'),
    (10003, 2, 'Учебный читатель (блок 1)'),
    (10004, 2, 'Учебный редактор (блок 1)');

SELECT setval(pg_get_serial_sequence('project_roles', 'role_id'),
              (SELECT max(role_id) FROM project_roles));

COMMIT;
