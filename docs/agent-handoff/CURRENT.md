# CURRENT — точка продолжения

**Обновлено:** 2026-12-10  
**Этап:** QA пневмоаксессуаров по элементам · **B4 термопара** — следующий этап плана, не начат  
**GitHub:** https://github.com/RomanSanych/mech-sim (public) · Issues · ветка `bug-inbox`  
**Активный handoff:** `docs/agent-handoff/sensors.md` · QA-разборы: `docs/qa/reviews/`  
**QA:** `docs/qa/` — полный STATUS (все recipes) · SMOKE · bug-report in-app  
**Пауза:** электро автотрасса — `docs/agent-handoff/electro-autoroute.md`

## Ветки

| Ветка / tag | Назначение |
|-------------|------------|
| `main` | единственная рабочая линия (main-only), только PR |
| `bug-inbox` | вложения баг-репортов из приложения; 2026-12-10 пересобрана от `main` |
| `review/check` | рабочая ветка QA аксессуаров; впереди `main` на 4 коммита, последний не запушен |
| `refactor/sensor-parts` | вынос общих 3D-деталей датчиков в `iso_sensor_parts.gd`; не влита |
| `dev-ivan`, `exp-ivan` | ветки Ивана — не трогать |
| `qa-baseline-2026-10-22` | tag старта QA |

Бывшие `dev` и `qa/pass-1` удалены (2026-11-27, переход на main-only). Фичи и фиксы — свежие ветки от `main` → PR в `main`. Удалены как рудимент: `qa/add-helloworld`, `kimiSettings`, `docs/main-only-sync`.

## Сейчас

- QA аксессуаров: `ACC-throttle`, `ACC-throttle_fixed`, `ACC-reservoir`, `ACC-regulator` — **passed** (приняты владельцем).
- В работе: `ACC-check`, `ACC-throttle_check`, `ACC-throttle_check_fixed` — `in_progress`, ждут приёмки; `ACC-frl` — отчёт и стенд готовы, не закоммичены.
- Остальное в `docs/qa/STATUS.md` — `qa_not_done` (включая тепловизор/КЗ, моторы, ППЦ).
- Не закоммичено в рабочем дереве: правка БПО (`symbol_geom.gd`, `schematic_view.gd`, два JSON УГО) — ждёт визуальной приёмки; артефакты FRL (`docs/qa/reviews/frl.md`, `test/review_frl.mechsim.json`, строка `ACC-frl` в `STATUS.md`).
- Открыты по редуктору: находка 9 (2D-сброс влево по ГОСТ, 3D-сброс вниз из бобышки) и находка 15 (остаток 0,120 бар при нулевой уставке).
- **B4 термопара** — следующий этап плана, не начат.
- Правило wipe: `.cursor/rules/no-full-file-wipe.mdc`.
- **Issue #3** (дверца↔датчик / КК / НШВИ): **CLOSED** — фикс `d285ecd` на всех ветках. Демо: `res://test/bug3_door_wire.mechsim.json`.
- Правило: фикс бага → сразу close Issue (`.cursor/rules/bug-fix-close-issue.mdc`).

## Следующий шаг

1. Визуальная приёмка правки БПО (якорь подписи + единый шрифт 13) → коммит.  
2. Решение владельца по FRL: отчёт, стенд, строка реестра, открытые вопросы.
3. Приёмка `ACC-check` и `ACC-throttle_check`.
4. `B4 термопара` — отдельной веткой от `main`, только по запросу владельца.

## Не трогать без запроса

- Электро-автотрасса, WIP-эталон кабинета; ядра целиком (`no-full-file-wipe.mdc`); смешивать QA-фиксы и B4 в одном PR; чужие ветки.
