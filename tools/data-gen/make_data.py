"""Generate claudeGame/data/*.json from the Obsidian numbers (04-수치설계).
Usage: python3 make_data.py <data_dir> <translations.csv>
2026-11-18 first version, 2026-11-30 hero rules (04-15 주인공과 동료)."""
import json, os, sys
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
T = {}  # translation key -> (en, ko)
def name(key, en, ko):
    T[key] = (en, ko); return key
txt = name   # UI strings go through the same table

# ------------------------------------------------------------------ items
ITEMS = []
def item(id, en, ko, cat, **kw):
    d = dict(id=id, name=name('ITEM_' + id.upper(), en, ko), category=cat); d.update(kw); ITEMS.append(d)
# raw materials (expeditions)
item('scrap', 'Scrap metal', '고철', 'material')
item('wood', 'Wood', '목재', 'material')
item('cloth', 'Cloth', '천', 'material')
item('plastic', 'Plastic', '플라스틱', 'material')
item('chemicals', 'Chemicals', '화학품', 'material')
item('fuel', 'Fuel', '연료', 'material')
item('battery', 'Battery', '배터리', 'material')
item('leather', 'Leather', '가죽', 'material')
item('parts', 'Parts', '부품', 'material')
item('seeds', 'Seeds', '씨앗', 'material')   # 3.0.11 (04-16): one sowing per seed
item('ingredients', 'Raw ingredients', '식재료', 'food_raw', spoil_days=3)
item('small_meat', 'Small meat', '작은 고기', 'food_raw', spoil_days=1)
item('dirty_water', 'Dirty water', '오염수', 'water_raw', water=30, sickness=dict(state='upset', chance=0.4))
# ready to use
item('canned_food', 'Canned food', '통조림', 'food', food=25, spoil_days=None)
item('bottled_water', 'Bottled water', '생수', 'water', water=30)
item('clean_water', 'Clean water', '정수된 물', 'water', water=30)
# processed
item('rope', 'Rope', '끈', 'material')
# cooked food
item('heated_can', 'Heated can', '데운 통조림', 'food', food=30, morale=1, eat_now=True)
item('veggie_soup', 'Vegetable soup', '채소 수프', 'food', food=40, water=10, spoil_days=2)
item('meat_skewer', 'Meat skewer', '고기 꼬치', 'food', food=35, spoil_days=1)
item('ration', 'Field ration', '휴대 식량', 'consumable', food=30, auto_use=dict(stat='food', below=40))
# tools & survival gear
item('hammer', 'Hammer', '망치', 'tool', durability=30)
item('crowbar', 'Crowbar', '쇠지렛대', 'tool', slot='tool', durability=10)
item('iron_pipe', 'Iron pipe', '쇠파이프', 'weapon', slot='weapon', durability=10, guard_bonus=1)
item('hatchet', 'Hatchet', '손도끼', 'tool', slot='tool', durability=10, loot_bonus=dict(wood=2))
item('water_filter', 'Water filter', '정수 필터', 'survival', durability=30)
item('canteen', 'Canteen', '물통', 'survival', slot='tool', durability=10, expedition=dict(water_decay_mult=0.75))
item('sleeping_bag', 'Sleeping bag', '침낭', 'survival', durability=10, sleep_gain=8, cold_chance_mult=0.5)
# clothing
item('poncho', 'Rain poncho', '방수 판초', 'clothing', slot='clothing', durability=3, blocks=['wet'])
item('warm_coat', 'Warm coat', '방한 외투', 'clothing', slot='clothing', durability=10, cold_chance_mult=0.5)
item('padded_workwear', 'Padded workwear', '덧댄 작업복', 'clothing', slot='clothing', durability=8, injury_mult=0.9)
item('cloth_bag', 'Cloth bag', '천 가방', 'bag', slot='bag', slots=8, extra_tool_slot=True)
# medical & consumables
item('bandage', 'Bandage', '붕대', 'medical', treats='light', health=15, auto_use_on_expedition=True)
item('disinfectant', 'Disinfectant', '소독약', 'medical', treats='infected', health_with_bandage=30)
item('splint', 'Splint', '부목', 'medical', treats='serious_first_aid')
item('can_lure', 'Can lure', '깡통 미끼', 'consumable', slot='consumable')
item('torch', 'Torch', '횃불', 'survival', durability=1, expedition=dict(night_penalty_mult=0.5))
item('metal_plate', 'Metal plate', '철판', 'material')
item('jerky', 'Smoked jerky', '훈제 육포', 'food', food=35, spoil_days=7)
item('spike_trap', 'Spike trap', '가시 함정', 'consumable', raid_strength=-2)
# 2026-11-30: revive items (04-15)
item('charcoal', 'Charcoal', '숯', 'material')
item('antibiotics', 'Antibiotics', '항생제', 'medical', treats='infected')
item('adrenaline', 'Adrenaline shot', '아드레날린 주사', 'medical', revive_hero=True)

# ------------------------------------------------------------------ facilities (prototype = early tier)
FAC = []
def fac(id, en, ko, cost, requires, hours, effects, start=False, tier='early', kind='facility', blueprint=False, upgrade_of=None, max_count=None):
    d = dict(id=id, name=name('FAC_' + id.upper(), en, ko), tier=tier, kind=kind, cost=cost,
             requires=requires, build_hours=hours, built_at_start=start, effects=effects, blueprint=blueprint)
    if upgrade_of: d['upgrade_of'] = upgrade_of
    if max_count: d['max_count'] = max_count
    FAC.append(d)
fac('workbench', 'Workbench', '작업대', {}, [], 0, dict(station='workbench'), start=True)
fac('rain_collector', 'Rain collector', '빗물 집수기', {}, [], 0, dict(daily=dict(dirty_water=7), daily_rain=dict(dirty_water=12)), start=True)
fac('stove', 'Stove', '화덕', dict(scrap=3, wood=2), ['hammer'], 2, dict(station='stove', fire_hours_per_fuel=4))
fac('bed', 'Bed', '침상', dict(wood=3, cloth=2), ['hammer'], 2, dict(sleep_gain=7, sleepers=1))
fac('storage_shelf', 'Storage shelf', '창고 선반', dict(wood=4), ['hammer'], 2, dict(storage_slots=20))
fac('barricade', 'Barricade', '바리케이드', dict(wood=4, scrap=2), ['hammer'], 2, dict(defense=1, durability=5), kind='defense')
fac('nail_board', 'Nail boards', '못 판자', dict(wood=2, scrap=1), [], 1, dict(defense=1, infected_strength=-1, breaks_after_raids=3), kind='defense')
fac('can_alarm', 'Can alarm', '깡통 경보기', dict(scrap=2, rope=1), [], 1, dict(alarm=True))
fac('rat_trap', 'Rat trap', '쥐덫', dict(wood=2, scrap=1, rope=1), ['hammer'], 2, dict(daily_random=dict(small_meat=[0, 2]), daily_trace=1))
# 2026-11-20: more to build in the prototype (playtest feedback)
fac('campfire', 'Campfire', '모닥불', dict(wood=3, scrap=1), ['hammer'], 1, dict(light=True, fuel_per_night=1, trace_per_night=1), max_count=1)
fac('watch_post', 'Watch post', '감시 초소', dict(wood=5, rope=1), ['hammer'], 2, dict(warning_minutes=120, guard_bonus=1), max_count=1)
fac('rain_collector_2', 'Rain collector Lv2', '빗물 집수기 Lv2', dict(plastic=4, scrap=2), ['hammer', 'rain_collector'], 2,
    dict(daily=dict(dirty_water=4), daily_rain=dict(dirty_water=6)), upgrade_of='rain_collector', max_count=1)
