"""Stage-3 rule check: one hero does all crafting; companions go out, guard, cook.
usage: python3 hero.py [runs]"""
import sys, copy, collections, statistics as st
from exp import ROUND4S, summary
from sim import run_many
def hero(**kw):
    T = copy.deepcopy(ROUND4S)
    H = dict(start=['정비공', '달리기 선수', '간호사'], hours=(9, 17), speed=1.0, help=1.0, revive_cap=2, golden=6)
    H.update(kw); T['hero'] = H
    return T
if __name__ == '__main__':
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 200
    CASES = [
        ('현재 (생존자 3명이 번갈아 제작)', copy.deepcopy(ROUND4S)),
        ('A 주인공 + 정비공·달리기·간호사, 8시간, 도움 없음', hero()),
        ('B A + 건설 때 동료 도움 1.5배', hero(help=1.5)),
        ('C B + 하루 10시간 작업 (8~18시)', hero(help=1.5, hours=(8, 18))),
        ('D C + 정비공이 수리 맡음', hero(help=1.5, hours=(8, 18), delegate='정비공')),
        ('E D에서 시작 동료를 달리기·간호사·일반인으로', hero(help=1.5, hours=(8, 18), start=['달리기 선수', '간호사', '일반인'])),
        ('F E + 숙련·작업대로 하루 1%씩 빨라짐', hero(help=1.5, hours=(8, 18), start=['달리기 선수', '간호사', '일반인'], speed_per_day=0.01)),
    ]
    rows = []
    for name, T in CASES:
        res = run_many(n, 'smart', T=T)
        s = summary(res)
        L = collections.Counter()
        for r in res: L += r['log']
        ms = s['milestones']
        def m(k):
            rate, day = ms[k]; return f"{rate*100:.0f}% {day:.0f}일" if rate else '-'
        rows.append((name, s['result'].get('승리', 0), s['result'].get('주인공 사망', 0), s['deaths'], s['score_med'],
                     L['craft_h'] / n, L['idle_h'] / n, L['hero_revive'] / n, m('작업대 Lv2'), m('증류기'), m('기계 작업대'), m('전기 울타리'),
                     s['causes']))
        print(name, flush=True)
    print()
    print('| 경우 | 승리 | 주인공 사망 | 사망(명) | 점수 중앙값 | 제작 시간/판 | 할 일 없음/판 | 주인공 살림 | 작업대 Lv2 | 증류기 | 기계 작업대 | 전기 울타리 |')
    print('|---|---|---|---|---|---|---|---|---|---|---|---|')
    for r in rows:
        print(f"| {r[0]} | {r[1]*100:.0f}% | {r[2]*100:.0f}% | {r[3]:.2f} | {r[4]:.0f} | {r[5]:.0f}h | {r[6]:.0f}h | {r[7]:.2f} | {r[8]} | {r[9]} | {r[10]} | {r[11]} |")
    print()
    for r in rows: print(r[0], {k: round(v, 2) for k, v in r[12].items()})
