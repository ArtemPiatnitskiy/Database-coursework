INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
SELECT employee_id, full_name FROM seed_employees ORDER BY employee_id;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
SELECT project_id, name FROM seed_projects ORDER BY project_id;

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
SELECT member_id, employee_id, project_id FROM seed_members ORDER BY member_id;
