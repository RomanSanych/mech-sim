# CURRENT — точка продолжения

**Обновлено:** 2026-12-11
**Этап:** QA пневмоаксессуаров по элементам · B4 термопара — следующий этап плана, не начат
**Активный handoff:** `docs/agent-handoff/sensors.md` · QA-разборы: `docs/qa/reviews/`
**Пауза:** электро-автотрасса — `docs/agent-handoff/electro-autoroute.md`

## Ветки

| Ветка / tag | Назначение |
|-------------|------------|
| `main` | единственная рабочая линия, только PR |
| `bug-inbox` | вложения баг-репортов из приложения; 2026-12-10 пересобрана от `main` |
| `review/check` | рабочая ветка QA аксессуаров; впереди `main` на 6 коммитов, из них 3 не запушены |
| `refactor/sensor-parts` | вынос общих 3D-деталей датчиков в `iso_sensor_parts.gd`; не влита |
| `dev-ivan`, `exp-ivan` | ветки Ивана — не трогать |
| `qa-baseline-2026-10-22` | tag старта QA |

## Сейчас

- **passed:** `ACC-throttle`, `ACC-throttle_fixed`, `ACC-reservoir`, `ACC-regulator` — приняты владельцем.
- **in_progress:** `ACC-check` — ждёт приёмки; `ACC-throttle_check` и `ACC-throttle_check_fixed` — БПО принята владельцем 2026-12-10; `ACC-frl` — стенд и отчёт готовы, ждёт визуальной приёмки, коммит отложен владельцем. Хроника правок: `docs/qa/reviews/frl-chronicle.md`. `ACC-shuttle` — аудит, стенд и правки 2026-12-11, ждёт визуальной приёмки и решений владельца: `docs/qa/reviews/shuttle.md`. 3D: передняя грань развёрнута к +Z (манометр спереди, кронштейн сзади), в `main_shell.gd` добавлена ветка камеры для `frl`; демо открыто на `res://test/review_frl.mechsim.json`; 2026-12-10 корпуса переделаны по замечаниям владельца: единый меш модулей вместо `_block`, три модуля одного профиля и высоты на общем основании, клапан отдельным модулем с красным рычагом; `gd_parse_check.py` — 1 файл без ошибок (877 строк при ориентире 500, вынос не сделан); числа и рендеры `docs/qa/refs/frl_v3_*.png`; 3D не принято владельцем 2026-12-10 (в референс не попал, внутреннее устройство непонятно, каналов воздуха нет) — третья неудачная итерация; ТЗ на пересборку по референсу Festo MSB4-FRC: `docs/qa/reviews/frl-3d-spec.md`, согласовано владельцем 2026-12-10. Шаг 1 (экстерьер) сделан и ждёт приёмки: `scripts/view3d/iso_frl_parts.gd` (новый) + `iso_frl.gd` (сборка, 185 строк), кадры `docs/qa/refs/frl_v4_*.png` и снимок окна `frl_v4_app_window.png`, камера ревью в `main_shell.gd` перенастроена. 2026-12-10 по замечанию владельца («очень грубо выглядит») криволинейные детали переделаны в коде, без Blender: колбы, кожух, купол лубрикатора, манометр, рычаг клапана, кронштейн — тела вращения и призмы в `iso_frl_parts.gd`; кадры `docs/qa/refs/frl_v5_*.png`, снимок окна `frl_v6_app_window.png`. Шаг 1 принят владельцем 2026-12-10. Шаг 2 (тракт воздуха и внутренние узлы) принят владельцем 2026-12-10, масштаб при Ø8 проверен: `build_air_path` в `iso_frl_parts.gd`, роль `duct` в `iso_cylinder.gd` (каналы скрыты вне рентгена), подписи узлов не делаются по решению владельца; кадры `docs/qa/refs/frl_v6_xray_*.png`, `frl_v6_normal_appview.png`. 2026-12-10 по запросу владельца — параметризация состава БПВ: три галочки в окне свойств, УГО с манометром, 3D по составу со сжатием блока (`circuit.gd`, `accessory_library.gd`, `schematic_view.gd`, `symbol_geom.gd`, `iso_frl.gd`, `iso_frl_parts.gd`, `workshop_view.gd`); демо `res://test/review_frl_composition.mechsim.json`, кадры `docs/qa/refs/frl_v7_*.png`; ждёт приёмки. 2026-12-10 по решениям владельца УГО БПВ переделано: модули в естественных размерах ISO, отсечной — символ 2/2 отдельного крана вдоль потока, tips полного состава ±100, рамка с клапаном 174,8 px по высоте (`data/symbols/frl_ugo.json`, `symbol_geom.gd`, `schematic_motion_part.gd`, `schematic_anim_layer.gd`); стенды `review_frl*.mechsim.json` переложены (ряды через 220 px); демо `demo_pneumo_all.mechsim.json` переложена 2026-12-10 по ответу владельца, доработана по его замечаниям о трассах и разведена по замечанию о пересечениях УГО (`tools/build_demo_pneumo_all.gd` + сцена, галереи 4 × 4 и 4 × 3, пересечений УГО 0, кадры `docs/qa/refs/frl_v8_demo_grid_*.png`); 2026-12-11 владелец подтвердил раскладку 4 × 4 и 4 × 3 (зум 0,47).
- **Открытые находки по редуктору:** 9 (2D-сброс влево по ГОСТ, 3D-сброс вниз из бобышки) и 15 (остаток 0,120 бар при нулевой уставке).
- **Не закоммичено:** артефакты FRL — `docs/qa/reviews/frl.md`, `test/review_frl.mechsim.json`, `test/review_frl_composition.mechsim.json`, `data/symbols/frl_ugo.json`, `tools/build_demo_pneumo_all.gd`, `test/demo_pneumo_all.mechsim.json`, `scripts/view3d/iso_frl.gd`, `scripts/view3d/iso_frl_parts.gd`, `scripts/ui/schematic_motion_part.gd`, `scripts/ui/schematic_anim_layer.gd`, строка `ACC-frl` в `STATUS.md`, референсы в `docs/qa/refs/`; артефакты shuttle — `docs/qa/reviews/shuttle.md`, `test/review_shuttle.mechsim.json`, правки в `scripts/domain/circuit.gd` и `scripts/view3d/iso_shuttle.gd`, строка `ACC-shuttle` в `STATUS.md`.
- **Issue #3** (дверца ↔ датчик / КК / НШВИ): закрыт, фикс `d285ecd`. Демо: `res://test/bug3_door_wire.mechsim.json`.
- Остальное — `qa_not_done` в `docs/qa/STATUS.md`.

