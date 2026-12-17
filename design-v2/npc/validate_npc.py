#!/usr/bin/env python3
"""validate_npc.py - structural and provenance checks for characters.json / robots.json.

    python3 -I validate_npc.py [--bible DIR] [--story DIR] [--ch0 FILE]
                               [--characters FILE] [--robots FILE]

Checks
  1. both files parse as JSON and carry the required fields
  2. ids are unique (within each file and across both)
  3. every `appears` / `mentioned_in` / `knows.from_chapter` is an integer 0..11
  4. every sample_lines entry and every robot line is found verbatim at its stated
     source (file + line, and JSON path for scripts)
  5. no invented dialogue: dialogue lists need a source on every entry, and any
     「quoted」 text anywhere else in the two files must occur in a source corpus
  6. robots: the four original types copy ch0.json robots.types exactly, the six
     new types have perception null with source "not specified", eye lights are
     only 青/琥珀/粉 (never red)
  7. every person / model row of the bible's 「人物与机器人」 section has an entry

Exit code 1 if anything fails. Standard library only; never writes any file.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
FAILS = []
CHECKS = 0


def fail(msg):
    FAILS.append(msg)


def check(cond, msg):
    global CHECKS
    CHECKS += 1
    if not cond:
        fail(msg)
    return cond


def parse_args(argv):
    o = {"bible": os.path.join(HERE, "..", "bible"), "story": os.path.join(HERE, "..", "story"),
         "ch0": "/mnt/user-data/uploads/chorus/godot/story/ch0.json",
         "characters": os.path.join(HERE, "characters.json"), "robots": os.path.join(HERE, "robots.json")}
    a = list(argv)
    while a:
        k = a.pop(0)
        if k.startswith("--") and k[2:] in o:
            o[k[2:]] = a.pop(0)
        else:
            print("unknown argument", k)
            sys.exit(2)
    return o


def resolve_file(opts, f):
    if f.startswith("bible/"):
        return os.path.join(opts["bible"], f[len("bible/"):])
    if f.startswith("story/"):
        return os.path.join(opts["story"], f[len("story/"):])
    if f.startswith("ch0/"):
        return opts["ch0"]
    return None


_cache = {}


def read_lines(path):
    if path not in _cache:
        with open(path, encoding="utf-8") as fh:
            _cache[path] = fh.read().split("\n")
    return _cache[path]


def read_json(path):
    key = ("json", path)
    if key not in _cache:
        with open(path, encoding="utf-8") as fh:
            _cache[key] = json.load(fh)
    return _cache[key]


def resolve_path(node, path):
    for m in re.finditer(r"\.([^.\[\]]+)|\[(\d+)\]", path):
        if m.group(1) is not None:
            node = node[m.group(1)]
        else:
            node = node[int(m.group(2))]
    return node


def strings_in(node):
    if isinstance(node, str):
        yield node
    elif isinstance(node, list):
        for x in node:
            yield from strings_in(x)
    elif isinstance(node, dict):
        for v in node.values():
            yield from strings_in(v)


def line_has(text, raw_line):
    return text in raw_line or json.dumps(text, ensure_ascii=False)[1:-1] in raw_line


def verify_line(opts, who, text, src):
    """text must be found verbatim at src."""
    if not check(isinstance(src, dict) and src.get("file"), f"{who}: line without source: {text[:20]}"):
        return
    p = resolve_file(opts, src["file"])
    if not check(p and os.path.exists(p), f"{who}: source file not found: {src.get('file')}"):
        return
    lines = read_lines(p)
    ln = src.get("line")
    if src["file"].endswith(".md"):
        if not check(isinstance(ln, int) and 1 <= ln <= len(lines), f"{who}: bad line {ln} in {src['file']}"):
            return
        check(text in lines[ln - 1], f"{who}: text not at {src['file']}:{ln}: {text[:30]}")
    else:
        path = src.get("path")
        if not check(path, f"{who}: json source needs a path: {text[:20]}"):
            return
        try:
            node = resolve_path(read_json(p), path)
        except Exception as e:  # noqa: BLE001
            fail(f"{who}: cannot resolve {src['file']} {path}: {e}")
            return
        ok = any(text in s for s in strings_in(node))
        check(ok, f"{who}: text not found at {src['file']} {path}: {text[:30]}")
        if isinstance(ln, int) and 1 <= ln <= len(lines):
            check(line_has(text, lines[ln - 1]) or any(line_has(s, lines[ln - 1]) and text in s
                                                       for s in strings_in(node)),
                  f"{who}: line {ln} of {src['file']} does not contain the text: {text[:30]}")


def main(argv):
    opts = parse_args(argv)
    # 1 parse
    docs = {}
    for k in ("characters", "robots"):
        try:
            docs[k] = json.load(open(opts[k], encoding="utf-8"))
        except Exception as e:  # noqa: BLE001
            print(f"FAIL: {opts[k]} does not parse: {e}")
            return 1
    chars = docs["characters"]["characters"]
    robots = docs["robots"]["robots"]

    req_c = ["id", "name", "kind", "age", "role_in_play", "arc", "look", "thermal", "appears", "knows",
             "wants", "will_not_say", "voice", "sample_lines", "open_questions", "source"]
    req_r = ["id", "name", "form", "eye_height_m", "thermal", "perception", "states", "weakness",
             "appears", "lines", "never", "source"]
    for c in chars:
        for f in req_c:
            check(f in c, f"character {c.get('id')}: missing field {f}")
        check(c.get("kind") in ("person", "model"), f"character {c.get('id')}: kind must be person/model")
        v = c.get("voice", {})
        check(isinstance(v, dict) and "description" in v and "rules" in v, f"character {c.get('id')}: voice needs description+rules")
        for grp in ("knows", "wants", "will_not_say"):
            for it in c.get(grp, []):
                check(it.get("source") in ("bible", "script", "guess"), f"character {c['id']}.{grp}: bad source {it.get('source')}")
    for r in robots:
        for f in req_r:
            check(f in r, f"robot {r.get('id')}: missing field {f}")

    # 2 ids
    ids = [c["id"] for c in chars]
    check(len(ids) == len(set(ids)), "duplicate character ids: " + str([i for i in set(ids) if ids.count(i) > 1]))
    rids = [r["id"] for r in robots]
    check(len(rids) == len(set(rids)), "duplicate robot ids")
    check(not (set(ids) & set(rids)), "ids shared between characters and robots: " + str(set(ids) & set(rids)))
    check(len(robots) == 10, f"expected 10 robot types, found {len(robots)}")

    # 3 chapters
    def chk_ch(who, lst):
        for x in lst:
            check(isinstance(x, int) and not isinstance(x, bool) and 0 <= x <= 11, f"{who}: chapter {x!r} outside 0..11")
    for c in chars:
        chk_ch(f"{c['id']}.appears", c["appears"])
        chk_ch(f"{c['id']}.mentioned_in", c.get("mentioned_in", []))
        chk_ch(f"{c['id']}.knows", [k["from_chapter"] for k in c["knows"]])
    for r in robots:
        chk_ch(f"{r['id']}.appears", r["appears"])

    # 4 lines at source
    n_lines = 0
    for c in chars:
        for s in c["sample_lines"]:
            n_lines += 1
            check(isinstance(s.get("text"), str) and s["text"].strip(), f"{c['id']}: empty sample line")
            verify_line(opts, c["id"], s.get("text", ""), s.get("source"))
    for r in robots:
        for st, items in r["lines"].items():
            for it in items:
                n_lines += 1
                verify_line(opts, r["id"] + "." + st, it.get("text", ""), it.get("source"))
    for it in docs["robots"].get("unassigned_lines", {}).get("lines", []):
        n_lines += 1
        verify_line(opts, "unassigned", it.get("text", ""), it.get("source"))

    # 5 invented dialogue: quoted text outside the dialogue lists must exist in a corpus
    corpus_parts = []
    for f in ("BIBLE_v2.md", "KEY_SCENES.md"):
        p = os.path.join(opts["bible"], f)
        if os.path.exists(p):
            corpus_parts.append(open(p, encoding="utf-8").read())
    for ch in range(1, 12):
        p = os.path.join(opts["story"], f"ch{ch}.json")
        if os.path.exists(p):
            corpus_parts.append("\n".join(strings_in(json.load(open(p, encoding="utf-8")))))
    if os.path.exists(opts["ch0"]):
        corpus_parts.append("\n".join(strings_in(json.load(open(opts["ch0"], encoding="utf-8")))))
    corpus = "\n".join(corpus_parts)
    check(len(corpus) > 1000, "source corpus is empty; check --bible/--story/--ch0")

    def scan(node, where, skip_keys):
        if isinstance(node, str):
            for q in re.findall(r"「([^」]+)」", node):
                check(q in corpus, f"{where}: quoted text not in any source (invented?): 「{q[:30]}」")
        elif isinstance(node, list):
            for i, x in enumerate(node):
                scan(x, f"{where}[{i}]", skip_keys)
        elif isinstance(node, dict):
            for k, v in node.items():
                if k in skip_keys:
                    continue
                scan(v, f"{where}.{k}", skip_keys)
    skip = {"sample_lines", "lines"}
    for c in chars:
        scan(c, c["id"], skip)
    for r in robots:
        scan(r, r["id"], skip)
    scan({k: v for k, v in docs["robots"].items() if k not in ("robots", "unassigned_lines")}, "robots.json", skip)
    for c in chars:
        for s in c["sample_lines"]:
            check("source" in s and s["source"], f"{c['id']}: sample line without source")

    # 6 robots
    ch0 = json.load(open(opts["ch0"], encoding="utf-8")) if os.path.exists(opts["ch0"]) else None
    orig = {"care": "社区关怀员", "dog": "安保四足", "delivery": "配送车", "cleaner": "清洁机器人"}
    eye_ok = {"青", "琥珀", "粉", None}
    for r in robots:
        for s in r["states"]:
            check(s.get("eye_light") in eye_ok, f"robot {r['id']} state {s.get('name')}: eye_light {s.get('eye_light')!r} not 青/琥珀/粉")
        check(not any("红" in str(s.get("eye_light") or "") for s in r["states"]), f"robot {r['id']}: red eye light")
        if r["id"] in orig:
            if ch0:
                t = ch0["robots"]["types"][r["id"]]
                p = r["perception"] or {}
                for k in ("speed", "engage_speed", "range", "fov", "detect", "eye", "r", "escort", "escort_time", "pause"):
                    check(p.get(k) == t[k], f"robot {r['id']}.perception.{k} = {p.get(k)!r}, ch0.json has {t[k]!r}")
                check(r["eye_height_m"] == t["eye"], f"robot {r['id']}: eye_height_m differs from ch0")
        else:
            check(r["perception"] is None, f"robot {r['id']}: perception must be null for new types")
            check(r.get("perception_source") == "not specified", f"robot {r['id']}: perception_source must be 'not specified'")
        for n in r["never"]:
            check(n.get("source"), f"robot {r['id']}: never rule without source")

    # 7 coverage of the bible section
    bp = os.path.join(opts["bible"], "BIBLE_v2.md")
    if os.path.exists(bp):
        bl = read_lines(bp)
        start = next(i for i, l in enumerate(bl) if l.strip() == "# 人物与机器人")
        sect = None
        names = []
        for i in range(start + 1, len(bl)):
            l = bl[i]
            if l.startswith("# "):
                break
            if l.startswith("## "):
                sect = l[3:].strip()
            if sect in ("陆家四口", "南埠的人", "体制里的人", "模型") and l.startswith("|") and not l.startswith("|---"):
                n = re.split(r"[，,]", [c.strip() for c in l.strip().strip("|").split("|")][0])[0]
                if n not in ("人物", "模型"):
                    names.append(n)
        have = {c["name"] for c in chars}
        for n in names:
            check(n in have, f"bible row {n} has no entry in characters.json")
        check(len(names) == 25, f"expected 25 bible rows (4+9+4+8), parsed {len(names)}")

    print(f"validate_npc: {len(chars)} characters, {len(robots)} robots, {n_lines} dialogue lines checked, {CHECKS} checks")
    if FAILS:
        print(f"FAIL: {len(FAILS)} problem(s)")
        for f in FAILS:
            print("  -", f)
        return 1
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
