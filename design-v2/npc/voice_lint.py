#!/usr/bin/env python3
"""voice_lint.py - checks that each speaker type in the chapter scripts keeps the
voice rules the design bible gives it.

    python3 -I voice_lint.py [STORY_DIR] [--characters FILE] [--robots FILE] [--ch0 FILE] [--quiet]

STORY_DIR defaults to ../story relative to this file (ch1.json ... ch11.json).
Rules are read from characters.json (voice.rules / voice.applies_to) and
robots.json (voice_rules). Exit code 1 only if there is at least one ERROR;
REVIEW items never change the exit code.

Standard library only. It never writes or modifies any file.
"""
import json
import os
import re
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))

# ----------------------------------------------------------------------------
# JSON loader that remembers the line number of every string
# ----------------------------------------------------------------------------


class S(str):
    """A str that remembers the 1-based line it came from."""
    line = 0


def load_json_lines(path):
    raw = open(path, encoding="utf-8").read()
    pos = 0
    n = len(raw)
    ws = " \t\r\n"

    def lineno(p):
        return raw.count("\n", 0, p) + 1

    def skip():
        nonlocal pos
        while pos < n and raw[pos] in ws:
            pos += 1

    def string():
        nonlocal pos
        start = pos
        pos += 1
        while raw[pos] != '"':
            pos += 2 if raw[pos] == "\\" else 1
        pos += 1
        val = json.loads(raw[start:pos])
        return val, lineno(start)

    def value():
        nonlocal pos
        skip()
        c = raw[pos]
        if c == "{":
            pos += 1
            out = {}
            skip()
            if raw[pos] == "}":
                pos += 1
                return out
            while True:
                skip()
                k, _ = string()
                skip()
                pos += 1  # colon
                out[k] = value()
                skip()
                if raw[pos] == ",":
                    pos += 1
                    continue
                pos += 1
                return out
        if c == "[":
            pos += 1
            out = []
            skip()
            if raw[pos] == "]":
                pos += 1
                return out
            while True:
                out.append(value())
                skip()
                if raw[pos] == ",":
                    pos += 1
                    continue
                pos += 1
                return out
        if c == '"':
            v, ln = string()
            s = S(v)
            s.line = ln
            return s
        m = re.compile(r"-?\d+(\.\d+)?([eE][+-]?\d+)?|true|false|null").match(raw, pos)
        pos = m.end()
        return json.loads(m.group(0))

    return value()


# ----------------------------------------------------------------------------
# Collect every spoken line from a chapter
# ----------------------------------------------------------------------------

STEP_TYPES = {"an", "o3", "jie", "qi", "ping", "ping_public", "ping_label", "npc",
              "care_single", "copy", "yao"}
ROBOT_NAME_HINT = ("机器人", "关怀员", "调度", "广播")
SAVE_FLAG = "ch9_saved_an"
FAIL_PREFIX_TYPE = {"安": "an", "平": "ping", "楼管": "care_single",
                    "关怀员": "care_single", "机器人": "care_single"}


def rec(ch, kind, speaker, text, path, saved, extra=None):
    d = {"ch": ch, "kind": kind, "speaker": speaker, "text": str(text),
         "path": path, "line": getattr(text, "line", 0), "saved": saved}
    if extra:
        d.update(extra)
    return d


