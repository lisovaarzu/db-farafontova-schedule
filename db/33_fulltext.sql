CREATE TABLE schedule_descriptions (
    schedule_entry_id integer PRIMARY KEY
        REFERENCES schedule_entries(id) ON DELETE CASCADE,
    description text NOT NULL -- Текстовое описание занятия
);


INSERT INTO schedule_descriptions (schedule_entry_id, description)
SELECT
    id,
    CASE
        WHEN id % 100 = 0 THEN 'Консультация перед экзаменом'
        WHEN id % 5 = 0 THEN 'Лабораторная работа'
        WHEN id % 3 = 0 THEN 'Практическое занятие'
        ELSE 'Лекционное занятие'
    END                      -- Генерируем разные описания занятий
FROM schedule_entries;


CREATE INDEX idx_schedule_description_gin
ON schedule_descriptions
USING gin (to_tsvector('russian', description));
-- GIN — инвертированный индекс, хранит слова и ссылки на строки, в которых они встречаются
-- to_tsvector преобразует текст в набор нормализованных слов (лексемы)
-- russian — учитываем особенности русского языка и словоформы


VACUUM (ANALYZE) schedule_descriptions;