fac('work_lamp', 'Work lamp', '작업등', dict(battery=1, scrap=1, rope=1), [], 1, dict(light=True, trace_per_night=1), max_count=1)
fac('reinforced_door', 'Reinforced door', '보강 문', dict(wood=3, scrap=3), ['hammer'], 3, dict(defense=2, durability=5), kind='defense', tier='mid')
fac('smoker', 'Smoker', '훈연기', dict(wood=4, scrap=2), ['hammer', 'stove'], 4, dict(station='smoker', daily_trace=1), tier='mid', max_count=1)
fac('infirmary_bed', 'Infirmary bed', '의무실 침상', dict(wood=2, cloth=2, disinfectant=1), ['bed'], 4, dict(heal_speed=2.0), tier='mid', max_count=1)
fac('workbench_2', 'Workbench Lv2', '작업대 Lv2', dict(scrap=6, parts=2), ['hammer'], 4, dict(station='workbench_2'),
    tier='mid', blueprint=True, upgrade_of='workbench', max_count=1)
fac('barbed_wire', 'Barbed wire', '철조망', dict(metal_plate=2, scrap=2), ['workbench_2'], 4, dict(defense=2, durability=5), kind='defense', tier='mid')
# 3.0.11 (04-16 통신탑 텃밭 침입 경로)
fac('garden', 'Vegetable bed', '텃밭', dict(wood=3, plastic=2), ['hammer'], 2, dict(garden=True), max_count=4)
fac('comms_tower', 'Comms tower', '통신탑', dict(scrap=6, wood=4, rope=2, parts=2, battery=1), ['hammer'], 6,
    dict(signal=dict(chance=0.35, step=0.15, max=0.8, trace=2, from_hour=18, to_hour=22, minutes=60, arrive_hours=[10, 16]),
         forecast_days=1), tier='mid', blueprint=True, max_count=1)
fac('watchtower', 'Watchtower', '감시탑', dict(metal_plate=3, wood=4), ['barricade', 'workbench_2'], 4,
    dict(warning_minutes=180, guard_mult=1.5), tier='mid', max_count=1)

# ------------------------------------------------------------------ recipes
REC = []
def rec(id, out, inputs, station, minutes, **kw):
    d = dict(id=id, output=out, inputs=inputs, station=station, minutes=minutes); d.update(kw); REC.append(d)
# the 10 prototype recipes (04-03)
rec('hammer', dict(hammer=1), dict(scrap=2, wood=1), 'workbench', 30, prototype=True)
rec('crowbar', dict(crowbar=1), dict(scrap=3), 'workbench', 45, prototype=True)
rec('water_filter', dict(water_filter=1), dict(plastic=2, cloth=1), 'workbench', 60, prototype=True)
rec('sleeping_bag', dict(sleeping_bag=1), dict(cloth=4, rope=1), 'workbench', 90, prototype=True)
rec('heated_can', dict(heated_can=1), dict(canned_food=1), 'stove', 15, fuel=1, prototype=True)
rec('veggie_soup', dict(veggie_soup=1), dict(ingredients=2, clean_water=1), 'stove', 30, prototype=True)
rec('poncho', dict(poncho=1), dict(plastic=3, rope=1), 'workbench', 45, prototype=True)
rec('warm_coat', dict(warm_coat=1), dict(cloth=5, rope=1), 'workbench', 120, prototype=True)
rec('bandage', dict(bandage=1), dict(cloth=2), 'workbench', 15, prototype=True)
rec('disinfectant', dict(disinfectant=1), dict(chemicals=1, clean_water=1), 'stove', 60, prototype=True)
# supporting early recipes
rec('rope', dict(rope=1), dict(cloth=2), 'workbench', 15)
rec('purify_water', dict(clean_water=1), dict(dirty_water=1), 'workbench', 5, uses_durability='water_filter')
rec('boil_water', dict(clean_water=1), dict(dirty_water=1), 'stove', 60, fuel=1)
rec('splint', dict(splint=1), dict(wood=1, cloth=1), 'workbench', 30)
rec('iron_pipe', dict(iron_pipe=1), dict(scrap=2), 'workbench', 30)
rec('hatchet', dict(hatchet=1), dict(scrap=2, wood=1), 'workbench', 30)
rec('canteen', dict(canteen=1), dict(plastic=2), 'workbench', 30)
rec('padded_workwear', dict(padded_workwear=1), dict(cloth=3, rope=1), 'workbench', 60)
rec('cloth_bag', dict(cloth_bag=1), dict(cloth=3, rope=1), 'workbench', 45)
rec('meat_skewer', dict(meat_skewer=1), dict(small_meat=2), 'stove', 15, fuel=1)
rec('torch', dict(torch=1), dict(wood=1, cloth=1), 'workbench', 15)
rec('spike_trap', dict(spike_trap=1), dict(wood=3, scrap=2), 'workbench', 60)
rec('metal_plate', dict(metal_plate=1), dict(scrap=3), 'workbench_2', 30)
rec('jerky', dict(jerky=1), dict(small_meat=2), 'smoker', 120, fuel=1)
rec('jerky_veg', dict(jerky=1), dict(ingredients=2), 'smoker', 120, fuel=1)
rec('salvage', {}, {}, 'workbench', 120, salvage=dict(weights=dict(wood=40, scrap=30, cloth=20, plastic=10), per_day=3, trace_first=1))
rec('ration', dict(ration=1), dict(canned_food=1), 'stove', 15)
rec('can_lure', dict(can_lure=1), dict(scrap=1, rope=1), 'workbench', 30)
rec('charcoal', dict(charcoal=1), dict(wood=2), 'stove', 60)
rec('recharge_battery', dict(battery=1), dict(parts=1, fuel=1), 'workbench', 60)
# 2026-11-30 hero rules: who may make what (04-15 주인공과 동료)
#  category = what a delegate takes over; life = any companion may make it (1.5x time);
#  life_jobs = companions who make it at full speed; hero_only = never delegated.
CATEGORY = dict(
    hammer='tools', crowbar='tools', iron_pipe='tools', hatchet='tools', can_lure='tools', spike_trap='tools',
    water_filter='survival', canteen='survival', torch='survival', purify_water='survival',
    sleeping_bag='clothing', poncho='clothing', warm_coat='clothing', padded_workwear='clothing', cloth_bag='clothing',
    heated_can='food', veggie_soup='food', meat_skewer='food', ration='food', jerky='food', jerky_veg='food', boil_water='food',
    bandage='medical', disinfectant='medical', splint='medical',
    rope='material', metal_plate='material', charcoal='material', recharge_battery='power', salvage='salvage')
LIFE = dict(heated_can=['cook'], veggie_soup=['cook'], meat_skewer=['cook'], boil_water=['cook'],
            bandage=['nurse', 'doctor'], torch=[], salvage=['mechanic'], purify_water=[])
for r_ in REC:
    r_['category'] = CATEGORY[r_['id']]
    if r_['id'] in LIFE:
        r_['life'] = True
        r_['life_jobs'] = LIFE[r_['id']]
    if r_['id'] in ('metal_plate',):
        r_['hero_only'] = True   # needs the blueprint workbench
    if r_['id'] in ('jerky', 'jerky_veg'):
        r_['tags'] = ['smoked']
