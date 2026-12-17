#!/usr/bin/env python3
"""Read a Claude Code `--output-format stream-json` log.

usage: stream.py result <log>               one-line JSON: {ok, turns, denials, text}
       stream.py audit <log>                every tool call, one per line (what it ran, what it edited)
       stream.py attempted <log> <text>     exit 0 if some tool call's input contains <text>
"""
import json, sys


def objs(path):
    for line in open(path, encoding="utf-8", errors="replace"):
        line = line.strip()
        if not line.startswith("{"):
            continue
        try:
            yield json.loads(line)
        except ValueError:
            continue


def walk(o):
    if isinstance(o, dict):
        yield o
        for v in o.values():
            for x in walk(v):
                yield x
    elif isinstance(o, list):
        for v in o:
            for x in walk(v):
                yield x


def tool_uses(path):
    for o in objs(path):
        if o.get("type") != "assistant":
            continue
        for d in walk(o):
            if d.get("type") == "tool_use" and "name" in d:
                yield d.get("name"), d.get("input") or {}


def main():
    a = sys.argv[1:]
    if len(a) >= 2 and a[0] == "result":
        res = None
        for o in objs(a[1]):
            if o.get("type") == "result":
                res = o
        if res is None:
            print(json.dumps({"ok": False, "turns": 0, "denials": 0, "text": "(no result message: the run was cut off or failed to start)"}, ensure_ascii=False))
            return 1
        text = res.get("result") or ""
        out = {"ok": not res.get("is_error", False) and res.get("subtype", "success") == "success", "turns": res.get("num_turns", 0),
               "denials": len(res.get("permission_denials") or []), "text": text[:3000], "subtype": res.get("subtype", "")}
        print(json.dumps(out, ensure_ascii=False))
        return 0 if out["ok"] else 1
    if len(a) >= 2 and a[0] == "audit":
        n = 0
        for name, inp in tool_uses(a[1]):
            n += 1
            if name == "Bash":
                d = "$ " + str(inp.get("command", "")).replace("\n", " ; ")[:300]
            elif "file_path" in inp:
                d = str(inp.get("file_path"))
            elif "path" in inp or "pattern" in inp:
                d = "%s %s" % (inp.get("pattern", ""), inp.get("path", ""))
            else:
                d = json.dumps(inp, ensure_ascii=False)[:200]
            print("%-12s %s" % (name, d))
        print("(%d tool calls)" % n)
        return 0
    if len(a) >= 3 and a[0] == "attempted":
        for name, inp in tool_uses(a[1]):
            if a[2] in json.dumps(inp, ensure_ascii=False):
                return 0
        return 1
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
