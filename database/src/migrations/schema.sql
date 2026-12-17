BEGIN;

CREATE TABLE employees (
    employee_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name varchar(256) NOT NULL
);

CREATE TABLE projects (
    project_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name varchar(256) NOT NULL,
    CONSTRAINT projects_name_unique UNIQUE (name)
);

CREATE TABLE project_members
(
	member_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	employee_id bigint NOT NULL,
	project_id bigint NOT NULL,
	CONSTRAINT projects_members_pair
		UNIQUE (employee_id, project_id),
	CONSTRAINT project_members_employees_fk
		FOREIGN KEY (employee_id)
			REFERENCES employees (employee_id)
			ON UPDATE RESTRICT
			ON DELETE CASCADE,
	CONSTRAINT project_members_project_fk
		FOREIGN KEY (project_id)
			REFERENCES projects (project_id)
			ON UPDATE RESTRICT
			ON DELETE CASCADE
);

CREATE VIEW v_project_members_display AS
SELECT m.member_id, m.project_id, m.employee_id, e.full_name
FROM project_members m
JOIN employees e USING (employee_id);

CREATE TABLE admin_roles (
    admin_role_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code varchar(20) NOT NULL,
    CONSTRAINT admin_roles_code_unique UNIQUE (code),
    CONSTRAINT admin_roles_code_valid CHECK (
        code IN ('project_admin', 'system_admin', 'superadmin')
    )
);

INSERT INTO admin_roles (code) VALUES
    ('project_admin'),
    ('system_admin'),
    ('superadmin');


CREATE TABLE admin_assignments (
    admin_assignment_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employee_id bigint NOT NULL,
    admin_role_id bigint NOT NULL,
    project_id bigint,
    assigned_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT admin_assignments_pair UNIQUE NULLS NOT DISTINCT (employee_id, project_id),
    CONSTRAINT admin_assignments_employee_fk
        FOREIGN KEY (employee_id)
            REFERENCES employees (employee_id)
            ON UPDATE RESTRICT
            ON DELETE CASCADE,
    CONSTRAINT admin_assignments_role_fk
        FOREIGN KEY (admin_role_id)
            REFERENCES admin_roles (admin_role_id)
            ON UPDATE RESTRICT
            ON DELETE RESTRICT,
    CONSTRAINT admin_assignments_member_fk
        FOREIGN KEY (employee_id, project_id)
            REFERENCES project_members (employee_id, project_id)
            ON UPDATE RESTRICT
            ON DELETE CASCADE
);

CREATE VIEW v_admin_assignments_display AS
SELECT a.admin_assignment_id, a.employee_id, r.code AS admin_role, a.project_id, a.assigned_at,
       e.full_name, p.name AS project_name
FROM admin_assignments a
JOIN admin_roles r USING (admin_role_id)
JOIN employees e USING (employee_id)
LEFT JOIN projects p USING (project_id);

CREATE TABLE documents (
    document_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL,
    name varchar(256) NOT NULL,
    content text NOT NULL DEFAULT '',
    CONSTRAINT documents_name_not_empty CHECK (btrim(name) <> ''),
    CONSTRAINT documents_project_fk FOREIGN KEY (project_id)
        REFERENCES projects (project_id) ON UPDATE RESTRICT ON DELETE CASCADE
);

CREATE TABLE operations (
    operation_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name varchar(32) NOT NULL,
    CONSTRAINT operations_name_not_empty CHECK (btrim(name) <> ''),
    CONSTRAINT operations_name_unique UNIQUE (name)
);

INSERT INTO operations (name) VALUES ('read'), ('edit');

CREATE TABLE permissions (
    permission_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    document_id bigint NOT NULL,
    operation_id bigint NOT NULL,
    CONSTRAINT permissions_pair UNIQUE (document_id, operation_id),
    CONSTRAINT permissions_document_fk FOREIGN KEY (document_id)
        REFERENCES documents (document_id) ON UPDATE RESTRICT ON DELETE CASCADE,
    CONSTRAINT permissions_operation_fk FOREIGN KEY (operation_id)
        REFERENCES operations (operation_id) ON UPDATE RESTRICT ON DELETE CASCADE
);

CREATE TABLE project_roles (
    role_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    project_id bigint NOT NULL,
    name varchar(256) NOT NULL,
    CONSTRAINT project_roles_name_not_empty CHECK (btrim(name) <> ''),
    CONSTRAINT project_roles_project_fk FOREIGN KEY (project_id)
        REFERENCES projects (project_id) ON UPDATE RESTRICT ON DELETE CASCADE
);

