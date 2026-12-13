# Расписание вуза

Тема № 8: **Расписание вуза**.

База данных хранит сведения о преподавателях, учебных группах, аудиториях, дисциплинах и расписании занятий и предназначена для формирования и контроля учебного расписания вуза.

| | |
| --- | --- |
| Главная таблица | `schedule_entries` |
| Связь N:M | `student_groups` и `disciplines` через `group_disciplines` |
| Бизнес-правило | Аудитория не может быть занята двумя занятиями в одно и то же время |
| СУБД | PostgreSQL 17 в Docker |

## Задания курса

Правила курса, установка и порядок сдачи: [docs/README.md](docs/README.md).

| Лаба | Задание |
| --- | --- |
| 1. Модель данных и схема | [docs/lab-1.md](docs/lab-1.md) |
| 2. Запросы | [docs/lab-2.md](docs/lab-2.md) |
| 3. Логика в базе | [docs/lab-3.md](docs/lab-3.md) |
| 4. Транзакции и доступ | [docs/lab-4.md](docs/lab-4.md) |
| 5. Производительность | [docs/lab-5.md](docs/lab-5.md) |
| Витрина к защите | [docs/showcase.md](docs/showcase.md) |

## Как запустить

```bash
cp .env.example .env
docker compose up -d
dbcheck run demo/lab1.sql
dbcheck run demo/lab2.sql --sql
dbcheck run demo/lab3.sql --sql
dbcheck --lab 3 --stars
```

Работа с базой:

```bash
docker compose exec db psql -U postgres -d app
```

Сценарий лабораторной работы №1 можно выполнить в `psql` командой:

```text
\i /demo/lab1.sql
```
Сценарий лабораторной работы №2 выполняется командой dbcheck run demo/lab2.sql --sql. Проверка дополнительных заданий: dbcheck --lab 2 --stars.

После изменения скриптов в папке `db/` базу необходимо пересоздать:

```bash
docker compose down -v
docker compose up -d
```

## ER-диаграмма

```mermaid
erDiagram
    teachers ||--o{ schedule_entries : "ведет"
    rooms ||--o{ schedule_entries : "проводится в"
    pair_slots ||--o{ schedule_entries : "назначена на"

    student_groups ||--o{ group_disciplines : "изучает"
    disciplines ||--o{ group_disciplines : "входит в"
    group_disciplines ||--o{ schedule_entries : "используется в"

    schedule_entries ||--o| schedule_descriptions : "имеет описание"

    teachers {
        int id PK
        text full_name
        text email UK
    }

    student_groups {
        int id PK
        text name UK
        int course
    }

    rooms {
        int id PK
        text building
        text room_number
        int capacity
    }

    disciplines {
        int id PK
        text name UK
    }

    group_disciplines {
        int group_id PK, FK
        int discipline_id PK, FK
    }

    pair_slots {
        int id PK
        int pair_number UK
        time starts_at
        time ends_at
    }

    schedule_entries {
        int id PK
        int group_id FK
        int discipline_id FK
        int teacher_id FK
        int room_id FK
        int pair_slot_id FK
        date lesson_date
        timestamptz created_at
        timestamptz updated_at
    }

    schedule_descriptions {
        int schedule_entry_id PK, FK
        text description
    }
```

## Ограничения

| Ограничение | Таблица и колонки | Зачем |
| --- | --- | --- |
| `UNIQUE` | `teachers.email` | Email преподавателя не должен повторяться |
| `UNIQUE` | `student_groups.name` | Название учебной группы должно быть уникальным |
| `UNIQUE` | `rooms(building, room_number)` | Одна аудитория не должна повторяться |
| `UNIQUE` | `disciplines.name` | Название дисциплины не должно повторяться |
| `UNIQUE` | `schedule_entries(lesson_date, pair_slot_id, room_id)` | Аудитория не может быть занята двумя занятиями одновременно |
| `UNIQUE` | `schedule_entries(lesson_date, pair_slot_id, group_id)` | У группы не может быть двух занятий одновременно |
| `CHECK` | `student_groups.course` | Курс должен быть от 1 до 6 |
| `CHECK` | `rooms.capacity` | Вместимость аудитории должна быть больше 0 |
| `CHECK` | `pair_slots.pair_number` | Номер пары должен быть от 1 до 10 |
| `CHECK` | `pair_slots.starts_at, pair_slots.ends_at` | Время окончания пары должно быть позже времени начала |

## Нормализация

Изначально данные расписания можно представить одной таблицей:

