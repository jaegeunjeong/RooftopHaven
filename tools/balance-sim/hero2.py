"""Fixes for the extra mouth: usage python3 hero2.py [runs]"""
import sys, collections
from hero import hero
from exp import summary
from sim import run_many
n = int(sys.argv[1]) if len(sys.argv) > 1 else 200
base = dict(help=1.5, hours=(8, 18), start=['달리기 선수', '간호사', '일반인'], speed_per_day=0.01)
def T(**extra):
    t = hero(**base)
    for k, v in extra.items():
        t[k] = v
    return t
CASES = [
    ('F (앞 표의 F)', T()),
    ('G F + 시작 물자 통조림·생수 +4', T(start_extra={'통조림': 4, '생수': 4})),
    ('H G + 빗물 더 받음 (비 6→8)', T(start_extra={'통조림': 4, '생수': 4}, rain=8)),
    ('I H + 주인공 작업 중 포만·수분 감소 -20%', None),
]
import copy
t = T(start_extra={'통조림': 4, '생수': 4}, rain=8)
CASES[3] = (CASES[3][0], t)
for name, Tt in CASES:
    res = run_many(n, 'smart', T=Tt)
    s = summary(res)
    print(f"| {name} | {s['result'].get('승리',0)*100:.0f}% | {s['result'].get('주인공 사망',0)*100:.0f}% | {s['deaths']:.2f} | {s['score_med']:.0f} | {s['causes']} |", flush=True)
