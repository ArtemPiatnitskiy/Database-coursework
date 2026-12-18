"""Создать отдельную тестовую базу с данными за пять лет."""

import argparse
from datetime import date
from getpass import getpass
import os
from pathlib import Path
import re
import sys

import psycopg
from psycopg import sql

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "database/tests/year_data"
SNAPSHOT_DATE = date(2026, 12, 17)
TABLES = (
    "employees", "projects", "project_members", "admin_roles", "admin_assignments",
    "documents", "operations", "permissions", "project_roles", "role_permissions",
    "role_requests", "role_assignments", "role_assignment_audit",
    "role_permission_audit", "admin_assignment_audit",
)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=5432)
    parser.add_argument("--user", required=True, help="Пользователь PostgreSQL с правом CREATE DATABASE")
    parser.add_argument("--profile", choices=("small", "main", "stress"), default="main")
    parser.add_argument("--year", type=int, default=SNAPSHOT_DATE.year)
    parser.add_argument("--database", help="Имя новой базы с префиксом access_control_test_year_")
    args = parser.parse_args(argv)
    if not 5 <= args.year <= SNAPSHOT_DATE.year:
        parser.error(f"Год окончания пятилетнего периода должен быть в пределах 5–{SNAPSHOT_DATE.year}")
    as_of = min(date(args.year, 12, 31), SNAPSHOT_DATE)
    database = args.database or f"access_control_test_year_{args.year}_{args.profile}"
    if not re.fullmatch(r"access_control_test_year_[a-z0-9_]+", database) or len(database) > 63:
        parser.error("Имя базы должно начинаться с access_control_test_year_ и содержать до 63 символов a-z, 0-9, _")

    connection = dict(host=args.host, port=args.port, user=args.user,
                      connect_timeout=5, application_name="year_data_generator")
    if "PGPASSWORD" not in os.environ and "PGPASSFILE" not in os.environ:
        connection["password"] = getpass("Пароль PostgreSQL: ")

    created = False
    try:
        with psycopg.connect(dbname="postgres", autocommit=True, **connection) as control:
            if control.execute("SELECT 1 FROM pg_database WHERE datname = %s", (database,)).fetchone():
                parser.error(f"База {database} уже существует. Выберите другое имя.")
            control.execute(sql.SQL("CREATE DATABASE {} TEMPLATE template0 ENCODING 'UTF8'").format(
                sql.Identifier(database),
            ))
            created = True

        with psycopg.connect(dbname=database, autocommit=True, **connection) as conn:
            conn.execute("SET TIME ZONE 'UTC'")
            conn.execute("SET search_path TO public")
            conn.execute("SET DateStyle TO 'ISO, YMD'")
            for filename in (
                "migrations/schema.sql",
                "data/reference.sql",
                "administration/views/members/v_project_members_display.sql",
                "administration/views/admins/v_admin_assignments_display.sql",
                "administration/indexes/members.sql",
                "document_access/indexes/documents.sql",
            ):
                conn.execute((ROOT / "database/src" / filename).read_text(encoding="utf-8-sig"))
            for directory in ("functions", "procedures", "queries", "triggers"):
                for path in sorted((ROOT / "database/src/administration" / directory).glob("*/*.sql")):
                    conn.execute(path.read_text(encoding="utf-8-sig"))
            tables = {row[0] for row in conn.execute(
                "SELECT tablename FROM pg_tables WHERE schemaname = 'public'",
            )}
            if tables != set(TABLES):
                raise ValueError("Состав таблиц изменился. Генератор нужно сверить с новой схемой.")

            print(f"База {database}; профиль {args.profile}; "
                  f"с {args.year - 4:04}-01-01 по {as_of.isoformat()} включительно, UTC", flush=True)
            files = ["00_profile.sql"]
            if args.profile == "small":
                files.append("small_functions.sql")
            else:
                files.extend(["01_organization.sql", "02_administration.sql"])
            files.extend(["03_catalog.sql", "04_requests.sql", "05_assignments_and_history.sql", "06_validate.sql"])
            if args.profile == "small":
                files.append("small_check.sql")
            with conn.transaction():
                if args.profile == "small":
                    conn.execute("SET TRANSACTION ISOLATION LEVEL SERIALIZABLE")
                conn.execute("SELECT set_config('seed.as_of', %s, true)", (as_of.isoformat(),))
                conn.execute("SELECT set_config('seed.profile', %s, true)", (args.profile,))
                conn.execute("SELECT set_config('seed.years', '5', true)")
                for filename in files:
                    path = DATA / filename
                    conn.execute(path.read_text(encoding="utf-8-sig"))
                    print(f"OK {path.name}", flush=True)
            for table in TABLES:
                identifier = sql.Identifier(table)
                count = conn.execute(sql.SQL("SELECT count(*) FROM {}").format(identifier)).fetchone()[0]
                print(f"{table}: {count}", flush=True)
        return 0
    except (psycopg.Error, ValueError, OSError) as exc:
        print(f"Подготовка не завершена: {exc}", file=sys.stderr)
        if created:
            print(f"Созданная база {database} оставлена для проверки. Повторный запуск требует нового имени.",
                  file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