CREATE TABLE role_permissions (
    role_id bigint,
    permission_id bigint,
    CONSTRAINT role_permissions_pk PRIMARY KEY (role_id, permission_id),
    CONSTRAINT role_permissions_role_fk FOREIGN KEY (role_id)
        REFERENCES project_roles (role_id) ON UPDATE RESTRICT ON DELETE CASCADE,
    CONSTRAINT role_permissions_permission_fk FOREIGN KEY (permission_id)
        REFERENCES permissions (permission_id) ON UPDATE RESTRICT ON DELETE CASCADE
);

CREATE TABLE role_requests (
    request_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    member_id bigint NOT NULL,
    role_id bigint NOT NULL,
    status varchar(8) NOT NULL DEFAULT 'pending',
    submitted_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    reason varchar(2000),
    decided_at timestamptz,
    decided_by_employee_id bigint,
    decided_by_name varchar(256),
    comment varchar(2000),
    CONSTRAINT role_requests_reason_not_empty CHECK (btrim(reason) <> ''),
    CONSTRAINT role_requests_comment_not_empty CHECK (btrim(comment) <> ''),
    CONSTRAINT role_requests_decider_name_not_empty CHECK (btrim(decided_by_name) <> ''),
    CONSTRAINT role_requests_decision_fields CHECK (
        (status = 'pending' AND decided_at IS NULL AND decided_by_employee_id IS NULL
            AND decided_by_name IS NULL AND comment IS NULL)
        OR (status IN ('approved', 'rejected') AND decided_at IS NOT NULL
            AND decided_by_employee_id IS NOT NULL AND decided_by_name IS NOT NULL)
    ),
    CONSTRAINT role_requests_time_order CHECK (decided_at >= submitted_at),
    CONSTRAINT role_requests_member_fk FOREIGN KEY (member_id)
        REFERENCES project_members (member_id) ON UPDATE RESTRICT ON DELETE CASCADE,
    CONSTRAINT role_requests_role_fk FOREIGN KEY (role_id)
        REFERENCES project_roles (role_id) ON UPDATE RESTRICT ON DELETE CASCADE
);

CREATE TABLE role_assignments (
    assignment_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    member_id bigint NOT NULL,
    role_id bigint NOT NULL,
    assigned_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    source_request_id bigint,
    CONSTRAINT role_assignments_source_unique UNIQUE (source_request_id),
    CONSTRAINT role_assignments_pair UNIQUE (member_id, role_id),
    CONSTRAINT role_assignments_member_fk FOREIGN KEY (member_id)
        REFERENCES project_members (member_id) ON UPDATE RESTRICT ON DELETE CASCADE,
    CONSTRAINT role_assignments_role_fk FOREIGN KEY (role_id)
        REFERENCES project_roles (role_id) ON UPDATE RESTRICT ON DELETE CASCADE,
    CONSTRAINT role_assignments_source_fk FOREIGN KEY (source_request_id)
        REFERENCES role_requests (request_id) ON UPDATE RESTRICT ON DELETE CASCADE
);


CREATE TABLE role_assignment_audit (
    audit_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    changed_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actor_employee_id bigint NOT NULL,
    action varchar(6) NOT NULL,
    employee_id bigint NOT NULL,
    role_id bigint NOT NULL,
    basis_request_id bigint,
    basis varchar(2000) NOT NULL,
    CONSTRAINT role_assignment_audit_action CHECK (action IN ('grant', 'revoke')),
    CONSTRAINT role_assignment_audit_basis_not_empty CHECK (btrim(basis) <> ''),
    CONSTRAINT role_assignment_audit_request CHECK (
        basis_request_id IS NULL OR action = 'grant'
    )
);

CREATE TABLE role_permission_audit (
    audit_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    changed_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actor_employee_id bigint NOT NULL,
    action varchar(6) NOT NULL,
    role_id bigint NOT NULL,
    document_id bigint NOT NULL,
    operation_id bigint NOT NULL,
    basis varchar(2000) NOT NULL,
    CONSTRAINT role_permission_audit_action CHECK (action IN ('grant', 'revoke')),
    CONSTRAINT role_permission_audit_basis_not_empty CHECK (btrim(basis) <> '')
);

CREATE TABLE admin_assignment_audit (
    audit_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    changed_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actor_employee_id bigint NOT NULL,
    action varchar(6) NOT NULL,
    employee_id bigint NOT NULL,
    admin_role_code varchar(20) NOT NULL,
    project_id bigint,
    admin_assignment_id bigint,
    actor_name varchar(256),
    assignment_state jsonb,
    CONSTRAINT admin_assignment_audit_action CHECK (action IN ('grant', 'revoke')),
    CONSTRAINT admin_assignment_audit_project CHECK (
        (admin_role_code = 'project_admin' AND project_id IS NOT NULL)
        OR (admin_role_code IN ('system_admin', 'superadmin') AND project_id IS NULL)
    )
);

COMMIT;