## Следующий шаг

1. `ACC-shuttle` (клапан «ИЛИ») — аудит, стенд `test/review_shuttle.mechsim.json`, отчёт `docs/qa/reviews/shuttle.md` и точечные правки сделаны 2026-12-11; строка `ACC-shuttle` в `docs/qa/STATUS.md` → `in_progress`. Не сделано: визуальная приёмка (УГО, 3D, свойства) — в чате не было MCP-инструментов Godot. Ждут решения владельца: нумерация портов по Festo, абсолютная калибровка площади, показ тега, перекрёстный поток 1↔2, шар в УГО на V-седле, сломанный `tools/build_demo_shuttle_or.py`. Коммит — после «принято».
2. FRL, 3D: шаг 1 (экстерьер, §§ 2–4) и шаг 2 (тракт воздуха и внутренние узлы, § 5) приняты владельцем 2026-12-10 — закрыто.
3. FRL: параметризация состава (галочки в окне свойств, УГО с манометром, 3D по составу) — сделана 2026-12-10, ждёт приёмки владельцем; демо `res://test/review_frl_composition.mechsim.json`. УГО переделано по решениям владельца 2026-12-10 (естественные размеры ISO, отсечной 2/2), ждёт приёмки; демо-сцена `test/demo_pneumo_all.mechsim.json` переложена, доработана по замечаниям о трассах и разведена по пересечениям УГО 2026-12-10 (галереи 4 × 4 и 4 × 3, раскладка подтверждена владельцем 2026-12-11).
4. FRL: правки по решениям владельца (каталог Festo MS-FRC, физика фильтра, предел уставки 12 бар), затем коммит артефактов.
5. Приёмка `ACC-check` и `ACC-throttle_check`.
6. `B4 термопара` — отдельной веткой от `main`, только по запросу владельца.

## Не трогать без запроса

Электро-автотрасса, WIP-эталон кабинета, ядра целиком (см. `AGENTS.md`), смешивание QA-фиксов и B4 в одном PR, чужие ветки.
