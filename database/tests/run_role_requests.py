#!/usr/bin/env python3
"""Проверка актуального SQL в изолированных схемах без изменения public."""

import argparse
from contextlib import contextmanager
import json
from pathlib import Path
import queue
import re
import subprocess
import sys
import threading
import time
import uuid


ROOT = Path(__file__).resolve().parents[2]
TESTS = Path(__file__).resolve().parent
PARSER = argparse.ArgumentParser(description=__doc__)
PARSER.add_argument(
    "--container", default="database-coursework-access-control-postgres"
)
ARGS = PARSER.parse_args()
COMMAND = [
    "docker", "exec", "-i", ARGS.container, "sh", "-c",
    'exec psql -X -qAt -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"',
]


def psql(sql):
    return subprocess.run(
        COMMAND, input=sql, text=True, capture_output=True, timeout=60
    )


def require_sql(sql):
    result = psql(sql)
    if result.returncode:
        raise RuntimeError(result.stderr)
    return result.stdout.strip()


class Session:
    def __init__(self, schema):
        self.process = subprocess.Popen(
            COMMAND, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.PIPE, text=True, bufsize=1,
        )
        self.output = queue.Queue()
        self.error = ""

        def read_output():
            for line in self.process.stdout:
                self.output.put(line.strip())
            self.output.put(None)

        threading.Thread(target=read_output, daemon=True).start()
        self.pid = int(self.query(
            f"SET search_path TO {schema}, pg_catalog; "
            "SET lock_timeout = '4s'; SET statement_timeout = '6s'; "
            "SELECT pg_backend_pid();"
        )[-1])

    def send(self, sql):
        marker = "done_" + uuid.uuid4().hex
        self.process.stdin.write(sql + f"\nSELECT '{marker}';\n")
        self.process.stdin.flush()
        return marker

    def receive(self, marker):
        rows = []
        deadline = time.monotonic() + 8
        while True:
            line = self.output.get(timeout=max(0.01, deadline - time.monotonic()))
            if line is None:
                self.process.wait(timeout=2)
                self.error = self.process.stderr.read()
                raise RuntimeError(self.error)
            if line == marker:
                return rows
            rows.append(line)

    def query(self, sql):
        return self.receive(self.send(sql))

    def expect_error(self, marker, state, pattern):
        try:
            self.receive(marker)
        except RuntimeError as error:
            message = str(error)
            if not re.search(rf"ERROR:\s+{re.escape(state)}:", message) or not re.search(pattern, message):
                raise AssertionError(f"Unexpected error: {message}") from error
            return
        raise AssertionError(f"Expected {state}, got success")

    def close(self):
        if self.process.poll() is None:
            try:
                self.process.stdin.write("ROLLBACK;\n\\q\n")
                self.process.stdin.flush()
            except BrokenPipeError:
                pass
            self.process.wait(timeout=8)
        self.process.stdin.close()
        self.process.stdout.close()
        self.process.stderr.close()


@contextmanager
def session_pair(schema):
    first = Session(schema)
    second = None
    try:
        second = Session(schema)
        first.query("\\set VERBOSITY verbose\n")
        second.query("\\set VERBOSITY verbose\n")
        yield first, second
    finally:
        # Первый участник может держать блокировку, которую ждёт второй.
        first.close()
        if second is not None:
            second.close()


def wait_for_lock(pid):
    deadline = time.monotonic() + 3
    while time.monotonic() < deadline:
        if require_sql(
            f"SELECT COALESCE((SELECT wait_event_type = 'Lock' "
            f"FROM pg_stat_activity WHERE pid = {pid}), false);"
        ) == "t":
            return
        time.sleep(0.05)
    raise AssertionError("Second session did not enter the expected lock wait")


