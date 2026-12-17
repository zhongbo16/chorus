# Recomputation of every number in the CHORUS v2 bible. Run: python3 numbers.py
import math
from math import sqrt, log, sin, atan, degrees
def chk(name, got, claimed, tol=0.02):
    ok = abs(got-claimed) <= tol*abs(claimed)
    print(f"{'OK ' if ok else 'BAD'} {name}: computed {got:.4g}, doc says {claimed}")
print("== Ch0 canon ledger")
P = sqrt(3)*132e3*179/1e6; chk("sqrt3*132kV*179A MW", P, 41.0, 0.005); print("   exact:", round(P,3))
Q = 7800*3.99*3.8/1e3; chk("7800*3.99*3.8 MW", Q, 118, 0.005); print("   exact:", round(Q,2))
print("   118-41 =", 118-41, "; exact gap", round(Q-P,2))
print("== Ch1")
chk("48V*0.06A W", 48*0.06, 3); chk("48V*0.85A W", 48*0.85, 41)
wh = 41*90/3600; chk("41W*90s Wh", wh, 1.0, 0.05)
print("   5y wake energy kWh", round(wh*365*5/1000,2), "| idle 3W*5y kWh (ignored by doc)", round(3*24*365*5/1000,1))
print("== Ch2 Newton cooling")
t = 18*log((55-22)/(41-22)); chk("t minutes", t, 10, 0.05)
print("== Ch3 ramp weighing")
m = 61400*0.85/(9.81*4*0.05); chk("mass kg", m, 26600, 0.01); print("   grade 5% -> sin =", round(sin(atan(0.05)),5))
print("   LNG per box", m/1000-10, " x8 =", 8*(m/1000-10), "t/day")
print("   thermal MW at 133 t/day, 50 MJ/kg:", round(133e3*50e6/86400/1e6,1), "| at 45 MJ/kg (LHV low):", round(133e3*45e6/86400/1e6,1))
print("   ISO tank 16.6 t ok (typ 17-20 t)")
print("   ramp 120 m @4 m/s =", 120/4, "s; headway 40 s -> gap on ramp", 40-30, "s")
print("== Ch6 CO2 headcount")
ex = 153000*600e-6; chk("excess CO2 m3/h", ex, 91.8, 0.001)
for r in (0.015,0.018,0.022,0.025,0.030):
    print(f"   per-person {r} m3/h -> {ex/r:.0f} people")
print("   +-10% airflow & +-30% per-person rate -> range", round(ex*0.9/0.030), "to", round(ex*1.1/0.015))
print("== Ch7 UPS")
print("   300Wh/450W =", 300/450, "h =", 300/450*60, "min (doc rule: 'Wh divided by W' omits x60)")
print("   71-40 =", 71-40, "min unpowered; at 80% usable:", 300*0.8/450*60)
print("== Ch8 copies")
print("   30MW=77*0.39:", round(77*0.39,2), "; /6kW =", 30e6/6e3, "copies (PUE=1.0 implied)")
print("   800 + 4112 =", 800+4112)
print("   all citizens at 6 kW (3e6 people):", 3e6*6e3/1e9, "GW")
print("== Ch9 meter")
print("   9kWh/0.125kW =", 9/0.125, "h; typical HDB 3-room ~10-13 kWh/day -> 72 h would be ~", 3*11, "kWh")
print("== Sync window (6 readings)")
from math import erf
Phi=lambda z:0.5*(1+erf(z/sqrt(2)))
for n,h in (("terminal",2.2),("cabinet",3.0),("buoy",2.6)):
    print(f"   {n}: P(0.6+hold<4s)= {Phi((4-h-0.6)/0.25):.4f}")
print("== Brain temp, straight-line paths between check points (m/s walk 3.8, run 7.0)")
import itertools
pts={"T":(1.2,-19.9),"C":(47.5,-28.5),"B":(-28,-46.2)}; inc={"T":.25,"C":.35,"B":.4}
d=lambda a,b: math.dist(pts[a],pts[b])
for rate,lab in ((0.008,'online 0.008'),):
  for spd in (3.8,7.0):
    res=[]
    for order in itertools.permutations("TCB"):
        lvl=0;pk=0
        for i,k in enumerate(order):
            lvl+=inc[k]; pk=max(pk,lvl)
            if i<2: lvl=max(0,lvl-rate*d(k,order[i+1])/spd)
        res.append((round(pk,2),"".join(order)))
    print("  ",lab,"speed",spd,sorted(res))
print("   doc claims 0.79-0.89 online; straight-line gives above")
print("== Ch4 waves")
print("   run 7 m/s * 14 s =", 7*14, "m =", 7*14/20, "pillar gaps; walk:", 3.8*14/20)
print("== Stack angular size")
print("   0.6 deg at 1228 m =", round(1228*math.tan(math.radians(0.6)),1), "m; 1.3 deg lock =", round(1228*math.tan(math.radians(1.3)),1), "m")
print("   distance spawn->stack:", round(sqrt(224**2+1207**2+39**2)), "m; err 1228/30 =", round(1228/30,1))
print("== Timeline")
print("   ch1 'hearing in 9 days' -> day ~10-11; ch10 '2 days before signing day 30' -> day 28 : gap", 28-10, "days")
print("== Playtime")
print("   5 chapters x 23 min (ch0 per timeline table) =", 5*23/60, "h vs doc claim 4-5 h")
print("== Misc")
print("   generations: 14 gens since 2029 =", 16/14, "yr/gen; gens 38-43 =6 gens ->", 6*16/14, "yr")
print("   2040 copy corpus 12y -> since", 2040-12, "(before 2031 Ping existed)")
print("   Cheng Yao b.2020 (25 in 2045): age in 2031 =", 2031-2020)
print("   skin contact limit ~43-44C; doc 03 pocket 52C")