def collect_chapter(ch, root):
    out = []
    all_strings = []  # (text, path, line) for whole-file scans

    def walk(node, path, saved, top):
        if isinstance(node, dict):
            for k, v in node.items():
                if top and k == "talk" and isinstance(v, list):
                    for i, t in enumerate(v):
                        place = str(t.get("place", ""))
                        sv = True if "仅当第9章存了安" in place else saved
                        for j, ln in enumerate(t.get("lines", [])):
                            out.append(rec(ch, "talk", str(t.get("who")), ln,
                                           f".talk[{i}].lines[{j}]", sv,
                                           {"talk_id": t.get("id")}))
                            all_strings.append((str(ln), f".talk[{i}].lines[{j}]", ln.line))
                    continue
                if top and k == "robots" and isinstance(v, dict):
                    for rid, states in (v.get("lines") or {}).items():
                        for st, tx in states.items():
                            if tx:
                                out.append(rec(ch, "robot", rid, tx,
                                               f".robots.lines.{rid}.{st}", None,
                                               {"state": st}))
                                all_strings.append((str(tx), f".robots.lines.{rid}.{st}", tx.line))
                    if v.get("note"):
                        all_strings.append((str(v["note"]), ".robots.note", v["note"].line))
                    continue
                if top and k == "fail" and isinstance(v, dict):
                    for fk, fv in v.items():
                        if isinstance(fv, dict) and fv.get("quote"):
                            q = fv["quote"]
                            m = re.match(r"^([^：:]{1,6})[：:](.*)$", str(q))
                            if m and m.group(1) in FAIL_PREFIX_TYPE:
                                r = rec(ch, FAIL_PREFIX_TYPE[m.group(1)], m.group(1),
                                        m.group(2), f".fail.{fk}.quote", None,
                                        {"from_fail_quote": True})
                                r["line"] = q.line
                                out.append(r)
                        walk(fv, f".fail.{fk}", saved, False)
                    continue
                walk(v, f"{path}.{k}", saved, False)
        elif isinstance(node, list):
            if node and isinstance(node[0], str) and node[0] in STEP_TYPES \
                    and len(node) >= 2 and all(isinstance(x, str) for x in node[1:]):
                t = node[0]
                if t == "npc" and len(node) >= 3:
                    out.append(rec(ch, "npc", str(node[1]), node[2], path, saved))
                else:
                    out.append(rec(ch, t, None, node[1], path, saved))
                all_strings.append((str(node[-1]), path, node[-1].line))
                return
            if node and node[0] == "branch" and len(node) == 3 and isinstance(node[2], dict):
                for k, v in node[2].items():
                    sv = saved
                    if node[1] == SAVE_FLAG:
                        sv = (k == "true")
                    walk(v, f"{path}[2].{k}", sv, False)
                return
            for i, x in enumerate(node):
                walk(x, f"{path}[{i}]", saved, False)
        elif isinstance(node, str):
            all_strings.append((str(node), path, node.line))

    walk(root, "", None, True)
    return out, all_strings


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

CN = {"零": 0, "〇": 0, "一": 1, "二": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7,
      "八": 8, "九": 9}


def cn2int(s):
    if s == "十":
        return 10
    if "十" in s:
        a, b = s.split("十", 1)
        return (CN.get(a, 1) if a else 1) * 10 + (CN.get(b, 0) if b else 0)
    v = 0
    for c in s:
        v = v * 10 + CN[c]
    return v


JIE_RE = re.compile(r"^命题([一二三四五六七八九十零〇]+)[：:]")
PART_RE = re.compile(r"[哦呀呢啦](?=[。！？!?…]|$|，遥)")  # also a particle right before the vocative 「，遥」
DIGIT_RE = re.compile(r"\d|[零一二两三四五六七八九十百千万]+(?=[个次分秒小时度点年天条张份位岁])")
COND_MARKS = ["如果", "就", "时", "若", "一旦", "假如"]
IMPERATIVE_RES = [
    re.compile(r"(^|[。！？；，：])请"),
    re.compile(r"你(们)?(必须|应该|应当|务必|最好|别|不要|不许|不得|得|要)"),
    re.compile(r"(^|[。！？；])(别|不要|不许|停止|立即|马上|务必)"),
]
THREATS = ["逮捕", "抓", "惩罚", "开枪", "伤害", "处罚", "拘留", "攻击", "射击", "击毙", "杀"]
THREAT_BENIGN = re.compile(r"抓(紧|稳|牢)")
RED_RE = re.compile(r"红[^，。；：？！\n]{0,3}(眼|灯|光)|(眼|灯)[^，。；：？！\n]{0,4}红")


class Rule:
    def __init__(self, rid, title, note=""):
        self.rid = rid
        self.title = title
        self.note = note
        self.checked = 0
        self.errors = []
        self.reviews = []
        self.info = []

    def err(self, r, msg):
        self.errors.append((r, msg))

    def rev(self, r, msg):
        self.reviews.append((r, msg))

    def inf(self, msg):
        self.info.append(msg)


def where(r):
    return f"ch{r['ch']} L{r['line']} {r['path']}"


def short(t, n=60):
    t = t.replace("\n", " ")
    return t if len(t) <= n else t[:n] + "…"