def concurrency_checks(schema):
    def sql(statement):
        return require_sql(f"SET search_path TO {schema}, pg_catalog;\n{statement}")

    def check(statement, label):
        if sql(statement) != "t":
            raise AssertionError(label)
        print("PASS: " + label, flush=True)

    request = int(sql("SELECT submit_role_request(3, 1, 1, 'Concurrent decision');"))
    with session_pair(schema) as (first, second):
        first.query(f"BEGIN; CALL approve_role_request({request}, 2, NULL);")
        pending = second.send(f"BEGIN; CALL reject_role_request({request}, 1, 'Concurrent rejection');")
        wait_for_lock(second.pid)
        first.query("COMMIT;")
        second.expect_error(pending, "P0001", "уже обработана")
    check(f"SELECT (SELECT status = 'approved' FROM role_requests WHERE request_id = {request}) "
          "AND (SELECT count(*) = 1 FROM role_assignments WHERE member_id = 2 AND role_id = 1) "
          "AND (SELECT count(*) = 1 FROM role_assignment_audit WHERE employee_id = 3 AND role_id = 1);",
          "concurrent approve/reject: observed wait, second decision rejected, consistent three tables")

    with session_pair(schema) as (first, second):
        first.query("BEGIN; CALL grant_project_role(4, 2, 2, 'Concurrent grant A');")
        pending = second.send("BEGIN; CALL grant_project_role(4, 2, 1, 'Concurrent grant B');")
        wait_for_lock(second.pid)
        first.query("COMMIT;")
        second.expect_error(pending, "23505", "role_assignments_pair")
    check("SELECT (SELECT count(*) = 1 FROM role_assignments WHERE member_id = 4 AND role_id = 2) "
          "AND (SELECT count(*) = 1 FROM role_assignment_audit WHERE employee_id = 6 AND role_id = 2);",
          "concurrent grants: observed wait, UNIQUE rejects duplicate with 23505, one grant event")

    with session_pair(schema) as (first, second):
        first.query("BEGIN; CALL revoke_project_role(4, 2, 2, 'Concurrent revoke A');")
        pending = second.send("BEGIN; CALL revoke_project_role(4, 2, 1, 'Concurrent revoke B');")
        wait_for_lock(second.pid)
        first.query("COMMIT;")
        second.expect_error(pending, "P0001", "не назначена")
    check("SELECT NOT EXISTS(SELECT 1 FROM role_assignments WHERE member_id = 4 AND role_id = 2) "
          "AND (SELECT count(*) = 1 FROM role_assignment_audit "
          "WHERE employee_id = 6 AND role_id = 2 AND action = 'revoke');",
          "concurrent revokes: observed wait, second sees missing assignment, one revoke event")

    for level, visible, error_state, pattern in (
        ("READ COMMITTED", "0", "P0001", "не назначена"),
        ("REPEATABLE READ", "1", "40001", "."),
    ):
        sql("CALL grant_project_role(4, 4, 2, 'Isolation setup');")
        with session_pair(schema) as (first, second):
            initial = second.query(
                f"BEGIN ISOLATION LEVEL {level}; "
                "SELECT count(*) FROM role_assignments WHERE member_id = 4 AND role_id = 4;"
            )
            if initial != ["1"]:
                raise AssertionError("Initial assignment missing")
            first.query("BEGIN; CALL revoke_project_role(4, 4, 2, 'Isolation delete'); COMMIT;")
            repeated = second.query(
                "SELECT count(*) FROM role_assignments WHERE member_id = 4 AND role_id = 4;"
            )
            if repeated != [visible]:
                raise AssertionError(f"Unexpected visibility at {level}: {repeated}")
            pending = second.send("CALL revoke_project_role(4, 4, 1, 'Stale revoke');")
            second.expect_error(pending, error_state, pattern)
        print(f"PASS: {level}: repeated SELECT returns {visible}, revoke returns {error_state}", flush=True)


