#!/usr/bin/env python3
"""重算 ch1-ch11 里所有 data 步骤中的公式结果，并核对 reads[*].mental.answer。
用法: python3 check_numbers.py
每行输出 PASS / FAIL。任何 FAIL 则退出码 1。"""
import json, math, os, sys

D = os.path.dirname(os.path.abspath(__file__))
S3 = math.sqrt(3)


def load(n):
    return json.load(open(os.path.join(D, f"ch{n}.json"), encoding="utf-8"))


def all_data(obj, out=None):
    """递归收集所有 ["data", text] 步骤文本。"""
    if out is None:
        out = []
    if isinstance(obj, list):
        if len(obj) >= 2 and obj[0] == "data" and isinstance(obj[1], str):
            out.append(obj[1])
        for x in obj:
            all_data(x, out)
    elif isinstance(obj, dict):
        for v in obj.values():
            all_data(v, out)
    return out


def r0(x):
    return f"{round(x):,}"


# (章, 标记子串, 重算值的表达式字符串生成函数) —— 标记子串用来在 data 行里定位公式，
# 结果文本由重算值生成，必须出现在同一行里。
CHECKS = [
    (1, "48 × 0.06", lambda: f"≈ {r0(48*0.06)} W"),
    (1, "48 × 0.85", lambda: f"≈ {r0(48*0.85)} W"),
    (1, "41 W × 90 s", lambda: f"≈ {r0(41*90)} J ≈ {41*90/3600:.1f} Wh"),
    (1, "1.0 Wh × 365 × 5", lambda: f"≈ {41*90/3600*365*5/1000:.1f} kWh"),
    (2, "18 × ln(33 ÷ 19)", lambda: f"≈ {r0(18*math.log(33/19))} 分钟"),
    (3, "61,400 × 0.85", lambda: f"≈ {61400*0.85/(9.81*4*0.05)/1000:.1f} 吨"),
    (3, "180,000 kg × 50", lambda: f"≈ {r0(180000*50e6/86400/1e6)} MW"),
    (4, "√3·V·I ≈", lambda: f"≈ {S3*132e3*179/1e6:.1f} MW"),
    (4, "ṁ·c·ΔT ≈", lambda: f"≈ {r0(7800*3.99*3.8/1000)} MW"),
    (4, "× 50 MJ/kg", lambda: f"≈ {r0(180000*50e6/86400/1e6)} MW"),
    (4, "104 − 77", lambda: f"= {104-77} MW"),
    (6, "1,200 × 600", lambda: f"= {1200*600e-6:.2f} m³/h"),
    (6, "0.72 ÷ 40", lambda: f"= {0.72/40:.3f} m³/(人·h)"),
    (6, "× 10⁻⁶ = 91.8", lambda: f"= {153000*600e-6:.1f} m³/h"),
    (6, "91.8 ÷ 0.018", lambda: f"= {r0(91.8/0.018)} 人"),
    (6, "t = E ÷ P = 90 ÷ 60", lambda: f"= {90/60:.1f} h = {r0(90/60*60)} 分钟"),
    (7, "300 ÷ 450", lambda: f"≈ {300/450:.2f} h ≈ {r0(300/450*60)} 分钟"),
    (7, "71 − 40", lambda: f"= {71-40} 分钟"),
    (7, "9 MW ÷ 副本功耗 5 kW", lambda: f"= {r0(9000/5)} 个副本"),
    (8, "90 × 1.05 × 282", lambda: f"≈ {r0(90*1.05*282/1000)} MW"),
    (8, "104 − 27 − 30", lambda: f"= {104-27-30} MW"),
    (8, "30 + 47", lambda: f"= {30+47} MW"),
    (8, "25,000 kW ÷ 5 kW", lambda: f"= {r0(25000/5)} 个"),
    (9, "11 × 9 ÷ 24", lambda: f"≈ {r0(11*9/24)} kWh"),
    (9, "t = 33 ÷ 11", lambda: f"= {r0(33/11)} 天"),
    (10, "118 − 62", lambda: f"= {118-62}"),
    (10, "9 分钟 × 60", lambda: f"= {9*60} 秒"),
    (11, "21 − 12", lambda: f"= {21-12} MW"),
    (11, "15,000 ÷ 30", lambda: f"= {r0(15000/30)} 倍"),
    (11, "3,000,000 × 5 kW", lambda: f"= {r0(3000000*5/1000)} MW" ),
    (11, "118 MW − 进去的电 41 MW", lambda: f"= {118-41} MW"),
]

