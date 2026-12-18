# Генерация тестовых данных блока Влада

Здесь находится весь SQL наполнения основного и стрессового наборов.
Каждый INSERT, DELETE, UPDATE и настройка identity вынесены в отдельный файл.
Python-скрипты читают эти файлы и управляют порядком выполнения.

| Набор                 | База                     | Сотрудники | Проекты | Участия | Назначения | События аудита |
| --------------------- | ------------------------ | ----------:| -------:| -------:| ----------:| --------------:|
| [Основной](main/)     | access_control_main_vlad | 40 000     | 200     | 65 000  | 287        | 487            |
| [Стрессовый](stress/) | access_control_perf_vlad | 10 000     | 200     | 194 000 | 1802       | 361 802        |

## Основной набор — main

Выполнять файлы в порядке номеров:

1. [01_employees.sql](main/01_employees.sql) — сотрудники.
2. [02_projects.sql](main/02_projects.sql) — проекты.
3. [03_project_members.sql](main/03_project_members.sql) — участия с неравномерным распределением.
4. [04_global_admins.sql](main/04_global_admins.sql) — суперадминистратор 1 и системный администратор 2.
5. [05_previous_project_admins.sql](main/05_previous_project_admins.sql) — 100 прошлых назначений.
6. [06_revoke_previous_project_admins.sql](main/06_revoke_previous_project_admins.sql) — их отзыв.
7. [07_project_admins.sql](main/07_project_admins.sql) — 285 действующих проектных назначений.
8. [08_employees_identity.sql](main/08_employees_identity.sql) — следующий ID сотрудника.
9. [09_projects_identity.sql](main/09_projects_identity.sql) — следующий ID проекта.
10. [10_project_members_identity.sql](main/10_project_members_identity.sql) — следующий ID участия.

Распределение: 5 проектов по 2000 участников, 15 по 1000, 50 по 400,
100 по 180, 20 по 100 и 10 пустых. У сотрудников 1 и 2 нет участий;
остальные сотрудники состоят в одном или двух проектах. Проекты 186–190 имеют
участников, но не имеют своего администратора.

## Стрессовый набор — stress

Сначала файлы `stress/01_*.sql` ... `stress/06_*.sql`: сотрудники, проекты,
участия, глобальные администраторы и два запроса настройки identity.
Получаются 10 проектов по 5000 участников, 180 по 800 и 10 пустых.

Затем история из [stress/history](stress/history/):

1. [01_project_admins.sql](stress/history/01_project_admins.sql) — 1800 проектных назначений.
2. [02_revoke_project_admins.sql](stress/history/02_revoke_project_admins.sql) — их отзыв.
3. Повторить эту пару 100 раз, затем выполнить INSERT из шага 1 ещё один раз,
   чтобы оставить действующие назначения. Цикл выполняет `benchmark_vlad.py`;
   сам SQL целиком находится в этих двух файлах.
4. [03_audit_dates.sql](stress/history/03_audit_dates.sql) — воспроизводимые даты синтетического журнала.
5. [04_assignment_dates.sql](stress/history/04_assignment_dates.sql) — соответствующие даты действующих назначений.

Административный аудит обоих наборов создаёт настоящий триггер. SQL-заглушек
для аудита нет. В стрессовом наборе отдельный UPDATE распределяет даты уже созданных
триггером событий; он предназначен только для подготовки нового синтетического набора.

## Порядок запуска

Подготовка требует **новой пустой БД**. Сначала установить
[schema.sql](../../../src/migrations/schema.sql), затем функции из `database/src/administration/functions` и процедуры из `database/src/administration/procedures`,
функции чтения из `database/src/administration/queries` и триггеры из `database/src/administration/triggers`.
После схемы до загрузки данных выполните data/reference.sql, administration/views/members/v_project_members_display.sql и administration/views/admins/v_admin_assignments_display.sql из database/src. Для исходного замера индекс участников не создаётся.

Вручную выполнять SQL в **одном подключении** DataGrip:

- Для основного набора: [begin.sql](begin.sql), [actor.sql](actor.sql), все файлы
  `main` по номерам, [commit.sql](commit.sql), [vacuum_analyze.sql](vacuum_analyze.sql).
- Для стрессового: begin, actor, файлы `stress` по номерам, commit; затем begin,
  actor, сто пар выдачи/отзыва и последняя выдача, commit; затем begin,
  два UPDATE дат, commit; в конце [vacuum_full.sql](vacuum_full.sql) и vacuum_analyze.

Разные подключения не разделяют транзакцию и контекст автора аудита.
После ошибки выполнить ROLLBACK. VACUUM выполняется после COMMIT, вне транзакции.

Автоматический запуск из корня вложенного репозитория:

```text
python -B -X utf8 scripts/prepare_main_vlad.py
python -B -X utf8 scripts/benchmark_vlad.py prepare
```

Первая команда готовит основной набор, вторая — стрессовый. Обе отказываются
перезаписывать существующую БД. Готовые базы уже наполнены: повторная генерация
для просмотра SQL или снятия auto_explain не нужна.

Малый учебный набор для access_control_dev находится отдельно в
[database/src/data/administration](../../../src/data/administration/README.md).
Документы, заявки и проектные роли других участников эти генераторы не заполняют.

После разделения SQL оба набора воспроизведены во временных БД. Сравнение всех
15 таблиц совпало без полей assigned_at и changed_at, которые учитываются отдельно
от содержимого при новом запуске генератора. Готовые учебная, основная и стрессовая
БД сохранили все строки, последовательности, индексы, функции и триггеры;
временные БД удалены. [Результаты проверки](../../../../docs/performance/vlad/generation_check.json).
