# Установка и первый запуск

Владелец проекта — Роман (RomanSanych). Вопросы «так задумано или баг» — к нему и в `docs/agent-handoff/CURRENT.md`. Роли и цикл задачи — `GUIDE.md`.

## Что нужно

- **MiniMax Code** — рабочий инструмент команды; правила проекта он берёт из `AGENTS.md` сам.
- **Git**, **Godot 4.7** (версия важна, проект привязан к 4.x), опционально **GitHub CLI** (`gh`) для Issues.
- Путь к Godot для валидатора парсинга `tools/gd_parse_check.py`: флаг `--godot PATH` или переменная окружения `GODOT_BIN`; на Windows нужен вариант `*_console.exe` (он подхватывается автоматически, если лежит рядом).
- Репозиторий: https://github.com/RomanSanych/mech-sim (public), ~350 МБ из-за CAD-референсов.

```bash
git config --global user.name "Имя Фамилия"
git config --global user.email "you@example.com"

# Вариант A — Роман дал доступ:
git clone https://github.com/RomanSanych/mech-sim.git
cd mech-sim

# Вариант B — без доступа: fork на GitHub, затем
git clone https://github.com/<you>/mech-sim.git
cd mech-sim
git remote add upstream https://github.com/RomanSanych/mech-sim.git
```

## Первый запуск

1. Godot → Import → папка клона → Run (F5). Откроется `scenes/main.tscn`. При первом запуске Godot создаст `.godot/` — он в `.gitignore`, не коммитить.
2. Открыть демо-сцену: в приложении Файл → Открыть, либо из терминала:
   `godot --path . -- --open=res://test/demo_sensor_inductive.mechsim.json`
3. Критерий «проект жив»: сцена открывается, Play запускает симуляцию — давление, золотники, LED датчиков, электросеть. Полный чек-лист — `../qa/SMOKE.md`.

## Промпты агенту

Правила проекта агент берёт из `AGENTS.md` сам, перечислять их в промпте не нужно.

Первый чат на машине:

```text
Ты — агент в проекте MechSim (учебный симулятор пневмо- и электросхем, Godot 4.7).
Задача этого чата: развернуть проект локально и подготовить рабочее место. Код пока не меняем.

1. Спроси имя и email для git и папку для клона.
2. Склонируй https://github.com/RomanSanych/mech-sim.git, проверь ветки.
3. Проверь, что установлен Godot 4.7; если нет — скажи, что поставить, и жди.
4. Прочитай AGENTS.md и docs/agent-handoff/CURRENT.md.
5. Открой проект в Godot, запусти главную сцену и демо res://test/demo_sensor_inductive.mechsim.json — убедись, что симуляция идёт.
6. В конце напиши: что развернуто, какая ветка активна, какие правила усвоены.
```

Каждая следующая задача — новый чат:

```text
Продолжаем MechSim по handoff.
@AGENTS.md @docs/agent-handoff/CURRENT.md @docs/agent-handoff/<этап>.md
Задача: <одна фраза>
Демо: <res://test/...>
```

Какой handoff-файл этапа приложить — смотри в `CURRENT.md`.

## Если что-то пошло не так

Локально: `git stash` или переклонирование. Удалённо сломать можно только force-push'ем, а он — только по прямой просьбе владельца.
