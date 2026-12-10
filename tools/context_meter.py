#!/usr/bin/env python3
"""context_meter.py — измеритель расхода токенов (MCode v2 + legacy Kimi Code).

Журналы usage:
  * MCode v2 (текущий рантайм): ~/.minimax/v2/sessions/**/messages.jsonl
      usage: {input, cacheRead, cacheWrite, output, totalTokens}
  * legacy Kimi Code: ~/.kimi-code/sessions/**/agents/*/wire.jsonl
      usage: {inputOther, inputCacheRead, inputCacheCreation, output}

Показывает по каждой сессии: число LLM-вызовов, текущий контекст, средний
контекст, суммарный output. Главная метрика расхода — ВЫЗОВЫ x КОНТЕКСТ:
контекст без счётчика вызовов показывает только половину картины.

Пороги (на блок/сессию):
  контекст: OK <200k | WARN 200-285k | CRIT >=285k (окно 400K; авто-компактизация MCode на 285K)
  вызовы:    OK <120  | WARN 120-200   | CRIT >=200

Использование:
  python tools/context_meter.py --session <id>   # текущая сессия (id из agent-context) + сессии за 6 ч
  python tools/context_meter.py            # без --session: «текущей» считается самая свежая по mtime
  python tools/context_meter.py --all      # все сессии в сторе
  python tools/context_meter.py <файл>     # конкретный журнал

Каталог сессии = <время>-session_<base64(session_id)>, поэтому --session находит сессию
однозначно. Без него при нескольких сессиях (параллельный чат, субагенты) «текущей»
может оказаться чужая.
"""
import base64
import glob
import json
import os
import sys
import time

MCODE = os.path.expanduser("~/.minimax/v2/sessions")
LEGACY = os.path.expanduser("~/.kimi-code/sessions")
CTX_WARN, CTX_CRIT = 200_000, 285_000
CALL_WARN, CALL_CRIT = 120, 200
WINDOW_H = 6


def _walk(o):
    """Все usage-объекты в записи, включая вложенные JSON-строки."""
    if isinstance(o, dict):
        u = o.get("usage")
        if isinstance(u, dict) and ("output" in u or "totalTokens" in u):
            yield u
        for v in o.values():
            yield from _walk(v)
        for v in o.values():
            if isinstance(v, str) and '"usage"' in v and v[:1] in "{[":
                try:
                    yield from _walk(json.loads(v))
                except Exception:
                    pass
    elif isinstance(o, list):
        for v in o:
            yield from _walk(v)


def _ctx(u):
    if "inputOther" in u or "inputCacheRead" in u:
        return ((u.get("inputOther", 0) or 0)
                + (u.get("inputCacheRead", 0) or 0)
                + (u.get("inputCacheCreation", 0) or 0))
    return ((u.get("input", 0) or 0)
            + (u.get("cacheRead", 0) or 0)
            + (u.get("cacheWrite", 0) or 0))


def read_log(path):
    calls, ctxs, out = 0, [], 0
    try:
        f = open(path, encoding="utf-8", errors="ignore")
    except OSError:
        return calls, ctxs, out
    with f:
        for line in f:
            if '"usage"' not in line:
                continue
            try:
                d = json.loads(line)
            except Exception:
                continue
            for u in _walk(d):
                calls += 1
                ctxs.append(_ctx(u))
                out += (u.get("output", 0) or 0)
    return calls, ctxs, out


def _row(path, sid, kind, mtime):
    calls, ctxs, out = read_log(path)
    if not calls:
        return None
    return {
        "id": sid, "path": path, "kind": kind, "calls": calls,
        "ctx_last": ctxs[-1], "ctx_avg": sum(ctxs) // len(ctxs),
        "ctx_max": max(ctxs), "out": out, "mtime": mtime,
    }


def collect_mcode():
    rows = []
    for p in glob.glob(os.path.join(MCODE, "**", "messages.jsonl"), recursive=True):
        r = _row(p, os.path.basename(os.path.dirname(p)), "mcode", os.path.getmtime(p))
        if r:
            rows.append(r)
    return rows