def fingerprint():
    result = psql("""
SELECT jsonb_build_object(
    'requests', (SELECT md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY request_id)::text, '[]'))
        FROM public.role_requests t),
    'assignments', (SELECT md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY assignment_id)::text, '[]'))
        FROM public.role_assignments t),
    'audit', (SELECT md5(COALESCE(jsonb_agg(to_jsonb(t) ORDER BY audit_id)::text, '[]'))
        FROM public.role_assignment_audit t),
    'routines', (SELECT md5(COALESCE(string_agg(pg_get_functiondef(p.oid), E'\\n' ORDER BY p.oid), ''))
        FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'public' AND p.prokind IN ('f', 'p'))
);
""")
    if result.returncode:
        sys.stderr.write(result.stderr)
        raise SystemExit(result.returncode)
    return json.loads(result.stdout)


schema_source = (ROOT / "database/src/schema.sql").read_text()
match = re.fullmatch(r"\s*BEGIN;\s*(.*?)\s*COMMIT;\s*", schema_source, re.I | re.S)
if not match:
    raise SystemExit("Expected schema.sql wrapped in exactly BEGIN / COMMIT")
schema_body = match.group(1)
entry = ROOT / "database/src/role_requests.sql"
modules = []
for raw_line in entry.read_text().splitlines():
    line = raw_line.strip()
    if not line or line.startswith("--"):
        continue
    include = re.fullmatch(r"\\ir (role_requests/[a-zA-Z0-9_]+\.sql)", line)
    if include is None:
        raise SystemExit(f"Unexpected line in role_requests.sql loader: {line}")
    modules.append((entry.parent / include.group(1)).read_text())
if not modules:
    raise SystemExit("No SQL modules listed in role_requests.sql")
operations = "\n".join(modules)
fixture = (TESTS / "role_requests_fixture.sql").read_text()
checks = (TESTS / "role_requests_test.sql").read_text()
for source in (schema_body, operations, fixture, checks):
    if re.search(r"^\s*(?:BEGIN|COMMIT|ROLLBACK)\s*;", source, re.I | re.M):
        raise SystemExit("Unexpected transaction control in test input")

schema_name = "role_requests_check_" + uuid.uuid4().hex[:12]
before = fingerprint()
script = f"""
BEGIN;
SET LOCAL statement_timeout = '10s';
SET LOCAL lock_timeout = '3s';
CREATE SCHEMA {schema_name};
SET LOCAL search_path TO {schema_name}, pg_catalog;
{schema_body}
{operations}
{fixture}
{checks}
ROLLBACK;
SELECT NOT EXISTS(SELECT 1 FROM pg_namespace WHERE nspname = '{schema_name}');
"""
result = psql(script)
sys.stderr.write(result.stderr)
if result.returncode:
    sys.stderr.write(result.stdout)
    raise SystemExit(result.returncode)
if result.stdout.strip().splitlines()[-1] != "t":
    raise SystemExit("Test schema was not rolled back")
after = fingerprint()
if before != after:
    raise SystemExit("Production rows or routine definitions changed during test run")
passed = result.stderr.count("NOTICE:  PASS:")
print(f"PASS: {passed} sequential checks")
print("PASS: entire test schema rolled back")

# Для двух подключений схема должна быть видна обоим: временно фиксируем
# отдельную тестовую схему и удаляем именно её в finally.
race_schema = "role_requests_race_" + uuid.uuid4().hex[:12]
try:
    require_sql(f"""
BEGIN;
CREATE SCHEMA {race_schema};
SET LOCAL search_path TO {race_schema}, pg_catalog;
{schema_body}
{operations}
{fixture}
COMMIT;
""")
    concurrency_checks(race_schema)
finally:
    require_sql(f"SET lock_timeout = '4s'; DROP SCHEMA IF EXISTS {race_schema} CASCADE;")
if fingerprint() != before:
    raise SystemExit("Production rows or routine definitions changed during concurrency tests")
print("PASS: concurrency test schema removed")
print("PASS: public requests, assignments, audit and routine definitions unchanged")