for r in REC:
    SPECIAL = {'purify_water': ('Purify water', '물 정수'), 'boil_water': ('Boil rainwater', '끓인 빗물'),
               'salvage': ('Salvage debris', '잔해 해체'), 'jerky_veg': ('Smoked veggies', '훈제 채소'),
               'recharge_battery': ('Recharge a battery', '배터리 충전')}
    r['name'] = name('RECIPE_' + r['id'].upper(), *SPECIAL[r['id']]) if r['id'] in SPECIAL else 'ITEM_' + list(r['output'])[0].upper()

# ------------------------------------------------------------------ locations
LOCS = dict(
    rules=dict(bag_slots=8, stack_in_bag=5, team_loot={'1': 1.0, '2': 1.8, '3': 2.5}, team_injury={'1': 1.0, '2': 0.8, '3': 0.6},
               depletion_per_visit=0.2, depletion_floor=0.3, regrow_per_day=0.1,
               injury_split=dict(light=0.8, serious=0.2), recall_return_ratio=0.5,
               teams=dict(up_to_3_survivors=1, from_4=2, from_6_with_antenna=3),
               night=dict(from_hour=22, to_hour=6, injury_mult=2.0, travel_mult=1.25, loot_bonus=0.3, rare_mult=2.0)),
    list=[
        dict(id='convenience_store', name=name('LOC_CONVENIENCE_STORE', 'Convenience store', '편의점'), tier='early', hours=6, injury=0.05,
             loot={'canned_food': [2, 4], 'bottled_water': [1, 3], 'ingredients': [0, 2], 'plastic': [1, 2]},
             rare=[dict(item='fuel', count=1, chance=0.30), dict(item='chemicals', count=1, chance=0.20), dict(item='battery', count=1, chance=0.25),
                   dict(item='antibiotics', count=1, chance=0.10), dict(blueprint='comms_tower', chance=0.35), dict(item='seeds', count=[1, 2], chance=0.25)],
             recruit=0.06, requires=[]),
        dict(id='clothing_mall', name=name('LOC_CLOTHING_MALL', 'Clothing mall', '의류 상가'), tier='early', hours=8, injury=0.08,
             loot={'cloth': [3, 6], 'plastic': [1, 2], 'wood': [2, 3], 'scrap': [0, 1]},
             rare=[dict(item='rope', count=1, chance=0.30), dict(item='warm_coat', count=1, chance=0.10),
                   dict(item='leather', count=[1, 2], chance=0.25, from_day=6), dict(blueprint='comms_tower', chance=0.35),
                   dict(item='seeds', count=[1, 2], chance=0.25)],
             recruit=0.08, requires=[]),
        dict(id='hardware_store', name=name('LOC_HARDWARE_STORE', 'Hardware store', '철물점'), tier='mid', from_day=6, hours=8, injury=0.10,
             loot={'scrap': [3, 5], 'parts': [1, 3], 'wood': [2, 3], 'canned_food': [0, 1]},
             rare=[dict(blueprint='workbench_2', chance=0.25), dict(item='battery', count=1, chance=0.20), dict(item='adrenaline', count=1, chance=0.05)],
             recruit=0.10, requires=[]),
    ])

# ------------------------------------------------------------------ radio events (3 for the prototype, from day 6)
def ch(id, en, ko, default=False, need=None, base=1.0, tag=None, bonus=None, success=None, fail=None, consume=None):
    return dict(id=id, text=name('EV_CH_' + id.upper(), en, ko), default=default, requires=need, base_chance=base,
                tag=tag, bonus=bonus or [], consume=consume, success=success or {}, fail=fail or {})
EVENTS = dict(
    rules=dict(start_day=6, pause_on_radio=True, per_expedition_first=1.0, per_expedition_second=0.3, response_seconds=5,
               response_seconds_with_radio=10, team_bonus={'1': 0, '2': 5, '3': 10},
               day_bonus=[dict(from_day=6, to_day=10, bonus=5), dict(from_day=11, to_day=15, bonus=0), dict(from_day=16, to_day=20, bonus=-5),
                          dict(from_day=21, to_day=30, bonus=-10)],
               low_health_penalty=dict(below=30, bonus=-10), fog=dict(hide=10, flee=10, fight=-10, search=-10),
               clamp=[35, 95]),
    list=[
        dict(id='horde', locations='any', title=name('EV_HORDE', 'Horde ahead', '감염체 무리'),
             line=name('EV_HORDE_LINE', "A pack of them at the end of the hall. What do we do?", '복도 끝에 놈들이 몰려 있어. 어떻게 할까?'),
             choices=[
                 ch('horde_hide', 'Hide and wait', '숨어서 기다린다', default=True, base=0.85, tag='hide', success=dict(hours=2), fail=dict(light_injuries=1, hours=2)),
                 ch('horde_break', 'Break through', '돌파한다', base=0.55, tag='fight', bonus=[dict(item='iron_pipe', bonus=20)],
                    success=dict(loot_mult=0.2), fail=dict(serious_injuries=1)),
                 ch('horde_lure', 'Throw a can lure', '깡통 미끼로 유인한다', need=dict(item='can_lure'), consume=dict(can_lure=1), base=0.80,
                    success={}, fail=dict(hours=1)),
             ]),
        dict(id='cache', locations='any', title=name('EV_CACHE', 'Locked storeroom', '숨은 창고'),
             line=name('EV_CACHE_LINE', "There's a locked steel door. Something's inside.", '잠긴 철문이 있어. 안에 뭔가 있는 것 같아.'),
             choices=[
                 ch('cache_skip', 'Move on', '지나친다', default=True, base=1.0),
                 ch('cache_crowbar', 'Pry it open', '쇠지렛대로 연다', need=dict(item='crowbar'), base=0.80, success=dict(extra_rare_rolls=1), fail=dict(hours=1, durability=dict(crowbar=2))),
                 ch('cache_smash', 'Smash it loudly', '소리를 내며 부순다', base=0.65, tag='search', bonus=[dict(job='mechanic', bonus=15)],
                    success=dict(extra_rare_rolls=1, trace=2), fail=dict(trace=2, chain=dict(event='horde', chance=0.3))),
             ]),
        dict(id='downpour', locations='any', weather=['rain'], title=name('EV_DOWNPOUR', 'Sudden downpour', '날씨 급변'),
             line=name('EV_DOWNPOUR_LINE', "It's pouring all of a sudden!", '갑자기 쏟아지기 시작했어!'),
             choices=[
                 ch('downpour_shelter', 'Take shelter', '건물에 피신한다', default=True, base=1.0, success=dict(hours=2)),
                 ch('downpour_poncho', 'Push on in ponchos', '판초를 쓰고 강행한다', need=dict(item='poncho'), base=0.85,
                    success=dict(durability=dict(poncho=1)), fail=dict(break_item='poncho', status='wet')),
                 ch('downpour_bare', 'Push on anyway', '맨몸으로 강행한다', base=0.45, bonus=[dict(job='runner', bonus=15)],
                    success={}, fail=dict(team_health=-15, status='wet')),
             ]),
        # --- only when the hero is alone and someone else runs the errand over the radio (alone=True)
        dict(id='alone_full_bag', alone=True, locations='any', title=name('EV_ALONE_FULL_BAG', 'Bag is full', '가방이 꽉 찼다'),
             line=name('EV_ALONE_FULL_BAG_LINE', "My bag's full. Should I keep loading?", '가방이 꽉 찼어. 더 담을까?'),
             choices=[
                 ch('full_back', 'Come back now', '그만 돌아와', default=True, base=1.0),
                 ch('full_more', 'Load more', '더 담아라', base=0.70, success=dict(loot_mult=0.3, hours=2), fail=dict(hours=2, contact_hurt=True)),
             ]),
        dict(id='alone_followed', alone=True, locations='any', title=name('EV_ALONE_FOLLOWED', 'Being followed', '누가 따라온다'),
             line=name('EV_ALONE_FOLLOWED_LINE', "Someone's following me, I think.", '누가 따라오는 것 같아.'),
             choices=[
                 ch('followed_around', 'Take the long way', '돌아서 와라', default=True, base=1.0, success=dict(hours=3)),
                 ch('followed_straight', 'Come straight here', '그냥 와라', base=0.6, success={}, fail=dict(trace=4, raid_chance=0.15)),
             ]),
        dict(id='alone_wounded', alone=True, locations='any', title=name('EV_ALONE_WOUNDED', 'Someone hurt', '다친 사람'),
             line=name('EV_ALONE_WOUNDED_LINE', "There's a hurt guy here. Bring him?", '다친 사람이 있어. 데려갈까?'),
             choices=[
                 ch('wounded_leave', 'Leave him', '두고 와라', default=True, base=1.0, success=dict(morale=-5)),
                 ch('wounded_bring', 'Bring him', '데려와라', base=1.0, success=dict(join_wounded=True, base_consume=dict(food=2, water=2))),
             ]),
        dict(id='alone_gear_broke', alone=True, locations='any', needs_lent=True, title=name('EV_ALONE_GEAR_BROKE', 'Your gear broke', '장비가 망가졌다'),
             line=name('EV_ALONE_GEAR_BROKE_LINE', "The thing you lent me just broke.", '네가 빌려준 장비가 망가졌어.'),
             choices=[
                 ch('gear_fix', 'Talk them through a fix', '고치는 법을 알려 준다', default=True, base=0.8, success=dict(hero_stamina=-10), fail=dict(hero_stamina=-10, lose_lent=True)),
                 ch('gear_drop', 'Drop it and come back', '버리고 와라', base=1.0, success=dict(lose_lent=True, hours=-1)),
             ]),
        dict(id='alone_shortcut', alone=True, locations='any', title=name('EV_ALONE_SHORTCUT', 'A shortcut', '지름길'),
             line=name('EV_ALONE_SHORTCUT_LINE', "There's a shortcut through the subway. Risky.", '지하철로 가면 빨라. 대신 위험해.'),
             choices=[
                 ch('shortcut_no', 'Stay on the street', '큰길로 와라', default=True, base=1.0),
                 ch('shortcut_yes', 'Take the shortcut', '지름길로 와라', base=0.55, success=dict(hours=-2, loot_mult=0.1), fail=dict(contact_hurt=True, loot_mult=-0.3)),
             ]),
    ])

