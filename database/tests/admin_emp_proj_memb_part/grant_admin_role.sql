-- Сначала выполнить database/src/administration/functions/admins/grant_admin_role.sql.
-- Защитный триггер области назначения должен быть установлен отдельно.
-- ID ролей из начального набора: 1 — project_admin, 2 — system_admin, 3 — superadmin.
-- Каждый блок BEGIN ... ROLLBACK выполнять отдельно; после ожидаемой ошибки выполнить ROLLBACK.
-- Строки отменяются, но автоматически выданные ID не возвращаются в счётчик.

-- 1. Успешная выдача: пять вызовов возвращают ID и создают пять назначений.
-- Системный администратор выдаёт проектную роль, суперадминистратор — все три вида.
-- Системный администратор также может назначить себя администратором проекта.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
,                       full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
,                       'Проверка: суперадминистратор'
),
                      (
	-2
                      , 'Проверка: системный администратор'
),
                      (
	-3
                      , 'Проверка: получатель проектной роли'
),
                      (
	-4
                      , 'Проверка: второй получатель проектной роли'
),
                      (
	-5
                      , 'Проверка: получатель системной роли'
),
                      (
	-6
                      , 'Проверка: получатель роли суперадминистратора'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
, employee_id
, project_id
) OVERRIDING SYSTEM VALUE
VALUES                      (
	-1
, -3
, -1
),                          (
	-2
, -4
, -1
),                          (
	-3
, -2
, -1
);

INSERT INTO admin_assignments
(
	admin_assignment_id
, employee_id
, admin_role_id
, project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
, -1
, 3
, NULL
), (
	-2
, -2
, 2
, NULL
);

SELECT grant_admin_role(-2, -3, 'project_admin', -1);
SELECT grant_admin_role(-1, -4, 'project_admin', -1);
SELECT grant_admin_role(-1, -5, 'system_admin');
SELECT grant_admin_role(-1, -6, 'superadmin');
SELECT grant_admin_role(-2, -2, 'project_admin', -1);

ROLLBACK;



-- 2. Системный администратор выдаёт system_admin: ожидается ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   2
,   NULL
);

SELECT grant_admin_role(-1, -2, 'system_admin');

ROLLBACK;

-- 3. Системный администратор выдаёт superadmin: ожидается ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   2
,   NULL
);

SELECT grant_admin_role(-1, -2, 'superadmin');

ROLLBACK;

-- 4. Администратор проекта выдаёт project_admin: ожидается ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
, employee_id
, project_id
) OVERRIDING SYSTEM VALUE
VALUES                      (
	-1
, -1
, -1
),                          (
	-2
, -2
, -1
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   1
,   -1
);

SELECT grant_admin_role(-1, -2, 'project_admin', -1);

ROLLBACK;

-- 5. Автор без административных назначений: ожидается ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
,   employee_id
,   project_id
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -2
,   -1
);

SELECT grant_admin_role(-1, -2, 'project_admin', -1);

ROLLBACK;

-- 6. Несуществующий автор: ожидается ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
,   employee_id
,   project_id
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -2
,   -1
);

SELECT grant_admin_role(-6, -2, 'project_admin', -1);

ROLLBACK;

-- 7. Неизвестный код роли: ожидается сообщение «Неизвестная административная роль».
-- Ожидаемый SQLSTATE: 22023.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'unknown_admin');

ROLLBACK;

-- 8. project_admin без проекта: ожидается ошибка защитного триггера.
-- Ожидаемый SQLSTATE: 23514.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
,   employee_id
,   project_id
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -2
,   -1
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'project_admin');

ROLLBACK;

-- 9. system_admin с проектом: ожидается ошибка защитного триггера.
-- Ожидаемый SQLSTATE: 23514.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
,   employee_id
,   project_id
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -2
,   -1
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'system_admin', -1);

ROLLBACK;

-- 10. superadmin с проектом: ожидается ошибка защитного триггера.
-- Ожидаемый SQLSTATE: 23514.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
,   employee_id
,   project_id
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -2
,   -1
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'superadmin', -1);

ROLLBACK;

-- 11. Получатель не участвует в проекте: ожидается ошибка внешнего ключа участия.
-- Ожидаемый SQLSTATE: 23503.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'project_admin', -1);

ROLLBACK;

-- 12. Несуществующий получатель: ожидается ошибка внешнего ключа сотрудника.
-- Ожидаемый SQLSTATE: 23503.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -6, 'system_admin');

ROLLBACK;

-- 13. Несуществующий проект: ожидается ошибка внешнего ключа участия.
-- Ожидаемый SQLSTATE: 23503.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'project_admin', -1);

ROLLBACK;

-- 14. Повторное проектное назначение: первый вызов успешен, второй даёт ошибку UNIQUE; оба изменения отменяются.
-- Ожидаемый SQLSTATE: 23505.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
,   employee_id
,   project_id
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -2
,   -1
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'project_admin', -1);
SELECT grant_admin_role(-1, -2, 'project_admin', -1);

ROLLBACK;

-- 15. Второе глобальное назначение: system_admin выдаётся, добавление superadmin тому же сотруднику даёт ошибку UNIQUE.
-- Ожидаемый SQLSTATE: 23505.
BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'system_admin');
SELECT grant_admin_role(-1, -2, 'superadmin');

ROLLBACK;
