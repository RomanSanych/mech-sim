#!/usr/bin/env python3
"""Проверка парсинга GDScript через Godot в режиме `--check-only`.

Использование:
    python tools/gd_parse_check.py                    # изменённые и новые .gd (git)
    python tools/gd_parse_check.py FILE_OR_DIR ...    # явные пути (файлы или каталоги)
    python tools/gd_parse_check.py --all              # все .gd проекта

Параметры:
    --jobs N       параллельные запуски Godot (по умолчанию 4)
    --godot PATH   путь к исполняемому файлу Godot
    --quiet        печатать только файлы с ошибками

Путь к Godot: `--godot`, затем переменная окружения `GODOT_BIN`, затем `godot`
в `PATH`. На Windows для захвата вывода предпочтительнее вариант `*_console.exe` —
если рядом с найденным `.exe` лежит такой файл, берётся он.

Код возврата: 0 — все файлы разобраны, 1 — есть ошибки парсинга,
2 — проверку запустить не удалось (нет Godot, пути вне проекта, нет файлов).
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import NoReturn

# Каталоги, которые не проверяются: кэш импорта и архивные снимки кода из refs/.
SKIP_DIRS = {".godot", "refs", ".git"}

# Строки вывода Godot, которые считаются описанием ошибки.
ERROR_MARKERS = ("SCRIPT ERROR", "Parse Error", "ERROR:", "at: ")

# Сколько строк вывода печатать на один файл с ошибкой.
MAX_LINES_PER_FILE = 12

PER_FILE_TIMEOUT = 90


def die(message: str) -> NoReturn:
    """Ошибка окружения: сообщение в stderr и код возврата 2."""
    print(message, file=sys.stderr)
    raise SystemExit(2)


def find_project_root(start: Path) -> Path:
    """Каталог с `project.godot` — сам `start` или ближайший родитель."""
    start = start.resolve()
    for candidate in (start, *start.parents):
        if (candidate / "project.godot").is_file():
            return candidate
    die("Не найден project.godot: запускай из каталога проекта")


def resolve_godot(explicit: str | None) -> str:
    """Путь к исполняемому файлу Godot или понятная ошибка."""
    raw = explicit or os.environ.get("GODOT_BIN") or shutil.which("godot") or shutil.which("godot4")
    if not raw:
        die(
            "Godot не найден: укажи --godot PATH, переменную GODOT_BIN "
            "или положи godot в PATH"
        )
    path = Path(raw).expanduser()
    if not path.is_file():
        die(f"Godot не найден по пути: {path}")
    if os.name == "nt" and path.suffix.lower() == ".exe" and "_console" not in path.stem:
        console = path.with_name(path.stem + "_console.exe")
        if console.is_file():
            return str(console)
    return str(path)


def git_changed_gd(root: Path) -> list[Path]:
    """Изменённые и новые .gd относительно HEAD плюс неотслеживаемые."""
    try:
        out = subprocess.run(
            ["git", "-C", str(root), "status", "--porcelain", "-z"],
            capture_output=True,
            check=True,
        ).stdout.decode("utf-8", "replace")
    except (OSError, subprocess.CalledProcessError):
        return []
    found: list[Path] = []
    for entry in out.split("\0"):
        if not entry:
            continue
        name = entry[3:] if len(entry) > 3 else ""
        if " -> " in name:  # переименование: берём новое имя
            name = name.split(" -> ", 1)[1]
        if name.endswith(".gd"):
            candidate = root / name
            if candidate.is_file():
                found.append(candidate)
    return found


def iter_gd(path: Path) -> list[Path]:
    """Все .gd под путём (файл отдаётся как есть, каталог обходится рекурсивно)."""
    if path.is_file():
        return [path] if path.suffix == ".gd" else []
    if not path.is_dir():
        return []
    result = []
    for dirpath, dirnames, filenames in os.walk(path):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for filename in filenames:
            if filename.endswith(".gd"):
                result.append(Path(dirpath) / filename)
    return result


def collect_targets(root: Path, paths: list[str], use_all: bool) -> list[Path]:
    if paths:
        targets: list[Path] = []
        for raw in paths:
            candidate = Path(raw) if Path(raw).is_absolute() else root / raw
            if not candidate.exists():
                die(f"Путь не найден: {raw}")
            targets.extend(iter_gd(candidate))
    elif use_all:
        targets = iter_gd(root)
    else:
        targets = git_changed_gd(root)
    seen: set[Path] = set()
    unique = []
    for target in targets:
        resolved = target.resolve()
        if resolved not in seen:
            seen.add(resolved)
            unique.append(resolved)
    return sorted(unique)


def check_one(godot: str, root: Path, file: Path) -> tuple[Path, list[str]]:
    """Проверить один файл. Возвращает список строк с ошибками (пустой — чисто)."""
    try:
        rel = file.relative_to(root)
    except ValueError:
        return file, [f"файл вне проекта {root}"]
    res_path = "res://" + rel.as_posix()
    try:
        proc = subprocess.run(
            [godot, "--headless", "--path", str(root), "--check-only", "--script", res_path],
            capture_output=True,
            timeout=PER_FILE_TIMEOUT,
        )
    except subprocess.TimeoutExpired:
        return file, [f"таймаут {PER_FILE_TIMEOUT} с"]
    except OSError as exc:
        return file, [f"не удалось запустить Godot: {exc}"]

    text = (proc.stdout + proc.stderr).decode("utf-8", "replace")
    lines = [line.rstrip() for line in text.splitlines() if line.strip()]
    errors = [line for line in lines if any(marker in line for marker in ERROR_MARKERS)]
    if not errors and proc.returncode != 0:
        errors = lines[-MAX_LINES_PER_FILE:] or [f"Godot завершился с кодом {proc.returncode}"]
    if proc.returncode != 0 and not errors:
        errors = [f"Godot завершился с кодом {proc.returncode}"]

    deduped: list[str] = []
    for line in errors:
        if line not in deduped:
            deduped.append(line)
    return file, deduped[:MAX_LINES_PER_FILE]


def main() -> int:
    parser = argparse.ArgumentParser(description="Проверка парсинга GDScript через Godot --check-only")
    parser.add_argument("paths", nargs="*", help="файлы или каталоги с .gd (по умолчанию — изменённые в git)")
    parser.add_argument("--all", action="store_true", help="проверить все .gd проекта")
    parser.add_argument("--jobs", type=int, default=4, help="параллельные запуски Godot (по умолчанию 4)")
    parser.add_argument("--godot", help="путь к исполняемому файлу Godot")
    parser.add_argument("--quiet", action="store_true", help="печатать только файлы с ошибками")
    args = parser.parse_args()

    root = find_project_root(Path.cwd())
    godot = resolve_godot(args.godot)
    targets = collect_targets(root, args.paths, args.all)
    if not targets:
        print("Нет файлов .gd для проверки")
        return 0 if not args.paths and not args.all else 2

    jobs = max(1, args.jobs)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        results = list(pool.map(lambda f: check_one(godot, root, f), targets))

    failed = [(file, errors) for file, errors in results if errors]
    for file, errors in results:
        rel = file.relative_to(root).as_posix() if file.is_relative_to(root) else str(file)
        if errors:
            print(f"FAIL {rel}")
            for line in errors:
                print(f"  {line}")
        elif not args.quiet:
            print(f"OK   {rel}")

    print(f"Проверено файлов: {len(results)}, с ошибками: {len(failed)}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
