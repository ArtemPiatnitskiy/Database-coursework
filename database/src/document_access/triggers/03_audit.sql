CREATE OR REPLACE FUNCTION trg_permissions_predelete_role_permissions()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    DELETE FROM role_permissions
    WHERE permission_id = OLD.permission_id;
    RETURN OLD;
END;
$$;

DROP TRIGGER IF EXISTS permissions_predelete_role_permissions_trg ON permissions;
CREATE TRIGGER permissions_predelete_role_permissions_trg
    BEFORE DELETE ON permissions
    FOR EACH ROW
    EXECUTE FUNCTION trg_permissions_predelete_role_permissions();

CREATE OR REPLACE FUNCTION trg_role_permissions_audit()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_maintenance text := lower(coalesce(current_setting('app.audit_maintenance', true), ''));
    v_actor_raw text := nullif(btrim(current_setting('app.actor_employee_id', true)), '');
    v_basis text := nullif(btrim(current_setting('app.audit_basis', true)), '');
    v_actor_id bigint;
    v_perm_id bigint;
    v_doc_id bigint;
    v_op_id bigint;
    v_action text;
BEGIN
    IF v_maintenance IN ('on', 'true', '1') THEN
        RETURN NULL;
    END IF;

    IF v_actor_raw IS NULL OR v_basis IS NULL THEN
        RAISE EXCEPTION 'Операция отклонена: не задан контекст аудита (app.actor_employee_id, app.audit_basis)'
            USING ERRCODE = 'P0001';
    END IF;

    BEGIN
        v_actor_id := v_actor_raw::bigint;
    EXCEPTION WHEN invalid_text_representation THEN
        RAISE EXCEPTION 'Некорректный идентификатор инициатора в контексте аудита: %', v_actor_raw
            USING ERRCODE = '22P02';
    END;

    IF TG_OP = 'INSERT' THEN
        v_perm_id := NEW.permission_id;
        v_action := 'grant';
    ELSE
        v_perm_id := OLD.permission_id;
        v_action := 'revoke';
    END IF;

    SELECT document_id, operation_id INTO v_doc_id, v_op_id
    FROM permissions
    WHERE permission_id = v_perm_id;

    INSERT INTO role_permission_audit (
        actor_employee_id, action, role_id, document_id, operation_id, basis
    )
    VALUES (
        v_actor_id,
        v_action,
        COALESCE(NEW.role_id, OLD.role_id),
        v_doc_id,
        v_op_id,
        v_basis
    );

    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS role_permissions_audit_trg ON role_permissions;
CREATE TRIGGER role_permissions_audit_trg
    AFTER INSERT OR DELETE ON role_permissions
    FOR EACH ROW
    EXECUTE FUNCTION trg_role_permissions_audit();

CREATE OR REPLACE FUNCTION trg_forbid_audit_modification()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_maintenance text := lower(coalesce(current_setting('app.audit_maintenance', true), ''));
BEGIN
    IF TG_OP = 'DELETE' AND v_maintenance IN ('on', 'true', '1') THEN
        RETURN OLD;
    END IF;

    RAISE EXCEPTION 'Журнал role_permission_audit защищён от изменений (операция % запрещена)', TG_OP
        USING ERRCODE = '42501';
END;
$$;

DROP TRIGGER IF EXISTS role_permission_audit_immutable_trg ON role_permission_audit;
CREATE TRIGGER role_permission_audit_immutable_trg
    BEFORE UPDATE OR DELETE ON role_permission_audit
    FOR EACH ROW
    EXECUTE FUNCTION trg_forbid_audit_modification();