| Группа | Курс | Дисциплина | Преподаватель | Email | Аудитория | Корпус | Номер пары | Начало | Конец | Дата |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |

В такой таблице сведения о группах, преподавателях, дисциплинах и аудиториях повторяются для каждой пары.

### 1НФ

Все значения хранятся отдельно, в одной ячейке находится одно значение.

### 2НФ

Данные, которые относятся к отдельным сущностям, вынесены в собственные таблицы: `teachers`, `student_groups`, `rooms`, `disciplines` и `pair_slots`.

Связь между группами и дисциплинами вынесена в отдельную таблицу `group_disciplines`.

### 3НФ

В таблицах отсутствуют зависимости между неключевыми полями. Информация о каждой сущности хранится в одном месте, а таблица `schedule_entries` содержит ссылки на связанные данные.

## Типы данных

| Данные | Тип | Причина |
| --- | --- | --- |
| Идентификаторы | `integer` | Используются как первичные и внешние ключи |
| Названия и ФИО | `text` | Строковые данные переменной длины |
| Курс | `integer` | Целое числовое значение |
| Вместимость аудитории | `integer` | Количество мест задаётся целым числом |
| Время начала и окончания пары | `time` | Хранится только время суток |
| Дата занятия | `date` | Для расписания требуется календарная дата |
| Время создания записи | `timestamptz` | Хранит дату и время создания записи с учётом часового пояса |

## Что происходит при удалении

| Связь | ON DELETE | Причина |
| --- | --- | --- |
| `group_disciplines → student_groups` | `CASCADE` | При удалении группы её связи с дисциплинами больше не нужны |
| `group_disciplines → disciplines` | `CASCADE` | При удалении дисциплины её связи с группами больше не нужны |
| `schedule_entries → group_disciplines` | `RESTRICT` | Нельзя удалить используемую в расписании связь |
| `schedule_entries → teachers` | `RESTRICT` | Нельзя удалить преподавателя, который указан в расписании |
| `schedule_entries → rooms` | `RESTRICT` | Нельзя удалить аудиторию, которая используется в расписании |
| `schedule_entries → pair_slots` | `RESTRICT` | Нельзя удалить время пары, которое используется в расписании |
| `schedule_descriptions → schedule_entries` | `CASCADE` | При удалении занятия автоматически удаляется его текстовое описание |

Для задания ★★ файл `db/03_generate.sql` создаёт 1000 дополнительных записей расписания с помощью `generate_series`.

## Гонка

В `demo/race.sql` моделируется одновременное добавление двух занятий в аудиторию A-101 на 3 декабря 2026 года.

Для проверки используются две пары с пересекающимся временем:
- 9-я пара: 19:00–20:20;
- 10-я пара: 19:30–20:50.

Окна A и B начинают отдельные транзакции и добавляют занятия в одну аудиторию. Триггер не видит незавершённую транзакцию другого пользователя, поэтому обе вставки проходят. Проверка возвращает `false`, поскольку бизнес-правило нарушено.

В `db/13_safe_schedule.sql` создана функция `add_schedule_lesson_safe`, которая блокирует строку аудитории с помощью `FOR UPDATE`.

В `demo/race_fixed.sql` второй пользователь ожидает завершения транзакции первого. После снятия блокировки триггер обнаруживает пересечение занятий и отклоняет вторую вставку. Проверка возвращает `true`.

Для ограничения доступа созданы две роли:
- `app_reader` — чтение данных через представления;
- `app_writer` — чтение представлений и добавление занятий через безопасную функцию.

Прямое изменение таблиц для этих ролей запрещено.

## Резервное копирование

Для создания резервной копии базы данных используется `pg_dump`:

```powershell
docker compose exec db pg_dump -U postgres -d app -Fc -f /tmp/lab4_backup.dump
docker compose cp db:/tmp/lab4_backup.dump ..\lab4_backup.dump
```

Резервная копия сохраняется вне репозитория.

Для проверки восстановления создаётся отдельная база данных:

```powershell
docker compose exec db psql -U postgres -d postgres -c "CREATE DATABASE app_restore_lab4;"
docker compose cp ..\lab4_backup.dump db:/tmp/lab4_restore.dump
docker compose exec db pg_restore -U postgres -d app_restore_lab4 --no-owner --no-acl /tmp/lab4_restore.dump
```

Проверка количества восстановленных записей:

```sql
SELECT COUNT(*) FROM schedule_entries;
```

При проверке резервной копии в рамках ЛР4 восстановлено 1020 записей. Исходная база `app` не изменяется.

