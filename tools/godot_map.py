#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
godot_map.py — детерминированная карта структуры Godot 4 проекта.

Зачем: AI-агент читает компактную карту вместо полных файлов — это на 80–95%
меньше токенов. Карта строится парсером (не нейросетью), поэтому содержит
только факты из кода и не может "придумать" сигнатуру функции.

Использование:
    python godot_map.py scan [путь_к_проекту] [--out project_map.txt]
    python godot_map.py file <файл.gd | файл.tscn>

Опции scan:
    --out FILE          записать результат в файл (по умолчанию — stdout)
    --include-addons    не пропускать папку addons/
    --max-children N    сколько дочерних нод сцены показывать до свёртки (10)
    --max-depth N       максимальная глубина дерева сцены (6)

Ограничения: только GDScript (.gd), сцены (.tscn) и project.godot.
C# (.cs) и ресурсы (.tres) не разбираются. Многострочные сигнатуры
функций показываются сокращённо.
"""

import argparse
import os
import re
import sys
from pathlib import Path

SKIP_DIRS = {".godot", ".git", ".import", ".mono", ".idea", ".vscode",
             "export", "exports", "build", "builds", "__pycache__", "addons"}

# ---------------------------------------------------------------------------
# Утилиты
# ---------------------------------------------------------------------------

def trunc(text, limit=60):
    text = " ".join(str(text).split())
    return text if len(text) <= limit else text[: limit - 1] + "…"


def indent_of(line):
    """Уровень вложенности: таб = 1, четыре пробела = 1."""
    tabs, spaces = 0, 0
    for ch in line:
        if ch == "\t":
            tabs += 1
        elif ch == " ":
            spaces += 1
        else:
            break
    return tabs + spaces // 4


def read_lines(path):
    return path.read_text(encoding="utf-8", errors="replace").splitlines()


# ---------------------------------------------------------------------------
# Парсер GDScript
# ---------------------------------------------------------------------------

RE_CLASS_NAME = re.compile(r"^class_name\s+(\w+)")
RE_EXTENDS = re.compile(r"^extends\s+(.+?)\s*$")
RE_SIGNAL = re.compile(r"^signal\s+(\w+)\s*(\(.*\))?")
RE_CONST = re.compile(r"^const\s+(\w+)(?:\s*:\s*[\w\.\[\]]+)?\s*:?=\s*(.+)$")
RE_ENUM = re.compile(r"^enum\s+(\w+)?\s*\{(.*)$")
RE_INNER = re.compile(r"^class\s+(\w+)(?:\s+extends\s+(.+?))?\s*:\s*$")
RE_VAR = re.compile(
    r"^(?P<ann>(?:(?:@export\w*(?:\([^)]*\))?|@onready|@rpc(?:\([^)]*\))?)\s+)*)"
    r"(?P<static>static\s+)?var\s+(?P<name>\w+)"
    r"(?:\s*:\s*(?P<type>[^=]+?))?"
    r"(?:\s*:?=\s*(?P<default>.+))?\s*$"
)
RE_FUNC = re.compile(
    r"^(?P<static>static\s+)?func\s+(?P<name>\w+)\s*\((?P<args>.*)\)"
    r"\s*(?:->\s*(?P<ret>[^:]+?))?\s*:\s*(?:#.*)?$"
)
RE_FUNC_OPEN = re.compile(r"^(?:static\s+)?func\s+(\w+)\s*\(")


def parse_gd(path):
    """Возвращает список строк карты для .gd файла."""
    try:
        lines = read_lines(path)
    except OSError as exc:
        return [f"[ошибка чтения: {exc}]"]

    items = []          # [indent, текст]
    header = []
    pending_doc = []    # накопленные ## комментарии
    open_funcs = []     # (indent, индекс в items) — для подсчёта строк тела
    n = len(lines)

    i = 0
    while i < n:
        raw = lines[i]
        s = raw.strip()
        ind = indent_of(raw)

        # Закрыть функции, тело которых закончилось
        if s and not s.startswith("#"):
            while open_funcs and ind <= open_funcs[-1][0]:
                f_ind, f_idx, f_start = open_funcs.pop()
                body = i - f_start
                if body > 1:
                    items[f_idx][1] += f"  [{body} строк]"
        in_func_body = bool(open_funcs) and ind > open_funcs[-1][0] if open_funcs else False

        if not s:
            pending_doc = []
            i += 1
            continue
        if s.startswith("##"):
            if not in_func_body:
                pending_doc.append(s.lstrip("# "))
            i += 1
            continue
        if s.startswith("#"):
            i += 1
            continue

        # --- заголовок файла ---
        if ind == 0:
            m = RE_CLASS_NAME.match(s)
            if m:
                header.append(f"class_name {m.group(1)}")
                i += 1
                continue
            m = RE_EXTENDS.match(s)
            if m:
                header.append(f"extends {trunc(m.group(1), 60)}")
                i += 1
                continue
            if s == "@tool":
                header.append("@tool")
                i += 1
                continue
        else:
            # extends внутри вложенного class-блока
            m = RE_EXTENDS.match(s)
            if m and not open_funcs:
                items.append([ind, f"extends {trunc(m.group(1), 60)}"])
                i += 1
                continue

        # Внутри тела функции locals не показываем
        if in_func_body:
            pending_doc = []
            i += 1
            continue

        doc = f"  ## {trunc(pending_doc[0], 90)}" if pending_doc else ""
        pending_doc = []

        m = RE_SIGNAL.match(s)
        if m:
            sig = f"signal {m.group(1)}{m.group(2) or ''}"
            items.append([ind, trunc(sig, 90) + doc])
            i += 1
            continue

        m = RE_ENUM.match(s)
        if m:
            body = m.group(2)
            j = i
            while "}" not in body and j + 1 < n and j - i < 40:
                j += 1
                body += " " + lines[j].strip()
            values = body.split("}")[0].strip().strip(",")
            name = (m.group(1) + " ") if m.group(1) else ""
            items.append([ind, f"enum {name}{{{trunc(values, 70)}}}"])
            i = j + 1
            continue

        m = RE_INNER.match(s)
        if m:
            ext = f" extends {m.group(2)}" if m.group(2) else ""
            items.append([ind, f"class {m.group(1)}{ext}"])
            i += 1
            continue

        m = RE_FUNC.match(s)
        if m:
            prefix = "static " if m.group("static") else ""
            ret = f" -> {trunc(m.group('ret'), 30)}" if m.group("ret") else ""
            text = f"{prefix}func {m.group('name')}({trunc(m.group('args'), 70)}){ret}{doc}"
            items.append([ind, text])
            open_funcs.append((ind, len(items) - 1, i))
            i += 1
            continue

        m_open = RE_FUNC_OPEN.match(s)  # многострочная сигнатура
        if m_open:
            items.append([ind, f"func {m_open.group(1)}(…) [многострочная сигнатура]{doc}"])
            open_funcs.append((ind, len(items) - 1, i))
            i += 1
            continue

        m = RE_CONST.match(s)
        if m and ind == 0:
            items.append([ind, f"const {m.group(1)} = {trunc(m.group(2), 50)}"])
            i += 1
            continue

        m = RE_VAR.match(s)
        if m and not s.startswith("func"):
            ann = m.group("ann") or ""
            flags = []
            if "@export" in ann:
                flags.append("@export")
            if "@onready" in ann:
                flags.append("@onready")
            if m.group("static"):
                flags.append("static")
            text = (" ".join(flags) + " " if flags else "") + f"var {m.group('name')}"
            if m.group("type"):
                text += f": {trunc(m.group('type'), 40)}"
            if m.group("default"):
                text += f" = {trunc(m.group('default'), 40)}"
            items.append([ind, text + doc])
            i += 1
            continue

        i += 1

    while open_funcs:  # функции, открытые до конца файла
        f_ind, f_idx, f_start = open_funcs.pop()
        body = n - f_start
        if body > 1:
            items[f_idx][1] += f"  [{body} строк]"

    out = []
    if header:
        out.append(" · ".join(header))
    out.extend(("  " * ind) + text for ind, text in items)
    return out


# ---------------------------------------------------------------------------
# Парсер сцен .tscn
# ---------------------------------------------------------------------------

RE_ATTR = re.compile(r'(\w+)\s*=\s*"([^"]*)"')
RE_EXTRES_REF = re.compile(r'ExtResource\("([^"]+)"\)')


def parse_tscn(path, max_children=10, max_depth=6):
    """Возвращает список строк карты для .tscn файла."""
    try:
        lines = read_lines(path)
    except OSError as exc:
        return [f"[ошибка чтения: {exc}]"]

    ext = {}      # id -> path
    nodes = []    # {name, type, parent, inst, script, children, full}
    conns = []    # {signal, from, to, method}
    cur = None
    n_resources = 0

    for raw in lines:
        s = raw.strip()
        if s.startswith("[ext_resource"):
            attrs = dict(RE_ATTR.findall(s))
            ext[attrs.get("id", "")] = attrs.get("path", "?")
            n_resources += 1
        elif s.startswith("[sub_resource"):
            n_resources += 1
            cur = None
        elif s.startswith("[node"):
            attrs = dict(RE_ATTR.findall(s))
            mi = RE_EXTRES_REF.search(s)
            inst_id = mi.group(1) if mi else None
            cur = {
                "name": attrs.get("name", "?"),
                "type": attrs.get("type"),
                "parent": attrs.get("parent"),
                "inst": ext.get(inst_id, inst_id) if inst_id else None,
                "script": None,
                "children": [],
                "full": None,
            }
            nodes.append(cur)
        elif s.startswith("[connection"):
            conns.append(dict(RE_ATTR.findall(s)))
            cur = None
        elif s.startswith("["):
            cur = None
        elif cur is not None and s.startswith("script") and "=" in s:
            m = RE_EXTRES_REF.search(s)
            if m:
                cur["script"] = ext.get(m.group(1), m.group(1))

    if not nodes:
        return ["[сцена без нод или не удалось разобрать]"]

    # Полные пути и дерево
    for node in nodes:
        if node["parent"] is None:
            node["full"] = "."
        else:
            base = "" if node["parent"] == "." else node["parent"]
            node["full"] = (base + "/" + node["name"]).lstrip("/")
    by_full = {node["full"]: node for node in nodes}
    roots = []
    for node in nodes:
        if node["parent"] is None:
            roots.append(node)
        else:
            parent = by_full.get(node["parent"])
            (parent["children"] if parent else roots).append(node)

    def label(node):
        text = node["name"]
        if node["type"]:
            text += f" ({node['type']})"
        if node["inst"]:
            text += f" [→ {node['inst']}]"
        if node["script"]:
            text += f" · {node['script'].split('/')[-1]}"
        return text

    out = []

    def render(node, prefix, depth):
        out.append(prefix + label(node))
        if depth >= max_depth and node["children"]:
            out.append(prefix + "  …")
            return
        kids = node["children"]
        shown = kids if len(kids) <= max_children else kids[:max_children]
        for child in shown:
            render(child, prefix + "  ", depth + 1)
        if len(kids) > max_children:
            out.append(prefix + f"  … (+{len(kids) - max_children} нод)")

    for root in roots:
        render(root, "", 0)

    if conns:
        out.append("подключения сигналов:")
        root_name = roots[0]["name"] if roots else "?"
        for c in conns:
            src = c.get("from", "?")
            src = root_name if src == "." else src.split("/")[-1]
            dst = c.get("to", "?")
            dst = root_name if dst == "." else dst.split("/")[-1]
            out.append(f"  {src}.{c.get('signal', '?')} -> {dst}.{c.get('method', '?')}")

    header = f"[нод: {len(nodes)} · ресурсов: {n_resources} · связей: {len(conns)}]"
    return [header] + out


# ---------------------------------------------------------------------------
# project.godot
# ---------------------------------------------------------------------------

def parse_project_file(path):
    name, autoloads = None, []
    try:
        lines = read_lines(path)
    except OSError:
        return name, autoloads
    section = ""
    for raw in lines:
        s = raw.strip()
        m = re.match(r"\[(.+?)\]", s)
        if m:
            section = m.group(1)
            continue
        if section == "application":
            m = re.match(r'config/name\s*=\s*"([^"]*)"', s)
            if m:
                name = m.group(1)
        elif section == "autoload":
            m = re.match(r'(\w+)\s*=\s*"\*?([^"]+)"', s)
            if m:
                autoloads.append(f"{m.group(1)} → {m.group(2)}")
    return name, autoloads


# ---------------------------------------------------------------------------
# Команды
# ---------------------------------------------------------------------------

def rel_posix(path, root):
    try:
        return path.relative_to(root).as_posix()
    except ValueError:
        return path.as_posix()


def map_one_file(path, root, args):
    suffix = path.suffix.lower()
    try:
        n_lines = sum(1 for _ in path.open("r", encoding="utf-8", errors="replace"))
    except OSError:
        n_lines = "?"
    title = f"── {rel_posix(path, root)} — {n_lines} строк ──"
    if suffix == ".gd":
        body = parse_gd(path)
    elif suffix == ".tscn":
        body = parse_tscn(path, args.max_children, args.max_depth)
    else:
        body = ["[формат не поддерживается: только .gd и .tscn]"]
    return [title] + body


def cmd_file(args):
    path = Path(args.path).resolve()
    if not path.is_file():
        print(f"Файл не найден: {path}", file=sys.stderr)
        return 1
    root = path.parent
    print("\n".join(map_one_file(path, root, args)))
    return 0


def cmd_scan(args):
    root = Path(args.path).resolve()
    if not root.is_dir():
        print(f"Папка не найдена: {root}", file=sys.stderr)
        return 1

    skip = SKIP_DIRS - {"addons"} if args.include_addons else SKIP_DIRS
    if getattr(args, "exclude", None):
        skip = skip | {d.strip() for d in args.exclude.split(",") if d.strip()}
    gd_files, tscn_files = [], []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames
                             if d not in skip and not d.startswith("."))
        for fn in sorted(filenames):
            p = Path(dirpath) / fn
            if fn.endswith(".gd"):
                gd_files.append(p)
            elif fn.endswith(".tscn"):
                tscn_files.append(p)

    proj_name, autoloads = parse_project_file(root / "project.godot")

    out = []
    out.append(f"# КАРТА ПРОЕКТА: {proj_name or root.name}")
    out.append(f"# Сгенерировано godot_map.py — только факты из кода, без интерпретаций.")
    if autoloads:
        out.append("autoload:")
        out.extend(f"  {a}" for a in autoloads)
    out.append(f"скриптов: {len(gd_files)} · сцен: {len(tscn_files)}")
    out.append("")
    out.append("## Скрипты (.gd)")
    for p in gd_files:
        out.append("")
        out.extend(map_one_file(p, root, args))
    if tscn_files:
        out.append("")
        out.append("## Сцены (.tscn)")
        for p in tscn_files:
            out.append("")
            out.extend(map_one_file(p, root, args))

    text = "\n".join(out) + "\n"
    if args.out:
        Path(args.out).write_text(text, encoding="utf-8")
        print(f"Карта записана: {args.out} "
              f"({len(text)} символов ≈ {len(text) // 4} токенов)")
    else:
        print(text)
    return 0


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")

    parser = argparse.ArgumentParser(
        description="Карта структуры Godot 4 проекта для AI-агентов")
    sub = parser.add_subparsers(dest="cmd", required=True)

    def add_common(p):
        p.add_argument("--max-children", type=int, default=10)
        p.add_argument("--max-depth", type=int, default=6)

    p_file = sub.add_parser("file", help="карта одного файла .gd/.tscn")
    p_file.add_argument("path")
    add_common(p_file)

    p_scan = sub.add_parser("scan", help="карта всего проекта")
    p_scan.add_argument("path", nargs="?", default=".")
    p_scan.add_argument("--out", help="записать карту в файл")
    p_scan.add_argument("--include-addons", action="store_true")
    p_scan.add_argument("--exclude",
                        help="доп. имена папок через запятую (как SKIP_DIRS)")
    add_common(p_scan)

    args = parser.parse_args()
    return cmd_file(args) if args.cmd == "file" else cmd_scan(args)


if __name__ == "__main__":
    sys.exit(main())
