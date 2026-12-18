BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка проектной роли'),
       (-2, 'Проверка системной роли'),
       (-3, 'Проверка суперадминистратора');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1), (-2, -2, -1), (-3, -3, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 1, -1), (-2, -2, 2, NULL), (-3, -3, 3, NULL);

SELECT * FROM admin_assignments
WHERE admin_assignment_id IN (-1, -2, -3);

ROLLBACK;


BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 1, NULL);

ROLLBACK;


BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 2, -1);

ROLLBACK;


BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, -1);

ROLLBACK;


BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 1, -1);

UPDATE admin_assignments SET project_id = NULL
WHERE admin_assignment_id = -1;

ROLLBACK;


BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 2, NULL);

UPDATE admin_assignments SET project_id = -1
WHERE admin_assignment_id = -1;

ROLLBACK;


BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка области назначения');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, NULL);

UPDATE admin_assignments SET project_id = -1
WHERE admin_assignment_id = -1;

ROLLBACK;
BEGIN;

INSERT INTO admin_roles (code) VALUES ('unknown_admin');

ROLLBACK;
