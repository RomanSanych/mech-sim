# MechSim — вход для агентов

Читай **в этом порядке** при старте чата/задачи:

1. Этот файл (обзор).
2. `docs/agent-handoff/CURRENT.md` — где остановились.
3. Handoff нужного этапа из `docs/agent-handoff/`.
4. Правила в `.cursor/rules/` (подхватываются автоматически; ниже — оглавление).

Работаем **только в этом репозитории**. Не начинай этап «с нуля» игнорируя handoff.

Новый разработчик в команде — краткая инструкция (git, запуск, безопасный workflow, промт для нейросети): [`docs/ONBOARDING.md`](docs/ONBOARDING.md).

## Как стартовать задачу

В первом ответе, если цель неочевидна, спроси коротко:

- что считать готовым в этом ходе;
- продолжать чат или открыть **новый** (см. `.cursor/rules/agent-workflow.mdc`);
- какая демо-сцена.

Шаблон старта нового чата (скопируй пользователю при необходимости):

```text
Продолжаем MechSim по handoff.
@AGENTS.md @docs/agent-handoff/CURRENT.md @docs/agent-handoff/<этап>.md
Задача: <одна фраза>
Демо: <res://test/...>
Не оценивай визуал скриншотами — жду мой фидбек.
```

## Правила (`.cursor/rules/`)

| Файл | Суть |
|------|------|
| `agent-workflow.mdc` | Старт задачи / новые чаты / ведение проекта / токены / handoff |
| `show-visuals-for-review.mdc` | Правка → демо → фидбек пользователя; без цикла скриншотов |
| `demo-after-changes.mdc` | `.agent_review_scene` + `run_scene` |
| `ugo-ports-on-grid.mdc` | Tips портов на `SCH_GRID` |
| `xray-window-only.mdc` | Рентген только над динамикой |
| `physics-fidelity.mdc` | Физика, не «красивая» анимация |
| `manufacturer-params.mdc` | Параметры из каталогов / рабочие величины |
| `muffler-wide-to-body.mdc` | Глушитель широким к корпусу (`Parts.add_silencer`) |
| `pneumo-one-port-one-tube.mdc` | Один пневмопорт — одна трубка |
| `gdscript-typed-vars.mdc` | Явные типы из Variant |
| `ask-before-searching.mdc` | УГО: as-extract / taxonomy; не гадать |
| `no-full-file-wipe.mdc` | **Запрет** `Write` целиком/пустым на существующие ядра (инцидент symbol_geom) |
| `bug-fix-close-issue.mdc` | Фикс бага → сразу close Issue (Completed), не ждать фидбек |

Skill УГО: `.cursor/skills/as-extract/SKILL.md`.

## Где код и демо

- УГО: `scripts/domain/symbol_geom.gd`, `data/symbols/*.json`
- 3D: `scripts/view3d/iso_*.gd`, `pneumo_parts.gd`
- Физика: `scripts/domain/circuit.gd`, каталоги `*_catalog.gd`
- Демо: `test/*.mechsim.json`, маркер `test/.agent_review_scene`
- Инструменты агента: `tools/godot_map.py` (карта `.gd`/`.tscn`), `tools/context_meter.py` (счётчик контекста и вызовов)

## Ведение проекта

- **Ветки:** main-only. Задача — свежая ветка от `main` (`feature/<кратко>`, `qa/fix-<id>`), результат — PR в `main`. Пуш в `main` запрещён. Чужие ветки не трогать.
- **Коммит и пуш — только по прямой просьбе.** В коммит идёт только относящееся к задаче; служебное (`SNAPSHOT.md`, `project_map.txt`, логи, скриншоты, `.godot/`) не коммитить. Сообщения — на русском.
- **Force-push, переписывание истории и удаление веток** — только по прямой просьбе; в `main` force-push запрещён.
- **`bug-inbox`** — ветка вложений баг-репортов из приложения; приложение само создаёт её от `main`, если её нет. Руками не переписывать.
- **Баг из приложения** → Issue; фикс → сразу `gh issue close` (`bug-fix-close-issue.mdc`).
- **Состояние:** точка продолжения — `docs/agent-handoff/CURRENT.md` (обновлять после подэтапа); поэлементное QA — `docs/qa/STATUS.md`; разборы — `docs/qa/reviews/`.
- Подробно — `.cursor/rules/agent-workflow.mdc` (раздел «Ведение проекта»).

## Токены (кратко)

Сделал → открыл демо → написал что изменилось → **стоп**. Визуал оценивает пользователь. Не крутить MCP-скриншоты без прямого «сделай скрин».

Подробно — `.cursor/rules/agent-workflow.mdc` (раздел «Токены»): карта файла перед чтением, чтение по якорям, `git diff` вместо перечитывания, батчинг вызовов, счётчик `python tools/context_meter.py --session <id>` (OK <250k и <120 вызовов, WARN, CRIT ≥400k/≥200), правила делегирования субагентам.