# reads[*].mental.answer / guess.answer 的独立重算 (章, 读数 id, 值)
MENTAL = [
    (1, "idle", 48*0.06),
    (1, "active", 48*0.85),
    (2, "drive", 18*math.log(33/19)),
    (3, "weigh", 61400*0.85/(9.81*4*0.05)),
    (3, "fuel", 180000*50e6/86400/1e6),
    (4, "redo", S3*132e3*179/1e6),
    (6, "calib", 1200*600e-6/40),
    (6, "vent", 153000*600e-6/0.018),
    (6, "oxygen", 90/60*60),
    (7, "dialysis", 300/450*60),
    (8, "stack", 90*1.05*282/1000),
    (8, "balance", 104-27-30),
    (8, "headcount", 25000/5),
    (9, "meter", 33/11),
    (11, "draw_math", 3000000*5e-3/30),
    (11, "last_calc", 118-41),
]

# 守恒闭合
CLOSURES = [
    ("电 41 + 燃料缺口 77 = 排热 118", 41 + 77 == 118),
    ("180 t LNG × 50 MJ/kg ÷ 86,400 s ≈ 104 MW", abs(180000*50e6/86400/1e6 - 104) < 0.5),
    ("燃料 104 = 烟囱 27 + 电 30 + 余热 47", 27 + 30 + 47 == 104),
    ("电 30 + 余热 47 = 77 (第0章缺口)", 30 + 47 == 77),
    ("30 MW = 5 (制冷/网络) + 25 (副本)", 5 + 25 == 30),
    ("2040 缺口 21 − 12 = 9", 21 - 12 == 9),
    ("11 箱 × 16.6 t ≈ 183 t，书上取 ≈ 180 t", abs(11*16.6 - 180) < 5),
    ("齐声念的实测：√3 × 132 × 179 ÷ 1000 取两位 = 40.92", round(S3 * 132 * 179 / 1000, 2) == 40.92),
    ("齐声念的排热：7,800 × 3.99 × 3.8 ÷ 1000 取两位 = 118.26", round(7800 * 3.99 * 3.8 / 1000, 2) == 118.26),
    ("齐声念的三个数自己减得平：118.26 − 40.92 = 77.34", round(118.26 - 40.92, 2) == 77.34),
]

fails = 0


def report(ok, msg):
    global fails
    print(("PASS  " if ok else "FAIL  ") + msg)
    if not ok:
        fails += 1


for ch, marker, f in CHECKS:
    lines = [t for t in all_data(load(ch)) if marker in t]
    exp = f()
    if not lines:
        report(False, f"ch{ch} 找不到标记 {marker!r}")
        continue
    ok = any(exp in t for t in lines)
    report(ok, f"ch{ch} [{marker}] 期望含 {exp!r}  实际: {lines[0]!r}")

for ch, rid, val in MENTAL:
    rd = load(ch)["reads"][rid]
    m = rd.get("mental") or rd.get("guess")
    if not m:
        report(False, f"ch{ch}.{rid} 缺少 mental")
        continue
    tol = m.get("tol", 0)
    ok = abs(m["answer"] - val) <= max(tol, 0.01 * abs(val))
    report(ok, f"ch{ch}.{rid}.mental answer={m['answer']} 重算={val:.4f}")

for name, ok in CLOSURES:
    report(ok, "闭合：" + name)

print("\n共 FAIL:", fails)
sys.exit(1 if fails else 0)
