# Курсовая БД — управление доступом к ресурсам проектов

Сервис управления доступом сотрудников организации к документам её проектов.
PostgreSQL хранит данные, выполняет предметные операции и записывает аудит.
Бэкенд на FastAPI предоставляет HTTP API.

Вход пользователей обеспечивает Keycloak. Для запуска через Docker локальные Python и PostgreSQL не нужны.

## Запуск final_test в трёх контейнерах

### Windows 10 и 11 — PowerShell

Запустите Docker Desktop в режиме Linux-контейнеров. Откройте PowerShell
в корне проекта на ветке `final_test`, где лежат три файла `compose.*.yaml`.
Для [скрипта PowerShell](scripts/final.ps1) не нужны Bash и OpenSSL.
Проверьте, что свободны порты 8000, 8080 и 55433.

```powershell
docker compose version
.\scripts\final.ps1 up -d --build --wait
.\scripts\final.ps1 ps
```

При первом запуске дождитесь загрузки образов и автоматического наполнения БД.
Когда все три сервиса получат статус `healthy`, покажите пароль учебных аккаунтов
и откройте приложение. Для первого входа используйте логин `superadmin`
и значение справа от знака `=`.

```powershell
Select-String -Path .env.final -Pattern '^FINAL_DEMO_PASSWORD='
Start-Process 'http://127.0.0.1:8000/'
```

