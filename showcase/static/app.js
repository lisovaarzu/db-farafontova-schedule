const $ = id => document.getElementById(id);

let options;
let monday = "2027-01-04";
let loadNumber = 0;

const form = $("lesson-form");
const dialog = $("lesson-dialog");

// Отправка запроса к Python-серверу
async function api(url, settings = {}) {
    const result = await fetch(url, settings);
    const data = await result.json();

    if (!result.ok) {
        throw new Error(
            data.code
                ? `${data.error} (SQLSTATE: ${data.code})`
                : data.error
        );
    }

    return data;
}

// Создание элементов без вставки HTML из базы
function element(tag, text = "", className = "") {
    const e = document.createElement(tag);
    e.textContent = text;
    e.className = className;
    return e;
}

// Заполнение выпадающих списков
function fill(select, rows, value, label, all = null) {
    select.replaceChildren();

    if (all !== null) {
        select.add(new Option(all, ""));
    }

    rows.forEach(row => {
        select.add(new Option(label(row), row[value]));
    });
}

const roomLabel = r => `${r.building}-${r.room_number}`;
const shortName = name => {
    const parts = name.split(" ");
    return parts[0] + " " +
        parts.slice(1).map(p => p[0] + ".").join("");
};

// Работа с датами календаря
function shift(date, days) {
    const d = new Date(date + "T00:00:00Z");
    d.setUTCDate(d.getUTCDate() + days);
    return d.toISOString().slice(0, 10);
}

function getMonday(date) {
    const day = new Date(date + "T00:00:00Z").getUTCDay();
    return shift(date, -((day + 6) % 7));
}

function period() {
    return new URLSearchParams({
        from: monday,
        to: shift(monday, 6)
    });
}

// Первоначальная загрузка справочников из PostgreSQL
async function init() {
    try {
        options = await api("/api/options");

        fill($("group"), options.groups, "group_id",
            r => r.group_name, "Все группы");

        fill($("teacher"), options.teachers, "teacher_id",
            r => r.teacher_name, "Все преподаватели");

        fill($("room"), options.rooms, "room_id",
            roomLabel, "Все аудитории");

        $("group").value = options.groups[0].group_id;

        $("connection").textContent = "● PostgreSQL подключён";
        $("connection").classList.add("online");
        $("add").disabled = false;

        await load();
    } catch (error) {
        showNotice(error.message, true);
    }
}

// Получение актуального расписания и отчёта
async function load() {
    $("report-week").value = monday;

    const number = ++loadNumber;
    const query = period();
    
    for (const key of ["group", "teacher", "room"]) {
        if ($(key).value) {
            query.set(key, $(key).value);
        }
    }

    if ($("keyword").value.trim()) {
        query.set("q", $("keyword").value.trim());
    }

    try {
        const [lessons, report] = await Promise.all([
            api("/api/schedule?" + query),
            api("/api/report?" + period())
        ]);

        if (number !== loadNumber) return;

        renderCalendar(lessons);
        renderReport(report);
    } catch (error) {
        if (number === loadNumber) {
            showNotice(error.message, true);
        }
    }
}

// Построение недельного расписания
function renderCalendar(lessons) {
    const head = $("calendar").querySelector("thead");
    const body = $("calendar").querySelector("tbody");

    head.replaceChildren();
    body.replaceChildren();

    const days = [
        "Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"
    ];

    const dates = days.map((_, i) => shift(monday, i));

    const header = element("tr");
    header.append(element("th", "Время"));

    dates.forEach((date, i) => {
        header.append(element(
            "th",
            `${days[i]} · ${date.slice(8)}.${date.slice(5, 7)}`
        ));
    });

    head.append(header);

    options.slots.forEach(slot => {
        const row = element("tr");
        const time = element("td", "", "time");

        time.append(
            element("b", `${slot.pair_number} пара`),
            element("span",
                `${slot.starts_at.slice(0, 5)}–${slot.ends_at.slice(0, 5)}`)
        );

        row.append(time);

        dates.forEach(date => {
            const cell = element("td");

            const matches = lessons.filter(lesson =>
                lesson.lesson_date === date &&
                lesson.pair_number === slot.pair_number
            );

            if (!matches.length) {
                const button = element("button", "+", "empty");
                button.title = "Добавить занятие";
                button.onclick = () => openForm(
                    date, slot.pair_slot_id
                );

                cell.append(button);
            }

            matches.forEach(lesson => {
                const card = element("div", "", "lesson");

                card.append(
                    element("b", lesson.discipline_name),
                    element("span", shortName(lesson.teacher_name)),
                    element("span", lesson.group_name),
                    element("span",
                        `Ауд. ${lesson.building}-${lesson.room_number}`),
                    element("span", lesson.description || "")
                );

                cell.append(card);
            });

            row.append(cell);
        });

        body.append(row);
    });

    $("visible-count").textContent =
        `Показано занятий: ${lessons.length}`;
}