def collect_legacy():
    rows = []
    pat = os.path.join(LEGACY, "**", "agents", "*", "wire.jsonl")
    for p in glob.glob(pat, recursive=True):
        agent = os.path.basename(os.path.dirname(p))
        sess = os.path.basename(os.path.dirname(os.path.dirname(os.path.dirname(p))))
        r = _row(p, "%s/%s" % (sess, agent), "legacy", os.path.getmtime(p))
        if r:
            rows.append(r)
    return rows


def print_rows(title, rows, current_id=None):
    if not rows:
        return 0, 0
    print("=== %s ===" % title)
    print("%-46s %7s %9s %9s %9s %9s" % ("сессия", "вызовы", "ctx_now", "ctx_avg", "ctx_max", "output"))
    total_calls = total_out = 0
    for r in sorted(rows, key=lambda x: -x["mtime"]):
        tag = " [ТЕКУЩАЯ]" if r["id"] == current_id else ""
        print("%-46s %7d %9d %9d %9d %9d%s" % (
            r["id"][:46], r["calls"], r["ctx_last"], r["ctx_avg"], r["ctx_max"], r["out"], tag))
        total_calls += r["calls"]
        total_out += r["out"]
    print("%-46s %7d %9s %9s %9s %9d" % ("ИТОГО", total_calls, "", "", "", total_out))
    print()
    return total_calls, total_out


def verdict(ctx, calls):
    if ctx >= CTX_CRIT or calls >= CALL_CRIT:
        print("CRIT: ctx ~%dk токенов, вызовов %d." % (ctx // 1000, calls))
        print("Действие: обновить docs/agent-handoff/CURRENT.md, выдать промт преемнику")
        print("и ЗАВЕРШИТЬ чат.")
        return 2
    if ctx >= CTX_WARN or calls >= CALL_WARN:
        print("WARN: ctx ~%dk токенов, вызовов %d." % (ctx // 1000, calls))
        print("Действие: предупредить пользователя и обновить docs/agent-handoff/CURRENT.md свежими решениями.")
        return 1
    print("OK: ctx ~%dk токенов, вызовов %d (бюджет блока: <%d вызовов)." % (
        ctx // 1000, calls, CALL_WARN))
    return 0


def main():
    argv = sys.argv[1:]
    if argv and not argv[0].startswith("-"):
        calls, ctxs, out = read_log(argv[0])
        print("%s: вызовов %d, ctx_last %d, output %d" % (argv[0], calls, ctxs[-1] if ctxs else 0, out))
        return 0

    all_mode = "--all" in argv
    session_arg = None
    for i, a in enumerate(argv):
        if a == "--session" and i + 1 < len(argv):
            session_arg = argv[i + 1]
        elif a.startswith("--session="):
            session_arg = a.split("=", 1)[1]
    cutoff = time.time() - WINDOW_H * 3600

    mcode = collect_mcode()
    wanted = None
    if session_arg:
        enc = base64.b64encode(session_arg.encode()).decode().rstrip("=")
        for r in mcode:
            if r["id"].endswith(enc):
                wanted = r
                break
        if wanted is None:
            print("ВНИМАНИЕ: сессия %s не найдена в сторе." % session_arg)
    if not all_mode:
        mcode = [r for r in mcode if r["mtime"] >= cutoff or r is wanted]
    mcode.sort(key=lambda r: -r["mtime"])
    if wanted is not None:
        current = wanted["id"]
    elif mcode:
        current = mcode[0]["id"]
        print("ПРИМЕЧАНИЕ: --session не передан — «текущей» считается самая свежая по mtime;")
        print("            при нескольких сессиях передавай --session <id> (id из agent-context).")
    else:
        current = None

    print_rows("MCode v2 (текущий рантайм)", mcode, current)

    legacy = collect_legacy()
    if not all_mode:
        legacy = [r for r in legacy if r["mtime"] >= cutoff]
    legacy_main = [r for r in legacy if r["id"].endswith("/main")]
    if legacy_main:
        legacy_main.sort(key=lambda r: -r["mtime"])
        current = current or legacy_main[0]["id"]
    print_rows("legacy Kimi Code", legacy, current)

    if current is None:
        print("Журналы usage не найдены (проверь ~/.minimax/v2/sessions).")
        return 0

    row = None
    for r in mcode + legacy:
        if r["id"] == current:
            row = r
            break
    if row is None:
        print("Журнал текущей сессии не найден.")
        return 0
    return verdict(row["ctx_last"], row["calls"])


if __name__ == "__main__":
    sys.exit(main())