Если выполнение скриптов ограничено, каждую команду с `.\scripts\final.ps1`
можно выполнить через отдельный процесс Windows PowerShell. Пример для запуска

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\final.ps1 up -d --build --wait
```

Для просмотра журнала, остановки с сохранением данных и повторного запуска
используйте соответствующую команду

```powershell
.\scripts\final.ps1 logs --tail 60
.\scripts\final.ps1 down
.\scripts\final.ps1 up -d --wait
```

### macOS, Linux или WSL

Из корня проекта с Docker Compose v2 и OpenSSL выполните

```sh
./scripts/final.sh up -d --build --wait
./scripts/final.sh ps
```

### Вход и инициализация на всех платформах

Скрипт передаёт Docker Compose три файла вместе. [PostgreSQL](compose.database.yaml)
создаёт БД `coursework` на `127.0.0.1:55433`, [Keycloak](compose.keycloak.yaml)
обслуживает вход на порту 8080, [FastAPI](compose.app.yaml) отдаёт собранный
интерфейс и API на порту 8000. Дождитесь статуса `healthy` у всех трёх сервисов.

Откройте [приложение](http://127.0.0.1:8000/) именно по адресу 127.0.0.1.
Для всех трёх учебных аккаунтов пароль указан в `FINAL_DEMO_PASSWORD`
в локальном файле `.env.final`. Скрипт создаёт его при первом запуске.
Файл исключён из Git. Сохраните его вместе с томами, поскольку изменение файла
не меняет уже назначенные пароли.

| Логин | Сотрудник | Доступ |
|---|---:|---|
| superadmin | 1 | Суперадминистратор |
| manager | 4 | Администратор проекта №1 |
| employee | 25 | Обычный участник проекта №1 |

[Swagger](http://127.0.0.1:8000/docs) использует тот же вход.
Для [консоли Keycloak](http://127.0.0.1:8080/admin/) используйте `admin` и
`FINAL_ADMIN_PASSWORD`, для PostgreSQL — `coursework` и `FINAL_DB_PASSWORD`.
Стенд рассчитан на локальную демонстрацию. Keycloak работает в режиме разработки
со встроенной БД в отдельном томе.

На пустом томе PostgreSQL автоматически выполняет [init-final.sql](database/init-final.sql).
Скрипт создаёт схему, загружает и проверяет [профиль main](database/tests/year_data/README.md)
за 2022–2026 годы, устанавливает процедуры, триггеры, представления и индексы.
В 15 таблицах будет 2 143 612 строк, включая 475 000 заявок.
Повторный запуск сохраняет данные и пропускает импорт. При ошибке первого запуска
проверьте журнал, поскольку на непустом томе инициализация сама не повторится.

Команды управления для macOS, Linux и WSL

```sh
./scripts/final.sh logs --tail 60
./scripts/final.sh down
./scripts/final.sh up -d --wait
```

## Отдельное окружение для разработки

Дальнейшие шаги относятся к прежнему варианту запуска с ручной установкой SQL.
Если запущен final_test, сначала остановите его командой `./scripts/final.sh down`
или `.\scripts\final.ps1 down` в PowerShell,
чтобы освободить порты.

[Первый запуск](#first) · [Повторный запуск](#again) · [Проверка и ошибки](#check)

<a id="first"></a>

## Первый запуск

Нужны Git, Docker Desktop или Docker Engine с Compose v2. Команды выполняются из корня репозитория, где находятся `database/` и `backend/`. Для готовой локальной копии пропустите клонирование.

```sh
git clone --branch dev_admin https://github.com/ArtemPiatnitskiy/Database-coursework.git
cd Database-coursework
docker compose version
```

### 1. Настроить два файла окружения

Скопируйте [database/.env.example](database/.env.example) в `database/.env` и [backend/.env.example](backend/.env.example) в `backend/.env`. Существующие файлы со своими данными сохраните. Ниже приведён согласованный пример для обоих файлов. Замените четыре значения `CHANGE_...` разными случайными паролями. Пароль `CHANGE_DB` должен совпадать во всех трёх местах. Для простоты используйте длинные пароли из букв и цифр. Спецсимволы в логине и пароле в URI требуют кодирования.

**database/.env**

```dotenv
POSTGRES_USER=db_owner
POSTGRES_PASSWORD=CHANGE_DB
POSTGRES_DB=access_control_dev
POSTGRES_PORT=55433
PGADMIN_DEFAULT_EMAIL=admin@example.com
PGADMIN_DEFAULT_PASSWORD=CHANGE_PGADMIN
PGADMIN_PORT=5050
```

**backend/.env**

```dotenv
APP_HOST=127.0.0.1
APP_PORT=8000
DATABASE_URL=postgresql://db_owner:CHANGE_DB@127.0.0.1:55433/access_control_dev
DOCKER_DATABASE_URL=postgresql://db_owner:CHANGE_DB@postgres:5432/access_control_dev
KEYCLOAK_ADMIN_PASSWORD=CHANGE_ADMIN
KEYCLOAK_DB_PASSWORD=CHANGE_KEYCLOAK_DB
```

`DATABASE_URL` используется при запуске Python на компьютере, `DOCKER_DATABASE_URL` — внутри Docker. Оба файла `.env` исключены из Git. В переменных окружения терминала не должно быть конфликтующих значений. На существующем томе замена пароля в файле сама по себе пароль БД не меняет.

### 2. Запустить PostgreSQL проекта

```sh
docker compose --env-file database/.env -f database/docker-compose.yaml up -d --wait postgres
```

PostgreSQL создаст базу при первом запуске с пустым томом. Схема проекта загружается отдельно. Для DataGrip и DBeaver используйте `127.0.0.1:55433`, базу `access_control_dev` и учётные данные из `database/.env`. Опционально можно запустить [pgAdmin](http://127.0.0.1:5050) командой `docker compose --env-file database/.env -f database/docker-compose.yaml up -d pgadmin`. В pgAdmin адрес сервера БД — `postgres`, порт `5432`.

### 3. Установить SQL на пустой БД

**Только для новой базы.** Если проект уже установлен, переходите к шагу 4. Автоматического применения миграций при старте контейнера нет. Ниже два способа одной установки. Выберите один.

#### Через DataGrip или DBeaver

1. Выполните целиком [database/src/migrations/schema.sql](database/src/migrations/schema.sql), затем `database/src/data/reference.sql`, `database/src/administration/views/members/v_project_members_display.sql`, `database/src/administration/views/admins/v_admin_assignments_display.sql`, `database/src/administration/indexes/members.sql`, `database/src/document_access/indexes/documents.sql`.
2. До установки триггеров один раз создайте первого сотрудника с глобальной ролью. Сохраните возвращённый `employee_id` для Keycloak.

```sql
WITH first_employee AS (
    INSERT INTO employees (full_name)
    VALUES ('Администратор стенда')
    RETURNING employee_id
)
INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
SELECT e.employee_id, r.admin_role_id, NULL
FROM first_employee e CROSS JOIN admin_roles r
WHERE r.code = 'superadmin'
RETURNING employee_id;
```

3. Выполните SQL-файлы в указанном порядке. Пути в таблице указаны относительно `database/src/`.

| Порядок | Файлы |
|---|---|
| 1 | Все `.sql` из предметных подпапок `administration/functions/` и `administration/procedures/` |
| 2 | Все `.sql` из `administration/queries/admins/`, `administration/queries/audit/`, `administration/queries/projects/` |
| 3 | `administration/triggers/admins/check_admin_assignment_project.sql`, `administration/triggers/audit/audit_admin_assignment.sql` |
| 4 | `document_access/views/view1.sql`, `document_access/views/view2.sql` |
| 5 | `document_access/functions/01_access_functions.sql`, `document_access/triggers/02_validation_trigger.sql`, `document_access/triggers/03_audit.sql`, `document_access/procedures/04_change_role_permission.sql` |
| 6 | В psql выполнить role_requests/install.psql. В DataGrip открыть перечисленные в нём файлы по порядку. |
| 7 | Для отчётов выполнить `role_requests/views/current.sql`, `role_requests/views/pending.sql` и `role_requests/views/monthly.sql` |

После шага 7 один раз выполните [индексы ролей](database/src/role_requests/indexes/). После импорта новых данных обновите [месячную статистику](database/src/role_requests/maintenance/refresh_monthly.sql). [Примеры запросов и параметры](database/src/role_requests/queries/queries.sql) запускаются через `psql -f` с указанием файла.

На Windows для отдельного файла доступна команда PowerShell `./scripts/dev-db.ps1 -Action run -File database/src/migrations/schema.sql`. Скрипты удаления и нагрузочные наборы в установку не входят.

#### Через Bash в Linux, macOS или WSL

Блок выполняет тот же порядок через `psql` из контейнера. При ошибке остановитесь и проверьте, какие файлы успели выполниться. Не запускайте весь блок повторно поверх созданной схемы.

```bash
(
  set -e
  run_sql() {
    docker compose --env-file database/.env -f database/docker-compose.yaml exec -T postgres \
      sh -c 'exec psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
  }
  run_sql < database/src/migrations/schema.sql
  run_sql < database/src/data/reference.sql
  run_sql < database/src/administration/views/members/v_project_members_display.sql
  run_sql < database/src/administration/views/admins/v_admin_assignments_display.sql
  run_sql < database/src/administration/indexes/members.sql
  run_sql < database/src/document_access/indexes/documents.sql
  run_sql <<'SQL'
WITH first_employee AS (
    INSERT INTO employees (full_name)
    VALUES ('Администратор стенда')
    RETURNING employee_id
)
INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
SELECT e.employee_id, r.admin_role_id, NULL
FROM first_employee e CROSS JOIN admin_roles r
WHERE r.code = 'superadmin'
RETURNING employee_id;
SQL
  for file in database/src/administration/{functions,procedures,queries,triggers}/*/*.sql \
              database/src/document_access/views/view{1,2}.sql \
              database/src/document_access/{functions/01_access_functions,triggers/02_validation_trigger,triggers/03_audit,procedures/04_change_role_permission}.sql \
              database/src/role_requests/{procedures/check_text,functions/helpers,functions/submit_role_request,procedures/requests,procedures/assignments,triggers/audit}.sql \
              database/src/role_requests/views/{current,pending,monthly}.sql \
              database/src/role_requests/indexes/*.sql
  do
    echo "$file"
    run_sql < "$file"
  done
)
```

Этот сценарий создаёт одного суперадминистратора. Проекты, документы и роли можно создать через Swagger. Не смешивайте его с полным [учебным набором](database/src/data/administration/README.md).

### 4. Запустить API, Keycloak и его отдельную PostgreSQL

```sh
docker compose --env-file backend/.env -f backend/docker-compose.yaml up -d --build
docker compose --env-file backend/.env -f backend/docker-compose.yaml ps
```

Сначала должна существовать сеть `database-coursework-access-control_default` из шага 2. При первом запуске Keycloak импортирует [область access-control](backend/keycloak/access-control-realm.json). Дождитесь открытия консоли входа. На существующем томе область сохраняется.

### 5. Создать пользователя и открыть Swagger

1. В [Keycloak](http://127.0.0.1:8080/admin/) войдите как `admin` с паролем `KEYCLOAK_ADMIN_PASSWORD` из `backend/.env`. Это администратор сервиса входа.
2. Переключитесь с `master` на `access-control`. Откройте **Users → Add user**. Задайте логин и **Employee ID** из шага 3. На свежей базе это обычно `1`. Для существующей базы проверьте ID запросом ниже.
3. Нажмите **Create → Credentials → Set password**. Если пароль временный, смените его при первом входе.
4. Откройте [Swagger UI](http://127.0.0.1:8000/docs). Нажмите **Authorize**, выберите `openid`, оставьте `client_id` равным `swagger`, а секрет пустым. Подтвердите вход и используйте логин сотрудника из пункта 2.
5. Выполните `GET /employees` через **Try it out → Execute**. Ожидается HTTP 200 и список сотрудников. Затем создайте проект через `POST /projects` с телом `{"name":"Учебный проект"}`. Первый запрос вернёт 201, повтор с тем же именем — 409.

```sql
SELECT employee_id, full_name
FROM v_admin_assignments_display
WHERE admin_role = 'superadmin' AND project_id IS NULL;
```

Для каждого следующего пользователя сначала создайте сотрудника в API, затем вручную привяжите его ID в Keycloak. Проверяйте соответствие ID владельцу учётной записи. Стенд использует HTTP и режим `start-dev` только для локальной работы.

<a id="again"></a>

## Повторный запуск и остановка

После настройки достаточно двух команд из корня. Если менялся SQL, обновите нужные функции и представления отдельно.

```sh
docker compose --env-file database/.env -f database/docker-compose.yaml up -d --wait postgres
docker compose --env-file backend/.env -f backend/docker-compose.yaml up -d --build
```

Для остановки с сохранением данных сначала остановите бэкенд, затем основную БД.

```sh
docker compose --env-file backend/.env -f backend/docker-compose.yaml stop
docker compose --env-file database/.env -f database/docker-compose.yaml stop
```

Не добавляйте `-v` к `docker compose down` при обычном перезапуске. Это удаляет тома выбранного проекта вместе с данными.

<a id="check"></a>

## Если что-то не запускается

| Симптом | Что проверить |
|---|---|
| Не найдена внешняя сеть | Запустите шаг 2 и проверьте имя сети в обоих Compose. |
| Ошибка подключения к PostgreSQL | Сверьте имя БД, логин и пароль. В Docker нужен адрес `postgres:5432`. |
| Swagger доступен, но запрос возвращает 500 | Проверьте логи и установку SQL из шага 3. Для API18–20 нужен `view2.sql` перед `01_access_functions.sql`. |
| Keycloak сообщает об ошибке redirect URI | Используйте `http://127.0.0.1:8000/docs`. При смене порта обновите redirect URI и Web origins клиента `swagger`. |
| HTTP 401 или 403 | При 401 повторите вход и проверьте атрибут Employee ID. При 403 проверьте назначенные права в PostgreSQL. |

```sh
docker compose --env-file backend/.env -f backend/docker-compose.yaml logs --tail 60 backend keycloak
docker compose --env-file database/.env -f database/docker-compose.yaml logs --tail 60 postgres
```

Локальный запуск без контейнера API и тесты описаны в [backend/README.md](backend/README.md). Для интеграционных тестов нужна отдельная БД `access_control_http_test_*`. См. также [OpenAPI запущенного сервера](http://127.0.0.1:8000/openapi.json).

## Структура

| Путь                                 | Назначение                                                             |
| ------------------------------------ | ---------------------------------------------------------------------- |
| `database/src/migrations/schema.sql` | 15 таблиц, ключи и ограничения |
| `database/src/data/reference.sql` | Начальное заполнение admin_roles и operations |
| [database/src/](database/src/README.md) | Карта SQL и порядок установки |
| database/src/administration/ | Сотрудники, проекты, участники и администраторы |
| database/src/role_requests/ | Заявки и назначения проектных ролей |
| database/src/document_access/ | Документы и разрешения |
| `database/src/data/administration/`  | Учебное наполнение и адресная очистка                                  |
| `database/src/migrations/`           | Начальная схема; отдельный скрипт снятия экспериментального индекса    |
| `database/tests/year_data/`          | Три набора всех таблиц с историей за 2022–2026 годы                    |
| `backend/`                           | FastAPI, проверка JWT и HTTP-тесты                                     |
| `docs/`                              | Диаграммы, правила и результаты измерений                              |
| `scripts/`                           | Запуск стенда и нагрузочные измерения                                  |

## Материалы

- [Схема таблиц в draw.io](docs/schema.drawio) и [экспорт в PDF](docs/schema.pdf).
- [Миграция и операции автора заявки](database/src/README.md#переход-на-отмену-и-правку-заявок).
- [ER-диаграмма](docs/er.pdf).
- [Соответствие ошибок SQL и HTTP](docs/sql-errors.md).
- [Генерация трёх наборов за пять лет и малый сценарий через функции](database/tests/year_data/README.md).
- [Техническое задание](docs/Техническое_задание_итоговый_курсовой_проект.pdf).

## Проверка индексов на отдельной базе

Из корня проекта с запущенным PostgreSQL в Docker и Python 3 выполните

```sh
python3 database/tests/role_indexes/run.py setup role_bench_demo
python3 database/tests/role_indexes/run.py measure role_bench_demo
python3 database/tests/role_indexes/run.py trial role_bench_demo
```

Команда `setup` создаёт новую базу и загружает профиль `stress` за 2022–2026 годы.
Для другого контейнера задайте переменную `PG_CONTAINER`.
Команда `measure` проверяет операции, снимает планы, создаёт индексы и повторяет замеры.
В `tmp/role_bench_demo/` сохраняются планы, размеры, сводка и результаты pgbench.
Команда `trial` временно добавляет покрывающий индекс и откатывает его создание.
Для нового сравнения выберите новое имя базы. Существующие базы сохраняются.