# ------------------------------------------------------------------ survival / config
CONFIG = dict(
    prototype=dict(run_days=10, helicopter_hour=12, helicopter_wait_hours=2),
    start=dict(day=1, hour=6, morale=60, stats=80,
               # the hero is named by the player each run; the companions are fixed until early access
               # 3.0.11 (04-16): the crafter starts alone; at 16:00 on day 1 two survivors knock and join
               survivors=[dict(name='', job='crafter', hero=True)],
               arrivals=dict(day=1, hour=16, stats=70, bring=dict(cloth_bag=1),
                             survivors=[dict(name=name('NAME_HARIN', 'Harin', '하린'), job='runner'),
                                        dict(name=name('NAME_SEOYEON', 'Seoyeon', '서연'), job='nurse')]),
               legacy_civilian=dict(name=name('NAME_MINJUN', 'Minjun', '민준'), job='civilian'),   # tests only
               equip={},
               inventory=dict(canned_food=8, bottled_water=8, dirty_water=4, scrap=6, wood=6, cloth=4, plastic=3, fuel=3),
               hero_names=[name('HERO_NAME_1', 'Jaeho', '재호'), name('HERO_NAME_2', 'Yuna', '유나'), name('HERO_NAME_3', 'Taegyu', '태규'),
                           name('HERO_NAME_4', 'Sora', '소라'), name('HERO_NAME_5', 'Dongha', '동하'), name('HERO_NAME_6', 'Eunji', '은지')]),
    # 3.0.11 (04-16): what grows in a vegetable bed; watered from dirty water each morning unless it rained
    garden=dict(crops=dict(sprouts=dict(days=2, harvest=dict(ingredients=2)), potato=dict(days=4, harvest=dict(ingredients=6))),
                water=dict(dirty_water=1)),
    blueprint_pity=dict(comms_tower=3),   # no tower plans after 3 early trips: the 4th brings them
    # 04-15: one crafter does the making, companions help (2026-11-30)
    hero=dict(build_setup_minutes=30, build_help_mult=1.5, companion_build_mult=0.7, life_craft_mult=0.667, delegate_mult=0.8,
              raid_victim_mult=1.5),   # 3.0.7: the workshop is hit first (x1.5 more with under two guards)
    gear=dict(slots=['weapon', 'clothing', 'bag', 'tool'], bag_extra_slot='tool2', wear_per_trip=1, broken_warn_at=2,
              bagless_slots=4, repair=dict(cost_mult=0.5, time_mult=0.5, max_loss=0.2, max_repairs=3)),
    collapse=dict(
        revive_health=30, revive_health_infirmary=40, max_health_loss=20, die_if_max_below=40,
        infirmary_golden_mult=1.5, doctor_hero_golden_mult=2.0,
        causes=dict(
            weak=dict(hours=8, options=[dict(who='nurse', items=dict(water=2, food=1)), dict(who='cook', items=dict(ingredients=1, water=1)),
                                          dict(who='any', items=dict(water=2, food=1))]),
            bleed=dict(hours=4, options=[dict(who='nurse', items=dict(bandage=2, disinfectant=1)), dict(who='doctor', items=dict(bandage=2)),
                                           dict(who='police', items=dict(bandage=2), once=True)]),
            infection=dict(hours=6, options=[dict(who='nurse', items=dict(antibiotics=1)), dict(who='doctor', items=dict(disinfectant=3)),
                                               dict(who='any', items=dict(antibiotics=1, disinfectant=1), chance=0.5)]),
            cold=dict(hours=6, needs_fire=True, options=[dict(who='nurse', items=dict(warm=1, water=1)), dict(who='civilian', items={}),
                                                          dict(who='any', items=dict(warm=1, water=1))]),
            poison=dict(hours=6, options=[dict(who='nurse', items=dict(charcoal=2, clean_water=2)), dict(who='farmer', items=dict(ingredients=2))]),
            crush=dict(hours=3, free=dict(mechanic_minutes=30, two_people_minutes=120, tool='crowbar'), then='bleed')),
        groups=dict(water=['clean_water', 'bottled_water'], food=['heated_can', 'veggie_soup', 'meat_skewer', 'canned_food', 'ration', 'jerky'],
                    warm=['warm_coat', 'sleeping_bag']),
        hero_whos=['nurse', 'doctor'],
        bite=dict(chance=0.2, hours=48, turned_strength=2, amputate=dict(who='nurse', items=dict(splint=1, bandage=2, disinfectant=1)),
                  amputated_work_mult=0.7),
        breach_crush_chance=0.25, upset_health_per_hour=-0.5),
    recruit=dict(max_people=6, visitor_from_day=3, visitor_chance=0.0,   # 3.0.11: visitors come by the comms tower now
                 start_stats=40, hurt_chance=0.3, civilian_share=0.2,
                 unseen_job_weight=2.0, mid_from_day=4,
                 jobs=dict(mechanic=1, tailor=1, cook=1, farmer=1, doctor=1, electrician=1, police=1),
                 mid_jobs=['doctor', 'electrician'],
                 names=[name('NAME_JIHO', 'Jiho', '지호'), name('NAME_MIRAE', 'Mirae', '미래'), name('NAME_GEONU', 'Geonu', '건우'),
                        name('NAME_HYEJIN', 'Hyejin', '혜진'), name('NAME_SEUNGMIN', 'Seungmin', '승민'), name('NAME_ARA', 'Ara', '아라'),
                        name('NAME_JUNSEO', 'Junseo', '준서'), name('NAME_BORA', 'Bora', '보라'), name('NAME_DOYUN', 'Doyun', '도윤')]),
    # 04-15: the hero alone sends outsiders on errands over the radio
    alone=dict(hours=[8, 16], per_day=1, morale_per_day=-3, success_morale=5, contacts_per_day=[2, 3], join_trust=60,
               trust=dict(start=0, success=20, share_many=20, share_few=-20, broken_promise=-30, no_answer=-5, hurt=-10),
               share=dict(many=0.3, half=0.5, few=0.8), few_vanish=0.2, midway_loss=0.2, base_trace=3,
               base_join_bonus=20, lend_bonus=20, lend_lost=0.3, many_event_bonus=10, risky_locations=['hardware_store'],
               contacts=[
                   dict(id='scavenger', name=name('CONTACT_SCAVENGER', 'Wandering scavenger', '떠돌이 청소부'), loot=1.0, joins='civilian',
                        info=name('CONTACT_SCAVENGER_INFO', 'Steady. Normal haul.', '무난하다. 수확 보통')),
                   dict(id='soldier', name=name('CONTACT_SOLDIER', 'Wounded soldier', '다친 군인'), loot=1.0, injury_mult=0.7, joins='police',
                        prepay=[dict(bandage=2), dict(disinfectant=1)],
                        info=name('CONTACT_SOLDIER_INFO', 'Goes anywhere. Wants medicine first.', '위험한 곳도 간다. 약을 먼저 원한다')),
                   dict(id='kids', name=name('CONTACT_KIDS', 'Young siblings', '어린 남매'), loot=0.7, trust_gain=30, joins='civilian', joins_count=2,
                        info=name('CONTACT_KIDS_INFO', 'Small haul. Trust builds fast. Both join.', '수확이 적다. 믿음이 빨리 쌓인다. 합류하면 둘 다 온다')),
                   dict(id='trader', name=name('CONTACT_TRADER', 'Radio operator at another base', '다른 거점의 무전수'), trade=True,
                        info=name('CONTACT_TRADER_INFO', 'Trades only: 3 of yours for 2 of theirs.', '물물교환만 한다: 내 물건 3 → 원하는 재료 2'),
                        offers=[dict(give=dict(canned_food=3), get=dict(parts=2)), dict(give=dict(cloth=3), get=dict(scrap=2)),
                                dict(give=dict(scrap=3), get=dict(rope=2)), dict(give=dict(wood=3), get=dict(bottled_water=2)),
                                dict(give=dict(plastic=3), get=dict(chemicals=2))]),
                   dict(id='shady', name=name('CONTACT_SHADY', 'Strange voice', '수상한 목소리'), loot=1.5, extra_rare=1, spy=0.25, share_fixed=0.7, joins='random',
                        info=name('CONTACT_SHADY_INFO', 'Big haul. Might be a raider scout.', '수확이 크다. 약탈자 정탐꾼일 수도 있다')),
               ],
               spy=dict(raider_days_earlier=2, raider_strength=2)),
    stats=dict(
        range=[0, 100], bands=dict(normal=60, caution=30, danger=1),
        decay_per_hour=dict(
            food=dict(rest=1.2, sleep=1.0, work=1.6, expedition=2.2),
            water=dict(rest=2.0, sleep=1.5, work=2.5, expedition=3.2),
            stamina=dict(rest=1.0, sleep=0.0, work=4.0, expedition=5.0)),
        sleep_gain_floor=5, heat_wave_water_mult=2.0,
        natural_heal=dict(per_hour=1, needs_food=50, needs_water=50, only_resting=True),
        at_zero_health_per_hour=dict(food=2, water=4),
        danger_effects=dict(food_work_mult=0.75, water_work_mult=0.75, stamina_work_mult=0.5),
        stamina_zero=dict(sleep_hours=2, morale=-2),
        collapse=dict(death_after_hours=6, revive_health=30)),
    auto=dict(eat_below=50, drink_below=50, sleep_from_hour=22, wake_hour=6, sleep_if_stamina_below=30, work_from_hour=9, work_to_hour=17),
    morale=dict(start=60, high=80, high_work_mult=1.1, low=30, low_work_mult=0.75, refuse_chance=0.1, zero_leave_chance=0.2, zero_lose_hours=24,
                daily=dict(same_food_two_days=-3, two_food_kinds=2, injury=-5, death=-25, stamina_collapse=-2, big_success=8),
                floor_sleepers=dict(min=2, morale=-2)),
    storage=dict(base_slots=40, stack=10),
    build=dict(hours=dict(early=2, mid=4, late=6), accident_chance=0.01, accident_chance_tired=0.05),
)
JOBS = [
    # 2026-11-30: the hero (crafter) plus companions; 'delegates' = craft categories the hero can hand over
    dict(id='crafter', name=name('JOB_CRAFTER', 'Crafter', '기술자'), hero=True),
    dict(id='runner', name=name('JOB_RUNNER', 'Runner', '달리기 선수'), stamina_decay_mult=0.8, expedition=dict(time_mult=0.75, flee_bonus=20, carry_home=True)),
    dict(id='nurse', name=name('JOB_NURSE', 'Nurse', '간호사'), treat_mult=1.5, delegates=['medical'],
         expedition=dict(team_injury_mult=0.7, downgrade_serious_chance=0.5)),
    dict(id='civilian', name=name('JOB_CIVILIAN', 'Civilian', '일반인'), start_bonus=10),
    dict(id='mechanic', name=name('JOB_MECHANIC', 'Mechanic', '정비공'), delegates=['tools', 'repair'], repair_cost_mult=0.5, expedition=dict(loot_add=dict(parts=1))),
    dict(id='tailor', name=name('JOB_TAILOR', 'Tailor', '재봉사'), delegates=['clothing'], expedition=dict(loot_add=dict(cloth=1))),
    dict(id='cook', name=name('JOB_COOK', 'Cook', '요리사'), delegates=['food'], delegate_mult=1.0, food_mult=1.25, expedition=dict(food_decay_mult=0.75)),
    dict(id='doctor', name=name('JOB_DOCTOR', 'Doctor', '의사'), delegates=['medical'], treat_mult=1.5,
         expedition=dict(team_injury_mult=0.8)),
    dict(id='electrician', name=name('JOB_ELECTRICIAN', 'Electrician', '전기 기술자'), delegates=['power'], expedition=dict(loot_add=dict(battery=1))),
    dict(id='farmer', name=name('JOB_FARMER', 'Farmer', '농부'), delegates=['smoked'], rat_trap_add=1, expedition=dict(loot_add=dict(ingredients=2))),
    dict(id='police', name=name('JOB_POLICE', 'Ex-cop', '전직 경찰'), guard_value=2, expedition=dict(raider_bonus=20)),
]
CATEGORY_NAMES = {k: name('CAT_' + k.upper(), en, ko) for k, en, ko in [
    ('tools', 'Tools', '도구'), ('survival', 'Survival gear', '생존 도구'), ('clothing', 'Clothing & bags', '의류·가방'),
    ('food', 'Food', '음식'), ('medical', 'Medicine', '의료'), ('material', 'Materials', '가공품'), ('power', 'Power', '전력'),
    ('smoked', 'Smoking', '훈제'), ('repair', 'Repairs', '수리'), ('salvage', 'Salvage', '해체')]}