// Диаграмма нагрузки и статистика
function renderReport(report) {
    $("total").textContent = report.total.toLocaleString("ru-RU");

    $("weekly").textContent = report.teachers.reduce(
        (sum, teacher) => sum + teacher.lesson_count, 0
    ).toLocaleString("ru-RU");

    $("teacher-count").textContent = report.teachers.length;

    $("bars").replaceChildren();

    if (!report.teachers.length) {
        $("bars").textContent = "На этой неделе занятий нет.";
        return;
    }

    const max = Math.max(
        ...report.teachers.map(t => t.lesson_count), 1
    );

    report.teachers.forEach(teacher => {
        const row = element("div", "", "bar-row");
        const track = element("div", "", "bar-track");
        const bar = element("div", "", "bar-fill");

        bar.style.width = `${teacher.lesson_count / max * 100}%`;
        track.append(bar);

        row.append(
            element("span", teacher.teacher_name),
            track,
            element("span", teacher.lesson_count)
        );

        $("bars").append(row);
    });
}

// Дисциплины, которые изучает выбранная группа
function updateDisciplines() {
    const group = form.elements.group_id.value;

    fill(
        form.elements.discipline_id,
        options.disciplines.filter(d => d.group_id == group),
        "discipline_id",
        r => r.discipline_name
    );
}

// Открытие формы добавления занятия
function openForm(date = monday, slot = "") {
    fill(form.elements.group_id, options.groups,
        "group_id", r => r.group_name);

    fill(form.elements.teacher_id, options.teachers,
        "teacher_id", r => r.teacher_name);

    fill(form.elements.room_id, options.rooms,
        "room_id", roomLabel);

    fill(form.elements.pair_slot_id, options.slots,
        "pair_slot_id", r => `${r.pair_number} пара`);

    if ($("group").value) {
        form.elements.group_id.value = $("group").value;
    }

    if ($("teacher").value) {
        form.elements.teacher_id.value = $("teacher").value;
    }

    if ($("room").value) {
        form.elements.room_id.value = $("room").value;
    }

    form.elements.lesson_date.value = date;

    if (slot) form.elements.pair_slot_id.value = slot;

    updateDisciplines();
    $("form-error").textContent = "";

    dialog.showModal();
}

// Сохранение через функцию PostgreSQL
form.addEventListener("submit", async event => {
    event.preventDefault();

    const data = Object.fromEntries(new FormData(form));
    $("save").disabled = true;
    $("form-error").textContent = "";

    try {
        const result = await api("/api/lessons", {
            method: "POST",
            headers: {"Content-Type": "application/json"},
            body: JSON.stringify(data)
        });

        dialog.close();

        monday = getMonday(data.lesson_date);
        $("week").value = monday;
        $("group").value = data.group_id;
        $("teacher").value = "";
        $("room").value = "";
        $("keyword").value = "";

        showNotice(`Занятие №${result.entry_id} успешно добавлено.`);

        // После добавления получаем обновлённый отчёт из базы
        await load();

    } catch (error) {
        // Показываем ошибку непосредственно от PostgreSQL
        if (error.message.includes(
            "schedule_entries_lesson_date_pair_slot_id_room_id_key"
        )) {
            $("form-error").textContent =
                "Эта аудитория уже занята в выбранное время. " +
                "Выберите другую аудиторию или номер пары. (SQLSTATE: 23505)";
        } else {
            $("form-error").textContent = error.message;
        }    } finally {
                $("save").disabled = false;
            }
        });

function showNotice(message, error = false) {
    $("notice").textContent = message;
    $("notice").classList.toggle("error", error);
}

// Переключение недель и фильтров
function changeWeek(date) {
    if (!date) return;

    monday = getMonday(date);
    $("week").value = monday;
    load();
}

$("prev").onclick = () => changeWeek(shift(monday, -7));
$("next").onclick = () => changeWeek(shift(monday, 7));
$("week").onchange = () => changeWeek($("week").value);

["group", "teacher", "room"].forEach(id => {
    $(id).onchange = load;
});

$("search-form").onsubmit = event => {
    event.preventDefault();
    load();
};

$("add").onclick = () => openForm();
$("close").onclick = () => dialog.close();
$("cancel").onclick = () => dialog.close();

form.elements.group_id.onchange = updateDisciplines;

// Занятость аудиторий
let roomsRequest = 0;

