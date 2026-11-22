import sys
from hero import hero
from exp import summary
from sim import run_many
base = dict(help=1.5, hours=(8, 18), start=['달리기 선수', '간호사', '일반인'], speed_per_day=0.01)
for name, extra in [('G2 시작 물자 +4, 비 6→7', dict(start_extra={'통조림': 4, '생수': 4}, rain=7)),
                    ('G3 시작 물자 +2, 비 6→8', dict(start_extra={'통조림': 2, '생수': 2}, rain=8))]:
    t = hero(**base); t.update(extra)
    s = summary(run_many(200, 'smart', T=t))
    print(f"| {name} | {s['result'].get('승리',0)*100:.0f}% | {s['result'].get('주인공 사망',0)*100:.0f}% | {s['deaths']:.2f} | {s['score_med']:.0f} | {s['causes']} |", flush=True)