NIGHT = dict(
    raid_check_hour=22,
    infected=dict(chance_per_trace=0.05, chance_max=0.9, base_chance_by_day=[[1, 5, 0.30], [6, 30, 0.45]], rain_mult=0.5,
                  strength_by_day=[[1, 2, 2], [3, 5, 4], [6, 7, 6], [8, 10, 8], [11, 15, 8], [16, 20, 10], [21, 25, 12], [26, 30, 14]], strength_per_5_trace=1,
                  final_night_bonus=6),   # 3.0.7 harder: chance +10%p, days 3-10 +1, final +6, raid hurts more
    raiders=dict(first_day=[8, 9], interval_days=[4, 6], strength_by_day=[[6, 10, 7], [11, 15, 8], [16, 20, 10], [21, 25, 13], [26, 30, 15]]),
    warning=dict(guard_minutes=60),
    night_work=dict(needs_light=True, until_hour=2),
    defense=dict(guard_value=1, guard_cap=4, sleeping_guards_need_alarm=True),
    outcomes=[
        dict(min_margin=2, result='perfect', trace=-2),
        dict(min_margin=0, result='held', guard_light_injury=0.3, defense_durability=-1, guard_health=-5),
        dict(min_margin=-2, result='partial', guard_injury=0.6, serious_share=0.25, infected_break_facilities=1, raider_steal=0.10, victim_health=-20),
        dict(min_margin=-99, result='breach', serious_injuries=[1, 2], storage_loss=0.25, break_facilities=[1, 2], morale=-10, victim_health=-50)],
    trace=dict(range=[0, 20], morning_decay=3, rain_extra_decay=2,
               sources=dict(fire_at_night=1, build=1, cooks_3_per_day=1, rat_trap_per_day=1, rotten_food_per_day=1, night_return=1, smash_choice=2)),
)
INJURIES = dict(
    light=dict(work_mult=0.9, heals_days=3, infection_chance_per_day=0.3, treatment='bandage'),
    serious=dict(work_mult=0.5, no_expedition=True, health_per_hour=-0.5, first_aid='splint', heals_days_with_splint=5,
                 infection_after_hours=24, infection_chance=0.5),
    infected=dict(health_per_hour=-1, sleep_gain_mult=0.5, cure=dict(disinfectant_days=3), collapse_after_days=3),
    cold=dict(sleep_gain_mult=0.5, no_expedition=True, rest_days=2),
    upset=dict(extra_water_per_hour=2, hours=12),
)
WEATHER = dict(prototype=dict(clear=65, rain=35), block_days=[1, 3],
               effects=dict(rain=dict(rain_collector='daily_rain', infected_chance_mult=0.5, trace_extra_decay=2, expedition_wet_unless='poncho')))
