BEGIN;

-- Учебные группы для фильтра расписания
CREATE OR REPLACE VIEW v_showcase_groups AS
SELECT id AS group_id, name AS group_name
FROM student_groups;


-- Дисциплины, которые изучает конкретная группа
CREATE OR REPLACE VIEW v_showcase_group_disciplines AS
SELECT gd.group_id, d.id AS discipline_id, d.name AS discipline_name
FROM group_disciplines gd
JOIN disciplines d ON d.id = gd.discipline_id;


-- Список аудиторий и их вместимость
CREATE OR REPLACE VIEW v_showcase_rooms AS
SELECT id AS room_id, building, room_number, capacity
FROM rooms;


-- Номера пар, время начала и окончания
CREATE OR REPLACE VIEW v_showcase_slots AS
SELECT id AS pair_slot_id, pair_number, starts_at, ends_at
FROM pair_slots;


-- Расписание с текстовыми описаниями занятий
CREATE OR REPLACE VIEW v_showcase_schedule AS
SELECT v.*, s.description
FROM v_schedule_details v
LEFT JOIN schedule_descriptions s
    ON s.schedule_entry_id = v.entry_id;


-- Отчёт о нагрузке преподавателей по датам
CREATE OR REPLACE VIEW v_showcase_teacher_daily AS
SELECT lesson_date, teacher_id, teacher_name,
       COUNT(*) AS lesson_count
FROM v_schedule_details
GROUP BY lesson_date, teacher_id, teacher_name;
-- Отчёт автоматически учитывает добавленные занятия при повторном чтении


-- Запрещаем общий доступ к представлениям
REVOKE ALL ON
    v_showcase_groups,
    v_showcase_group_disciplines,
    v_showcase_rooms,
    v_showcase_slots,
    v_showcase_schedule,
    v_showcase_teacher_daily
FROM PUBLIC;


-- Разрешаем приложению читать данные через представления
GRANT SELECT ON
    v_showcase_groups,
    v_showcase_group_disciplines,
    v_showcase_rooms,
    v_showcase_slots,
    v_showcase_schedule,
    v_showcase_teacher_daily
TO app_reader;
-- app_writer наследует права app_reader из 4 лабораторной

COMMIT;