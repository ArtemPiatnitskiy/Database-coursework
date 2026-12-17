import argparse
import asyncio
import os

import asyncpg

from .account_queries import AccountQueries
from .auth import load_jwt_key, parse_employee_id, sign_token


async def employee_exists(employee_id: int) -> bool:
    conn = await asyncpg.connect(os.environ["DATABASE_URL"], timeout=3)
    try:
        return await AccountQueries(conn).employee_exists(employee_id)
    finally:
        await conn.close()


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description="Выпустить учебный JWT на 180 дней")
    parser.add_argument("employee_id", help="ID существующего сотрудника")
    args = parser.parse_args(argv)
    employee_id = parse_employee_id(args.employee_id)
    if employee_id is None:
        parser.error("Некорректный employee_id")
    if not os.environ.get("DATABASE_URL"):
        parser.error("Не задана переменная DATABASE_URL")
    try:
        key = load_jwt_key()
    except RuntimeError as exc:
        parser.error(str(exc))

    try:
        exists = asyncio.run(employee_exists(employee_id))
    except (asyncpg.PostgresError, asyncpg.InterfaceError, OSError):
        parser.error("Не удалось проверить сотрудника в PostgreSQL")
    if not exists:
        parser.error("Сотрудник не найден")
    print(sign_token(employee_id, key))


if __name__ == "__main__":
    main()