SCORE = dict(per_day=100, win=3000, signal=500, per_boarded=500, per_joined=200, per_death=-300,
             per_food_water=5, per_material=1, per_processed=3, per_blueprint=50,
             grades=[['S', 12000], ['A', 8000], ['B', 4000], ['C', 0]],
             prototype_grades=[['S', 6000], ['A', 5000], ['B', 3500], ['C', 0]],
             prototype_note='체험판·프로토타입(10일)은 같은 식에 날 수만 10일로 계산한다')

CONFIG['categories'] = CATEGORY_NAMES
UI = [
    ('REASON_HERO_STAYS', 'The crafter only goes when fewer than two companions can', '동료가 2명 이상 갈 수 있으면 주인공은 남는다'),
    ('REASON_HERO_AWAY', 'The crafter is out: nobody on the radio', '주인공이 외출 중이라 무전을 쓸 수 없다'),
    ('REASON_NOT_AT_BASE', 'Not at the base', '거점에 없음'),
    ('REASON_NO_MEDIC_NURSE', 'Needs a nurse or doctor', '간호사나 의사가 필요'),
    ('REASON_NO_MEDIC_MEDIC', 'Needs a nurse, doctor or the crafter', '간호사·의사·주인공이 필요'),
    ('REASON_NO_MEDIC_ANY', 'Nobody to do it', '할 사람이 없음'),
    ('TASK_TREAT', 'Treat {name} ({item})', '{name} 치료 ({item})'),
    ('TREAT_AMPUTATE', 'amputation', '절단'),
    ('WARN_NEEDS_TREAT', '{name} needs treating: {item}', '{name} 치료 필요: {item}'),
    ('WARN_TREATED_BY', '{who} treated {name} ({item})', '{who}이(가) {name}을(를) 치료했다 ({item})'),
    ('WARN_NO_RADIO', 'Radio call from the {place} team: nobody at the base to answer, they decide alone', '{place} 팀 무전: 거점에 받을 사람이 없어 팀이 알아서 판단했다'),
    ('WARN_CANT_WAKE', 'The crafter is out: nobody to wake everyone', '주인공이 없어 모두 깨울 수 없다'),
    ('ALERT_NO_HERO', 'The crafter is out: only those on watch will fight', '주인공이 외출 중이라 경비만 싸운다'),
    ('HERO_AWAY_BANNER', '{name} is out ({place}, {left}): no crafting, no radio, no waking', '{name} 외출 중 ({place}, {left}): 제작 멈춤 · 무전 못 받음 · 깨우기 불가'),
    ('RADIO_LOCKED', 'needs {item}', '{item} 필요'),
    ('MAKE_IT', 'Make {item}', '{item} 만들기'),
    ('USES', 'For', '쓰임'),
    ('USE_BUILD', 'build {list}', '짓기 {list}'),
    ('USE_CRAFT', 'craft {list}', '제작 {list}'),
    ('USE_RADIO', 'radio: {list}', '무전: {list}'),
    ('USE_SLOT', '{slot} slot', '{slot} 칸'),
    ('USE_GUARD', 'guard +{n}', '경비 +{n}'),
    ('USE_EXP', 'helps on expeditions', '원정에 도움'),
    ('USE_RAID', 'weakens a raid', '습격 약하게'),
    ('USE_SLEEP', 'a bed', '잠자리'),
    ('USE_TREAT', 'treatment', '치료'),
    ('USE_RESCUE', 'saving the fallen', '쓰러진 사람 살리기'),
    ('CARE_NEEDS', 'Needs {item}', '치료 필요: {item}'),
    ('EFFECT', 'Does', '효과'),
    ('FX_GARDEN', 'grows sprouts (2 days) or potatoes (4 days); 1 dirty water a day', '새싹(2일)·감자(4일) 재배, 하루 오염수 1'),
    ('FX_SIGNAL', 'send a signal in the evening: someone may answer and come (trace +2)', '저녁에 신호 보내기: 생존자가 응답해 찾아옴 (흔적 +2)'),
    ('FX_FORECAST', "tomorrow's weather", '내일 날씨 예보'),
    ('WARN_KNOCK', 'A knock at the door: {names} want in. They join the base', '문 두드리는 소리: {names}이(가) 거점에 합류했다'),
    ('WARN_SIGNAL_OK', 'Someone answered the signal: a survivor will come tomorrow around {time}', '신호에 응답이 왔다: 내일 {time}쯤 생존자가 찾아온다'),
    ('WARN_SIGNAL_NONE', 'No answer to the signal tonight (next time {p}%)', '오늘 밤은 응답이 없다 (다음엔 {p}%)'),
    ('WARN_HARVEST', 'Harvest from the vegetable bed: {item} {n}', '텃밭 수확: {item} {n}'),
    ('WARN_GARDEN_DRY', 'No dirty water for the vegetable beds: they did not grow today', '텃밭에 줄 오염수가 없어 오늘은 자라지 않았다'),
    ('TASK_SIGNAL', 'Send a signal', '신호 보내기'),
    ('ROOF', 'Roof', '옥상'),
    ('AREA_INSIDE', 'Top floor', '7층'),
    ('AREA_ROOF', 'Roof', '옥상'),
    ('PANEL_HIDE', 'Hide ▸', '접기 ▸'),
    ('PANEL_SHOW', '◂ Menu', '◂ 메뉴'),
    ('TOMORROW', 'tomorrow', '내일'),
    ('SIGNAL_BUTTON', 'Send a signal ({p}% answer)', '신호 보내기 (응답 {p}%)'),
    ('SIGNAL_VISITOR', 'A survivor is coming on day {d} around {time}', '{d}일째 {time}쯤 생존자가 온다'),
    ('GARDEN_PLOT', 'Bed {n}', '텃밭 {n}'),
    ('GARDEN_EMPTY', 'empty', '비어 있음'),
    ('GARDEN_GROWING', '{crop} {d}/{days} days', '{crop} {d}/{days}일'),
    ('PLANT', 'Sow {crop}', '{crop} 심기'),
    ('CROP_SPROUTS', 'Sprouts', '새싹'),
    ('CROP_POTATO', 'Potatoes', '감자'),
    ('ARRIVALS_SOON', 'Alone for now. Someone may come by in the afternoon', '아직 혼자다. 오후에 누군가 찾아올지도 모른다'),
    ('REASON_NO_TOWER', 'Needs a comms tower', '통신탑 필요'),
    ('REASON_SIGNAL_DONE', 'Already signalled today', '오늘은 이미 신호를 보냄'),
    ('REASON_SIGNAL_WAIT', 'Someone is already on the way', '이미 누가 오는 중'),
    ('REASON_SIGNAL_HOURS', 'Only 18:00-22:00', '18~22시에만'),
    ('REASON_FULL', 'No room for more people', '더 받을 자리가 없음'),
    ('REASON_NO_SEEDS', 'No seeds', '씨앗 없음'),
    ('REASON_BUSY', 'Already in use', '이미 쓰는 중'),
    ('GUARD_KEPT', 'Back on watch when home', '돌아오면 다시 경비'),
    ('STOCK_FOOD', 'Food & water', '음식·물'),
    ('STOCK_MATERIAL', 'Materials', '제작 재료'),
    ('STOCK_MEDICAL', 'Medical', '의약품'),
    ('STOCK_GEAR', 'Tools & gear', '도구·장비'),
    ('STOCK_OTHER', 'Other', '기타'),
    ('FX_STATION', 'lets you make {list}', '만들 수 있게 됨: {list}'),
    ('FX_DEFENSE', 'night defense +{n}', '밤 방어 +{n}'),
    ('FX_INF_STRENGTH', 'infected strength {n}', '감염체 강도 {n}'),
    ('FX_GUARD_BONUS', 'guards +{n}', '경비 방어 +{n}'),
    ('FX_GUARD_MULT', 'guards x{n}', '경비 방어 ×{n}'),
    ('FX_ALARM', 'everyone wakes and fights when a raid comes', '습격 때 모두 저절로 깨어 싸움'),
    ('FX_WARNING', 'hear raids {h}h early', '습격을 {h}시간 먼저 알아챔'),
    ('FX_DURABILITY', 'wears down after {n} raids held', '습격을 {n}번 막으면 닳아 없어짐'),
    ('FX_BREAKS', 'breaks after {n} raids', '습격 {n}번 뒤 망가짐'),
    ('FX_DAILY', 'every day {items}', '매일 {items}'),
    ('FX_DAILY_RAIN', 'rainy days {items}', '비 오는 날 {items}'),
    ('FX_BED', 'a bed for one (sleep +{n})', '1명 잠자리 (수면 회복 +{n})'),
    ('FX_STORAGE', 'storeroom +{n} slots', '창고 +{n}칸'),
    ('FX_LIGHT', 'light at night (work after dark, keeps warm)', '밤 불빛 (밤에 일하기, 추위 막기)'),
    ('FX_FUEL', 'burns {n} fuel a night', '밤마다 연료 {n}'),
    ('FX_HEAL', 'injuries heal x{n}', '부상 회복 ×{n}'),
    ('FX_TRACE', 'trace +{n} a day (more raids)', '흔적 하루 +{n} (습격 확률 ↑)'),
    ('STATUS_NIGHT', 'Tonight: infected {p}%, strength {st} vs defense {d}', '오늘 밤: 감염체 {p}% · 강도 {st} vs 방어 {d}'),
    ('STATUS_RAIDERS', '+ raiders (strength {st})', '+ 약탈자 (강도 {st})'),
    ('RADIO_PAUSED', '(time stopped)', '(시간 멈춤)'),
    ('CARE_TREAT', 'Treat', '치료하기'),
    ('CARE_QUEUED', 'in the queue', '대기열에 있음'),
    ('CARE_DONE_TODAY', 'Infected: dosed today ({n}/{m})', '감염: 오늘 치료함 ({n}/{m})'),
    ('REASON_AMPUTATED', "Can't go out any more", '더는 원정을 못 감'),
    ('REASON_RISKY', "They won't go there without gear", '장비 없이는 거기 안 간다'),
    ('REASON_PREPAY', 'Wants {item} first', '{item}을(를) 먼저 원한다'),
    ('REASON_ALONE_USED', 'Already used the radio today', '오늘은 무전을 이미 썼다'),
    ('REASON_ALONE_HOURS', 'The radio works 08:00-16:00', '무전은 08~16시에만'),
    ('REASON_PICK_CONTACT', 'Pick someone on the radio', '무전 상대를 고르세요'),
    ('REASON_CONTACT_OUT', 'Someone is already out for you', '이미 나간 사람이 있음'),
    ('COLLAPSE_WEAK', 'weakness', '쇠약'), ('COLLAPSE_BLEED', 'bleeding', '출혈'), ('COLLAPSE_INFECTION', 'infection shock', '감염 쇼크'),
    ('COLLAPSE_COLD', 'hypothermia', '저체온'), ('COLLAPSE_POISON', 'poisoning', '중독'), ('COLLAPSE_CRUSH', 'trapped', '깔림'),
    ('CAUSE_AFTEREFFECT', 'too many close calls', '후유증 누적'), ('CAUSE_TURNED', 'turned', '변이'), ('CAUSE_RAID', 'killed in the raid', '습격'),
    ('WARN_COLLAPSED_CAUSE', '{name} collapsed ({cause}). {h} to save them', '{name}이(가) 쓰러졌다 ({cause}). {h} 안에 살려야 한다'),
    ('WARN_REVIVED_BY', '{who} saved {name} ({item})', '{who}이(가) {name}을(를) 살렸다 ({item})'),
    ('WARN_REVIVE_FAILED', '{who} tried to save {name} and failed', '{who}이(가) {name}을(를) 살리려 했지만 실패했다'),
    ('WARN_FREED', '{name} was pulled out of the rubble', '{name}을(를) 잔해에서 꺼냈다'),
    ('WARN_DIED', '{name} died ({cause})', '{name}이(가) 죽었다 ({cause})'),
    ('WARN_AFTEREFFECT', "{name}'s max health is now {n}", '{name}의 최대 건강이 {n}(으)로 줄었다 (후유증)'),
    ('WARN_BITTEN', '{name} was bitten! 48h to treat it', '{name}이(가) 물렸다! 48시간 안에 처치해야 한다'),
    ('WARN_AMPUTATED', "The nurse amputated {name}'s arm. Alive, but no more expeditions", '간호사가 {name}의 팔을 절단했다. 살았지만 다시는 원정을 못 간다'),
    ('WARN_TURNED', '{name} turned. The infected are stronger tonight', '{name}이(가) 변이했다. 오늘 밤 감염체가 더 강하다'),
    ('WARN_CRUSHED', '{name} is trapped under the rubble', '{name}이(가) 무너진 잔해에 깔렸다'),
    ('WARN_JOINED', '{name} ({job}) joined the base', '{name}({job})이(가) 거점에 합류했다'),
    ('WARN_GEAR_WORN', "{name}'s {item} needs repair", '{name}의 {item} 수리 필요'),
    ('WARN_GEAR_BROKE', "{name}'s {item} broke", '{name}의 {item}이(가) 망가졌다'),
    ('WARN_REPAIRED', '{name} repaired the {item}', '{name}이(가) {item}을(를) 고쳤다'),
    ('WARN_ALONE', 'Everyone is gone. Only the radio is left', '모두 떠났다. 남은 건 무전기뿐이다'),
    ('WARN_CONTACT_LEFT', '{contact} set out for {place}', '{contact}이(가) {place}(으)로 출발했다'),
    ('WARN_CONTACT_BACK', '{contact} left supplies at {where}', '{contact}이(가) {where}에 물자를 두고 갔다'),
    ('WARN_CONTACT_VANISHED', '{contact} vanished with the haul', '{contact}이(가) 물자를 들고 사라졌다'),
    ('WARN_CONTACT_SPY', 'That voice was a raider scout. They know where we are', '그 목소리는 약탈자 정탐꾼이었다. 거점 위치가 알려졌다'),
    ('WARN_TRADED', 'Trade done: {give} for {get}', '교환 완료: {give} → {get}'),
    ('WARN_NOT_ANSWERED', 'No answer on the radio: trust -5', '무전에 답하지 않았다: 믿음 -5'),
    ('RESULT_HERO_DIED', 'The crafter is gone. The base falls silent', '주인공이 쓰러졌다. 거점은 끝났다'),
    ('UI_HERO_NAME', 'Your name', '주인공 이름'), ('UI_START', 'Start', '시작'), ('UI_RANDOM_NAME', 'Random', '무작위'),
    ('UI_START_INFO', 'You are the crafter on the roof. You make everything; your companions go out, guard and cook.',
     '당신은 옥상 공방의 기술자입니다. 제작은 모두 당신이 하고, 동료는 원정·경비·밥을 맡습니다.'),
    ('SLOT_WEAPON', 'Weapon', '무기'), ('SLOT_CLOTHING', 'Clothes', '옷'), ('SLOT_BAG', 'Bag', '가방'), ('SLOT_TOOL', 'Tool', '도구'),
    ('SLOT_TOOL2', 'Tool 2', '도구2'), ('GEAR_REMOVE', 'Take off', '빼기'), ('GEAR_REPAIR', 'Repair ({cost})', '수리 ({cost})'),
    ('TASK_REPAIR', 'Repair {item}', '{item} 수리'), ('TASK_SETUP', 'needs the crafter to set up', '주인공이 자리 잡아야 함'),
    ('WORK_DELEGATE', 'Hand over', '맡기기'), ('CRAFT_LIFE', 'companions can make', '동료도 만듦'),
    ('UI_HERO', 'crafter', '주인공'), ('UI_MAXHP', 'max {n}', '최대 {n}'), ('UI_BITTEN', 'bitten {h}', '물림 {h}'),
    ('UI_GOLDEN', '{cause}, {h} left', '{cause}, {h} 남음'), ('UI_AMPUTATED', 'one arm', '한 팔'),
    ('ALONE_TITLE', 'Radio errands (you are alone)', '무전 원정 (혼자 남음)'),
    ('ALONE_INFO', 'Once a day, 08:00-16:00. Pick who, where and on what terms. Trust 60+ and they may join.',
     '하루 한 번, 08~16시. 상대·장소·조건을 고른다. 믿음이 60을 넘으면 합류할 수도 있다.'),
    ('ALONE_TRUST', 'trust {n}', '믿음 {n}'), ('ALONE_SHARE', 'Share', '몫'),
    ('SHARE_MANY', 'Generous (keep 30%)', '많이 (내 몫 30%)'), ('SHARE_HALF', 'Half', '반반'), ('SHARE_FEW', 'Stingy (keep 80%)', '적게 (내 몫 80%)'),
    ('ALONE_LEND', 'Lend gear', '장비 빌려주기'), ('LEND_NONE', 'Nothing', '안 빌려줌'),
    ('ALONE_MEET', 'Drop point', '만날 곳'), ('MEET_BASE', 'Base (they learn where)', '거점 (위치 알려 줌)'), ('MEET_MIDWAY', 'Halfway', '중간 지점'),
    ('ALONE_SEND', 'Send over the radio', '무전으로 맡기기'), ('ALONE_TRADE', 'Trade {give} for {get}', '{give} → {get} 교환'),
    ('ALONE_OUT', '{contact}: {place}', '{contact}: {place}'), ('WHERE_BASE', 'the stairwell door', '계단실 문 앞'), ('WHERE_MIDWAY', 'the halfway point', '중간 지점'),
    ('REPORT_CONTACT_TITLE', '{contact} came back from {place}', '{contact}이(가) {place}에서 돌아왔다'),
    ('REPORT_YOUR_SHARE', 'Your share', '내 몫'), ('REPORT_JOINED', '{name} joined the base', '{name}이(가) 합류했다'),
    ('REPORT_LENT_LOST', 'The lent {item} did not come back', '빌려준 {item}은(는) 돌아오지 않았다'),
    ('RADIO_EFFECT_TRUST', 'trust {n}', '믿음 {n}'),
]
for k, en, ko in UI:
    txt(k, en, ko)