def load_json(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


# ----------------------------------------------------------------------------
# main
# ----------------------------------------------------------------------------


def main(argv):
    story_dir = os.path.join(HERE, "..", "story")
    chars_path = os.path.join(HERE, "characters.json")
    robots_path = os.path.join(HERE, "robots.json")
    ch0_path = "/mnt/user-data/uploads/chorus/godot/story/ch0.json"
    quiet = False
    args = list(argv)
    while args:
        a = args.pop(0)
        if a == "--characters":
            chars_path = args.pop(0)
        elif a == "--robots":
            robots_path = args.pop(0)
        elif a == "--ch0":
            ch0_path = args.pop(0)
        elif a == "--quiet":
            quiet = True
        else:
            story_dir = a

    chars = {c["id"]: c for c in load_json(chars_path)["characters"]}
    robots_doc = load_json(robots_path) if os.path.exists(robots_path) else {}
    rob_rules = robots_doc.get("voice_rules", {})

    recs, strings = [], []
    missing = []
    for ch in range(1, 12):
        p = os.path.join(story_dir, f"ch{ch}.json")
        if not os.path.exists(p):
            missing.append(p)
            continue
        root = load_json_lines(p)
        r, s = collect_chapter(ch, root)
        recs += r
        strings += [(ch, *x) for x in s]
    if missing:
        print("missing chapter files:", *missing, sep="\n  ")
        return 2

    def of(*types):
        return [r for r in recs if r["kind"] in types]

    def speaker_is(r, names):
        return r["kind"] in ("talk", "npc") and r["speaker"] in names

    def voice_of(cid):
        return chars[cid]["voice"] if cid in chars else {"rules": {}, "applies_to": {}}

    def select(cid):
        at = voice_of(cid).get("applies_to", {})
        types = set(at.get("step_types", []))
        names = set(at.get("speakers", []))
        return [r for r in recs if r["kind"] in types or speaker_is(r, names)]

    rules = []

    # ---- R1 jie ------------------------------------------------------------
    R = Rule("R1 jie", "界碑: 以「命题」+中文数字开头")
    rules.append(R)
    v = voice_of("jiebei")["rules"]
    jie = select("jiebei")
    R.checked = len(jie)
    prev = {}
    seen_bodies = defaultdict(dict)
    for r in jie:
        m = JIE_RE.match(r["text"])
        if v.get("must_start_with") and not m:
            R.err(r, f"不以「命题+数字：」开头: {short(r['text'])}")
            continue
        n = cn2int(m.group(1))
        grp = (r["ch"], "talk" if r["kind"] == "talk" else "step", r.get("talk_id"))
        p = prev.get(grp)
        if p is not None and n != p + 1 and n != 1:
            R.rev(r, f"编号 {p}→{n} 不连续/倒退: {short(r['text'])}")
        prev[grp] = n
        body = r["text"][m.end():]
        key = (r["ch"], n)
        if key in seen_bodies and seen_bodies[key]["body"] != body:
            o = seen_bodies[key]
            R.rev(r, f"同章命题{n}重复使用且内容不同(另见 {where(o['r'])}): {short(r['text'])}")
        else:
            seen_bodies.setdefault(key, {"body": body, "r": r})

    # ---- R2 ping / ping_label ---------------------------------------------
    R = Rule("R2 ping", "平(ping / ping_label): 无感叹号、无「我认为」、无第二人称祈使")
    rules.append(R)
    pv = voice_of("ping")["rules"]
    pl = select("ping")
    R.checked = len(pl)
    exempt = pv.get("bible_exempt_substrings", [])
    never = pv.get("never_phrases", ["我认为"])
    R2b = Rule("R2b ping-review", "平 ping: 既无数字、也无「口径」、也无条件词(如果/就/时)")
    rules.append(R2b)
    ping_only = [r for r in pl if r["kind"] in ("ping", "ping_public")]
    R2b.checked = len(ping_only)
    for r in pl:
        t = r["text"]
        if "！" in t or "!" in t:
            R.err(r, f"感叹号: {short(t)}")
        for ph in never:
            if ph in t:
                R.err(r, f"出现「{ph}」: {short(t)}")
        for rx in IMPERATIVE_RES:
            m = rx.search(t)
            if m:
                if any(e in t for e in exempt):
                    R.rev(r, f"祈使句式「{m.group(0)}」, 但这句是圣经「反派：平」样例原文: {short(t)}")
                else:
                    R.err(r, f"第二人称祈使/请求「{m.group(0)}」: {short(t)}")
                break
    for r in ping_only:
        t = r["text"]
        if not (DIGIT_RE.search(t) or "口径" in t or any(c in t for c in COND_MARKS)):
            R2b.rev(r, f"无数字/口径/条件句: {short(t)}")

    # ---- R3 an -------------------------------------------------------------
    R = Rule("R3 an", "安: 存入03之前句尾「哦/呀/呢/啦」占比; 存入后不应再有")
    rules.append(R)
    av = voice_of("an")["rules"]
    an = select("an")
    R.checked = len(an)
    thr = av.get("min_particle_share_pre_save", 0.30)
    save_ch = av.get("save_chapter", 9)
    per_ch = defaultdict(lambda: [0, 0])
    for r in an:
        r["has_part"] = bool(PART_RE.search(r["text"]))
        if r["saved"] is True:
            if r["has_part"]:
                R.rev(r, f"已存入03 (flag {SAVE_FLAG}=true) 却有语气词: {short(r['text'])}")
            continue
        if r["saved"] is None and r["ch"] > save_ch:
            if r["has_part"]:
                R.rev(r, f"第{r['ch']}章, 脚本无法判断是否已存入03, 请人工确认: {short(r['text'])}")
            continue
        per_ch[r["ch"]][1] += 1
        per_ch[r["ch"]][0] += 1 if r["has_part"] else 0
    for c in sorted(per_ch):
        k, n = per_ch[c]
        share = k / n if n else 0
        tag = "(存入抉择所在章, 抉择前)" if c == save_ch else ""
        R.inf(f"ch{c}: {k}/{n} = {share:.0%} {tag}")
        if share < thr:
            R.rev({"ch": c, "line": 0, "path": "(chapter)"},
                  f"第{c}章安的语气词占比 {share:.0%} < {thr:.0%} ({k}/{n}){tag}")
    no_an = [c for c in range(1, save_ch + 1) if c not in per_ch]
    if no_an:
        R.inf("这些章节没有安的台词: " + ", ".join(f"ch{c}" for c in no_an))
    # informational: 您/你
    pron = defaultdict(Counter)
    for r in an:
        if "您" in r["text"]:
            pron[r["ch"]]["您"] += 1
        if "你" in r["text"]:
            pron[r["ch"]]["你"] += 1
    R.inf("安的称呼(信息, 圣经没有规定): " + "; ".join(
        f"ch{c} 您{pron[c]['您']}/你{pron[c]['你']}" for c in sorted(pron)))

    # ---- R4 o3 -------------------------------------------------------------
    R = Rule("R4 o3", "03: 慢、字面; 超过40字的行(复核), 含「不知道」的占比(统计)")
    rules.append(R)
    ov = voice_of("o3")["rules"]
    o3 = select("o3")
    R.checked = len(o3)
    maxlen = ov.get("max_line_chars_review", 40)
    kn = Counter()
    tot = Counter()
    for r in o3:
        tot[r["ch"]] += 1
        if "不知道" in r["text"]:
            kn[r["ch"]] += 1
        if len(r["text"]) > maxlen:
            R.rev(r, f"{len(r['text'])} 字 > {maxlen}: {short(r['text'])}")
    for c in sorted(tot):
        R.inf(f"ch{c}: 「不知道」 {kn[c]}/{tot[c]} = {kn[c] / tot[c]:.0%}")
    if o3:
        R.inf(f"合计: {sum(kn.values())}/{len(o3)} = {sum(kn.values()) / len(o3):.0%}")

    # ---- R5 robots ---------------------------------------------------------
    R = Rule("R5 robots", "关怀员/机器人: 用「您」不用「你」; 无威胁词; 不提红色眼灯")
    rules.append(R)
    threats = rob_rules.get("threat_words", THREATS)
    robot_recs = [r for r in recs if r["kind"] in ("care_single", "robot")
                  or (r["kind"] in ("talk", "npc") and any(h in (r["speaker"] or "") for h in ROBOT_NAME_HINT))
                  or (r["kind"] == "care_single")]
    # robots.json lines (ch0, bible quotes, chapters) + lines of robots outside the ten types
    def rj_items():
        for rb in robots_doc.get("robots", []):
            for st, items in (rb.get("lines") or {}).items():
                for it in items:
                    yield rb["id"], st, it
        for it in robots_doc.get("unassigned_lines", {}).get("lines", []):
            yield "unassigned", it.get("state", "?"), it

    for rid, st, it in rj_items():
        m = re.search(r"story/ch(\d+)\.json", it["source"]["file"])
        if m and rid != "unassigned":
            continue  # chapter lines are already scanned directly above
        robot_recs.append({"ch": int(m.group(1)) if m else 0, "kind": "robots.json", "speaker": rid,
                           "text": it["text"], "path": f"robots.json:{rid}.{st}",
                           "line": it["source"].get("line", 0)})
    R.checked = len(robot_recs)
    for r in robot_recs:
        t = r["text"]
        if "你" in t:
            R.err(r, f"机器人用了「你」: {short(t)}")
        for w in threats:
            idx = t.find(w)
            while idx != -1:
                if not (w == "抓" and THREAT_BENIGN.match(t, idx)):
                    R.err(r, f"威胁词「{w}」: {short(t)}")
                    break
                idx = t.find(w, idx + 1)
    red_hits = 0
    for ch, text, path, line in strings:
        if RED_RE.search(text):
            red_hits += 1
            R.err({"ch": ch, "line": line, "path": path}, f"疑似红色眼灯: {short(text)}")
    R.inf(f"检查了 {len(strings)} 个字符串是否提到红色眼灯; 命中 {red_hits}")
    R.inf("「抓紧/抓稳/抓牢」不算威胁词 (ch7 blackout 失败文案「请抓紧我」)")

    # ---- R6 qi -------------------------------------------------------------
    R = Rule("R6 qi", "齐声(qi): 作为集体用「我们」; 只有「我」没有「我们」的行列出复核")
    rules.append(R)
    qi = select("qisheng")
    R.checked = len(qi)
    for r in qi:
        t = r["text"]
        if "我" in t and "我们" not in t:
            trig = r["ch"] == 11 and r["path"].startswith(".endings.ood")
            tag = "【预期例外: 第11章触发语之后的单独一个声音】" if trig else ""
            R.rev(r, f"有「我」无「我们」{tag}: {short(t)}")
        elif "我们" not in t:
            R.rev(r, f"既无「我们」也无「我」: {short(t)}")

    # ---- R7 npc speaker names ---------------------------------------------
    R = Rule("R7 names", "npc/talk 说话人名字一致; 列出每个说话人及行数")
    rules.append(R)
    sp = defaultdict(lambda: [0, set()])
    for r in recs:
        if r["kind"] in ("npc", "talk"):
            sp[r["speaker"]][0] += 1
            sp[r["speaker"]][1].add(r["ch"])
    known = {}
    for c in chars.values():
        for nm in c.get("script_names", []):
            known[nm] = c["id"]
    R.checked = len(sp)
    base = defaultdict(set)
    for nm in sp:
        base[re.sub(r"[（(].*?[）)]", "", nm)].add(nm)
    names = list(base)
    for i, a in enumerate(names):
        for b in names[i + 1:]:
            if len(a) >= 2 and len(b) >= 2 and (a in b or b in a):
                R.err({"ch": 0, "line": 0, "path": "(speakers)"},
                      f"疑似同一人两种写法: 「{a}」与「{b}」")
    for nm, ids in sorted(base.items()):
        if len(ids) > 1:
            R.err({"ch": 0, "line": 0, "path": "(speakers)"}, f"「{nm}」有多种标注: {sorted(ids)}")
    for nm, (n, chs) in sorted(sp.items(), key=lambda kv: -kv[1][0]):
        tag = known.get(nm)
        R.inf(f"{nm}: {n} 行, 章 {','.join(map(str, sorted(chs)))}"
              + (f" -> {tag}" if tag else " -> (characters.json 中没有)"))
        if not tag:
            R.rev({"ch": min(chs), "line": 0, "path": "(speakers)"},
                  f"说话人「{nm}」不在 characters.json 的 script_names 中")

    # ---- R8 长庚 / 沈既白 --------------------------------------------------
    R = Rule("R8 qing", "长庚 / 沈既白: 不说「请」(长庚=错误; 沈既白=复核)")
    rules.append(R)
    cg = select("changgeng")
    sj = select("shenjibai")
    R.checked = len(cg) + len(sj)
    for r in cg:
        if "请" in r["text"]:
            R.err(r, f"长庚说了「请」: {short(r['text'])}")
    for r in sj:
        if "请" in r["text"]:
            R.rev(r, f"沈既白说了「请」: {short(r['text'])}")
    R.inf(f"长庚在脚本里没有自己的台词 ({len(cg)} 行); 沈既白 {len(sj)} 行")
    # numbered points for 沈既白 (review only)
    num_lead = re.compile(r"^[一二三四五六七八九十][，,、]")
    unnum = [r for r in sj if not num_lead.match(r["text"])]
    for r in unnum:
        R.rev(r, f"沈既白这一行没有分点编号(圣经: 说话分点编号): {short(r['text'])}")

    # ---- I1 voice table ----------------------------------------------------
    R = Rule("I1 voice-table", "信息: 各说话人的声音特征(验证「闭着眼也分得出」), 只统计 >=3 行的说话人")
    rules.append(R)
    groups = defaultdict(list)
    for r in recs:
        if r["kind"] in ("talk", "npc"):
            groups[r["speaker"]].append(r)
        elif r["kind"] in ("yao",):
            groups["(陆遥 yao)"].append(r)
        else:
            groups[f"<{r['kind']}>"].append(r)
    R.checked = len(recs)
    R.inf(f"{'说话人':<14}{'行':>4}{'哦呀呢啦':>8}{'您':>5}{'你':>5}{'均长':>6}")
    for g, rs in sorted(groups.items(), key=lambda kv: -len(kv[1])):
        if len(rs) < 3:
            continue
        pp = sum(1 for r in rs if PART_RE.search(r["text"]))
        nn = sum(1 for r in rs if "您" in r["text"])
        ny = sum(1 for r in rs if "你" in r["text"])
        al = sum(len(r["text"]) for r in rs) / len(rs)
        R.inf(f"{g:<14}{len(rs):>4}{pp / len(rs):>8.0%}{nn:>5}{ny:>5}{al:>6.1f}")

    R = Rule("I2 repeats", "信息: 同一说话人在不同位置逐字重复的台词(口头禅还是复制粘贴)")
    rules.append(R)
    seen = defaultdict(list)
    for r in recs:
        if r["kind"] in ("yao", "sys", "robot"):
            continue
        who = r["speaker"] or f"<{r['kind']}>"
        seen[(who, r["text"])].append(r)
    R.checked = len(seen)
    for (who, text), rs in sorted(seen.items(), key=lambda kv: -len(kv[1])):
        if len(rs) > 1 and len(text) >= 8:
            R.inf(f"{who} x{len(rs)}: {short(text, 36)}  <- " + ", ".join(f"ch{x['ch']}L{x['line']}" for x in rs))

    # ----------------------------------------------------------------------
    total_err = sum(len(r.errors) for r in rules)
    total_rev = sum(len(r.reviews) for r in rules)
    print("voice_lint: story =", os.path.normpath(story_dir))
    print(f"scanned {len(recs)} spoken lines in ch1..ch11")
    print()
    print("| rule | title | checked | errors | reviews |")
    print("|---|---|---:|---:|---:|")
    for r in rules:
        print(f"| {r.rid} | {r.title} | {r.checked} | {len(r.errors)} | {len(r.reviews)} |")
    print(f"| TOTAL | | | {total_err} | {total_rev} |")
    for r in rules:
        print()
        print(f"== {r.rid}: {r.title}")
        for rr, msg in r.errors:
            print(f"  ERROR  {where(rr)}  {msg}")
        if not quiet:
            for rr, msg in r.reviews:
                print(f"  review {where(rr)}  {msg}")
            for msg in r.info:
                print(f"  info   {msg}")
        elif r.reviews:
            print(f"  ({len(r.reviews)} review items hidden by --quiet)")
    print()
    print(f"RESULT: {total_err} errors, {total_rev} review items")
    return 1 if total_err else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
