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
4. Представление действующих назначений входит в install.psql. В существующей базе перед обновлением бэкенда выполните [current.sql](role_requests/views/current.sql) для добавления member_id и source_request_id. Для остальных отчётов установите role_requests/views/pending.sql и monthly.sql. Месячное представление создавайте после загрузки данных или обновите его после импорта.

Перемещение файлов не меняет объекты уже установленной базы. [Переход на процедуры](migrations/admin_procedures.psql) нужен только базам со старыми административными функциями RETURNS void.

### Обновление каскадного отзыва на установленной базе

Если административные операции ещё являются функциями, используйте переход на процедуры выше.
Если процедуры уже установлены, повторно выполните [remove_project_member](administration/procedures/members/remove_project_member.sql),
[delete_employee](administration/procedures/employees/delete_employee.sql) и [delete_project](administration/procedures/projects/delete_project.sql).
В обоих случаях обновите [триггеры назначений](role_requests/triggers/audit.sql).
На отдельной базе профиля stress запустите в psql [тест каскадов](../tests/role_indexes/cascade.sql).
Он выполняет ROLLBACK, но значения последовательностей могут увеличиться.

### Переход на отмену и правку заявок

Для **существующей** базы предыдущей версии сделайте резервную копию, проверьте её
восстановление и дубликаты названий. Запускайте один раз в окно обслуживания
из корня проекта через psql с подключением к нужной базе.

```sh
psql -X -v ON_ERROR_STOP=1 -d access_control -f database/src/migrations/request_lifecycle.psql
```

[Миграция](migrations/request_lifecycle.psql) блокирует изменяемые таблицы до
фиксации, сохраняет ID и переименовывает только проект №17 при совпадении с №16
«Архив проектов». Другие дубликаты остановят миграцию. Внутри транзакции
пересоздаются v_pending_role_requests, mv_monthly_role_request_stats и два
зависимых индекса. До запуска проверьте нестандартные права и индексы на
представлениях, их нужно перенести отдельно. На новой базе достаточно обычной
установки из migrations/schema.sql. Смена административных функций на процедуры
и обновление каскадов описаны выше и выполняются отдельно.

Согласуйте обновление API и клиента с изменением БД. В «Моих заявках» у автора
доступны правка обоснования и отмена ожидающей заявки. Доступные операции API
включают `PATCH /role-requests/{request_id}` с полем `reason` (null убирает текст)
и `POST /role-requests/{request_id}/cancel`. В отчёте помесячная статистика
меняется после [обновления](role_requests/maintenance/refresh_monthly.sql).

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
