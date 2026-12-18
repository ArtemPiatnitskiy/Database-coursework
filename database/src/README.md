# SQL по предметным областям

| Папка | За что отвечает |
|---|---|
| [administration](administration/) | Сотрудники, проекты, участие, административные назначения и их аудит |
| [role_requests](role_requests/) | Заявки, выдача и отзыв проектных ролей, история и статистика |
| [document_access](document_access/) | Документы, операции, разрешения ролей и проверка доступа |

В каждом блоке функции лежат в `functions`, процедуры в `procedures`, триггеры вместе с их функциями в `triggers`. Представления находятся в `views`, индексы в `indexes`. В `queries` и `reports` находятся запросы и отчёты.

## Установка

Общая схема находится в [migrations/schema.sql](migrations/schema.sql), справочники в [data/reference.sql](data/reference.sql). Для полной установки см. [инструкцию запуска](../../README.md).

1. В administration установите представления, затем функции, процедуры, запросы и триггеры из предметных подпапок.
2. В document_access выполните views/view1.sql и views/view2.sql, затем файлы 01–04 из functions, triggers и procedures в порядке номеров.
3. В role_requests откройте [install.psql](role_requests/install.psql). В DataGrip или DBeaver выполните указанные там файлы по очереди. В psql можно выполнить сам файл.
4. Для отчётов по заявкам установите role_requests/views/current.sql, pending.sql и monthly.sql. Месячное представление создавайте после загрузки данных или обновите его после импорта.

Перемещение файлов не меняет объекты уже установленной базы. [Переход на процедуры](migrations/admin_procedures.psql) нужен только базам со старыми административными функциями RETURNS void.

## Индексы по предметным блокам

Пути указаны относительно database/src. Каждый файл выполняется один раз.

| Файл в indexes | Назначение | Когда создавать |
|---|---|---|
| administration/indexes/members.sql | Участники проекта | После migrations/schema.sql. Уже включён в генератор годовых данных |
| [documents.sql](document_access/indexes/documents.sql) | Документы проекта | После migrations/schema.sql. Уже включён в генератор годовых данных |
| role_requests/indexes/roles.sql | Поиск ролей проекта | После создания таблиц |
| role_requests/indexes/role_requests.sql | Ожидающие заявки и решения | После создания таблиц |
| role_requests/indexes/role_audit.sql | История проектных назначений | После создания таблиц |
| role_requests/indexes/monthly_requests.sql | Месячная статистика заявок | После role_requests/views/monthly.sql |
| document_access/indexes/monthly_permissions.sql | Изменения разрешений за месяц | После document_access/views/mv.sql, до конкурентного обновления |

Для ранее созданной базы сначала проверьте существующие индексы. Перенос определения в другой файл сам по себе не требует пересоздания объекта.