files = dict(items=dict(list=ITEMS), facilities=dict(list=FAC), recipes=dict(list=REC), locations=LOCS, events=EVENTS,
             config=CONFIG, jobs=dict(list=JOBS), night=NIGHT, injuries=INJURIES, weather=WEATHER, score=SCORE)
for k, v in files.items():
    v = dict(v); v['_source'] = 'Obsidian rooftop-haven/04-수치설계 (2026-11-18). Edit numbers here; the notes are the design record.'
    with open(os.path.join(OUT, k + '.json'), 'w', encoding='utf-8') as f:
        json.dump(v, f, ensure_ascii=False, indent='\t'); f.write('\n')
import csv
csv_path = sys.argv[2]
rows = list(csv.reader(open(csv_path, encoding='utf-8')))
head, body = rows[0], rows[1:]
keys = {r[0] for r in body}
for k, (en, ko) in T.items():
    if k not in keys: body.append([k, en, ko])
    else:
        for r in body:
            if r[0] == k: r[1], r[2] = en, ko
with open(csv_path, 'w', encoding='utf-8', newline='') as f:
    w = csv.writer(f, lineterminator='\n'); w.writerow(head); w.writerows(body)
print(len(ITEMS), 'items', len(FAC), 'facilities', len(REC), 'recipes', len(T), 'translation keys')
