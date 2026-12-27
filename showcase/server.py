import os
import json
import psycopg

from datetime import date
from flask import Flask, request, Response
from psycopg.rows import dict_row

app = Flask(__name__, static_folder="static", static_url_path="")


# Подключение под ролями из ЛР4
def connect(writer=False):
    return psycopg.connect(
        host="db",
        port=5432,
        dbname=os.environ.get("DB_NAME", "app"),
        user="app_writer" if writer else "app_reader",
        password=os.environ[
            "APP_WRITER_PASSWORD" if writer
            else "APP_READER_PASSWORD"
        ],
        row_factory=dict_row
    )


# Преобразуем данные базы в формат JSON для сайта
def response(data, status=200):
    return Response(
        json.dumps(data, ensure_ascii=False, default=str),
        status=status,
        mimetype="application/json"
    )


# Главная страница сайта
@app.get("/")
def index():
    return app.send_static_file("index.html")


# Проверка подключения
@app.get("/api/health")
def health():
    with connect() as conn:
        reader = conn.execute(
            "SELECT current_user AS role"
        ).fetchone()["role"]

    with connect(writer=True) as conn:
        writer = conn.execute(
            "SELECT current_user AS role"
        ).fetchone()["role"]

    return response({
        "status": "ok",
        "reader": reader,
        "writer": writer
    })


# Получаем данные для выпадающих списков
@app.get("/api/options")
def options():
    with connect() as conn:
        return response({
            "groups": conn.execute(
                "SELECT * FROM v_showcase_groups ORDER BY group_name"
            ).fetchall(),

            "disciplines": conn.execute(
                "SELECT * FROM v_showcase_group_disciplines ORDER BY discipline_name"
            ).fetchall(),

            "teachers": conn.execute(
                "SELECT teacher_id, teacher_name FROM v_teacher_load ORDER BY teacher_name"
            ).fetchall(),

            "rooms": conn.execute(
                "SELECT * FROM v_showcase_rooms ORDER BY building, room_number"
            ).fetchall(),

            "slots": conn.execute(
                "SELECT * FROM v_showcase_slots ORDER BY pair_number"
            ).fetchall()
        })


# Период отображения расписания
def get_period():
    start = date.fromisoformat(
        request.args.get("from", "2027-01-04")
    )
    end = date.fromisoformat(
        request.args.get("to", "2027-01-10")
    )

    if not 0 <= (end - start).days <= 31:
        raise ValueError("Некорректный диапазон дат")

    return start, end


# Просмотр расписания с фильтрами
@app.get("/api/schedule")
def schedule():
    start, end = get_period()

    sql = """
        SELECT *
        FROM v_showcase_schedule
        WHERE lesson_date BETWEEN %s AND %s
    """

    params = [start, end]

    # Фильтрация по группе, преподавателю и аудитории
    for key, column in (
        ("group", "group_id"),
        ("teacher", "teacher_id"),
        ("room", "room_id")
    ):
        value = request.args.get(key)

        if value:
            sql += f" AND {column} = %s"
            params.append(int(value))

    # Полнотекстовый поиск из ЛР5
    keyword = request.args.get("q", "").strip()

    if keyword:
        sql += """
            AND to_tsvector('russian', description)
            @@ plainto_tsquery('russian', %s)
        """
        params.append(keyword)

    sql += " ORDER BY lesson_date, pair_number, group_name"

    with connect() as conn:
        return response(conn.execute(sql, params).fetchall())


# Отчёт о нагрузке преподавателей
@app.get("/api/report")
def report():
    start, end = get_period()

    with connect() as conn:
        teachers = conn.execute("""
            SELECT teacher_id, teacher_name,
                   SUM(lesson_count)::bigint AS lesson_count
            FROM v_showcase_teacher_daily
            WHERE lesson_date BETWEEN %s AND %s
            GROUP BY teacher_id, teacher_name
            ORDER BY lesson_count DESC, teacher_name
        """, (start, end)).fetchall()

        total = conn.execute("""
            SELECT COALESCE(SUM(lesson_count), 0)::bigint AS total
            FROM v_teacher_load
        """).fetchone()["total"]

    return response({
        "teachers": teachers,
        "total": total
    })


# Добавление занятия через безопасную функцию из ЛР4
@app.post("/api/lessons")
def add_lesson():
    data = request.get_json()

    with connect(writer=True) as conn:
        result = conn.execute("""
            SELECT add_schedule_lesson_safe(
                %s, %s, %s, %s, %s, %s
            ) AS entry_id
        """, (
            int(data["group_id"]),
            int(data["discipline_id"]),
            int(data["teacher_id"]),
            int(data["room_id"]),
            int(data["pair_slot_id"]),
            date.fromisoformat(data["lesson_date"])
        )).fetchone()

    # Все проверки выполняет сама база, а не сайт
    return response(result, 201)


# Передаём ошибку базы на сайт
@app.errorhandler(psycopg.Error)
def database_error(error):
    if error.sqlstate in ("P0001", "23505", "23503", "23514"):
        return response({
            "error": error.diag.message_primary,
            "code": error.sqlstate
        }, 409)

    app.logger.error("Database error: %s", error)
    return response({"error": "Ошибка базы данных"}, 503)


@app.errorhandler(ValueError)
@app.errorhandler(KeyError)
@app.errorhandler(TypeError)
def input_error(error):
    return response({"error": "Проверьте заполнение полей"}, 400)


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)