## Производительность

В таблицу `schedule_entries` добавлено 100 000 записей
с помощью `generate_series`. Общее количество занятий — 101 020.

### Сравнение запросов до и после создания индексов

| Запрос | План до | Время до, мс | План после | Время после, мс | Ускорение |
|---|---|---:|---|---:|---:|
| Занятия преподавателя | Seq Scan | 5.670 | Bitmap Heap Scan + Bitmap Index Scan | 2.980 | 1.90 раза |
| Занятия аудитории | Seq Scan | 5.804 | Bitmap Heap Scan + Bitmap Index Scan | 3.808 | 1.52 раза |
| Занятия группы по дисциплине | Seq Scan | 5.196 | Bitmap Heap Scan + Bitmap Index Scan | 3.614 | 1.44 раза |

Время получено с помощью EXPLAIN ANALYZE.

Для демонстрации запросов без индексов используется DROP INDEX
внутри транзакции. После ROLLBACK индексы восстанавливаются.

### Созданные индексы

| Индекс | Колонки | Тип |
|---|---|---|
| idx_schedule_teacher_date | teacher_id, lesson_date | Составной |
| idx_schedule_room | room_id | Обычный |
| idx_schedule_group_discipline | group_id, discipline_id | Составной |
| idx_schedule_pair_slot | pair_slot_id | Обычный |
| idx_schedule_teacher_2026 | teacher_id | Частичный |
| idx_schedule_teacher_cover | teacher_id, lesson_date INCLUDE (room_id) | Покрывающий |
| idx_schedule_description_gin | to_tsvector('russian', description) | GIN |

Все внешние ключи основной таблицы покрыты индексами.

### Когда индекс не используется

```sql
EXPLAIN ANALYZE
SELECT *
FROM schedule_entries
WHERE room_id > 0;
```

Условию соответствуют все 101 020 записей, поэтому планировщик
выбирает Seq Scan. Последовательное чтение всей таблицы дешевле,
чем обращение к каждой записи через индекс.

Время выполнения — 12.792 мс.

### Размеры таблиц и индексов

Размеры получены с помощью pg_size_pretty, pg_table_size
и pg_indexes_size.

| Объект | Размер |
|---|---:|
| Таблица schedule_entries | 7584 kB |
| Все индексы schedule_entries | 15 MB |
| Общий размер schedule_entries | 22 MB |
| Таблица schedule_descriptions | 7192 kB |
| Все индексы schedule_descriptions | 2512 kB |
| GIN-индекс | 288 kB |

### ★ Особые индексы

Частичный индекс используется для поиска занятий преподавателя
до 2027 года. Время выполнения — 0.056 мс.

Покрывающий индекс содержит все необходимые для запроса колонки.
Используется Index Only Scan, время выполнения — 0.047 мс.
Heap Fetches = 0, обращения к строкам таблицы отсутствуют.

### ★★ Полнотекстовый поиск

Для полнотекстового поиска создан GIN-индекс по текстовым
описаниям занятий с использованием русского словаря.

Поиск консультаций:

| Способ поиска | План | Время, мс |
|---|---|---:|
| LIKE | Seq Scan | 16.062 |
| GIN и оператор @@ | Bitmap Heap Scan + Bitmap Index Scan | 0.985 |

Оба запроса находят 1010 записей.
Полнотекстовый поиск выполняется примерно в 16.3 раза быстрее.

GIN позволяет искать по нормализованным словам с учётом
словоформ, в отличие от поиска по совпадению символов через LIKE.

## Что сделано по лабам

| Лаба | Что сделано | Сценарий |
| --- | --- | --- |
| 1 | Создана модель данных, таблицы, ключи, ограничения и тестовые данные | `demo/lab1.sql` |
| 2 | 15 SQL-запросов: JOIN, группировки, подзапросы, INSERT, UPDATE, DELETE, CTE, оконные функции и аналитика | `demo/lab2.sql` |
| 3 | Созданы представления, функции, триггеры, материализованный отчёт, поиск по фильтрам и журнал изменений | `demo/lab3.sql` |
| 4 | Реализованы транзакции, откат при ошибке, роли пользователей, гонка и её исправление с помощью блокировки | `demo/lab4.sql`, `demo/race.sql`, `demo/race_fixed.sql` |
| 5 | Сгенерировано 100 000 дополнительных занятий, созданы индексы, сравнены планы и время запросов, реализован полнотекстовый поиск | `demo/lab5.sql` |