async function loadRooms() {
    if (!options) return;

    const request = ++roomsRequest;
    const date = $("rooms-date").value || monday;
    $("rooms-date").value = date;

    const grid = $("rooms-grid");
    grid.textContent = "Загрузка...";

    try {
        const query = new URLSearchParams({
            from: date,
            to: date
        });

        const lessons = await api("/api/schedule?" + query);

        if (request !== roomsRequest) return;

        grid.replaceChildren();

        options.rooms.forEach(room => {
            const card = element("article", "", "room-card");

            const roomLessons = lessons.filter(
                lesson => lesson.room_id == room.room_id
            );

            card.append(
                element("h3", roomLabel(room)),
                element("p",
                    `Вместимость: ${room.capacity} мест`,
                    "room-info"
                ),
                element("p",
                    `Занятий за день: ${roomLessons.length}`,
                    "room-info"
                )
            );

            const slots = element("div", "", "room-slots");

            options.slots.forEach(slot => {
                const busy = roomLessons.some(lesson =>
                    lesson.starts_at < slot.ends_at &&
                    lesson.ends_at > slot.starts_at
                );

                const item = element(
                    "div",
                    slot.pair_number,
                    busy ? "room-slot busy" : "room-slot"
                );

                item.title =
                    `${slot.pair_number} пара — ` +
                    (busy ? "Есть занятие" : "Нет занятия");

                slots.append(item);
            });

            const button = element(
                "button",
                "Посмотреть расписание"
            );

            button.onclick = () => {
                $("group").value = "";
                $("teacher").value = "";
                $("room").value = room.room_id;
                $("keyword").value = "";

                window.location.hash = "#schedule";
                changeWeek(date);
            };

            card.append(slots, button);
            grid.append(card);
        });

    } catch (error) {
        if (request === roomsRequest) {
            grid.textContent = error.message;
        }
    }
}

// Переключение страниц
function updateNavigation() {
    const titles = {
        "#schedule": "Расписание занятий",
        "#report": "Нагрузка преподавателей",
        "#rooms": "Аудиторный фонд"
    };

    const hash = window.location.hash;
    const current = titles[hash] ? hash : "#schedule";

    $("schedule").hidden = current !== "#schedule";
    $("report").hidden = current !== "#report";
    $("rooms").hidden = current !== "#rooms";

    document.querySelector("main h1").textContent =
        titles[current];

    document.querySelector(".metrics").hidden =
        current === "#rooms";

    $("add").hidden = current !== "#schedule";

    document.querySelectorAll("nav a").forEach(link => {
        const active = link.getAttribute("href") === current;

        link.classList.toggle("active", active);

        if (active) {
            link.setAttribute("aria-current", "page");
        } else {
            link.removeAttribute("aria-current");
        }
    });

    $("report-week").value = monday;

    if (current === "#rooms") {
        loadRooms();
    }

    window.scrollTo(0, 0);
}

// Управление неделей отчёта
        $("report-prev").onclick =
            () => changeWeek(shift(monday, -7));

        $("report-next").onclick =
            () => changeWeek(shift(monday, 7));

        $("report-week").onchange =
            () => changeWeek($("report-week").value);

        $("rooms-date").onchange = loadRooms;

        window.addEventListener("hashchange", updateNavigation);

        updateNavigation();

        init().then(() => {
            if (window.location.hash === "#rooms") {
                loadRooms();
    }
});

/* Лепестки роз и сакуры */
(() => {
    const layer = document.createElement("div");
    layer.className = "petals-layer";
    layer.setAttribute("aria-hidden", "true");
    document.body.appendChild(layer);

    for (let i = 0; i < 50; i++) {
        const petal = document.createElement("div");
        petal.className = "falling-petal";

        if (i % 5 === 0) {
            petal.classList.add("sakura");
        }

        const size = i < 25
            ? 9 + Math.random() * 14
            : 3 + Math.random() * 5;

        petal.style.width = `${size}px`;
        petal.style.height = `${size}px`;
        petal.style.left = `${Math.random() * 100}%`;
        petal.style.opacity = 0.4 + Math.random() * 0.45;
        petal.style.animationDuration = `${12 + Math.random() * 13}s`;
        petal.style.animationDelay = `-${Math.random() * 20}s`;

        const shape = document.createElement("div");
        shape.className = "petal-shape";

        petal.appendChild(shape);
        layer.appendChild(petal);
    }
})();

/* Красная подсветка статуса PostgreSQL */
function highlightDatabaseStatus() {
    const status = [...document.querySelectorAll("body *")]
        .reverse()
        .find(element =>
            /PostgreSQL\s+подключ[её]н/i.test(element.textContent)
        );

    if (status) {
        status.classList.add("database-glow");
    }
}

highlightDatabaseStatus();
setTimeout(highlightDatabaseStatus, 2000);