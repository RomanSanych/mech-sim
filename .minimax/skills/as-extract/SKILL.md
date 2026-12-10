---
name: as-extract
description: |
  Извлечение геометрии и таксономии условных графических обозначений (УГО) для MechSim
  из открытых SVG ISO 1219 и экспорта Automation Studio P7.0. Use this skill when задача
  касается рисования или правки УГО, символов цилиндров и клапанов, деталей конфигуратора,
  файлов data/symbols/*.json, out/taxonomy/*.json или скриптов tools/as_extract/scripts/.
  Триггеры: «поправь УГО», «добавь символ клапана», «импортируй SVG ISO 1219».
  Не загружай для правок 3D-геометрии, физики и интерфейса: там УГО не участвует.
---

# AS / ISO 1219 extract pipeline

## Inputs to collect

- Какой символ нужен: тип элемента и вариант (двусторонний цилиндр, клапан 5/2 и т. п.).
- Какой источник доступен: открытый SVG ISO 1219 или экспорт Automation Studio (DXF/EMF).

Если символ не назван однозначно — спроси пользователя, а не перебирай каталоги наугад.

## Procedure

1. Сверить стандарты: Famic документирует ISO 1219-1 (символы) и ISO 1219-2 (схемы). Подробности — `tools/as_extract/STANDARDS.md`.
2. Предпочтительный путь — открытые SVG ISO 1219 с Wikimedia Commons (CC-BY-SA):

   ```powershell
   cd tools/as_extract
   .\scripts\import_iso1219_svg.ps1 -SvgPath .\out\iso1219_svg\double_acting.svg
   ```

   Запечённый дефолт: `data/symbols/verin_default.json` → константы и раскладка в `symbol_geom.gd`.
3. Запасной путь — официальный экспорт AS: DXF/EMF через Export diagram или буфер обмена EMF (`capture_clipboard_emf.ps1`) → `import_dxf.ps1` / `import_emf.ps1` → `promote_import.ps1`.
4. Таксономия:

   ```powershell
   .\scripts\extract_taxonomy.ps1
   .\scripts\extract_picker_index.ps1
   ```
5. Проверить результат в Godot: `symbol_strokes.gd` загружает `res://data/symbols/verin_default.json`; параметрическая отрисовка использует раскладку ISO, а верхнеуровневый `strokes[]` нужен только для запекания AS DXF/EMF.

## Failure handling

- SVG не импортируется — перейти на DXF/EMF, а не рисовать символ вручную.
- `AS.Sec.Controller` и закрытые `BD/*.db` не расшифровывать: это закрытые форматы, задача не в том, чтобы их обходить.
- PNG/BAML/DLL из Automation Studio в репозиторий не копировать.

## Windows (win32) platform notes

Все скрипты — PowerShell, запускать из `tools/as_extract`.
