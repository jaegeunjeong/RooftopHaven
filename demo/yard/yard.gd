class_name Yard
extends Node2D
## Trial of the new concept: an abandoned garage on the ground. Send people out for materials
## by day, build, guard at night, mend the truck and get away (12/30). There is no last day: raids grow.
## Not wired to the main game. Run: res://demo/yard/yard.tscn
## Map 960x700 seen through 960x540 (28px top bar, 48px bottom bar): one map, scroll freely.
## `-- --bot=idle|home|one|two|all --seed=N` plays by itself and prints the result
## (home: builds and guards, sends nobody; one, two, all: how many go out each morning).

const ART := "res://art/yard/"
const PEOPLE := "res://art/characters/"
const LEVELS: Array[String] = ["old", "wood", "plate", "wire", "concrete", "shock"]
const HERO := "res://art/characters/hero/"
## Real seconds per game hour: by day, while a raid is on, and in a quiet night (busy hero or not).
const HOUR_DAY := 14.0
const HOUR_RAID := 20.0
const HOUR_BUSY := 8.0
const HOUR_QUIET := 3.5
const START := 7.0
const DUSK := 20.0
const DAWN := 29.0                       # 05:00: the infected leave
const NEXT := 30.0                       # 06:00: the next day begins
const LAST_LEAVE := 14.0                 # nobody sets out after this
const TOP := 28.0
const BOTTOM := 48.0
const MAX_HP: Array[float] = [75.0, 140.0, 215.0, 310.0, 430.0, 520.0]
## Work on a fence piece, by its level: -1 broken, 0 the old fence, 1 boards, 2 plates, 3 barbed wire, 4 concrete, 5 live wires.
const STEPS: Array[Dictionary] = [
	{"name": "다시 세우기", "cost": {"wood": 2}, "secs": 5.0, "info": ""},
	{"name": "판자로 보강하기", "cost": {"wood": 2}, "secs": 5.0, "info": "두 배 가까이 버틴다"},
	{"name": "철판 덧대기", "cost": {"scrap": 2, "wood": 1}, "secs": 6.0, "info": "판자보다 1.5배 버틴다"},
	{"name": "철조망 두르기", "cost": {"scrap": 1, "rope": 1}, "secs": 6.0, "info": "더 버티고, 울타리를 치는 감염체가 다친다"},
	{"name": "콘크리트로 받치기", "cost": {"cement": 2, "scrap": 2}, "secs": 9.0, "info": "철조망보다 1.4배 버틴다. 시멘트는 철물점에 많다"},
	{"name": "전기 통하게 하기", "cost": {"wire": 1, "parts": 1}, "secs": 9.0, "info": "울타리를 치는 감염체가 크게 다치고 잠깐 굳는다"},
]
const LOOKS: Array[String] = ["부서짐", "낡은 울타리", "판자", "철판", "철조망", "콘크리트", "전기 울타리"]
const TOWER_COST := {"wood": 4, "scrap": 1}
const TOWER_SECS := 9.0
## Towers after the first wooden one: how they are made better, and what each step is worth.
const TOWER_STEPS: Array[Dictionary] = [
	{"name": "철판 두르기", "cost": {"plate": 1, "scrap": 3}, "secs": 9.0, "info": "위에서 1.3배 세게, 더 멀리 쏜다. 잘 부서지지 않는다"},
	{"name": "탐조등 달기", "cost": {"wire": 1, "parts": 2}, "secs": 10.0, "info": "습격 때 비춘 감염체가 느려지고 1.25배 아프게 맞는다"},
]
const TOWER_LOOKS: Array[String] = ["망루 자리", "나무 망루", "철판 망루", "탐조등 망루"]
const TOWER_REACH: Array[float] = [340.0, 340.0, 420.0, 420.0]
const TOWER_MIGHT: Array[float] = [1.0, 1.0, 1.3, 1.3]
const DAZZLED := 0.6                     # how fast they still walk in the beam
const LIT := 1.25                        # and how much harder they are hit
## How many come, against the first balance (12/31: too easy at 1.0).
const HARD := Vector2(1.0, 1.6)          # on the second day, and from the eighth on
const HARD_LATE := 0.07                 # more for each day after the eighth
const HARD_LAST := 1.3                   # the three waves at the end come close together
const FIX_COST := {"wood": 1}
const FIX_SECS := 3.0
const FIX_HP := 70.0
const BOLTS := 8
## Made at the bench.
const CRAFT: Array[Dictionary] = [
	{"id": "bolts", "at": "bench", "plan": "crossbow", "name": "볼트 8개", "cost": {"scrap": 1}, "secs": 4.0, "info": "석궁에 쓴다. 없으면 쏘지 못한다"},
	{"id": "fire", "at": "bench", "name": "화염병 2개", "cost": {"cloth": 1, "fuel": 1}, "secs": 5.0, "info": "밤에 길바닥에 던진다"},
	{"id": "pipe", "at": "bench", "name": "쇠파이프", "cost": {"scrap": 2}, "secs": 5.0, "info": "단단한 근접 무기"},
	{"id": "spear", "at": "bench", "name": "긴 창", "cost": {"wood": 1, "scrap": 1}, "secs": 6.0, "info": "울타리 너머로 찌른다. 덜 다친다"},
	{"id": "crossbow", "at": "bench2", "plan": "crossbow", "name": "석궁과 볼트 8개", "cost": {"wood": 2, "scrap": 2, "rope": 1}, "secs": 9.0, "info": "멀리서 쏜다. 볼트가 든다"},
	{"id": "cans", "at": "bench", "once": true, "name": "깡통 경보기", "cost": {"scrap": 1, "rope": 1}, "secs": 5.0, "info": "습격 30분 전에 방향과 수를 알리고, 자는 사람도 깨운다"},
	{"id": "armor", "at": "bench2", "plan": "armor", "name": "누빈 작업복", "cost": {"cloth": 3, "rope": 1}, "secs": 9.0, "info": "입은 사람은 35% 덜 다친다"},
	{"id": "steel", "at": "bench2", "plan": "steel", "once": true, "name": "강철 망치", "cost": {"scrap": 4, "parts": 1}, "secs": 10.0, "info": "만들고 고치는 일이 1.5배 빨라진다"},
	{"id": "tips", "at": "bench2", "plan": "tips", "once": true, "name": "쇠촉 틀", "cost": {"scrap": 3, "parts": 1}, "secs": 9.0, "info": "볼트의 공격력 17 → 24"},
	{"id": "edge", "at": "bench2", "plan": "edge", "once": true, "name": "숫돌 바퀴", "cost": {"scrap": 3, "wood": 1}, "secs": 9.0, "info": "모든 근접 무기가 25% 강해진다"},
	{"id": "filter", "at": "bench2", "plan": "filter", "once": true, "name": "정수 필터", "cost": {"cloth": 1, "parts": 1}, "secs": 8.0, "info": "빗물통마다 물 +1"},
	{"id": "bat", "at": "bench", "name": "나무 방망이", "cost": {"wood": 2}, "secs": 4.0, "info": "약하지만 고철이 안 든다"},
	{"id": "hatchet", "at": "bench", "name": "손도끼", "cost": {"wood": 1, "scrap": 3}, "secs": 7.0, "info": "근접 무기 중 가장 아프다"},
	{"id": "plate", "at": "bench2", "name": "철판", "cost": {"scrap": 4}, "secs": 9.0, "info": "고철을 두드려 편다. 트럭에 쓴다"},
	{"id": "hone", "at": "bench", "name": "무기 손질", "cost": {"scrap": 1}, "secs": 10.0, "info": "하루에 한 번. 내일 아침까지 모두 20% 세진다"},
]
## Blueprints: found on expeditions, in any order. Each opens something new.
const PLANS := {
	"crossbow": {"name": "석궁", "icon": "crossbow", "info": "기계 작업대에서 석궁을, 작업대에서 볼트를 만들 수 있다"},
	"armor": {"name": "누빈 작업복", "icon": "padded_workwear", "info": "기계 작업대에서 몸을 지키는 옷을 만들 수 있다"},
	"steel": {"name": "강철 망치", "icon": "hammer", "info": "기계 작업대에서 일을 빨리 하는 망치를 만들 수 있다"},
	"tips": {"name": "쇠촉 틀", "icon": "bolts", "info": "기계 작업대에서 볼트를 더 아프게 만들 수 있다"},
	"edge": {"name": "숫돌 바퀴", "icon": "hatchet", "info": "기계 작업대에서 무기 날을 세울 수 있다"},
	"filter": {"name": "정수 필터", "icon": "water_filter", "info": "기계 작업대에서 빗물통을 강화할 수 있다"},
	"shock": {"name": "전기 울타리", "icon": "wiring", "info": "콘크리트 울타리에 전기를 통하게 할 수 있다. 습격하는 밤마다 연료 1을 쓴다"},
	"lure": {"name": "라디오 미끼", "icon": "radio_lure", "info": "정문이 아닌 울타리 한 칸에 달면 소리를 듣고 감염체 셋 중 둘이 그 칸으로 몰린다. 거기에 함정과 경비를 모으자"},
}
const PLAN_LUCK := {"store": 0.35, "mall": 0.5, "hardware": 0.6, "gas": 0.5, "junk": 0.8}
## Set up at one piece of the fence.
const TRAPS := {
	"nails": {"name": "못 판자 깔기", "cost": {"wood": 1, "scrap": 1}, "secs": 5.0, "uses": 10},
	"spikes": {"name": "가시 말뚝 박기", "cost": {"wood": 3}, "secs": 6.0, "uses": 30},
	"lure": {"name": "라디오 미끼 달기", "cost": {"scrap": 1, "parts": 1}, "secs": 5.0, "uses": 0},
}
const WEAPONS := {
	"bat": {"name": "나무 방망이", "dmg": 11.0, "cool": 1.0, "reach": 76.0},
	"pipe": {"name": "쇠파이프", "dmg": 15.0, "cool": 1.0, "reach": 76.0},
	"hatchet": {"name": "손도끼", "dmg": 18.0, "cool": 1.1, "reach": 76.0},
	"spear": {"name": "긴 창", "dmg": 16.0, "cool": 1.1, "reach": 104.0},
	"crossbow": {"name": "석궁", "dmg": 17.0, "cool": 1.6, "reach": 310.0},
	"hammer": {"name": "망치", "dmg": 12.0, "cool": 0.95, "reach": 76.0},      # the hero's tool: for work, never for a fight
}
## What each companion is good for at home: shown in their menu, when they turn up, and when they are sent away.
const ROLES := {
	"seoyeon": {"job": "간호사", "does": "정비소에 있으면 누운 사람이 1.5배 빨리 낫고, 상처를 감싸면 체력이 30 회복된다", "lost": "누운 사람이 천천히 낫는다"},
	"harin": {"job": "육상 선수", "does": "습격 때 다른 사람보다 1.4배 빨리 뛴다", "lost": "습격 때 빨리 뛰어갈 사람이 없다"},
	"minjun": {"job": "소방관", "does": "깨어 있으면 기술자를 도와 짓고 고치는 일이 20% 빨라진다", "lost": "짓고 고치는 일이 느려진다"},
	"taeo": {"job": "산사람", "does": "망루에 경비를 세우면 습격을 1시간 전에 보고 모두 깨운다", "lost": "망루에서 미리 봐 줄 사람이 없다"},
}
const SHOCK := 7.0                       # from a live fence, each time one of them strikes it
const NURSE := 1.5
const NURSED := 30.0                     # a bandage by the nurse
const HELP := 1.2
const SWIFT := 1.4
## Companions. One is there from the start, the others turn up; four at most.
const FOLK := {
	"seoyeon": {"title": "서연", "weapon": "bat", "says": "간호사였어요. 다친 사람은 제가 볼게요."},
	"harin": {"title": "하린", "weapon": "pipe", "says": "육상 선수였어요. 뛰는 건 자신 있어요."},
	"minjun": {"title": "민준", "weapon": "hatchet", "says": "소방서에 있었습니다. 힘쓰는 일은 맡겨 주세요."},
	"taeo": {"title": "태오", "weapon": "spear", "says": "산에서 지냈어. 창 하나면 충분해."},
}
const CREW_MAX := 4
const MEET := 0.12                       # a team happens on someone who wants to come along
const JOIN := 0.2                        # someone helped wants to stay
const TRADER_FROM := 7                   # the day from which the trader may come by
const TRADER_AT := Vector2(500, 638)
const WORTH := {"food": 2.0, "water": 2.0, "wood": 1.0, "scrap": 1.5, "cloth": 2.0, "rope": 2.0, "fuel": 3.0, "parts": 4.0}
## What someone in need gives in return, besides what the place itself has.
const THANKS: Array[Dictionary] = [{"food": 5, "water": 4}, {"parts": 3, "scrap": 3}, {"cloth": 4, "rope": 2}, {"scrap": 7, "wood": 4}, {"fuel": 3, "food": 3}]
const NO_WEAPON := "망치로는 싸울 수 없다. 작업대에서 무기를 만들자. 만들면 X로 바꿔 든다."
const NEAR := 62.0                       # how close the hero must stand to work on something
const ROAD_END := 860.0                  # the far side of the road, where they come from
const GATE_OUT := Vector2(420, 640)
const NAMES := {"food": "식량", "water": "물", "wood": "목재", "scrap": "고철", "cloth": "천", "rope": "끈", "fuel": "연료", "parts": "부품", "bolts": "볼트", "fire": "화염병",
		"tire": "바퀴", "battery": "배터리", "engine": "엔진", "wire": "배선", "plate": "철판", "cement": "시멘트"}
const RARE: Array[String] = ["bolts", "cement"]          # shown only once there is one
const FOR_CAR: Array[String] = ["tire", "plate", "battery", "wire", "engine"]   # only for the truck: on a strip of their own
const ICONS := {"food": "canned_food", "water": "bottled_water", "fire": "firebomb", "engine": "engine_part", "wire": "wiring", "plate": "metal_plate"}
## The truck: what each step needs, what it gives.
const CAR: Array[Dictionary] = [
	{"name": "바퀴 달고 차체 펴기", "cost": {"tire": 2, "plate": 2, "scrap": 6, "parts": 2}, "secs": 16.0, "done": "차가 네 바퀴로 섰다!", "from": "바퀴는 폐차장에 하나, 주유소 두 번째 방문에 하나 있다. 철판은 철물점에서 나오고 기계 작업대에서도 만든다."},
	{"name": "배터리와 배선 잇기", "cost": {"battery": 1, "wire": 3, "parts": 3, "rope": 2}, "secs": 16.0, "done": "전조등이 켜졌다! 밤에 앞길을 비춘다.", "from": "배터리는 폐차장을 두 번째 뒤질 때 꼭 나온다. 배선은 주유소에 있고, 의류 상가에도 조금 있다."},
	{"name": "엔진 살리기", "cost": {"engine": 2, "parts": 5, "scrap": 6, "fuel": 1}, "secs": 20.0, "done": "엔진이 돈다! 이제 짐과 연료만 채우면 떠날 수 있다.", "from": "엔진 부품은 폐차장과 철물점을 세 번째 뒤질 때 꼭 하나씩 나온다."},
	{"name": "연료 채우고 짐 싣기", "cost": {"fuel": 8, "food": 8, "water": 8, "cloth": 4}, "secs": 14.0, "done": "떠날 준비가 끝났다! 트럭을 눌러 시동을 걸자.", "from": "연료는 주유소에, 천은 의류 상가에 많다."},
]
## The road out: starting the engine calls everything within earshot. Hours from the start, how many.
const LAST_STAND: Array[Vector2] = [Vector2(0.4, 8), Vector2(1.5, 10), Vector2(2.8, 13)]
## Places open one after another: coming back from the second shows the way to the first.
const ROADS := {"mall": "store", "gas": "hardware", "junk": "gas"}
const CAR_FIX := {"scrap": 2}
const MEND := {"cloth": 1}
const BOUND := 18.0                      # what a bandage gives back, once a day
const WRAP := {"cloth": 2}               # for the knee
## Everyone gets hungry and thirsty by the hour, more so on the road, and helps themselves at home.
const NEED := 0.025
const MEAL := 0.6
const COLD := 0.45                       # a cold tin; a hot meal at the stove gives 0.85
const RAIN := 2                          # water in the barrel every morning
## Where people can be sent: hours there and back, what one trip of two brings (least, most).
const PLACES := {
	"store": {"name": "편의점", "icon": "store", "map": Vector2(122, 232), "hours": 4.0, "danger": 0,
			"info": "가깝다. 먹을 것과 물이 남아 있다.", "loot": {"food": Vector2i(6, 8), "water": Vector2i(4, 5), "cloth": Vector2i(1, 1), "rope": Vector2i(1, 1), "scrap": Vector2i(1, 2), "wood": Vector2i(2, 3)}},
	"mall": {"name": "의류 상가", "icon": "mall", "map": Vector2(317, 73), "hours": 5.0, "danger": 0,
			"info": "천과 끈이 많다. 치료와 화염병에 쓴다.", "loot": {"cloth": Vector2i(4, 5), "rope": Vector2i(3, 4), "wood": Vector2i(5, 7), "food": Vector2i(1, 2)}},
	"hardware": {"name": "철물점", "icon": "hardware", "map": Vector2(143, 83), "hours": 6.0, "danger": 1,
			"info": "목재와 고철, 시멘트. 울타리를 쌓을 재료다.", "loot": {"wood": Vector2i(17, 20), "scrap": Vector2i(5, 7), "parts": Vector2i(1, 2), "rope": Vector2i(1, 2), "cement": Vector2i(4, 6)}},
	"gas": {"name": "주유소", "icon": "gas", "map": Vector2(567, 245), "hours": 6.0, "danger": 1,
			"info": "연료와 부품. 운이 좋으면 배터리도 있다.", "loot": {"fuel": Vector2i(4, 5), "water": Vector2i(2, 3), "food": Vector2i(2, 3), "scrap": Vector2i(2, 4), "parts": Vector2i(1, 2), "wood": Vector2i(2, 3)}},
	"junk": {"name": "폐차장", "icon": "junkyard", "map": Vector2(547, 79), "hours": 8.0, "danger": 2,
			"info": "멀고 위험하다. 차에 달 바퀴와 부품이 있다.", "loot": {"scrap": Vector2i(8, 11), "parts": Vector2i(3, 4), "wood": Vector2i(5, 7), "cement": Vector2i(1, 3)}},
}
## The events of the expeditions are in events.gd.
const TOWER_Y := 568.0
## Wreckage the wind and the nights leave in the yard: the hero takes it apart by day.
const HEAPS := {
	"wood": {"name": "널빤지 더미", "gives": {"wood": 3}, "secs": 9.0},
	"scrap": {"name": "고철 더미", "gives": {"scrap": 2}, "secs": 9.0},
	"rags": {"name": "짐 꾸러미", "gives": {"cloth": 1, "rope": 1}, "secs": 8.0},
}
const NOWHERE := Vector2(-999, -999)
const TOWER_HP: Array[float] = [70.0, 70.0, 150.0, 150.0]
const LIFT := 72.0
## Where feet cannot go: walls, furniture, the truck, the fence. Feet areas, not whole pictures.
const CELL := 10
const SOLID: Array[Rect2] = [
	Rect2(0, 0, 722, 168), Rect2(0, 168, 14, 216), Rect2(702, 0, 32, 384),                 # garage walls
	Rect2(0, 340, 272, 44), Rect2(434, 340, 288, 44),                                    # front wall
	Rect2(734, 0, 226, 278), Rect2(950, 278, 10, 420), Rect2(0, 384, 10, 316),               # truck, outer walls
	Rect2(0, 592, 960, 268),                                                             # fence and road
]
const DAY := Color(1.0, 0.97, 0.90)
const EVENING := Color(0.86, 0.62, 0.48)
const NIGHT := Color(0.46, 0.49, 0.62)


## One piece of the line, 0-7; 3 is the gate. How well it holds shows only in how it looks.
class Slot extends RefCounted:
	var index := 0
	var level := 0
	var hp := 0.0
	var sprite: Sprite2D
	var shake := 0.0
	var hit_at := -100.0
	var open := false                        # the gate, while someone walks through
	var fall_t := 99.0                       # seconds since it came down, for the collapse
	var fell := ""
	var traps := {}                      # nails, spikes -> uses left; both can stand at one piece
	var trap_art: Array[Sprite2D] = []
	var lure := false
	var lure_art: Sprite2D
	var extra := 0.0                     # from work done with a sure hand

	func max_hp() -> float:
		return MAX_HP[level] + extra if level >= 0 else 1.0

	## 0 sound, 1 battered, 2 torn open, 3 about to go, 4 broken: told by looks, sway and shouts.
	func stage() -> int:
		if level < 0:
			return 4
		var k := hp / max_hp()
		return 0 if k > 0.78 else (1 if k > 0.52 else (2 if k > 0.26 else 3))

	func rect() -> Rect2:
		return Rect2(index * 120.0 + 2, 540, 116, 62)

	func title() -> String:
		return "정문" if index == 3 else "울타리 %d" % (index + 1 if index < 3 else index)

	func art() -> String:
		var base := "gate_" if index == 3 else "fence_"
		if open and level >= 0:
			return "gate_open"
		return base + "broken" if level < 0 else "%s%s_%d" % [base, LEVELS[level], stage() + 1]

	func work_at() -> Vector2:
		return Vector2(index * 120.0 + 34, 576)

	func guard_at() -> Vector2:
		return Vector2(index * 120.0 + 84, 578)


var slots: Array[Slot] = []
var towers: Array[bool] = [false, false, false]
var tower_men: Array[YardActor] = [null, null, null]
var tower_at: Array[Vector2] = [NOWHERE, NOWHERE, NOWHERE]     # where the player marked one out
var tower_lv: Array[int] = [0, 0, 0]      # 1 wood, 2 plates, 3 with a searchlight
var tower_hp: Array[float] = [0.0, 0.0, 0.0]
var _tower_bits: Array[Array] = [[], [], []]                   # its lamp
var facs: Array[YardFacility] = []
var heaps: Array[Node2D] = [null, null, null]                  # wreckage lying in the yard
var honed := 0                           # the day the weapons were last seen to
var _stray_at := 99.0                    # hour at which a few wander up the road in daylight
var powered := false                     # tonight the live fences are on
var _spotted := -1                       # the wave Taeo saw from the tower
var _beat := 0.0                         # the hammer's rhythm, 0-1
var _tapped := false
var _doing := {}                         # the job under the hammer
var _hits := 0
var _ring := 0.0                         # how fresh the last good blow is
var plans: Array[String] = []            # blueprints in hand
var made: Array[String] = []             # one-off upgrades already built
var armors := 0                          # padded suits nobody wears yet
var placing := ""                        # what the player is choosing a place for
var _start_at := {}                      # begin this job as soon as the hero gets there
var _begged := false
const NO_HAMMER := "망치를 들어야 일할 수 있다. X로 바꿔 들자."
var gear := ""                           # the weapon the hero owns; hero.weapon says what is in hand
var _wake: YardActor                     # the sleeper the hero is on the way to
var _build_button: Button
var people: Array[YardActor] = []
var foes: Array[YardActor] = []
var shots: Array[Dictionary] = []
var chips: Array[Dictionary] = []
var stock := {"food": 8, "water": 8, "wood": 24, "scrap": 10, "cloth": 4, "rope": 2, "fuel": 1, "parts": 0, "bolts": 0, "fire": 0, "tire": 0, "battery": 0, "engine": 0, "wire": 0, "plate": 0, "cement": 0}
var day := 1
var trips: Array[Dictionary] = []        # {"place", "who", "state", "left_at", "back", "call_at", "call", "more", "notes"}
var flags := {}                          # what the events left behind: true, or the day it lasts to
var later: Array[Dictionary] = []        # {"day", "gives", "news", "say"}: comes back on a later morning
var luck := {}                           # place -> how much better it is from now on
var _seen := {}                          # place -> events it has had
var open_places: Array[String] = ["store", "hardware"]
var _road_heard := false                 # the comms tower tells of one road, once
var leaving := false                     # the engine is running: hold out, then go
var emptied := {}                        # place -> how picked over it is; fills up again with the days
const REFILL := 0.3                      # of one visit, each day
var visits := {}                         # place -> times emptied
var car_stage := 0
var raids: Array[Array] = []             # per night: [Vector2(hour, how many), ...]
var screens := YardScreens.new()
var _raid: Array = []                    # tonight's
var _known := false                      # someone saw what is coming tonight
var _sign_said := false
var _nagged := false
var _left_dawn := false
var _night_kills := 0
var _night_broken := 0
var _wreck_x := 0.0
var _wrecks: Array[Sprite2D] = []
var _smashed := 0                        # equipment broken last night
var _car_art: Sprite2D
var _car_glow: Sprite2D
var _was_speed := 1.0
var _rush := false                       # hurrying to the evening or the morning
var _trip_button: Button
var _side: YardSidebar
var _folder: Button
var _cam_x := 480.0
var _skip: Button
var _drop_button: Button
var rack := {"bat": 0, "pipe": 0, "hatchet": 0, "spear": 0, "crossbow": 0}
var cans := false
const SHOUT := 300.0                     # how far the hero's voice wakes a sleeper
var aiming := false
var mouse := Vector2.ZERO
var guide := YardGuide.new()
var bubbles: Array[Dictionary] = []
var _quake := 0.0
var throws: Array[Dictionary] = []
var fires: Array[Dictionary] = []
var tasks: Array[Dictionary] = []        # {"kind", "i", "id", "left", "total", "cost"}
var car_hp := 100.0
var hour := START
var ended := false
var kills := 0
var hero: YardActor
var _wave := 0
var _sides: Array[float] = []          # where each wave gathers, x on the road
var _warned := -1
var _floor := Node2D.new()
var _cans_art: Node2D
var _all_button: Button
var _throw_button: Button
var _picked := {}
var _hover := {}
var _bot := ""
var _bot_t := 0.0
var _rng := RandomNumberGenerator.new()
var _sort := Node2D.new()
var _cam := Camera2D.new()
var _cam_y := 0.0
var _zoom := 1.5
var _follow := true                      # the view stays on the hero until the player looks elsewhere
var _in_raid := false
var _mixed := {}                         # wave -> who is in it
var _met_kinds: Array[String] = []       # kinds of infected already pointed out
var _far_zoom := 0.0                     # what to go back to after a raid
var _grid := AStarGrid2D.new()
var _idle := 0.0                         # how long the hero has stood with nothing to do
var _target: YardActor                   # the infected the player sent the hero at
var _pool: Array[String] = []            # who is still out there
var _guest := {}                         # today's chance to meet someone: {"who", "how", "at", "state", "place"}
var _visitor: YardActor
var help := ""                           # today's call for help: a place, only heard with the comms tower
var news := ""                           # today's tip: a place with more to find
var trader := {}                         # {"at", "until", "state", "deals"}
var _trader_man: YardActor
var _last_trader := -9
var _go_trade := false
var _steer := false                      # the mouse button is held on the ground
var _steer_rest := false
var _goal_at := Vector2(-1, -1)          # where the hero was sent, for the mark on the ground
var _pointer := Vector2(480, 270)       # the mouse on the screen
var _dragging := false
var _tint := CanvasModulate.new()
var _lamps: Array[PointLight2D] = []
var _smoke: AnimatedSprite2D
var _dents: Sprite2D
var _flames: Array[AnimatedSprite2D] = []
var _tower_art: Array[Sprite2D] = []
var _beams := {}                         # tower -> its searchlight: lamp, cone, pool of light, the light on the road
var _rails: Array[Sprite2D] = []
var _ui := CanvasLayer.new()
var _clock: Label
var _notice: Label
var _stock_row: HBoxContainer
var _stock_labels: Dictionary = {}
var _car_strip: PanelContainer
var _speed_row: HBoxContainer
var _menu: PanelContainer
var _menu_key := ""
var _alert: Button
var _alert_y := 0.0
var _alert_x := 480.0
var _said_t := 0.0
var _speed := 1.0


func _ready() -> void:
	var game_seed := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bot="):
			_bot = a.trim_prefix("--bot=")
		elif a.begins_with("--seed="):
			game_seed = int(a.trim_prefix("--seed="))
	if game_seed > 0:
		_rng.seed = game_seed
	else:
		_rng.randomize()
	GameClock.set_process(false)
	GameState.set_process(false)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var map := Sprite2D.new()
	map.texture = load(ART + "map/yard_base.png")
	map.centered = false
	add_child(map)
	add_child(_tint)
	add_child(_floor)
	_furnish()
	_sort.y_sort_enabled = true
	add_child(_sort)
	# quiet nights and raids take turns in the first week; after that _plan_night goes on by itself
	var mid := _rng.randi() % 2
	raids = [[], [Vector2(_rng.randf_range(21.5, 23.0), 6)], [], [Vector2(_rng.randf_range(21.5, 24.0), 7)], [], [], [Vector2(21.5, 7), Vector2(25.5, 8)]]
	raids[4 + mid] = [Vector2(_rng.randf_range(21.5, 24.5), 10)]
	_plan_night()
	for i in 8:
		var s := Slot.new()
		s.index = i
		s.hp = MAX_HP[s.level]
		s.sprite = Sprite2D.new()
		s.sprite.centered = false
		_sort.add_child(s.sprite)
		slots.append(s)
		_dress(s)
	for i in tower_at.size():
		var t := Sprite2D.new()
		t.texture = load(ART + "defense/tower_building.png")
		t.centered = false
		t.offset = Vector2(-48, -136)
		t.position = tower_at[i] - Vector2(0, 2)
		t.modulate.a = 0.0
		_sort.add_child(t)
		_tower_art.append(t)
		var r := Sprite2D.new()
		r.texture = load(ART + "defense/tower_front.png")
		r.centered = false
		r.offset = Vector2(-48, -138)
		r.position = tower_at[i] + Vector2(0, 2)
		r.visible = false
		_sort.add_child(r)
		_rails.append(r)
	_cans_art = Node2D.new()
	_cans_art.position = Vector2(0, 599)
	_cans_art.visible = false
	for k in 8:
		var c := Sprite2D.new()
		c.texture = load(ART + "defense/cans.png")
		c.centered = false
		c.position = Vector2(k * 120.0, -62)
		_cans_art.add_child(c)
	_sort.add_child(_cans_art)
	hero = _person("hero", "기술자", HERO, Vector2(200, 230))
	hero.arm("hammer")
	hero.max_hp = 80.0
	hero.hp = 80.0
	for who: String in FOLK:
		_pool.append(who)
	_join(_pool[_rng.randi() % _pool.size()], Vector2(360, 440))
	for l: Array in [[Vector2(360, 530), 0.95, 150.0], [Vector2(480, 530), 0.95, 150.0], [Vector2(8, 530), 0.9, 150.0], [Vector2(952, 530), 0.9, 150.0],
			[Vector2(200, 570), 0.35, 130.0], [Vector2(640, 570), 0.35, 130.0], [Vector2(790, 570), 0.35, 130.0],
			[Vector2(225, 105), 0.9, 130.0], [Vector2(646, 158), 1.0, 170.0], [Vector2(934, 212), 0.5, 80.0]]:
		_lamp(l[0], l[1], l[2])
	_lamps[7].set_meta("fac", 0)                # the bench lamp and the stove only shine when they work
	_lamps[8].set_meta("fac", 2)
	add_child(_cam)
	_cam.position = Vector2(400, 200)
	_cam.zoom = Vector2(_zoom, _zoom)
	_cam_y = 242.0
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS     # 1.5x stays sharp on a big window
	_block()
	_litter()
	var over := CanvasLayer.new()
	over.follow_viewport_enabled = true
	add_child(over)
	var marks := YardOverlay.new()
	marks.yard = self
	over.add_child(marks)
	add_child(screens)
	screens.layer = 8
	screens.yard = self
	_build_ui()
	add_child(guide)
	guide.setup(self, _ui)
	_say("바닥을 누르면 걸어간다. 울타리나 작업대는 가까이 가야 일할 수 있다.", 9.0)
	screens.morning.call_deferred("첫째 날 아침", ["버려진 정비소에 고장 난 트럭이 한 대 있다. 고치면 이 도시를 떠날 수 있다.",
			"여기까지 살아서 온 사람은 나와 %s, 둘뿐이다. 이 도시에서 다른 사람을 만나기는 쉽지 않다." % people[1].title,
			"낮에는 동료를 보내 재료를 구하고, 나는 만들고 짓는다. 해가 지면 울타리를 지킨다. 오래 머물수록 놈들이 더 많이 몰려온다."] as Array[String], "시작하기")


func is_night() -> bool:
	return hour >= DUSK


func clock_text(h: float) -> String:
	return "%02d:%02d" % [int(h) % 24, int(fmod(h, 1.0) * 60.0)]


## The word with the right particle: one after a closed syllable, the other after an open one.
func _j(word: String, closed: String, open: String) -> String:
	var c := word.unicode_at(word.length() - 1)
	var shut := (c - 0xAC00) % 28 != 0 if c >= 0xAC00 and c <= 0xD7A3 else c in [0x30, 0x31, 0x33, 0x36, 0x37, 0x38]
	return word + (closed if shut else open)


func icon_of(k: String) -> String:
	return "res://art/items/%s.png" % ICONS.get(k, k)


func bot_playing() -> bool:
	return _bot != ""


func bot_choice(t: Dictionary, ev: Dictionary) -> Dictionary:
	if ev["id"] == "meet":
		return ev["picks"][0]
	var can := picks_for(t, ev).filter(func(p: Dictionary) -> bool: return can_pay(p.get("cost", {})))
	return can[-1] if can.size() > 2 else can[_rng.randi() % can.size()]


## How fast the hour goes: a quiet night is short, a raid is watched.
func _pace() -> float:
	if leaving:
		return HOUR_RAID
	if hour < DUSK:
		return HOUR_DAY
	if not foes.is_empty() or (_wave < _raid.size() and hour > _raid[_wave].x - 0.4):
		return HOUR_RAID
	return HOUR_QUIET if _idle > 5.0 or hero.asleep else HOUR_BUSY


## A window is open: everything waits for the answer.
func halt(on: bool) -> void:
	if on:
		_was_speed = 1.0 if _rush else (_speed if _speed == 0.0 else Engine.time_scale)
		_rush = false
		_close_menu()
		aiming = false
		_set_speed(0.0)
	else:
		_set_speed(_was_speed)


# ------------------------------------------------------------------ days and nights

func _plan_raids(upto: int) -> void:
	while raids.size() < upto:                   # the longer they stay, the worse it gets
		var n := raids.size() + 1
		var big := 9.0 + 1.3 * (n - 7)
		if not raids[-1].is_empty() and _rng.randf() < 0.55:
			raids.append([])
		elif _rng.randf() < 0.65:
			raids.append([Vector2(_rng.randf_range(21.5, 24.5), big)])
		else:
			raids.append([Vector2(21.5, roundf(big * 0.65)), Vector2(25.5, roundf(big * 0.65))])


func _plan_night() -> void:
	_plan_raids(day)
	_raid = []
	for w: Vector2 in raids[day - 1]:            # they come after noise: more people, more of them
		_raid.append(Vector2(w.x, _crowd(w.y)))
	_plan_day()
	_stray_at = _rng.randf_range(10.0, 16.0) if day >= 3 and _rng.randf() < 0.5 else 99.0
	_wave = 0
	_mixed.clear()
	_warned = -1
	_spotted = -1
	_known = false
	_sign_said = false
	_nagged = false
	_left_dawn = false
	_night_kills = kills
	_night_broken = 0
	_smashed = 0
	_sides.clear()
	for k in _raid.size():
		_sides.append([200.0, 480.0, 760.0][_rng.randi() % 3])
	_known = not _raid.is_empty() and day <= int(flags.get("foretold", 0))


## What comes tonight, in words.
func _raid_tells() -> String:
	if _raid.is_empty():
		return "오늘 밤은 아무도 오지 않는다"
	var n := 0
	for w: Vector2 in _raid:
		n += int(w.y)
	return "오늘 밤 %s쯤, %d마리, %s" % [clock_text(_raid[0].x), n, _side_name(0)]


## Noise out there: more of them come tonight, even on a quiet night.
func _stir(n: int) -> void:
	if _raid.is_empty():
		_raid.append(Vector2(22.5, n + 1))
		_sides.append([200.0, 480.0, 760.0][_rng.randi() % 3])
	else:
		_raid[0].y += n


func _crowd(many: float) -> float:
	return roundf(many * (HARD_LAST if leaving else lerpf(HARD.x, HARD.y, clampf((day - 2) / 6.0, 0.0, 1.0)) + HARD_LATE * clampf(day - 8, 0, 10)) * (0.26 + 0.2 * people.size()))


func _omens() -> void:
	if leaving:
		return
	if hour >= 19.0 and not _nagged:
		_nagged = true
		var ready := false
		for a in people:
			ready = ready or a.guard
		if not ready:
			_say("곧 해가 진다. 경비가 아무도 없다! 자는 사람은 습격이 와도 못 일어난다.", 8.0)
	if _sign_said or hour < 17.5:
		return
	_sign_said = true
	if _known:
		return
	var coming := not _raid.is_empty()
	if _rng.randf() < 0.2 and _raid.size() < 2:         # the birds are not always right
		coming = not coming
	if fac("comms"):
		if _raid.is_empty():
			_say("통신탑: 주변에 움직임이 없다. 오늘 밤은 조용하다.", 8.0)
		else:
			_known = true
			_say("통신탑: 무리가 온다. %s, %s에 %d마리.%s" % [clock_text(_raid[0].x), _side_name(0), int(_raid[0].y), " 그 뒤에 또 온다." if _raid.size() > 1 else ""], 9.0)
		return
	if _raid.size() > 1:
		_say("온 도시가 술렁인다. 오늘 밤은 크게 온다.", 8.0)
	else:
		_say("새 떼가 한꺼번에 날아오른다. 오늘 밤은 심상치 않다." if coming else "바람도 없이 고요하다. 별일 없을 것 같다.", 8.0)


func _dawn() -> void:
	if _left_dawn or hour < DAWN or leaving:
		return
	_left_dawn = true
	for e in foes:                                 # they do not like the light
		e.path = [Vector2(e.position.x, ROAD_END + 60.0)]
		e.speed = 60.0
		var tw := create_tween()
		tw.tween_property(e, "modulate:a", 0.0, 3.0)
		tw.tween_callback(e.queue_free)
	foes.clear()
	_say("해가 뜬다.", 5.0)


func _next_day() -> void:
	if hour < NEXT or ended or leaving:
		return
	hour -= 24.0
	for s in slots:
		s.hit_at = -100.0
	for t in trips:
		for k: String in ["left_at", "back", "call_at"]:
			t[k] = float(t[k]) - 24.0
	var lines: Array[String] = []
	if not _raid.is_empty():
		lines.append("밤새 감염체 %d마리를 막아 냈다.%s" % [kills - _night_kills, (" 울타리 %d칸이 무너졌다." % _night_broken if _night_broken > 0 else "") + (" 시설 %d개가 부서졌다." % _smashed if _smashed > 0 else "")])
	else:
		lines.append("아무 일 없는 밤이었다.")
	var rain := 0
	var crop := 0
	for x in facs:
		if x.ready_now():
			rain += RAIN + (1 if made.has("filter") else 0) if x.kind == "rain" else 0
			crop += 1 if x.kind == "garden" and day + 1 - x.born >= 2 else 0
		x.look(day + 1)
	stock["water"] = int(stock["water"]) + rain
	stock["food"] = int(stock["food"]) + crop
	if rain + crop > 0:
		lines.append(("빗물 %d통을 모았다. " % rain if rain > 0 else "") + ("텃밭에서 식량 %d개를 거뒀다." % crop if crop > 0 else ""))
	lines.append("남은 식량 %d, 물 %d. 하루에 %d씩 쓴다.%s" % [int(stock["food"]), int(stock["water"]), people.size(), "" if fac("rain") else " 빗물통이 없어 물이 모이지 않는다."])
	for a in people:
		if a.heal_at > 0.0:
			a.heal_at -= 24.0
		if a.down and a != hero and a.heal_at <= 0.0:   # fell last night: a day in bed
			a.heal_at = 12.0 if fac("clinic") else 30.0
			var lie := _claim(a)
			a.position = _lying(lie) if lie else Vector2(170.0 + people.find(a) * 96.0, 268)
			a.path.clear()
			a.asleep = lie != null
			lines.append("%s 다쳐서 누워 있다. %s" % [_j(a.title, "은", "는"), "치료 침대 덕분에 낮이면 일어난다." if fac("clinic") else "천으로 치료하면 오후에 일어난다."])
		elif not a.down:
			a.asleep = false
			a.care = ""
			a.roused = -99.0
			a.rally = false
	day += 1
	powered = false
	for id: String in emptied:
		emptied[id] = maxf(0.0, float(emptied[id]) - REFILL)
	_sweep()
	_plan_night()
	_litter()
	var goal := "트럭 %d/4 · 다음: %s. %s" % [car_stage, CAR[car_stage]["name"], CAR[car_stage]["from"]] if car_stage < CAR.size() else "떠날 준비가 끝났다. 트럭을 눌러 시동을 걸 수 있다."
	if day >= 7 and car_stage < CAR.size():
		goal += " 오래 머물수록 감염체가 더 많이 몰려온다."
	if goal != "":
		lines.append(goal)
	for l: Dictionary in later.duplicate():       # what someone promised, or what was overheard
		if int(l["day"]) > day:
			continue
		later.erase(l)
		var line: String = l["say"]
		if l.has("news"):
			if news == "":
				var others := open_places.filter(func(id: String) -> bool: return id != help)
				news = others[_rng.randi() % others.size()]
			line += " 오늘 %s에 물건이 많다." % PLACES[news]["name"]
		for id: String in l.get("gives", {}):
			stock[id] = int(stock[id]) + int(l["gives"][id])
		lines.append(line + (" (%s)" % _gives_text(l["gives"]) if l.has("gives") else ""))
	if day == int(flags.get("resting", 0)):
		lines.append("하린의 무릎이 다 나았다. 이제 하린이 가는 원정은 1시간 짧다.")
	if day <= int(flags.get("foretold", 0)):
		lines.append("태오가 읽은 흔적: %s." % _raid_tells())
	lines.append_array(day_news())
	screens.morning("%d일째 아침" % day, lines, "하루 시작")


## Someone who is here and on their feet (asleep or not).
func at_home(who: String) -> YardActor:
	for a in people:
		if a.who == who and not a.trip and not a.away and not a.down:
			return a
	return null


func nurse_for(a: YardActor) -> bool:
	return a.who != "seoyeon" and at_home("seoyeon") != null


## Health an hour for someone lying down.
func heal_rate(a: YardActor, good: bool) -> float:
	var k := 1.8
	if good:
		k = (20.0 if flags.has("pills") else 10.0) if fac("clinic") and a.care == "rest" else 3.8
	return k * (NURSE if nurse_for(a) else 1.0)


## When someone in bed will be up again.
func well_at(a: YardActor) -> float:
	return hour + maxf((a.max_hp * 0.9 - a.hp) / heal_rate(a, _on_bed(a)), (a.tired - 0.15) / 0.085)


## Minjun lends a hand while he is awake.
func lifter() -> YardActor:
	var m := at_home("minjun")
	return m if m != null and not m.asleep else null


func work_rate() -> float:
	return (1.5 if made.has("steel") else 1.0) * (HELP if lifter() else 1.0)


## Taeo up on a tower.
func lookout() -> YardActor:
	var t := at_home("taeo")
	return t if t != null and t.guard and t.post >= 100 and not t.asleep else null


## Harin runs when it matters; not on a bad knee.
func run_speed(a: YardActor) -> float:
	return 92.0 * (SWIFT if a.who == "harin" and (not foes.is_empty() or alarmed()) and resting_days() == 0 and not flags.has("knee") else 1.0)


## Hunger and thirst. At home people eat and drink by themselves while there is any.
func _needs(hours: float) -> void:
	for a in people:
		var k := NEED * hours * (1.5 if a.trip else 1.0)
		a.food = maxf(0.0, a.food - k)
		a.water = maxf(0.0, a.water - k)
		if a.asleep:
			var good := _on_bed(a)
			var fed := a.food > 0.15 and a.water > 0.15        # nobody mends on an empty stomach
			a.tired = maxf(0.0, a.tired - hours * (0.085 if good else 0.045))
			a.hp = minf(a.max_hp, a.hp + hours * heal_rate(a, good)) if not a.down and fed else a.hp
		elif not a.trip:
			a.tired = minf(1.0, a.tired + hours * (0.030 if is_night() else 0.012))
			a.hp = minf(a.max_hp, a.hp + hours * 0.6) if not a.down and a.food > 0.2 and a.water > 0.2 else a.hp
		if (a.food <= 0.0 or a.water <= 0.0) and not a.down:
			a.hp = maxf(5.0, a.hp - 2.0 * hours)
	if minf(hero.food, hero.water) < 0.3 and not _begged and foes.is_empty():
		_begged = true
		_say("%s. Q를 누르면 챙겨 먹는다." % ("배가 고프다" if hero.food < hero.water else "목이 마르다"), 7.0)
	elif minf(hero.food, hero.water) > 0.5:
		_begged = false


## Only the hero can wake a sleeper: standing close, with a shout.
func _rouse(a: YardActor) -> void:
	a.healing = false
	a.asleep = false
	a.care = ""
	a.roused = hour
	bubbles.append({"at": hero.position + Vector2(0, -98), "text": "일어나!", "left": 1.4, "loud": true})
	_say("%s 깨웠다." % _j(a.title, "을", "를"), 3.0)


func sleeper_near() -> YardActor:
	if not is_night() or hero.down or hero.asleep:
		return null
	for a in people:
		if a != hero and a.asleep and not a.down and a.position.distance_to(hero.position) < 75.0:
			return a
	return null


## Sends one companion after one of the infected: inside, wherever it is; outside, to the fence it is at.
func send_at(a: YardActor, foe: YardActor) -> void:
	if a.down or a.trip or not foes.has(foe):
		return
	if a.asleep:
		if a.position.distance_to(hero.position) > SHOUT:
			go_wake(a)
			_say("%s 멀리서 자고 있다. 깨우러 간다." % _j(a.title, "은", "는"), 4.0)
			return
		_rouse(a)
	if not a.guard:
		post_to(a, clampi(int(foe.position.x / 120.0), 0, 7) if foe.goal < 0 else foe.goal)
		a.rally = true
	a.prey = foe
	bubbles.append({"at": a.position + Vector2(0, -98), "text": "맡겨!", "left": 1.4, "loud": true})


func _nearest_foe(at: Vector2) -> YardActor:
	var best: YardActor = null
	for e in foes:
		if best == null or e.position.distance_to(at) < best.position.distance_to(at):
			best = e
	return best


## The hero shouts: everyone awake, and whoever sleeps within earshot, goes for the nearest one.
func all_out() -> void:
	if foes.is_empty() or hero.down or ended:
		return
	hero.asleep = false
	hero.care = ""
	bubbles.append({"at": hero.position + Vector2(0, -98), "text": "모두 싸워!", "left": 1.8, "loud": true})
	var went := 0
	var deaf: Array[String] = []
	for a in people:
		if a == hero or a.down or a.trip:
			continue
		if a.asleep and a.position.distance_to(hero.position) > SHOUT:
			deaf.append(a.title)
			continue
		if a.asleep:
			a.asleep = false
			a.care = ""
			a.roused = hour
		var foe := _nearest_foe(a.position)
		if not a.guard:
			post_to(a, clampi(int(foe.position.x / 120.0), 0, 7) if foe.goal < 0 else foe.goal)
			a.rally = true
		a.charge = true
		went += 1
	if not deaf.is_empty():
		_say("%s 멀리서 자느라 못 들었다. 가까이 가서 깨우자." % _j(", ".join(deaf), "은", "는"), 6.0)
	elif went > 0:
		_say("동료 %d명이 싸우러 나선다." % went, 4.0)
	else:
		_say("싸울 수 있는 동료가 없다.", 4.0)


func ordered() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for a in people:
		if a.prey != null and foes.has(a.prey):
			out.append((a.prey as YardActor).body_rect())
	return out


func go_wake(a: YardActor) -> void:
	_lead_to(a.position + Vector2(0, -46))
	_wake = a
	_close_menu()


## A day without an expedition: pottering at the benches, the garden, the truck, a look at the fence, a stroll.
func _potter(a: YardActor, delta: float) -> void:
	a.lift = 0.0
	a.speed = 62.0
	if alarmed():                                # up and waiting at the fence, where they are coming
		var near := slots[clampi(int(_sides[_wave] / 120.0) - 1 + people.find(a) % 3, 0, 7)].work_at() + Vector2(people.find(a) * 8.0, -6)
		a.speed = run_speed(a)
		a.helping = null
		a.hammer = ""
		a.chore = ""
		a.chore_t = 0.0
		if a.position.distance_to(near) > 6.0:
			if a.path.is_empty() or a.path[-1].distance_to(near) > 6.0:
				_walk(a, near)
		else:
			a.face = "front"
		return
	if a.moving():
		return
	if a.helping == null and a.who in ["seoyeon", "minjun"] and _lend_hand(a):   # drops what they were at
		return
	a.chore_t -= delta
	if a.chore_t > 0.0:
		a.face = a.chore_face
		a.hammer = a.chore
		return
	a.helping = null
	if _lend_hand(a):
		return
	var spots: Array[Array] = []                 # where, action, face, seconds
	for x in facs:
		if x.ready_now():
			match x.kind:
				"bench", "bench2", "garden": spots.append([x.stand + Vector2(_rng.randf_range(-20, 20), 0), "work_back", "back", 11.0])
				"stove", "rain", "shelf": spots.append([x.stand, "", "back", 5.0])
	for k in 2:
		var i := _rng.randi() % 8
		spots.append([slots[i].work_at() + Vector2(50, -4), "", "front", 5.0])
		spots.append([Vector2(_rng.randf_range(240, 900), _rng.randf_range(400, 540)), "", ["front", "right", "left"][_rng.randi() % 3], 3.0])
	spots.append([Vector2(_rng.randf_range(780, 870), 290), "work_back", "back", 10.0])
	var s: Array = spots[_rng.randi() % spots.size()]
	var at: Vector2 = s[0] if _free(s[0]) else (Vector2(_open_cell(s[0])) + Vector2(0.5, 0.5)) * CELL
	for o in people:                             # not where somebody else is, or is going
		if o != a and not o.away and (o.position if o.path.is_empty() else o.path[-1]).distance_to(at) < 40.0:
			a.chore_t = 0.6
			a.chore = ""
			return
	a.chore = s[1]
	a.chore_face = s[2]
	a.chore_t = float(s[3]) * _rng.randf_range(0.7, 1.4)
	_walk(a, at)


## What someone off duty needs most right now.
## Seoyeon goes to whoever lies hurt, Minjun to the hero at work.
func _lend_hand(a: YardActor) -> bool:
	var at := Vector2.ZERO
	if a.who == "seoyeon":
		for o in people:
			if o != a and o.asleep and o.hp < o.max_hp * 0.9 and o.bed != null and is_instance_valid(o.bed) and (a.helping == null or o.hp < (a.helping as YardActor).hp):
				a.helping = o
				at = (o.bed as YardFacility).stand
	elif a.who == "minjun" and hero.hammer != "":
		a.helping = hero
		at = hero.position + Vector2(46 if a.position.x > hero.position.x else -46, 4)
	if a.helping == null or not _free(at):
		a.helping = null
		return false
	a.chore = "work_back"
	a.chore_face = "back"
	a.chore_t = 7.0
	a.speed = 92.0
	_walk(a, at)
	return true


func _want_care(a: YardActor) -> String:
	if a.water < 0.42 and int(stock["water"]) > 0:
		return "drink"
	if a.food < 0.42 and int(stock["food"]) > 0:
		return "eat"
	if a != hero and foes.is_empty() and not alarmed() and (a.healing or a.tired > 0.6 or a.hp < a.max_hp * 0.5 or (is_night() and hour > a.roused + 1.5)) and _claim(a) != null:
		return "rest"
	return ""


func _on_bed(a: YardActor) -> bool:
	for x in facs:
		if (x.kind == "bed" or x.kind == "clinic") and x.ready_now() and x.rect().grow(8.0).has_point(a.position + Vector2(0, -12)):
			return true
	return false


func _lying(x: YardFacility) -> Vector2:
	return x.position + (Vector2(76, 1) if x.kind == "clinic" else Vector2(52, 1))


## The hero lies down at once and stays down until moved. Without a bed: the floor.
func lie_down(x: YardFacility = null) -> void:
	if hero.down or not foes.is_empty():
		_say("지금은 누울 때가 아니다.")
		return
	if x != null and _sleeper_of(x) != null and _sleeper_of(x) != hero:
		_say("%s 자고 있다." % _j(_sleeper_of(x).title, "이", "가"))
		return
	if x == null:
		x = _claim(hero)
	if x == null:
		_say("누울 침대가 없다. 짓기(B)에서 침대를 놓자.", 5.0)
		return
	_lead_to(hero.position)
	hero.path.clear()
	_goal_at = Vector2(-1, -1)
	hero.bed = x
	hero.care = "rest"


func _care_spot(a: YardActor) -> Vector2:
	var x: YardFacility = null
	match a.care:
		"rest": return _lying(a.bed)
		"drink": x = fac("rain")
		"eat": x = fac("stove")
	if x == null:                            # nothing built for it: out of a tin or a bottle, right here
		return a.position
	return x.stand + Vector2(people.find(a) * 7.0 - 14.0, 0)


## Going to eat, drink or lie down. True while busy with it.
func _tend(a: YardActor, delta: float) -> bool:
	if a.care == "rest" and _claim(a) == null:      # no bed, no sleep
		a.care = ""
		a.asleep = false
	if a.care == "":
		return false
	var at := _care_spot(a)
	var here := at == a.position and a.care != "rest"
	if here:
		a.path.clear()
	if a.position.distance_to(at) > 4.0:
		a.asleep = false
		a.care_t = 0.0
		if a.path.is_empty() or a.path[-1].distance_to(at) > 1.0:
			a.path = _route(a.position, at)
		return true
	if a.moving():
		return true
	a.care_t += delta
	if a.care == "rest":
		a.asleep = true
		if a.healing and minf(a.food, a.water) < 0.2 and _want_care(a) in ["eat", "drink"]:   # up for a bite, then back
			a.asleep = false
			a.care = _want_care(a)
			return true
		if a != hero and a.tired < 0.15 and ((not is_night() and a.hp > a.max_hp * 0.9) or (is_night() and _bed_wanted() and not a.healing)):
			if a.healing:
				_say("%s 다 나았다." % _j(a.title, "이", "가"), 5.0)
			a.healing = false
			a.asleep = false
			a.care = ""
			a.roused = hour
		return a.care != ""
	a.face = "front" if here else "back"
	if a.care_t < 1.8:
		return true
	a.care_t = 0.0
	var what := "food" if a.care == "eat" else "water"
	if int(stock[what]) > 0:
		stock[what] = int(stock[what]) - 1
		if a.care == "eat":
			var warm := fac("stove") != null
			a.food = minf(1.0, a.food + (0.85 if warm else COLD))
			if warm:
				a.hp = minf(a.max_hp, a.hp + 5.0)
		else:
			a.water = minf(1.0, a.water + MEAL)
		bubbles.append({"at": a.position + Vector2(0, -92), "text": ("따뜻한 식사  식량 -1" if fac("stove") else "차가운 통조림  식량 -1") if a.care == "eat" else "물 -1", "left": 2.2, "loud": false})
	a.care = ""
	return false


# ------------------------------------------------------------------ meeting people
# ------------------------------------------------------------------ meeting people

func _join(who: String, at: Vector2) -> YardActor:
	_pool.erase(who)
	return _person(who, FOLK[who]["title"], PEOPLE + who + "/", at).arm(FOLK[who]["weapon"])


## What this one day offers. Calls and tips are gone tomorrow.
func _plan_day() -> void:
	help = ""
	news = ""
	trader = {}
	_plan_calls(false)
	# not in the first week: by then there is something to trade. The first visit is the 7th or 8th day.
	var due := day >= TRADER_FROM and day - _last_trader >= 2
	if due and (_rng.randf() < (0.6 if fac("comms") else 0.4) or (_last_trader < 0 and day > TRADER_FROM)):
		_last_trader = day
		var at := _rng.randf_range(8.5, 12.5)
		trader = {"at": at, "until": at + 5.5, "state": "", "deals": _deals(6 if fac("comms") else 3)}


## Heard over the comms tower. The day it is finished there is always someone on the air.
func _plan_calls(sure: bool) -> void:
	if fac("comms") == null:
		return
	var all := open_places
	if help == "" and (sure or _rng.randf() < 0.55):
		help = all[_rng.randi() % all.size()]
	if news == "" and _rng.randf() < 0.45:
		news = all[_rng.randi() % all.size()]
		if news == help:
			news = ""


## Someone on the air knows a road: one closed place opens at once, the most useful first.
func _hear_road() -> String:
	if _road_heard:
		return ""
	_road_heard = true
	for id: String in ["gas", "junk", "mall"]:
		if not open_places.has(id):
			open_places.append(id)
			return "%s 가는 길을 알려 준다. " % _j(PLACES[id]["name"], "으로", "로")
	return ""


func day_news() -> Array[String]:
	var out: Array[String] = []
	if help != "":
		out.append("통신탑: %s에서 도움을 청한다. 오늘 안에 가야 한다." % PLACES[help]["name"])
	if news != "":
		out.append("통신탑: 오늘 %s에 물건이 많다고 한다." % PLACES[news]["name"])
	if not trader.is_empty() and fac("comms"):
		out.append("통신탑: 떠돌이 상인이 %s쯤 들른다고 한다." % clock_text(float(trader["at"])))
	return out


# ------------------------------------------------------------------ the travelling trader

## He takes what there is plenty of and brings what is short.
func _deals(many: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var short := WORTH.keys()
	var have := {}
	for x: String in short:                      # a little chance, drawn once, so the order holds
		have[x] = float(stock[x]) * float(WORTH[x]) + _rng.randf() * 8.0
	short.sort_custom(func(a: String, b: String) -> bool: return float(have[a]) < float(have[b]))
	for k in many:
		var get: String = short[k % short.size()]
		var plenty := short.filter(func(x: String) -> bool: return x != get)
		plenty.reverse()
		var give: String = plenty[_rng.randi() % 3]
		var n := 2 if float(WORTH[get]) >= 3.0 else _rng.randi_range(3, 4)
		out.append({"give": {give: ceili(n * float(WORTH[get]) * 1.4 / float(WORTH[give]))}, "get": {get: n}, "done": false})
	var left := PLANS.keys().filter(func(id: String) -> bool: return not plans.has(id))
	if not left.is_empty() and _rng.randf() < 0.5:
		out[-1] = {"give": [{"food": 5, "cloth": 2}, {"scrap": 9}, {"parts": 3}][_rng.randi() % 3], "get": {}, "plan": left[_rng.randi() % left.size()], "done": false}
	return out


func deal(k: int) -> void:
	var d: Dictionary = trader["deals"][k]
	if d["done"] or not can_pay(d["give"]) or (d.has("plan") and plans.has(d["plan"])):
		return
	_pay(d["give"])
	for id: String in d["get"]:
		stock[id] = int(stock[id]) + int(d["get"][id])
	if d.has("plan"):
		plans.append(d["plan"])
	d["done"] = true


func trader_here() -> bool:
	return not trader.is_empty() and trader["state"] == "here" and _trader_man != null


func _by_trader() -> bool:
	return trader_here() and not hero.down and hero.position.distance_to(TRADER_AT + Vector2(0, -62)) < 60.0


func _run_trader() -> void:
	if _go_trade and _by_trader():
		_go_trade = false
		hero.path.clear()
		_goal_at = Vector2(-1, -1)
		screens.trade()
		return
	if trader.is_empty() or screens.open:
		return
	match String(trader["state"]):
		"":
			if hour >= float(trader["at"]) and foes.is_empty():
				trader["state"] = "coming"
				_trader_man = YardActor.new()
				_trader_man.setup("trader", PEOPLE + "trader/", Vector2(1000, 652))
				_trader_man.speed = 70.0
				_sort.add_child(_trader_man)
				_trader_man.path = [Vector2(TRADER_AT.x, 652), TRADER_AT]
				_say("떠돌이 상인이 온다.", 6.0)
		"coming":
			if not _trader_man.moving():
				trader["state"] = "here"
				_trader_man.face = "front"
				_say("상인이 정문 앞에 왔다. 눌러서 거래한다. %s쯤 떠난다." % clock_text(float(trader["until"])), 8.0)
		"here":
			if hour >= float(trader["until"]) or not foes.is_empty():
				trader["state"] = "gone"
				_trader_man.path = [Vector2(TRADER_AT.x, 652), Vector2(-60, 652)]
				_say("상인이 길을 떠난다.", 4.0)
		"gone":
			if not _trader_man.moving():
				_trader_man.queue_free()
				_trader_man = null
				trader = {}


# ------------------------------------------------------------------ someone at the gate

func _guests() -> void:
	if _guest.is_empty() or screens.open:
		return
	match String(_guest["how"]) + String(_guest["state"]):
		"visit":
			if hour >= float(_guest["at"]) and foes.is_empty() and (hour < DUSK or _guest.has("brought")):
				_guest["state"] = "coming"
				_visitor = YardActor.new()
				_visitor.setup(_guest["who"], PEOPLE + String(_guest["who"]) + "/", Vector2(-40, 652))
				_sort.add_child(_visitor)
				_visitor.path = [Vector2(410, 652), GATE_OUT]
				_visitor.face = "back"
				_say("원정대가 데려온 사람이 정문으로 온다.", 6.0)
		"visitcoming":
			if not _visitor.moving():
				_guest["state"] = "asking"
				screens.guest(String(_guest["who"]))


func let_in(yes: bool) -> void:
	var who := String(_guest["who"])
	_guest = {}
	if yes:
		var a := _join(who, _visitor.position)
		a.food = 0.35
		a.water = 0.35
		a.path = [Vector2(420, 556), Vector2(330.0 + people.size() * 34.0, 450)]
		_say("%s 함께하기로 했다!" % _j(a.title, "이", "가"), 6.0)
		_visitor.queue_free()
	else:
		_visitor.path = [Vector2(410, 652), Vector2(-60, 652)]
		var gone := _visitor
		get_tree().create_timer(8.0).timeout.connect(func() -> void:
			if is_instance_valid(gone):
				gone.queue_free())
	_visitor = null


# ------------------------------------------------------------------ expeditions

func shape(a: YardActor) -> String:
	if a.down:
		return "다침"
	var t := "지침" if a.tired > 0.6 else ("피곤함" if a.tired > 0.3 else "멀쩡함")
	if a.who == "harin" and resting_days() > 0:
		t = "무릎 쉬는 중"
	elif a.who == "harin" and flags.has("knee"):
		t += " · 무릎 아픔"
	return t + (" · 상처" if a.hp < a.max_hp * 0.6 else "") + (" · 배고픔" if a.food < 0.25 else "") + (" · 목마름" if a.water < 0.25 else "")


## Days until Harin's knee is well again.
func resting_days() -> int:
	return maxi(0, int(flags.get("resting", 0)) - day)


## What keeps someone from being sent out, or may go wrong: a word for the card at the side, and the whole of it.
func trouble(a: YardActor) -> Array[String]:
	if a.down or a.trip:
		return []
	if a.who == "harin" and resting_days() > 0:
		return ["무릎 %d일" % resting_days(), "무릎을 쉬게 하는 중이다. %d일째 아침부터 원정을 갈 수 있다. 정비소 일과 경비는 할 수 있다." % int(flags["resting"])]
	if a.who == "harin" and flags.has("knee"):
		return ["무릎 아픔", "아픈 무릎을 참고 있다. 다음 원정에서 크게 다칠 수 있다."]
	if a.hp < a.max_hp * 0.6:
		return ["상처", "다쳤다. 천으로 감싸거나 침대에 눕히면 낫는다."]
	if a != hero and a.tired > 0.85:
		return ["지침", "너무 지쳐서 원정을 갈 수 없다. 침대에서 쉬어야 한다."]
	return []


## What someone has gained for good from what happened out there.
func gift(a: YardActor) -> String:
	if a.who == "harin" and flags.has("swift") and resting_days() == 0:
		return "무릎이 나았다: 원정이 1시간 짧다"
	if a.who == "minjun" and flags.has("axe"):
		return "소방서 도끼: 공격이 25% 강하다"
	if a.who == "seoyeon" and flags.has("pills"):
		return "병원 약: 치료 침대에서 두 배 빨리 낫는다"
	return ""


func cannot_go(a: YardActor) -> String:
	if a.down:
		return "누워 있음"
	if a.away or a.trip:
		return "나가 있음"
	if a.who == "harin" and resting_days() > 0:
		return "무릎 쉬는 중, %d일째부터" % int(flags["resting"])
	return "너무 지침" if a.tired > 0.85 else ""


func trip_hours(place: String, who: Array = []) -> float:
	var quick: bool = flags.has("swift") and who.any(func(a: YardActor) -> bool: return a.who == "harin")
	return float(PLACES[place]["hours"]) + (1.0 if place == help else 0.0) - (1.0 if quick else 0.0)


## Someone who could still join, and is not already on the way with another team.
func _stranger() -> String:
	var free := _pool.filter(func(id: String) -> bool:
		return not trips.any(func(o: Dictionary) -> bool: return o.get("guest", "") == id or o.get("brought", "") == id or o["call"].get("who", "") == id))
	var coming := _pool.size() - free.size()
	return "" if free.is_empty() or not _guest.is_empty() or people.size() + coming > CREW_MAX else String(free[_rng.randi() % free.size()])


## One event for this team: a story of someone in it, a thread from before, something of the place, or the usual.
## A place tells its own events once through before it repeats any.
func _draw_event(t: Dictionary) -> Dictionary:
	var place: String = t["place"]
	var names: Array = (t["who"] as Array).map(func(a: YardActor) -> String: return a.who)
	var gone: Array = _seen.get_or_add(place, [])
	var fits := YardEvents.ALL.filter(func(e: Dictionary) -> bool:
		return ((e["at"] as Array).is_empty() or (e["at"] as Array).has(place)) and (not e.has("if") or flags.has(e["if"])) and (not e.has("not") or not flags.has(e["not"])) \
				and not (e.has("raid") and _raid.is_empty()) and float(t["back"]) + float(e.get("room", 0.0)) <= 20.5 \
				and (not e.has("story") or names.has(e["story"])) and not (_seen.get_or_add("once", []) as Array).has(e["id"]) \
				and not (t["seen"] as Array).has(e["id"]) and not trips.any(func(o: Dictionary) -> bool: return (o["seen"] as Array).has(e["id"])))
	var story := fits.filter(func(e: Dictionary) -> bool: return e.has("story"))
	var thread := fits.filter(func(e: Dictionary) -> bool: return e.has("if") and not gone.has(e["id"]))
	var usual := fits.filter(func(e: Dictionary) -> bool: return (e["at"] as Array).size() != 1 and not e.has("story") and not e.has("if"))
	var own := fits.filter(func(e: Dictionary) -> bool: return (e["at"] as Array).size() == 1)
	var fresh := own.filter(func(e: Dictionary) -> bool: return not gone.has(e["id"]))
	if fresh.is_empty():
		for e in own:
			gone.erase(e["id"])
		fresh = own
	var roll := _rng.randf()
	var from := story if roll < 0.22 and not story.is_empty() else (thread if roll < 0.6 and not thread.is_empty() else (usual if roll > 0.85 and not usual.is_empty() or fresh.is_empty() else fresh))
	if from.is_empty():
		return {}
	var ev: Dictionary = (from[_rng.randi() % from.size()] as Dictionary).duplicate(true)
	(t["seen"] as Array).append(ev["id"])
	gone.append(ev["id"])
	if ev.has("once") or ev.has("story"):
		(_seen["once"] as Array).append(ev["id"])
	if ev["id"] == "boss" and flags.has("robbed"):       # they know whose hands were in their things
		ev["text"] = "약탈자들이 길을 막았어. 자기들 물건을 훔친 걸 알고 있어! 통행료를 더 내래."
		ev["picks"][0]["cost"] = {"scrap": 10}
	return ev


func send(place: String, who: Array[YardActor]) -> bool:
	who = who.filter(func(a: YardActor) -> bool: return cannot_go(a) == "" and a != hero)
	if who.is_empty() or hour > LAST_LEAVE or ended or leaving or not open_places.has(place):
		return false
	var hours := trip_hours(place, who)
	var t := {"place": place, "who": who, "state": "out", "left_at": hour, "back": hour + hours, "call_at": hour + hours * _rng.randf_range(0.3, 0.5),
			"call": {}, "next": {}, "more": {}, "mult": 1.0, "after": 0.0, "seen": [] as Array[String], "notes": [] as Array[String]}
	t["call"] = _draw_event(t)
	if _rng.randf() < 0.3:
		t["next"] = _draw_event(t)
	if flags.has("knee") and who.any(func(a: YardActor) -> bool: return a.who == "harin"):
		t["knee"] = true
	if place == help:
		t["help"] = true
		help = ""
	elif _stranger() != "" and _rng.randf() < MEET:
		t["call"] = {"id": "meet", "who": _stranger(), "text": "살아 있는 사람을 만났어. 혼자래. 같이 가고 싶다는데, 데려갈까?", "picks": [{"b": "데려온다"}, {"b": "미안하지만 안 된다"}]}
	if place == news:
		t["news"] = true
		t["mult"] = 1.6
		news = ""
	trips.append(t)
	var side := -40.0 if (PLACES[place]["map"] as Vector2).x < 310.0 else 1000.0
	for k in who.size():
		var a := who[k]
		a.old_post = a.post if a.guard else -1
		_leave_post(a)
		a.guard = false
		a.trip = true
		a.healing = false
		a.asleep = false
		var x := 412.0 + k * 14.0
		a.path = _route(a.position, Vector2(x, 556))
		a.path.append_array([Vector2(x, 648.0 + k * 9.0), Vector2(side, 648.0 + k * 9.0)] as Array[Vector2])
	_say("%s 떠난다. %s쯤 돌아온다." % [_j(PLACES[place]["name"], "으로", "로"), clock_text(hour + hours)], 6.0)
	return true


func _run_trips() -> void:
	for t in trips.duplicate():
		var still := false
		for a: YardActor in t["who"]:
			still = still or a.moving()
		if t["state"] == "out" and not still:
			t["state"] = "away"
			for a: YardActor in t["who"]:
				a.away = true
				a.visible = false
		elif t["state"] == "away" and not (t["call"] as Dictionary).is_empty() and hour >= float(t["call_at"]):
			var ev: Dictionary = t["call"]
			t["call"] = t["next"]
			t["next"] = {}
			t["call_at"] = hour + (float(t["back"]) - hour) * _rng.randf_range(0.4, 0.7)
			if fac("comms"):
				screens.radio(t, ev)
				return
			_on_their_own(t, ev)
		elif t["state"] == "away" and hour >= float(t["back"]):
			t["state"] = "in"
			for k: int in t["who"].size():
				var a: YardActor = t["who"][k]
				a.away = false
				a.visible = true
				var x := 412.0 + k * 14.0
				a.position.y = 648.0 + k * 9.0
				a.path = [Vector2(x, a.position.y), Vector2(x, 556), Vector2(380.0 + k * 40.0, 450)]
			if t.has("guest") and _pool.has(t["guest"]):
				var g := _join(t["guest"], (t["who"][0] as YardActor).position + Vector2(-20 if (t["who"][0] as YardActor).position.x < 400 else 20, 12))
				g.food = 0.3
				g.water = 0.3
				g.trip = true
				g.path = [Vector2(426, 660), Vector2(426, 556), Vector2(300, 450)]
				t["who"].append(g)
				(t["notes"] as Array[String]).push_front("%s 함께 왔다! “%s”" % [_j(g.title, "이", "가"), FOLK[g.who]["says"]])
			_say("원정대가 돌아온다!", 4.0)
		elif t["state"] == "in" and not still:
			trips.erase(t)
			_unpack(t)
			return


## The choices this team has: those of someone who is not with them, or of a thing nobody has, are left out.
func picks_for(t: Dictionary, ev: Dictionary) -> Array:
	return (ev["picks"] as Array).filter(func(p: Dictionary) -> bool:
		return (not p.has("who") or _in_team(t, p["who"]) != null) and (not p.has("has") or flags.has(p["has"])))


## Who is on the radio: the one whose story it is, the one who knew what to do, or whoever leads.
func speaker(t: Dictionary, ev: Dictionary, p: Dictionary = {}) -> YardActor:
	var who: String = p.get("who", ev.get("story", ""))
	return _in_team(t, who) if who != "" else t["who"][0]


func _in_team(t: Dictionary, who: String) -> YardActor:
	for a: YardActor in t["who"]:
		if a.who == who:
			return a
	return null


## No comms tower: the team decides by its own nature and tells the story when it is back.
func _on_their_own(t: Dictionary, ev: Dictionary) -> void:
	if ev["id"] == "meet":
		t["brought"] = ev["who"]                # the hero decides at the gate
		return
	var can := picks_for(t, ev).filter(func(p: Dictionary) -> bool: return can_pay(p.get("cost", {})))
	var best: Dictionary = can[0]
	var lead := speaker(t, ev)
	var order: Array = YardEvents.NATURE[lead.who]
	for p: Dictionary in can:
		if p.has("who") or p.has("has"):        # someone knows just what to do
			best = p
			lead = speaker(t, ev, p)
			break
		if order.find(p["way"]) < order.find(best["way"]):
			best = p
	var notes: Array[String] = t["notes"]
	var at := notes.size()
	var said := answer(t, ev, best)
	if said.begins_with("알았어") or said.begins_with("그래"):       # nobody told them to: say what they did
		said = "길을 돌아오느라 늦었어." if (best["win"] as Dictionary).has("back") else "위험해 보여서 그냥 왔어."
	notes.insert(at, "%s %s: “%s”%s" % [ev["was"], lead.title, said, "\n→ " + String(t["facts"]) if t["facts"] != "" else ""])
	t["pic"] = YardEvents.picture(ev)


func _unpack(t: Dictionary) -> void:
	var pl: Dictionary = PLACES[t["place"]]
	var been := int(visits.get(t["place"], 0))
	visits[t["place"]] = been + 1
	var bare := float(emptied.get(t["place"], 0.0))
	emptied[t["place"]] = bare + 1.0 + float(t["after"])
	var hands := 0.0
	for a: YardActor in t["who"]:
		hands += 0.4 if a.tired > 0.6 else 0.5
	var k := (0.35 + hands * 0.65) * float(t["mult"]) * pow(0.72, bare)
	if fac("shelf"):
		k *= 1.15
	k *= float(luck.get(t["place"], 1.0))
	if t["place"] == "gas" and day < int(flags.get("burnt", 0)):
		k *= 0.5
	var loot := {}
	for id: String in pl["loot"]:
		var span: Vector2i = pl["loot"][id]
		var n := roundi(_rng.randi_range(span.x, span.y) * k * (pow(1.2, bare) if id == "wood" else 1.0))      # planks run out slower
		if n > 0:
			loot[id] = n
	if t["place"] == "junk":                       # the first visit always finds a wheel, the second a battery
		if been == 0:
			loot["tire"] = 1
		if been == 1 or (been == 0 and _rng.randf() < 0.35):
			loot["battery"] = 1
		if been >= 2:
			loot["engine"] = 1
	elif t["place"] == "gas":
		loot["wire"] = _rng.randi_range(1, 2)
		if been == 1:
			loot["tire"] = 1
		if _rng.randf() < 0.3:
			loot["battery"] = 1
	elif t["place"] == "hardware":
		loot["plate"] = 1
		if been == 2:
			loot["engine"] = 1
	elif t["place"] == "mall":
		loot["wire"] = 1
	for id: String in t["more"]:
		var n := maxi(0, int(loot.get(id, 0)) + int(t["more"][id]))
		if n > 0:
			loot[id] = n
	var notes: Array[String] = t["notes"]
	if t.has("knee"):
		flags.erase("knee")
		if _rng.randf() < 0.4:
			notes.append("하린의 무릎이 꺾였다. 쉬게 했어야 했다.")
			_scratch(_in_team(t, "harin"), 30.0, t, PackedStringArray())
	if t.has("news"):
		notes.push_front("들은 대로 물건이 많았다.")
	if t.has("help"):                              # thanks on top of the usual finds
		var gift: Dictionary = THANKS[_rng.randi() % THANKS.size()]
		var got := PackedStringArray()
		for id: String in gift:
			loot[id] = int(loot.get(id, 0)) + int(gift[id])
			got.append("%s %d" % [NAMES[id], int(gift[id])])
		notes.push_front("갇혀 있던 사람들을 구했다! 고맙다며 %s 나눠 주었다." % _j(", ".join(got), "을", "를"))
		if not t.has("brought") and not _pool.is_empty() and people.size() <= CREW_MAX and _guest.is_empty() and _rng.randf() < JOIN:
			t["brought"] = _pool[_rng.randi() % _pool.size()]
	for id: String in loot:
		stock[id] = int(stock[id]) + int(loot[id])
	for a: YardActor in t["who"]:
		a.trip = false
		a.tired = minf(1.0, a.tired + float(pl["hours"]) * 0.055)
		if a.old_post >= 0:
			post_to(a, a.old_post)
		if a.tired > 0.6:
			notes.append("%s 많이 지쳤다. 오늘 밤 경비를 서면 힘을 다 못 쓴다." % _j(a.title, "은", "는"))
	var found := ""
	var left := PLANS.keys().filter(func(id: String) -> bool: return not plans.has(id))
	if not left.is_empty() and (plans.is_empty() or _rng.randf() < float(PLAN_LUCK[t["place"]]) + (0.3 if t.has("help") else 0.0)):
		found = left[_rng.randi() % left.size()]
		if not plans.has("crossbow") and _rng.randf() < 0.35:
			found = "crossbow"
		plans.append(found)
	if t.has("brought") and _pool.has(t["brought"]) and people.size() <= CREW_MAX:
		notes.push_front("함께 가고 싶다는 사람이 따라왔다. 정문 밖에서 기다린다.")
		_guest = {"who": t["brought"], "how": "visit", "at": hour, "state": "", "place": "", "brought": true}
	for id: String in ROADS:
		if ROADS[id] == t["place"] and not open_places.has(id):
			open_places.append(id)
			notes.push_front("%s 가는 길을 찾았다!" % _j(PLACES[id]["name"], "으로", "로"))
	screens.returned(t, loot, notes, found)


## What the player told a team to do, and how it went. What it changed is left in t["facts"].
func answer(t: Dictionary, ev: Dictionary, p: Dictionary) -> String:
	t["facts"] = ""
	if ev["id"] == "meet":
		if p == ev["picks"][1]:
			return "…알았어. 물 한 병 나눠 주고 헤어질게."
		t["guest"] = ev["who"]
		return "이름은 %s래. 같이 돌아갈게!" % FOLK[ev["who"]]["title"]
	_pay(p.get("cost", {}))
	var r: Dictionary = p["win"]
	if p.has("odds"):
		var odds := 0.0
		if p["odds"] is String:                  # a fight: many hands and good weapons
			for a: YardActor in t["who"]:
				odds += 0.14 + float(WEAPONS[a.weapon]["dmg"]) / 100.0 * (1.15 if a.armor else 1.0)
			odds = clampf(odds, 0.15, 0.9)
		else:
			odds = float(p["odds"])
		if _rng.randf() >= odds:
			r = p["lose"]
	return _apply(t, r)


func _apply(t: Dictionary, r: Dictionary) -> String:
	var who: Array = t["who"]
	var one: YardActor = who[_rng.randi() % who.size()]
	var said: String = String(r["say"]).replace("{who}", _j(one.title, "이", "가"))
	var facts := PackedStringArray()
	var more: Dictionary = r.get("more", {})
	if r.has("guest") and _rng.randf() < float(r["guest"]):
		var new := _stranger()
		if new != "":
			t["guest" if fac("comms") else "brought"] = new
			said = "구했어! 갈 데가 없대." + (" 이름은 %s래. 같이 돌아갈게." % FOLK[new]["title"] if fac("comms") else "")
			more = {}
			facts.append("새 사람이 따라온다")
	if r.has("mult"):
		t["mult"] = float(t["mult"]) * float(r["mult"])
		facts.append("가져오는 물건 %s" % ("늘어남" if float(r["mult"]) > 1.0 else "줄어듦"))
	for id: String in more:
		t["more"][id] = int(t["more"].get(id, 0)) + int(more[id])
		facts.append("%s +%d" % [NAMES[id], int(more[id])])
	for id: String in r.get("rob", {}):
		var n := mini(int(stock[id]), int(r["rob"][id]))
		stock[id] = int(stock[id]) - n
		if n > 0:
			facts.append("%s -%d" % [NAMES[id], n])
	if r.has("back"):
		t["back"] = float(t["back"]) + float(r["back"])
		if fac("comms"):
			facts.append("%s쯤 돌아온다" % clock_text(float(t["back"])))
	if r.has("hurt"):
		_scratch(one, float(r["hurt"]), t, facts)
	if r.has("hurt_who"):
		_scratch(_in_team(t, r["hurt_who"][0]), float(r["hurt_who"][1]), t, facts)
	for a: YardActor in who:
		if r.has("hurt_all"):
			_scratch(a, float(r["hurt_all"]), t, facts)
		if r.has("fight"):
			_scratch(a, _rng.randf_range(26.0, 40.0) * (1.0 - float(WEAPONS[a.weapon]["dmg"]) / 30.0) / sqrt(who.size()), t, facts)
		if r.has("tired"):
			a.tired = minf(1.0, a.tired + float(r["tired"]))
	if r.has("tired"):
		facts.append("모두 지침" if float(r["tired"]) > 0.15 else "모두 조금 지침")
	if r.has("tired_who"):
		var a := _in_team(t, r["tired_who"][0])
		a.tired = minf(1.0, a.tired + float(r["tired_who"][1]))
		facts.append("%s 기운이 빠졌다" % _j(a.title, "은", "는"))
	if r.has("home"):
		for a in people:
			a.hp = minf(a.max_hp, a.hp + float(r["home"]))
		facts.append("모두 체력 +%d" % int(r["home"]))
	if r.has("armor"):
		armors += int(r["armor"])
		facts.append("누빈 작업복 +%d" % int(r["armor"]))
	if r.has("noise"):
		_stir(int(r["noise"]))
		facts.append("오늘 밤 감염체 +%d" % int(r["noise"]))
	if r.has("calm") and not _raid.is_empty():
		_raid[0].y = maxf(1.0, _raid[0].y - float(r["calm"]))
		facts.append("오늘 밤 감염체가 줄었다")
	if r.has("known"):
		_known = true
		facts.append(_raid_tells())
	if r.has("tell"):
		flags["foretold"] = day + int(r["tell"])
		_plan_raids(day + int(r["tell"]))
		var when := PackedStringArray()
		for k in int(r["tell"]):
			when.append("%s %s" % [["내일", "모레", "글피"][k], "조용함" if (raids[day + k] as Array).is_empty() else "온다"])
		facts.append(", ".join(when))
	if r.has("skip"):
		_plan_raids(day + 4)
		for k in range(day, raids.size()):
			if not (raids[k] as Array).is_empty():
				raids[k] = []
				break
		facts.append("다음 습격 하나가 비껴간다")
	if r.has("road"):
		var shut := PLACES.keys().filter(func(id: String) -> bool: return not open_places.has(id))
		if shut.is_empty():
			t["more"]["fuel"] = int(t["more"].get("fuel", 0)) + 2
			facts.append("연료 +2")
		else:
			var id: String = shut[0]
			for want: String in ["gas", "junk", "mall"]:
				if shut.has(want):
					id = want
					break
			open_places.append(id)
			facts.append("%s 가는 길을 알았다" % _j(PLACES[id]["name"], "으로", "로"))
	if r.has("rest"):
		flags["resting"] = day + 1 + int(r["rest"][1])
	if r.has("flag"):
		flags[r["flag"]] = true
	if r.has("drop"):
		flags.erase(r["drop"])
	for id: String in r.get("until", {}):
		flags[id] = day + int(r["until"][id])
	if r.has("luck"):
		luck[t["place"]] = float(r["luck"])
		facts.append("앞으로 이곳에서 더 많이 가져온다")
	t["after"] = float(t["after"]) + float(r.get("after", 0.0))
	if r.has("later"):
		var l: Dictionary = (r["later"] as Dictionary).duplicate(true)
		l["day"] = day + int(l["days"])
		later.append(l)
	if r.has("fact"):
		facts.append(r["fact"])
	t["facts"] = " · ".join(facts)
	return said


func _gives_text(gives: Dictionary) -> String:
	var out := PackedStringArray()
	for id: String in gives:
		out.append("%s +%d" % [NAMES[id], int(gives[id])])
	return ", ".join(out)


func _scratch(a: YardActor, dmg: float, t: Dictionary, facts: PackedStringArray) -> void:
	dmg *= (0.65 if a.armor else 1.0) * (0.5 if flags.has("dogs") and t["place"] == "junk" else 1.0)
	a.hp = maxf(8.0, a.hp - dmg)
	facts.append("%s 체력 -%d" % [a.title, roundi(dmg)])
	var line := "%s 다쳐서 돌아왔다." % _j(a.title, "이", "가")
	if not (t["notes"] as Array).has(line):
		(t["notes"] as Array).append(line)


# ------------------------------------------------------------------ setting up

func _person(who: String, title: String, base: String, at: Vector2) -> YardActor:
	var a := YardActor.new()
	a.setup(who, base, at)
	a.title = title
	_sort.add_child(a)
	people.append(a)
	return a


## The fixed things: each stands on its own floor line so people pass in front or behind.
func _furnish() -> void:
	for f: Array in [["bench", 94, 183, 1], ["bench2", 251, 185, 1], ["stove", 598, 185, 1]]:
		var x := _add_fac(f[0], Vector2(f[1], f[2]), YardFacility.BROKEN, f[3])
		x.fixed = true
		x.stand = x.position + x.data()["stand"]
	_car_art = Sprite2D.new()
	_car_art.texture = load(ART + "car/car_0.png")
	_car_art.centered = false
	_car_art.offset = Vector2(0, 8 - _car_art.texture.get_height())
	_car_art.position = Vector2(730, 272)
	_sort.add_child(_car_art)
	_smoke = AnimatedSprite2D.new()                # a beaten car smokes: there is no gauge
	_smoke.sprite_frames = _reel("fx/smoke_car", 8, 8.0, true)
	_smoke.position = Vector2(914, 150)
	_smoke.z_index = 1
	_smoke.visible = false
	_smoke.play("default")
	add_child(_smoke)
	_dents = Sprite2D.new()
	_dents.centered = false
	_dents.offset = Vector2(0, -136)
	_dents.position = Vector2(730, 272.5)
	_sort.add_child(_dents)
	_car_glow = Sprite2D.new()
	_car_glow.texture = load(ART + "car/car_light.png")
	_car_glow.centered = false
	_car_glow.position = Vector2(730, 136)
	_car_glow.material = _unlit()
	_car_glow.z_index = 1
	_car_glow.visible = false
	add_child(_car_glow)
	for x: int in [0, 360, 480, 960]:
		var post := Sprite2D.new()
		post.texture = load(ART + "defense/torch.png")
		post.position = Vector2(clampi(x, 8, 952), 599)
		post.offset = Vector2(0, -58)
		_sort.add_child(post)
		_flame(Vector2(post.position.x, 539))


func _add_fac(kind: String, at: Vector2, state: int, skin: int = 1) -> YardFacility:
	var x := YardFacility.new()
	x.setup(kind, at, state, skin)
	_sort.add_child(x)
	facs.append(x)
	return x


## The first working one of a kind.
func fac(kind: String) -> YardFacility:
	for x in facs:
		if x.kind == kind and x.ready_now():
			return x
	return null


func count(kind: String) -> int:
	var n := 0
	if kind == "tower":
		for at in tower_at:
			n += 1 if at != NOWHERE else 0
	for x in facs:
		n += 1 if x.kind == kind else 0
	return n


# ------------------------------------------------------------------ choosing a place

func ghost_at(kind: String, m: Vector2) -> Vector2:
	if kind == "tower":
		return Vector2(clampf(roundf(m.x / 10.0) * 10.0, 60, 900), TOWER_Y)
	var wide := YardFacility.picture(kind, YardFacility.READY).get_width()
	return Vector2(roundf((m.x - wide / 2.0) / 10.0) * 10.0, roundf((m.y + 10.0) / 10.0) * 10.0)


## A heap in the way, or so close behind that it would be hidden.
func _heap_in(feet: Rect2) -> bool:
	for h in heaps:
		if h != null and feet.grow_individual(4, 46, 4, 26).intersects(Rect2(h.position + Vector2(-44, -14), Vector2(88, 18))):
			return true
	return false


func can_put(kind: String, at: Vector2) -> bool:
	var feet := Rect2(at + Vector2(-44, -22), Vector2(88, 26))
	if kind != "tower":
		var f: Rect2 = YardFacility.KINDS[kind]["feet"]
		feet = Rect2(at + f.position, f.size)
		if feet.end.y > 552.0 or _in_garage(feet.get_center()) == bool(YardFacility.KINDS[kind]["out"]):
			return false
	else:
		for o in tower_at:
			if absf(o.x - at.x) < 110.0:
				return false
		if absf(at.x - 420.0) < 70.0:                # the gate stays clear
			return false
	if _heap_in(feet):
		return false
	if feet.intersects(Rect2(284, 200, 140, 240)) and feet.intersects(Rect2(290, 330, 130, 90)):
		return false                              # and so does the door
	for x in range(int(feet.position.x / CELL), int((feet.end.x - 1) / CELL) + 1):
		for y in range(int(feet.position.y / CELL), int((feet.end.y - 1) / CELL) + 1):
			if x < 0 or y < 0 or x > 95 or y > 69 or _grid.is_point_solid(Vector2i(x, y)):
				return false
	# nothing may be walled off: from the door to the gate, the truck, the bench
	_block(feet)
	var open := true
	var spots: Array[Vector2] = [Vector2(420, 556), Vector2(800, 288), Vector2(60, 556), Vector2(900, 556)]
	for x in facs:
		spots.append(x.stand)
	for spot in spots:
		open = open and not _grid.get_point_path(_open_cell(Vector2(355, 390)), _open_cell(spot)).is_empty()
	_block()
	return open


func put(kind: String, at: Vector2) -> bool:
	if not can_put(kind, at):
		var f: Rect2 = Rect2(-44, -22, 88, 26) if kind == "tower" else YardFacility.KINDS[kind]["feet"]
		_say("더미가 가리고 있다. 먼저 뜯어내자." if _heap_in(Rect2(at + f.position, f.size)) else "거기에는 놓을 수 없다.", 3.0)
		return false
	placing = ""
	if kind == "tower":
		var i := tower_at.find(NOWHERE)
		tower_at[i] = at
		_sweep(at.x)
		_tower_art[i].position = at - Vector2(0, 2)
		_tower_art[i].modulate.a = 0.42
		_rails[i].position = at + Vector2(0, 2)
		_lead_to(_place("tower", i))
		_start_at = {"kind": "tower", "i": i}
		return true
	var x := _add_fac(kind, at, YardFacility.PLAN, 1 + count("bed") % 4)
	_block()
	x.stand = _stand_by(x)
	_lead_to(x.stand)
	_start_at = {"kind": "fac", "i": facs.find(x)}
	return true


## In front of it if there is room, else behind or beside.
func _stand_by(x: YardFacility) -> Vector2:
	var f := x.feet()
	var c := f.get_center()
	for p: Vector2 in [Vector2(c.x, f.end.y + 10), Vector2(f.position.x - 12, c.y), Vector2(f.end.x + 12, c.y), Vector2(c.x, f.position.y - 12)]:
		if _free(p):
			return p
	return (Vector2(_open_cell(c)) + Vector2(0.5, 0.5)) * CELL


func clear_away(kind: String, i: int) -> void:
	for t in tasks.duplicate():
		if t["kind"] == kind and int(t["i"]) == i:
			_refund(t)
			tasks.erase(t)
	if kind == "tower":
		_fell_tower(i)
	else:
		var x := facs[i]
		if x.ready_now():
			for k: String in x.data()["cost"]:
				stock[k] = int(stock[k]) + int(x.data()["cost"][k]) / 2
		for t in tasks:
			if t["kind"] == "fac" and int(t["i"]) > i:
				t["i"] = int(t["i"]) - 1
		facs.erase(x)
		x.queue_free()
	_start_at = {}
	_block()
	_close_menu()


func _fell_tower(i: int) -> void:
	if tower_men[i]:
		var a: YardActor = tower_men[i]
		_leave_post(a)
		a.guard = false
		if a != hero:
			set_guard(a, true)
	towers[i] = false
	tower_lv[i] = 0
	_beams.erase(i)
	for t in tasks.duplicate():
		if t["kind"] == "raise" and int(t["i"]) == i:
			tasks.erase(t)
	tower_at[i] = NOWHERE
	_tower_art[i].modulate.a = 0.0
	_tower_art[i].texture = load(ART + "defense/tower_building.png")
	_rails[i].visible = false
	for n: Node in _tower_bits[i]:
		if n is PointLight2D:
			_lamps.erase(n)
		n.queue_free()
	_tower_bits[i] = []


## The tower's own pictures for the step it has reached.
func _dress_tower(i: int) -> void:
	var n := "tower" if tower_lv[i] < 2 else "tower%d" % tower_lv[i]
	_tower_art[i].texture = load(ART + "defense/%s_back.png" % n)
	_rails[i].texture = load(ART + "defense/%s_front.png" % n)
	_rails[i].visible = true
	if tower_lv[i] < 3 or _beams.has(i):
		return
	var head := Sprite2D.new()                    # the searchlight on the rail
	head.texture = load(ART + "defense/searchlight.png")
	head.hframes = 3
	head.frame = 1
	head.position = tower_at[i] + Vector2(30, 3)
	head.offset = Vector2(0, -125)
	_sort.add_child(head)
	var cone := Polygon2D.new()
	cone.color = Color(1.0, 0.95, 0.74, 0.13)
	cone.material = _unlit()
	cone.z_index = 3
	cone.visible = false
	add_child(cone)
	var pool := _lamp(tower_at[i] + Vector2(0, 110), 2.6, 120.0)
	pool.color = Color(1.0, 0.94, 0.78)
	pool.scale = Vector2(1.0, 0.72)
	pool.set_meta("beam", i)
	_beams[i] = {"head": head, "cone": cone, "pool": pool, "at": tower_at[i] + Vector2(0, 110)}
	_tower_bits[i].append_array([head, cone, pool])


## The searchlights follow the nearest infected while someone is up there and the power is on.
func _sweep_beams(delta: float) -> void:
	for e in foes:
		e.slow = 1.0
	for i: int in _beams:
		var b: Dictionary = _beams[i]
		var man := tower_men[i]
		var on: bool = powered and not foes.is_empty() and man != null and not man.down and not man.asleep and man.lift >= LIFT
		(b["cone"] as Polygon2D).visible = on
		if b.get("on") != on:
			(b["head"] as Sprite2D).texture = load(ART + "defense/searchlight%s.png" % ("_on" if on else ""))
			(b["head"] as Sprite2D).material = _unlit() if on else null
		b["on"] = on
		if not on:
			continue
		var from := tower_at[i] + Vector2(30, -126)
		var best: YardActor = null
		for e in foes:
			if e.position.y < ROAD_END and (best == null or e.position.distance_to(tower_at[i]) < best.position.distance_to(tower_at[i])):
				best = e
		if best != null:
			b["at"] = (b["at"] as Vector2).move_toward(best.position + Vector2(0, -16), delta * 320.0)
		var at: Vector2 = b["at"]
		(b["pool"] as PointLight2D).position = at
		var side := (at - from).orthogonal().normalized() * 62.0
		(b["cone"] as Polygon2D).polygon = PackedVector2Array([from + side * 0.08, at + side, at - side, from - side * 0.08])
		(b["head"] as Sprite2D).frame = 0 if at.x < from.x - 70.0 else (2 if at.x > from.x + 70.0 else 1)
		for e in foes:
			if (e.position + Vector2(0, -16)).distance_to(at) < 84.0:
				e.slow = DAZZLED


## Whoever stands on a tower is lit by its lamp.
func _hang_lamp(i: int) -> void:
	for part: String in ["tower_lamp", "tower_lamp_light"]:
		var s := Sprite2D.new()
		s.texture = load(ART + "defense/" + part + ".png")
		s.centered = false
		s.offset = Vector2(-48, -139)
		s.position = tower_at[i] + Vector2(0, 3)
		if part == "tower_lamp_light":
			s.material = _unlit()
		_sort.add_child(s)
		_tower_bits[i].append(s)
	_tower_bits[i].append(_lamp(tower_at[i] + Vector2(-20, -112), 1.15, 105.0))


func _unlit() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return m


func _flame(at: Vector2) -> void:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = _reel("defense/torch_fire", 4, 9.0, true)
	s.position = at
	s.material = _unlit()
	s.z_index = 1
	s.play("default")
	s.frame = _rng.randi() % 4
	_flames.append(s)
	add_child(s)


func _reel(file: String, n: int, fps: float, loop: bool) -> SpriteFrames:
	var out := SpriteFrames.new()
	out.set_animation_speed("default", fps)
	out.set_animation_loop("default", loop)
	var tex: Texture2D = load(ART + file + ".png")
	var w := tex.get_width() / float(n)
	for k in n:
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(k * w, 0, w, tex.get_height())
		out.add_frame("default", a)
	return out


## A short effect that plays once and goes.
func _pop(file: String, n: int, fps: float, at: Vector2, lit: bool = true) -> void:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = _reel("fx/" + file, n, fps, false)
	s.position = at.round()
	s.z_index = 2
	if not lit:
		s.material = _unlit()
	s.play("default")
	s.animation_finished.connect(s.queue_free)
	add_child(s)


func _lamp(at: Vector2, energy: float, radius: float) -> PointLight2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(0.7, 0.7, 0.7), Color(0.22, 0.22, 0.22), Color.BLACK])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var p := PointLight2D.new()
	p.texture = tex
	p.position = at
	p.texture_scale = radius * 2.0 / 128.0
	p.color = Color(1.0, 0.78, 0.52)
	p.set_meta("energy", energy)
	add_child(p)
	_lamps.append(p)
	return p


func _dress(s: Slot) -> void:
	var name := s.art()
	if s.sprite.get_meta("art", "") != name:
		s.sprite.set_meta("art", name)
		s.sprite.region_enabled = false
		s.sprite.texture = load(ART + "fence/" + name + ".png")
	s.sprite.offset = Vector2(0, -88)
	s.sprite.position = Vector2(s.index * 120.0, 598)


## A trap or lure appears where it was set; used-up or broken ones go away.
func _dress_trap(s: Slot) -> void:
	for old in s.trap_art:
		old.queue_free()
	s.trap_art.clear()
	for id: String in s.traps:
		var art := Sprite2D.new()
		art.texture = load(ART + "defense/%s_%d.png" % [id, 1 if int(s.traps[id]) * 2 > int(TRAPS[id]["uses"]) else 2])
		art.centered = false
		art.position = Vector2(s.index * 120.0, 626)
		if id == "nails":
			_floor.add_child(art)
		else:
			art.offset = Vector2(0, -44)
			_sort.add_child(art)
		s.trap_art.append(art)
	if s.lure_art:
		s.lure_art.queue_free()
		s.lure_art = null
	if s.lure:
		s.lure_art = Sprite2D.new()
		s.lure_art.texture = load(ART + "defense/lure.png")
		s.lure_art.position = Vector2(s.index * 120.0 + 60, 599)
		s.lure_art.offset = Vector2(0, -34)
		_sort.add_child(s.lure_art)


# ------------------------------------------------------------------ walking

func _in_garage(p: Vector2) -> bool:
	return p.x < 716.0 and p.y < 362.0


## Marks the ground nobody can stand on. Again whenever a tower goes up.
func _block(more: Rect2 = Rect2()) -> void:
	_grid.region = Rect2i(0, 0, 96, 86)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = Vector2(CELL, CELL) / 2.0
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	_grid.fill_solid_region(_grid.region, false)     # update() keeps the old marks
	var solid := SOLID.duplicate()
	for i in tower_at.size():
		if towers[i]:
			solid.append(Rect2(tower_at[i] + Vector2(-38, -20), Vector2(76, 24)))
	for x in facs:
		solid.append(x.feet())
	if more.size.x > 0.0:
		solid.append(more)
	for q: Rect2 in solid:                           # every cell whose middle lies in it
		var a := Vector2i((q.position / CELL - Vector2(0.5, 0.5)).ceil())
		var b := Vector2i((q.end / CELL - Vector2(0.5, 0.5)).ceil())
		_grid.fill_solid_region(Rect2i(a, b - a).intersection(_grid.region))


func _free(p: Vector2) -> bool:
	var c := Vector2i(p / CELL).clamp(Vector2i.ZERO, Vector2i(95, 85))
	return not _grid.is_point_solid(c)


## The nearest ground one can stand on.
func _open_cell(p: Vector2) -> Vector2i:
	var mid := Vector2i(p / CELL).clamp(Vector2i.ZERO, Vector2i(95, 85))
	if not _grid.is_point_solid(mid):
		return mid
	var best := Vector2i(35, 45)
	var near := 1e9
	for ring in range(1, 96):                # outward, until nothing nearer can come
		if near < 1e9 and (ring - 1) * CELL > sqrt(near):
			break
		for k in range(-ring, ring + 1):
			for c: Vector2i in [mid + Vector2i(k, -ring), mid + Vector2i(k, ring), mid + Vector2i(-ring, k), mid + Vector2i(ring, k)]:
				if _grid.region.has_point(c) and not _grid.is_point_solid(c):
					var d := ((Vector2(c) + Vector2(0.5, 0.5)) * CELL).distance_squared_to(p)
					if d < near:
						near = d
						best = c
	return best


func _clear(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 4.0)
	for i in n + 1:
		if not _free(a.lerp(b, float(i) / maxf(1.0, n))):
			return false
	return true


## Round the furniture and through the door. The end may be on something (a bed, a tower): the last step goes straight.
func _route(from: Vector2, to: Vector2) -> Array[Vector2]:
	var pts: Array[Vector2] = [from]
	if not (_free(from) and _free(to) and _clear(from, to)):
		var goal := _open_cell(to)
		pts.append_array(_grid.get_point_path(_open_cell(from), goal, true))
		if pts.size() > 1 and Vector2i(pts[-1] / CELL) != goal:      # cut off: as near as the ground allows
			to = pts[-1]
	pts.append(to)
	var out: Array[Vector2] = []
	var k := 0
	while k < pts.size() - 1:                    # skip every corner that can be cut
		var next := k + 1
		for j in range(pts.size() - 1, k + 1, -1):
			if _clear(pts[k], pts[j]):
				next = j
				break
		k = next
		out.append(pts[k])
	return out


## The player sends the hero somewhere: jobs wait, the view comes along.
func _lead_to(p: Vector2) -> void:
	if hero.down or ended:
		return
	var at := p
	if not _free(p):                             # slide along a wall instead of hopping from cell to cell
		at = (Vector2(_open_cell(p)) + Vector2(0.5, 0.5)) * CELL
		if _free(Vector2(p.x, at.y)):
			at.x = p.x
		elif _free(Vector2(at.x, p.y)):
			at.y = p.y
	if hero.guard:
		_leave_post(hero)
		hero.guard = false
	_target = null
	_idle = 0.0
	_follow = true
	_start_at = {}
	_wake = null
	_go_trade = false
	hero.care = ""
	_goal_at = at
	hero.asleep = false
	hero.hammer = ""
	if hero.position.distance_to(at) > 4.0:
		hero.path = _route(hero.position, at)


## Where the hero has to stand for a job.
func _place(kind: String, i: int) -> Vector2:
	match kind:
		"make": return _bench_of(CRAFT[i]["at"]).stand
		"fac": return facs[i].stand
		"tower", "raise": return tower_at[i] + Vector2(-52, 4)
		"car", "dent": return Vector2(800, 288)
		"heap": return heaps[i].position + Vector2(-52, 4) if heaps[i] != null else hero.position
	return slots[i].work_at()


func _bench_of(kind: String) -> YardFacility:
	return facs[0] if kind == "bench" else facs[1]


func at_hand(kind: String, i: int) -> bool:
	return not hero.down and hero.position.distance_to(_place(kind, i)) < NEAR


## The unfinished job the hero is standing at.
func _job_here() -> Dictionary:
	if hero.weapon != "hammer":
		return {}
	for t in tasks:
		if at_hand(t["kind"], int(t["i"])):
			return t
	return {}


## E: the obvious thing right here. Mend or rebuild the fence, or open the bench.
func _quick(first: bool) -> void:
	if not _job_here().is_empty() and hero.hammer != "":
		if first:
			_tap()
		return
	var z := sleeper_near()
	if z:
		if first:
			_rouse(z)
		return
	if _by_trader():
		if first:
			screens.trade()
		return
	for s in slots:
		if at_hand("slot", s.index):
			if hero.weapon != "hammer" and (s.level < 0 or s.hp < s.max_hp()):
				_say(NO_HAMMER, 4.0)
				return
			if not order("fix" if s.level >= 0 else "up", s.index) and first:
				_say("여기는 멀쩡하다." if s.level >= 0 and s.hp >= s.max_hp() else "목재가 모자라다.")
			return
	for h in heaps.size():
		if heaps[h] != null and at_hand("heap", h):
			if hero.weapon != "hammer":
				_say(NO_HAMMER, 4.0)
			else:
				order("heap", h)
			return
	var i := near_fac()
	if i >= 0:
			var x := facs[i]
			if order("fac", i) or (hero.weapon != "hammer" and not x.ready_now()):
				return
			if not first:
				return
			if (x.kind == "bed" or x.kind == "clinic") and x.ready_now():
				lie_down(x)
			elif x.kind == "stove" and x.ready_now() and hero.food < 0.85 and int(stock["food"]) > 0:
				hero.care = "eat"
			elif x.kind == "rain" and x.ready_now() and hero.water < 0.85 and int(stock["water"]) > 0:
				hero.care = "drink"
			else:
				_picked = {"kind": "fac", "i": i, "rect": facs[i].rect()}
				_menu_key = ""


## The equipment the hero is standing at. A bed counts from any side.
func near_fac() -> int:
	var best := -1
	var near := 1e9
	for i in facs.size():
		var x := facs[i]
		if at_hand("fac", i) or (x.kind == "bed" and x.feet().grow(26.0).has_point(hero.position)):
			var d := minf(hero.position.distance_to(x.stand), hero.position.distance_to(x.feet().get_center()))
			if d < near:
				near = d
				best = i
	return best


func _walk(a: YardActor, to: Vector2) -> void:
	if a.position.distance_to(to) > 2.0:
		a.path = _route(a.position, to)


# ------------------------------------------------------------------ the hero's jobs

## How many of this the truck still takes; without a name, all of its own parts together.
func car_needs(id: String = "") -> int:
	var n := 0
	for k in range(car_stage, CAR.size()):
		for c: String in CAR[k]["cost"]:
			if c == id or (id == "" and FOR_CAR.has(c)):
				n += int(CAR[k]["cost"][c])
	return n


func can_pay(cost: Dictionary) -> bool:
	for k: String in cost:
		if int(stock[k]) < int(cost[k]):
			return false
	return true


func _pay(cost: Dictionary) -> void:
	for k: String in cost:
		stock[k] = int(stock[k]) - int(cost[k])


## What a job would take; empty when there is nothing to do there.
func _job(kind: String, i: int, id: String = "") -> Dictionary:
	var cost := {}
	var secs := 0.0
	match kind:
		"up":
			if _planned(i) >= top_level():
				return {}
			cost = STEPS[_planned(i) + 1]["cost"]
			secs = float(STEPS[_planned(i) + 1]["secs"])
		"fix":
			if slots[i].level < 0 or slots[i].hp >= slots[i].max_hp():
				return {}
			cost = FIX_COST
			secs = FIX_SECS
		"tower":
			if towers[i] or tower_at[i] == NOWHERE or _has_task("tower", i):
				return {}
			cost = TOWER_COST
			secs = TOWER_SECS
		"raise":
			if not towers[i] or tower_lv[i] >= 3 or _has_task("raise", i):
				return {}
			cost = TOWER_STEPS[tower_lv[i] - 1]["cost"]
			secs = float(TOWER_STEPS[tower_lv[i] - 1]["secs"])
		"trap":
			if not _can_set(i, id):
				return {}
			cost = TRAPS[id]["cost"]
			secs = float(TRAPS[id]["secs"])
		"make":
			if not knows(i) or not _bench_of(CRAFT[i]["at"]).ready_now() or (CRAFT[i].has("once") and (made.has(CRAFT[i]["id"]) or _has_task("make", i))) or (CRAFT[i]["id"] == "hone" and (honed == day or _has_task("make", i))):
				return {}
			cost = CRAFT[i]["cost"]
			secs = float(CRAFT[i]["secs"])
		"car":
			if car_stage >= CAR.size() or _has_task("car", 0):
				return {}
			cost = CAR[car_stage]["cost"]
			secs = float(CAR[car_stage]["secs"])
		"fac":
			var x := facs[i]
			if _has_task("fac", i) or (x.ready_now() and x.hp >= float(x.data()["hp"])):
				return {}
			cost = x.data()["cost"] if x.state == YardFacility.PLAN else (FIX_COST if x.ready_now() else x.data()["mend"])
			secs = 3.0 if x.ready_now() else float(x.data()["secs"])
		"dent":
			if car_hp >= 99.0 or _has_task("dent", 0):
				return {}
			cost = CAR_FIX
			secs = 6.0
		"heap":
			if heaps[i] == null or _has_task("heap", i):
				return {}
			secs = float(HEAPS[heaps[i].get_meta("kind")]["secs"])
	return {"cost": cost, "secs": secs}


## The hero starts on it, standing right there.
func order(kind: String, i: int, id: String = "") -> bool:
	var job := _job(kind, i, id)
	if hero.down or ended or tasks.size() >= 8 or job.is_empty() or not at_hand(kind, i) or not can_pay(job["cost"]):
		return false
	if hero.weapon != "hammer":               # work is done with the hammer, nothing else
		_say(NO_HAMMER, 4.0)
		return false
	_pay(job["cost"])
	tasks.append({"kind": kind, "i": i, "id": id, "left": job["secs"], "total": job["secs"], "cost": job["cost"]})
	_idle = 0.0
	return true


func knows(k: int) -> bool:
	return not CRAFT[k].has("plan") or plans.has(CRAFT[k]["plan"])


func _can_set(i: int, id: String) -> bool:
	if id == "lure" and (not plans.has("lure") or i == 3):      # never on the gate
		return false
	for t in tasks:
		if t["kind"] == "trap" and int(t["i"]) == i and t["id"] == id:
			return false
	return not slots[i].lure if id == "lure" else not slots[i].traps.has(id)


## How far a fence piece can be taken; the last step needs its blueprint.
func top_level() -> int:
	return LEVELS.size() - 1 if plans.has("shock") else LEVELS.size() - 2


func _planned(i: int) -> int:
	var n := slots[i].level
	for t in tasks:
		if t["kind"] == "up" and int(t["i"]) == i:
			n += 1
	return n


func _has_task(kind: String, i: int) -> bool:
	for t in tasks:
		if t["kind"] == kind and int(t["i"]) == i:
			return true
	return false


func _drop_tasks() -> void:
	for t in tasks:
		_refund(t)
	tasks.clear()
	hero.hammer = ""


func _refund(t: Dictionary) -> void:
	for k: String in t["cost"]:
		stock[k] = int(stock[k]) + int(t["cost"][k])
	if t["kind"] == "fac":
		facs[int(t["i"])].working = false
		facs[int(t["i"])].look(day)
	elif t["kind"] == "tower":
		_tower_art[int(t["i"])].modulate.a = 0.42


func _task_name(t: Dictionary) -> String:
	var i := int(t["i"])
	match String(t["kind"]):
		"up": return slots[i].title() + (" 다시 세우기" if slots[i].level < 0 else " 보강하기")
		"fix": return slots[i].title() + " 고치기"
		"tower": return "망루 짓기"
		"raise": return "망루 " + String(TOWER_STEPS[tower_lv[i] - 1]["name"])
		"fac": return String(facs[i].data()["name"]) + (" 놓기" if facs[i].state == YardFacility.PLAN else " 고치기")
		"trap": return "%s %s" % [slots[i].title(), TRAPS[t["id"]]["name"]]
		"car": return "트럭 " + String(CAR[car_stage]["name"])
		"dent": return "트럭 찌그러진 곳 펴기"
		"heap": return "더미 뜯기"
	return String(CRAFT[i]["name"]) + " 만들기"


func _work(delta: float) -> void:
	hero.hammer = ""
	# far away: run, and keep running until nearly there, so the pace does not change back and forth
	var on_foot := hero.position.distance_to(_goal_at) if hero.moving() and _goal_at.x >= 0.0 else 0.0
	hero.running = not foes.is_empty() or on_foot > (30.0 if hero.running else 90.0)      # no strolling in a raid
	hero.speed = 132.0 if hero.running else 92.0
	if hero.down:
		return
	if hero.guard:
		_idle = 0.0
	if _fight():
		return
	if hero.moving():
		_idle = 0.0
		return
	_goal_at = Vector2(-1, -1)
	if not _start_at.is_empty() and at_hand(_start_at["kind"], int(_start_at["i"])):
		var go := _start_at
		_start_at = {}
		if not order(go["kind"], int(go["i"])) and hero.weapon == "hammer":
			_say("재료가 모자란다. 자리만 잡아 두었다.", 5.0)
	if _wake != null:
		if not _wake.asleep:
			_wake = null
		elif hero.position.distance_to(_wake.position) < 75.0:
			_rouse(_wake)
			_wake = null
	if hero.care != "" and _tend(hero, delta):
		return
	var t := _job_here()
	if t.is_empty():
		_doing = {}
		if hero.guard:
			return
		_idle += delta
		if not foes.is_empty() or not is_night():
			hero.asleep = false
		elif _idle > 6.0 and not hero.asleep and not alarmed():       # a quiet night: to bed
			if _claim(hero) != null:
				hero.care = "rest"
		return
	_idle = 0.0
	hero.asleep = false
	var i := int(t["i"])
	var at := _place(t["kind"], i)
	var way := "hammer_back"
	match String(t["kind"]):
		"tower", "raise", "trap", "dent", "fac", "heap": way = "hammer_right"
		"car": way = "car_right"
		"up", "fix": way = "fix_right"
	if hero.position.distance_to(at) > 2.0:
		hero.path = [at]
		return
	hero.hammer = way
	if not is_same(_doing, t):                  # down to work, however it was started: the menu is in the way
		_doing = t
		if not String(_picked.get("kind", "build")) in ["build", "person"]:
			_close_menu()
	t["left"] = float(t["left"]) - delta * work_rate()
	_keep_time(t, delta)
	if t["kind"] == "tower":
		_tower_art[i].modulate.a = 1.0
	if t["kind"] == "fac" and not facs[i].working and not facs[i].ready_now():
		facs[i].working = true
		facs[i].look(day)
	if float(t["left"]) > 0.0:
		return
	tasks.erase(t)
	hero.hammer = ""
	hero.face = "front"
	var fine := _hits >= need_hits(t)
	_hits = 0
	_beat = 0.0
	_tapped = false
	match String(t["kind"]):
		"up":
			var s := slots[i]
			var lost := s.max_hp() - s.hp if s.level >= 0 else 0.0
			s.level = mini(LEVELS.size() - 1, s.level + 1)
			if fine:
				s.extra = 30.0
			s.hp = maxf(20.0, s.max_hp() - lost)
			_dress(s)
			_burst(s.rect().get_center(), Color(0.8, 0.66, 0.44), 8)
		"fix":
			if slots[i].level >= 0:
				slots[i].hp = minf(slots[i].max_hp(), slots[i].hp + FIX_HP)
				_dress(slots[i])
		"car":
			_say(CAR[car_stage]["done"], 7.0)
			car_stage += 1
			car_hp = 100.0
			_car_art.texture = load(ART + "car/car_%d.png" % car_stage)
			_burst(Vector2(840, 200), Color(1.0, 0.86, 0.5), 30)
		"dent":
			car_hp = minf(100.0, car_hp + 45.0)
		"tower":
			towers[i] = true
			tower_lv[i] = 1
			tower_hp[i] = TOWER_HP[1]
			_dress_tower(i)
			_hang_lamp(i)
			_block()
			_say("망루가 섰습니다. 누르면 사람을 올릴 수 있습니다.")
		"raise":
			tower_lv[i] += 1
			tower_hp[i] = TOWER_HP[tower_lv[i]]
			_dress_tower(i)
			_burst(tower_at[i] + Vector2(0, -90), Color(0.7, 0.74, 0.78), 12)
			_say("%s 완성했다. %s." % [_j(TOWER_LOOKS[tower_lv[i]], "을", "를"), TOWER_STEPS[tower_lv[i] - 2]["info"]], 7.0)
		"fac":
			var x := facs[i]
			var fresh := not x.ready_now()
			x.finish(day)
			_burst(x.position + Vector2(x.rect().size.x / 2.0, -30), Color(0.85, 0.72, 0.5), 14)
			if fresh:
				_say("%s 쓸 수 있다. %s." % [_j(x.data()["name"], "을", "를"), x.data()["info"]], 6.0)
				if x.kind == "comms":
					var way_to := _hear_road()
					if hour < LAST_LEAVE - 1.0:
						_plan_calls(true)
						_say("통신탑에 목소리가 잡힌다! %s원정 지도(M)를 보자." % way_to, 8.0)
					elif way_to != "":
						_say("통신탑에 목소리가 잡힌다! " + way_to, 8.0)
		"trap":
			if t["id"] == "lure":
				for o in slots:                 # one radio: hanging a second takes the first down
					if o.lure:
						o.lure = false
						_dress_trap(o)
				slots[i].lure = true
			else:
				slots[i].traps[t["id"]] = int(TRAPS[t["id"]]["uses"])
			_dress_trap(slots[i])
		"make":
			if CRAFT[i].has("once"):
				made.append(CRAFT[i]["id"])
				_say("%s 완성! %s" % [CRAFT[i]["name"], CRAFT[i]["info"]], 6.0)
			match String(CRAFT[i]["id"]):
				"bolts": stock["bolts"] = int(stock["bolts"]) + BOLTS
				"fire": stock["fire"] = int(stock["fire"]) + 2
				"cans":
					cans = true
					_cans_art.visible = true
				"steel", "tips", "edge", "filter": pass
				"plate": stock["plate"] = int(stock["plate"]) + 1
				"hone":
					honed = day
					_say("모두의 무기를 손질했다. 내일 아침까지 20% 세진다.", 6.0)
				"armor":
					armors += 1
					_say("누빈 작업복 완성. 사람을 눌러 입혀 주세요.")
				"crossbow":
					rack["crossbow"] = int(rack["crossbow"]) + 1
					stock["bolts"] = int(stock["bolts"]) + BOLTS
					_say("석궁 완성! " + _new_weapon("crossbow"), 7.0)
				_:
					rack[CRAFT[i]["id"]] = int(rack[CRAFT[i]["id"]]) + 1
					_say("%s 완성! %s" % [CRAFT[i]["name"], _new_weapon(CRAFT[i]["id"])], 7.0)
		"heap":
			var h := heaps[i]
			var gives: Dictionary = HEAPS[h.get_meta("kind")]["gives"]
			var words := PackedStringArray()
			for k: String in gives:
				var n := int(gives[k]) + (1 if fine else 0)
				stock[k] = int(stock[k]) + n
				words.append("%s %d" % [NAMES[k], n])
			if _rng.randf() < 0.12:
				stock["parts"] = int(stock["parts"]) + 1
				words.append("부품 1")
			_burst(h.position + Vector2(0, -16), Color(0.72, 0.56, 0.36), 18)
			_say("더미에서 %s 얻었다." % _j(", ".join(words), "을", "를"), 5.0)
			heaps[i] = null
			h.queue_free()
			guide.did("heap")
	if fine:
		_fine_work(t)


## Work struck in time comes out better than it was planned.
func _fine_work(t: Dictionary) -> void:
	var note := ""
	match String(t["kind"]):
		"up": note = "울타리가 더 단단하다"
		"heap": note = "하나씩 더 건졌다"
		"fix":
			var s := slots[int(t["i"])]
			s.hp = minf(s.max_hp(), s.hp + 40.0)
			note = "더 말끔히 고쳤다"
		"trap":
			if t["id"] != "lure":
				slots[int(t["i"])].traps[t["id"]] = int(float(TRAPS[t["id"]]["uses"]) * 1.4)
				note = "함정이 더 오래간다"
		"make":
			if CRAFT[int(t["i"])]["id"] == "bolts":
				stock["bolts"] = int(stock["bolts"]) + 4
				note = "볼트가 4개 더 나왔다"
			elif CRAFT[int(t["i"])]["id"] == "fire":
				stock["fire"] = int(stock["fire"]) + 1
				note = "화염병이 1개 더 나왔다"
	if note == "":
		for k: String in ["scrap", "wood", "cloth"]:
			if (t["cost"] as Dictionary).has(k):
				stock[k] = int(stock[k]) + 1
				note = "%s 1개를 아꼈다" % NAMES[k]
				break
	bubbles.append({"at": hero.position + Vector2(0, -98), "text": "솜씨 좋게! " + note, "left": 2.4, "loud": false})


## The hammer falls once a beat. A blow in time (E) drives the work on; two or three make it fine work.
const BEAT := 1.15
const SWEET := 0.16                      # how far off the beat still counts

func _keep_time(t: Dictionary, delta: float) -> void:
	_hits = int(t.get("hits", 0))
	_ring = maxf(0.0, _ring - delta * 2.0)
	_beat += delta / BEAT
	if _beat >= 1.0:
		_beat -= 1.0
		_tapped = false


func need_hits(t: Dictionary) -> int:
	return 2 if float(t["total"]) / work_rate() < 6.0 else 3


func _tap() -> void:
	var t := _job_here()
	if t.is_empty() or hero.moving() or hero.hammer == "" or _tapped:
		return
	_tapped = true                           # one try a beat
	if absf(_beat - 0.7) > SWEET:
		return
	_hits += 1
	t["hits"] = _hits
	_ring = 1.0
	t["left"] = float(t["left"]) - 0.9
	_quake = maxf(_quake, 0.7)
	_burst(hero.position + Vector2(18, -40), Color(1.0, 0.8, 0.45), 7)


## For the overlay: 0-1 through the beat, or -1 when no work is going on.
func beat() -> float:
	return _beat if hero.hammer != "" and not hero.moving() and not _job_here().is_empty() else -1.0


# ------------------------------------------------------------------ by day in the yard

## A few heaps lie about each morning; what was not taken apart stays.
func _litter() -> void:
	for i in heaps.size():
		if heaps[i] != null or _rng.randf() < 0.2:
			continue
		for n in 30:
			var at := Vector2(_rng.randf_range(70, 900), _rng.randf_range(405, 515)).round()
			var ok := _free(at) and _free(at + Vector2(-52, 4)) and absf(at.x - 420.0) > 60.0
			for x in facs:
				ok = ok and not x.rect().grow(44.0).has_point(at)
			for k in tower_at.size():
				ok = ok and at.distance_to(tower_at[k]) > 100.0
			for h in heaps:
				ok = ok and (h == null or h.position.distance_to(at) > 150.0)
			if not ok:
				continue
			var kind: String = ["wood", "wood", "scrap", "scrap", "rags"][_rng.randi() % 5]
			var heap := Node2D.new()
			heap.position = at
			heap.set_meta("kind", kind)
			heaps[i] = heap
			_sort.add_child(heap)
			for part: Array in ([["yard/defense/tower_broken", Vector2(-48, -136)]] if kind == "wood" else ([["items/scrap", Vector2(-34, -30)], ["items/scrap", Vector2(4, -32)], ["items/scrap", Vector2(-16, -24)]] if kind == "scrap" else [["items/cloth_bag", Vector2(-26, -31)], ["items/cloth", Vector2(-2, -27)]])):
				var art := Sprite2D.new()
				art.texture = load("res://art/%s.png" % part[0])
				art.centered = false
				art.position = part[1]
				heap.add_child(art)
			break


func heap_rect(i: int) -> Rect2:
	return Rect2(heaps[i].position + Vector2(-44, -40), Vector2(88, 42))


## Now and then a few come up the road in broad daylight, with everyone away.
func _strays() -> void:
	if hour < _stray_at or is_night() or leaving:
		return
	_stray_at = 99.0
	var n := mini(3, 1 + _rng.randi() % (1 + day / 3))
	var x := _rng.randf_range(120, 840)
	for k in n:
		_foe(Vector2(clampf(x + k * 46.0, 30, 930), ROAD_END + 12.0 + k * 12), "c" if day >= 5 and _rng.randf() < 0.3 else "")
	if _rush:
		_set_speed(1.0)
	hero.asleep = false
	_say("대낮에 감염체 %d마리가 길을 따라온다! 무기를 들자(X)." % n, 8.0)
	bubbles.append({"at": hero.position + Vector2(0, -98), "text": "대낮에?!", "left": 1.6, "loud": true})


# ------------------------------------------------------------------ the crew

## Only people on guard fight. Without a post they stand near the gate.
## The hero swings a hammer: at whoever the player clicked, or at anything that comes within reach.
func _fight() -> bool:
	hero.fighting = true                      # what is in hand shows: the hammer or a weapon
	if hero.guard:
		return false
	if hero.weapon == "hammer":               # a tool, not a weapon
		_target = null
		return false
	var bow := hero.weapon == "crossbow" and int(stock["bolts"]) > 0
	var far := float(WEAPONS["crossbow"]["reach"])
	if _target != null and not foes.has(_target):
		_target = null
	if _target != null:
		hero.asleep = false
		_idle = 0.0
		var spot := _target.position
		var reach := 46.0
		if _target.goal >= 0:                         # still outside: strike over the fence
			spot = Vector2(clampf(_target.position.x, 24, 936), 580)
			reach = 12.0
		if bow and hero.position.distance_to(_target.position) < far - 20.0:
			hero.path.clear()
			if hero.cool <= 0.0:
				_shoot(hero, far)
			return true
		if hero.position.distance_to(spot) > reach:
			if hero.path.is_empty() or hero.path[-1].distance_to(spot) > 16.0:
				hero.path = _route(hero.position, spot)
			return true
		hero.path.clear()
		hero.face = "front" if _target.goal >= 0 else hero.face
		if hero.cool <= 0.0:
			_strike(hero)
		return true
	if hero.moving() or hero.cool > 0.0:
		return false
	var busy := not _job_here().is_empty()
	if bow and not busy:
		var n := shots.size()
		_shoot(hero, far)
		if shots.size() > n:
			return true
	for e in foes:                                    # with work in hand, only what got inside counts
		if (e.goal < 0 or not busy) and e.position.distance_to(hero.position) < 76.0:
			_strike(hero)
			return true
	return false


## X: the hammer to work, the weapon to fight.
## The first weapon made goes to the hero's belt; later ones wait on the rack.
func _new_weapon(w: String) -> String:
	if gear == "":
		rack[w] = int(rack[w]) - 1
		gear = w
		return "X로 바꿔 든다."
	return "V로 바꿔 들거나, 동료를 눌러 쥐여 준다."


## V: the next weapon from the rack.
func next_weapon() -> void:
	var all := rack.keys()
	var from := all.find(gear)
	for k in all.size():
		var w: String = all[(from + 1 + k) % all.size()]
		if int(rack[w]) > 0 and w != gear:
			give(hero, w)
			_target = null
			_say("%s 들었다. %s" % [_j(WEAPONS[w]["name"], "을", "를"), "볼트가 없어 휘두르기만 한다. 작업대에서 볼트를 만들자." if w == "crossbow" and int(stock["bolts"]) <= 0 else "다음 무기: V, 망치: X"], 5.0)
			return
	if gear != "" and hero.weapon == "hammer":
		swap_hands()
	else:
		_say("바꿔 들 무기가 없다. 작업대에서 더 만들 수 있다." if gear != "" else NO_WEAPON, 4.0)


func swap_hands() -> void:
	if gear == "":
		_say(NO_WEAPON, 5.0)
	else:
		hero.arm(gear if hero.weapon == "hammer" else "hammer")
		_target = null
		if hero.weapon == "hammer" and hero.guard:
			set_guard(hero, false)
		_say("%s 들었다.%s" % [_j(WEAPONS[hero.weapon]["name"], "을", "를"), " 싸울 수 있지만 일은 안 된다." if hero.weapon != "hammer" else " 이제 일은 되지만 공격은 안 한다."], 3.0)


## Weapon out, if there is one. False: the hero has nothing to fight with.
func _draw_weapon() -> bool:
	if gear == "":
		_say(NO_WEAPON, 5.0)
		return false
	if hero.weapon == "hammer":
		hero.arm(gear)
	return true


func set_guard(a: YardActor, on: bool) -> void:
	if a.down or a.trip or (a == hero and on and not _draw_weapon()):
		return
	a.guard = on
	a.healing = false
	a.asleep = false
	a.rally = false
	if on:
		if a.post < 0:
			for i: int in [3, 5, 1, 4, 2]:
				if not _manned(i):
					post_to(a, i)
					return
			post_to(a, 3)
	else:
		_leave_post(a)
		if a != hero:
			_walk(a, Vector2(300 + a.position.x / 6.0, 440))


func give(a: YardActor, weapon: String) -> void:
	if int(rack[weapon]) <= 0:
		return
	rack[weapon] = int(rack[weapon]) - 1
	if a == hero:
		if gear != "":
			rack[gear] = int(rack[gear]) + 1
		gear = weapon
		hero.arm(weapon)
		return
	rack[a.weapon] = int(rack[a.weapon]) + 1
	a.arm(weapon)


func post_to(a: YardActor, where: int) -> void:
	if a.down or a.trip or (a == hero and not _draw_weapon()):
		return
	a.asleep = false
	a.care = ""
	a.rally = false
	_leave_post(a)
	a.guard = true
	a.post = where
	if where >= 100:
		if tower_men[where - 100] != null:
			set_guard(tower_men[where - 100], false)
		tower_men[where - 100] = a
		_walk(a, tower_at[where - 100])
	else:
		a.at_slot = where
		_walk(a, _stand(a, where))


func _leave_post(a: YardActor) -> void:
	for i in tower_men.size():
		if tower_men[i] == a:
			tower_men[i] = null
	a.post = -1
	a.at_slot = -1
	a.lift = 0.0


func _manned(i: int) -> bool:
	for a in people:
		if a.guard and not a.down and a.post == i:
			return true
	return false


func _stand(a: YardActor, i: int) -> Vector2:
	return slots[i].guard_at() + Vector2((people.find(a) - 2) * 20.0, 0)


## A bed for this person: the one they have, or a free one. When beds are short the most tired go first.
func _claim(a: YardActor) -> YardFacility:
	if a.bed != null and is_instance_valid(a.bed) and (a.bed as YardFacility).ready_now():
		return a.bed
	a.bed = null
	var open: Array[YardFacility] = []
	for x in facs:
		if (x.kind == "bed" or (x.kind == "clinic" and a.hp < a.max_hp * 0.6)) and x.ready_now() and _sleeper_of(x) == null:
			open.append(x)
	var ahead := 0
	for o in people:
		if o != a and o != hero and a != hero and not o.down and not o.trip and not (o.guard and is_night()) and o.bed == null and o.tired > maxf(0.3, a.tired + 0.05):
			ahead += 1
	if a.hp < a.max_hp * 0.6:                    # the hurt go to the clinic bed, whoever else is tired
		for x in open:
			if x.kind == "clinic":
				a.bed = x
				return x
	if open.size() <= ahead:
		return null
	a.bed = open[0]
	return open[0]


func _sleeper_of(x: YardFacility) -> YardActor:
	for a in people:
		if a.bed == x:
			return a
	return null


## Someone is up at night only for want of a bed.
func _bed_wanted() -> bool:
	for o in people:
		if o != hero and not o.down and not o.trip and not o.guard and o.bed == null and o.tired > 0.4:
			return true
	return false


func _mend(a: YardActor) -> void:
	if a.down and a.heal_at > 15.5 and can_pay(MEND):
		_pay(MEND)
		a.heal_at = maxf(15.0, hour + 3.0)
		_say("%s의 상처를 감쌌다. %s쯤 일어날 수 있다." % [a.title, clock_text(a.heal_at)], 5.0)


## On their feet but hurt: a bandage, once a day.
func bandage(a: YardActor) -> void:
	if a.down or a.trip or a.bound == day or not can_pay(MEND):
		return
	_pay(MEND)
	a.bound = day
	var gain := NURSED if nurse_for(a) else BOUND
	a.hp = minf(a.max_hp, a.hp + gain)
	bubbles.append({"at": a.position + Vector2(0, -92), "text": "체력 +%d  천 -1" % int(gain), "left": 2.2, "loud": false})
	_say(("서연이 %s의 상처를 감쌌다." if nurse_for(a) else "%s의 상처를 감쌌다.") % a.title, 4.0)


## To bed until well, in the clinic bed if it is free.
func heal_up(a: YardActor) -> void:
	if a.down or a.trip or not foes.is_empty():
		_say("지금은 누울 때가 아니다.")
		return
	var x := fac("clinic")
	if x != null:
		var o := _sleeper_of(x)
		if o != null and o != a and o != hero and o.hp > a.hp and o.hp >= o.max_hp * 0.8:   # well enough to make room
			get_up(o)
			o.bed = null
			o = null
		if o == null:
			a.bed = x
	if _claim(a) == null:
		_say("빈 침대가 없다. 짓기(B)에서 침대나 치료 침대를 놓자.", 5.0)
		return
	if a.guard:
		set_guard(a, false)
	a.healing = true
	a.care = "rest"
	_say("%s 나을 때까지 %s에서 쉰다." % [_j(a.title, "은", "는"), "치료 침대" if a.bed != null and (a.bed as YardFacility).kind == "clinic" else "침대"], 4.0)


func _clinic_free(a: YardActor) -> bool:
	var x := fac("clinic")
	return x != null and (_sleeper_of(x) == null or _sleeper_of(x) == a or (_sleeper_of(x) != hero and _sleeper_of(x).hp >= a.max_hp * 0.8))


func get_up(a: YardActor) -> void:
	a.healing = false
	a.asleep = false
	a.care = ""
	a.roused = hour


## The knee: wrapped, it is well a day sooner; and it is never too late to let her rest.
func wrap_knee() -> void:
	if flags.has("knee"):
		flags.erase("knee")
		flags["swift"] = true
		flags["resting"] = day + 2
		_say("하린이 무릎을 쉬게 한다. %d일째 아침부터 원정을 갈 수 있다." % (day + 2), 6.0)
	elif resting_days() > 0 and not flags.has("wrapped") and can_pay(WRAP):
		_pay(WRAP)
		flags["wrapped"] = true
		flags["resting"] = int(flags["resting"]) - 1
		_say("하린의 무릎을 단단히 감쌌다. " + ("이제 다 나았다!" if resting_days() == 0 else "%d일째 아침이면 낫는다." % int(flags["resting"])), 6.0)


## The buttons that make someone well.
func _care_buttons(v: Container, a: YardActor) -> void:
	if a.asleep and a.hp < a.max_hp * 0.9:
		v.add_child(_label("%s쯤 다 낫는다%s" % [clock_text(fmod(well_at(a), 24.0)), " · 서연이 돌봐서 1.5배 빠름" if nurse_for(a) else ""], 11, Color(0.66, 0.9, 0.86)))
	if a.hp < a.max_hp * 0.8:
		var b := _button(("서연이 상처 감싸기 (천 1) 체력 +%d" % int(NURSED) if nurse_for(a) else "상처 감싸기 (천 1) 체력 +%d" % int(BOUND)) if a.bound != day else "상처는 내일 다시 감쌀 수 있다", bandage.bind(a))
		b.disabled = a.bound == day or not can_pay(MEND)
		v.add_child(b)
		if a != hero and not a.healing:
			v.add_child(_button("치료 침대에 눕히기" if _clinic_free(a) else "나을 때까지 눕히기", func() -> void:
				heal_up(a)
				_close_menu()))
		if fac("clinic") == null:
			v.add_child(_label("치료 침대를 지으면 누워서 훨씬 빨리 낫는다", 11, Color(0.66, 0.63, 0.57)))
	if a.healing:
		v.add_child(_button("그만 쉬고 일어나기", func() -> void:
			get_up(a)
			_close_menu()))
	if a.who == "harin" and flags.has("knee"):
		v.add_child(_button("이틀 쉬게 하기", func() -> void:
			wrap_knee()
			_close_menu()))
	elif a.who == "harin" and resting_days() > 0 and not flags.has("wrapped"):
		var w := _button("무릎 감싸기 (천 2) 하루 빨리 낫는다", func() -> void:
			wrap_knee()
			_close_menu())
		w.disabled = not can_pay(WRAP)
		v.add_child(w)


func _crew(delta: float) -> void:
	for a in people:
		if a.down and a.heal_at > 0.0 and hour >= a.heal_at:
			a.down = false
			a.asleep = false
			a.heal_at = 0.0
			a.hp = 34.0
			a.tired = 0.4
			_walk(a, Vector2(300 + people.find(a) * 40.0, 440))
			_say("%s 자리에서 일어났다." % _j(a.title, "이", "가"), 5.0)
		if a.care != "rest" and not a.down:
			a.bed = null
		if a == hero and a.prey != null and not foes.has(a.prey):
			a.prey = null
		if a.down or a.trip or (a == hero and (not a.guard or not _job_here().is_empty())):
			continue
		if a != hero:
			a.hammer = ""
			a.speed = run_speed(a)
			if foes.is_empty():
				a.prey = null
				a.charge = false
			elif a.prey != null and not foes.has(a.prey):
				a.prey = null
			if a.rally and foes.is_empty():       # over: back to what they were doing
				a.rally = false
				a.guard = false
				_leave_post(a)
				a.roused = hour - 1.2
			elif not a.guard and not foes.is_empty() and not a.asleep:      # awake: they take up arms by themselves
				var want := -1
				var near := 1e9
				for e in foes:
					var d := e.position.distance_to(a.position)
					if d < near:
						near = d
						want = clampi(int(e.position.x / 120.0), 0, 7) if e.goal < 0 else e.goal
				post_to(a, want)
				a.rally = true
		var duty := a.guard and (is_night() or not foes.is_empty())
		a.fighting = false
		if a != hero and not duty and not a.asleep:
			for e in foes:                        # even off duty, nobody lets themselves be eaten
				if e.goal < 0 and e.position.distance_to(a.position) < 80.0:
					a.asleep = false
					a.fighting = true
					a.path.clear()
					if a.cool <= 0.0:
						_strike(a)
			if a.fighting:
				continue
			if a.care == "":
				a.care = _want_care(a)
				if a.care != "" and a.post >= 0:
					a.lift = 0.0
			if _tend(a, delta):
				continue
			if not is_night() or not a.guard:
				_potter(a, delta)
				continue
		elif a != hero and not duty and a.care != "":          # napping by day
			if _tend(a, delta):
				continue
		elif a != hero and duty and a.care != "":          # called back to the fence
			a.care = ""
			a.asleep = false
			a.path.clear()
		if not a.guard:
			continue
		if a.post >= 100 and not a.moving() and a.position.distance_to(tower_at[a.post - 100]) > 3.0:
			_walk(a, tower_at[a.post - 100])
		var on_tower := a.post >= 100 and not a.moving() and a.position.distance_to(tower_at[a.post - 100]) < 3.0
		a.lift = move_toward(a.lift, LIFT if on_tower else 0.0, delta * 90.0)
		if a.post < 100:
			if _chase(a):
				continue
			_cover(a)
		if a.moving():
			continue
		a.face = "front"
		if a.cool > 0.0:
			continue
		if on_tower:
			if a.lift >= LIFT:
				_shoot(a, TOWER_REACH[tower_lv[a.post - 100]])
		elif a.weapon == "crossbow" and int(stock["bolts"]) > 0:
			_shoot(a, float(WEAPONS["crossbow"]["reach"]))
		else:
			_strike(a)


## A guard helps the nearest piece that is being torn at and has nobody, then goes back.
func _cover(a: YardActor) -> void:
	var busy: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
	for e in foes:
		if e.goal >= 0 and not e.moving():
			busy[e.goal] += 1
	var want := a.post
	if busy[a.post] == 0:
		var near := 99.0
		for i in 8:
			if busy[i] == 0:
				continue
			var taken := 0
			for o in people:
				if o != a and o.guard and not o.down and o.at_slot == i:
					taken += 1
			var far := absf(i - a.at_slot) + taken * 3.0 - busy[i] * 0.3
			if far < near:
				near = far
				want = i
	if a.prey != null and foes.has(a.prey) and (a.prey as YardActor).goal >= 0:
		want = (a.prey as YardActor).goal
	if want != a.at_slot or (not a.moving() and a.position.distance_to(_stand(a, want)) > 4.0):
		a.at_slot = want
		_walk(a, _stand(a, want))


## Someone got in: the nearest guards on the ground go for them.
func _chase(a: YardActor) -> bool:
	var prey: YardActor = null
	var near := 1e9 if a.charge else 460.0
	for e in foes:
		var d := e.position.distance_to(a.position)
		if e.goal < 0 and d < near:
			near = d
			prey = e
	if a.prey != null and foes.has(a.prey) and (a.prey as YardActor).goal < 0:      # told to take this one
		prey = a.prey
		near = prey.position.distance_to(a.position)
	if prey == null:
		return false
	if near > 46.0:
		if a.path.is_empty() or a.path[-1].distance_to(prey.position) > 24.0:
			_walk(a, prey.position)
	else:
		a.path.clear()
		if a.cool <= 0.0:
			_strike(a)
	return true


func _shoot(a: YardActor, reach: float) -> void:
	var best: YardActor = null
	var near := reach
	for e in foes:
		var d := e.position.distance_to(a.position)
		if d < near and e.position.y < ROAD_END:
			near = d
			best = e
	if a.prey != null and foes.has(a.prey) and a.prey.position.distance_to(a.position) < reach and a.prey.position.y < ROAD_END:
		best = a.prey
	if best == null:
		return
	var bolt := a.weapon == "crossbow" and int(stock["bolts"]) > 0
	if bolt:
		stock["bolts"] = int(stock["bolts"]) - 1
		if int(stock["bolts"]) == 0:
			_say("볼트가 떨어졌다! 이제 석궁으로는 쏘지 못하고 휘두르기만 한다.", 7.0)
	a.cool = 1.5 * (1.0 + 0.45 * a.tired)
	a.face = "right" if best.position.x > a.position.x + 60 else ("left" if best.position.x < a.position.x - 60 else "front")
	a.play("shoot_front" if bolt else "throw_front", 0.7)
	shots.append({"at": a.position + Vector2(0, -a.lift - 46), "to": best.position + Vector2(0, -46), "foe": best, "stone": not bolt,
			"dmg": (float(WEAPONS["crossbow"]["dmg"]) + (7.0 if made.has("tips") else 0.0) if bolt else 8.0) * _might(a) * (TOWER_MIGHT[tower_lv[a.post - 100]] if a.post >= 100 and a.lift > 20.0 else 1.0)})


func _strike(a: YardActor) -> void:
	var w: Dictionary = WEAPONS[a.weapon]
	var bow := a.weapon == "crossbow"       # out of bolts: swing it
	var reach := 76.0 if bow else float(w["reach"])
	var near := foes.duplicate()
	if a == hero and _target != null:         # the one that was clicked comes first
		near.push_front(_target)
	elif a.prey != null and foes.has(a.prey):
		near.push_front(a.prey)
	for e in near:
		if absf(e.position.x - a.position.x) < reach and absf(e.position.y - a.position.y) < reach:
			a.cool = (1.0 if bow else float(w["cool"])) * (1.0 + 0.45 * a.tired)
			if absf(e.position.x - a.position.x) > absf(e.position.y - a.position.y) * 1.4:
				a.face = "right" if e.position.x > a.position.x else "left"
			else:
				a.face = "front" if e.position.y > a.position.y else "back"
			var side := a.face == "right" or a.face == "left"
			a.play("swing_right" if side else ("thrust_front" if a.weapon == "spear" else "swing_front"), 0.55)
			var dmg := 8.0 if bow else float(w["dmg"])
			if made.has("edge"):
				dmg *= 1.25
			_hurt_foe(e, dmg * _might(a))
			return


## The tired and the hungry hit softer; with the headlights on everyone sees what they hit.
func _might(a: YardActor) -> float:
	return (1.2 if honed == day else 1.0) * (1.25 if flags.has("axe") and a.who == "minjun" else 1.0) * (1.0 - 0.3 * a.tired) * (1.15 if car_stage >= 2 else 1.0) * (0.8 if a.food < 0.15 or a.water < 0.15 else 1.0)


# ------------------------------------------------------------------ fire bombs

func _aim() -> void:
	if int(stock["fire"]) <= 0:
		_say("화염병이 없다. 작업대에서 만들 수 있다.", 4.0)
	else:
		aiming = true
		_close_menu()
		_go_to(666.0)
		_say("감염체나 길바닥을 누르면 던진다.", 5.0)


## Where a bomb aimed here will land: at the feet of the infected under the mouse, or on the road.
## The fence itself counts as the road right before it. INF: nowhere to throw.
func fire_at(p: Vector2) -> Vector2:
	var best := Vector2.INF
	for e in foes:
		if e.body_rect().grow(4.0).has_point(p) and (best == Vector2.INF or e.position.y > best.y):
			best = e.position
	if best == Vector2.INF and p.y >= 540.0:
		best = Vector2(p.x, maxf(p.y, 640.0))
	return best


func _throw(to: Vector2) -> void:
	var at := fire_at(to)
	if at == Vector2.INF:                    # still aiming: try again
		_say("감염체나 길바닥을 눌러야 던진다. 그만두려면 오른쪽 클릭.", 4.0)
		return
	aiming = false
	if int(stock["fire"]) <= 0:
		return
	var by := hero
	var near := 1e9
	for a in people:
		if a.guard and not a.down and a.position.distance_to(at) < near:
			near = a.position.distance_to(at)
			by = a
	stock["fire"] = int(stock["fire"]) - 1
	by.play("throw_front", 0.6)
	_follow = true
	throws.append({"from": by.position + Vector2(0, -60 - by.lift), "to": at, "t": 0.0})


func _burn(delta: float) -> void:
	for b in throws.duplicate():
		b["t"] = float(b["t"]) + delta * 1.8
		if float(b["t"]) >= 1.0:
			throws.erase(b)
			var glow := _lamp(b["to"], 1.3, 130.0)
			_lamps.erase(glow)
			glow.energy = 1.2
			fires.append({"at": b["to"], "left": 6.0, "glow": glow})
			_burst(b["to"], Color(1.0, 0.6, 0.2), 18)
			_burning(fires[-1])
	for f in fires.duplicate():
		f["left"] = float(f["left"]) - delta
		var at: Vector2 = f["at"]
		for e in foes.duplicate():
			if absf(e.position.x - at.x) < 62.0 and absf(e.position.y - at.y) < 34.0:
				_hurt_foe(e, 11.0 * delta, true)
		if at.y > 590.0 and at.y < 636.0:      # thrown short: the fence burns too
			var s := slots[clampi(int(at.x / 120.0), 0, 7)]
			if s.level >= 0:
				_hurt_slot(s, 4.0 * delta)
		if float(f["left"]) <= 0.0:
			(f["glow"] as Node).queue_free()
			(f["art"] as Node).queue_free()
			fires.erase(f)


func _burning(f: Dictionary) -> void:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = _reel("fx/fire_ground", 8, 12.0, true)
	s.offset = Vector2(0, -26)
	s.position = (f["at"] as Vector2) + Vector2(0, 8)
	s.material = _unlit()
	s.play("default")
	_sort.add_child(s)
	f["art"] = s


func _hurt_slot(s: Slot, dmg: float) -> void:
	var was := s.stage()
	s.hp -= dmg
	if s.hp <= 0.0:
		s.level = -1
		s.hp = 0.0
		s.extra = 0.0
		_night_broken += 1
		s.lure = false
		_dress_trap(s)
		_say(_j(s.title(), "이", "가") + " 뚫렸다!", 5.0)
		s.fall_t = 0.0
		s.fell = s.sprite.get_meta("art", "").rstrip("01234") + "fall"
		_pop("dust_fall", 8, 11.0, Vector2(s.index * 120.0 + 60, 584))
	_dress(s)
	var now := s.stage()
	if now > was:
		var c := s.rect().get_center()
		_burst(c, Color(0.72, 0.56, 0.36), [0, 10, 16, 22, 44][now])
		_burst(c + Vector2(0, 20), Color(0.60, 0.55, 0.46), [0, 5, 9, 14, 30][now])
		_quake = maxf(_quake, [0.0, 0.5, 1.2, 2.5, 6.0][now])
		_shout(s, ["", "금이 갔어!", "구멍이 났어!", "%s 못 버텨!" % s.title(), "뚫렸다!"][now], ["", "쩍", "우지끈", "삐거덕", "와르르"][now])


## The nearest guard calls it out; with nobody there, only the noise of it.
func _shout(s: Slot, words: String, noise: String) -> void:
	for a in people:
		if a.guard and not a.down and absf(a.position.x - (s.index * 120.0 + 60.0)) < 110.0:
			bubbles.append({"at": a.position + Vector2(0, -98 - a.lift), "text": words, "left": 2.2, "loud": s.stage() >= 3})
			return
	bubbles.append({"at": Vector2(s.index * 120.0 + 60, 530), "text": noise, "left": 1.8, "loud": s.stage() >= 3})


## A piece about to go keeps swaying and shedding bits, hit or not.
func _creak(s: Slot, delta: float) -> void:
	var base := Vector2(s.index * 120.0, 598)
	var push := Vector2(sin(hour * 900.0) * 2.0 * s.shake, 0)
	s.sprite.skew = 0.0
	if s.stage() == 3:
		var sway := sin(hour * 90.0 + s.index) * 0.5 + sin(hour * 230.0) * 0.2
		s.sprite.skew = sway * 0.05 + s.shake * 0.05
		push += Vector2(0, 1)
		if randf() < delta * 2.5:
			chips.append({"at": Vector2(s.index * 120.0 + randf_range(10, 110), 556), "v": Vector2(randf_range(-12, 12), 0),
					"col": Color(0.66, 0.52, 0.36), "life": 0.55})
	s.sprite.position = (base + push).round()
	if s.fall_t < 0.6:                            # it comes down over half a second
		s.fall_t += delta
		s.sprite.region_enabled = true
		s.sprite.texture = load(ART + "fence/" + s.fell + ".png")
		s.sprite.region_rect = Rect2(mini(5, int(s.fall_t * 10.0)) * 120, 0, 120, 96)
		if s.fall_t >= 0.6:
			s.sprite.set_meta("art", "")
			_dress(s)


func _hurt_foe(e: YardActor, dmg: float, quiet: bool = false) -> void:
	if not foes.has(e):
		return
	e.hp -= dmg * (LIT if e.slow < 1.0 else 1.0)
	if not quiet:
		_burst(e.position + Vector2(0, -44), Color(0.45, 0.42, 0.36), 4)
	if e.hp <= 0.0:
		kills += 1
		foes.erase(e)
		_drop(e)


## The fallen play their fall, lie a while, and are gone.
func _drop(e: YardActor) -> void:
	e.path.clear()
	e.play("fall", 0.7)
	e.freeze_last = true
	var tw := create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(e, "modulate:a", 0.0, 1.0)
	tw.tween_callback(e.queue_free)


func _hurt_person(a: YardActor, dmg: float) -> void:
	if a.down:
		return
	if a.armor:
		dmg *= 0.65
	if a == hero and a.hp >= 28.0 and a.hp - dmg < 28.0:
		_say("위험하다! 물러나야 한다. 기술자가 쓰러지면 끝이다.", 5.0)
		bubbles.append({"at": a.position + Vector2(0, -98), "text": "으윽!", "left": 1.6, "loud": true})
	a.hp -= dmg
	if a.asleep:                             # nobody sleeps through a bite
		a.asleep = false
		a.care = ""
		a.roused = hour
	if a.cool < 0.4:
		a.play("hurt_front", 0.3)
	_burst(a.position + Vector2(0, -44 - a.lift), Color(0.62, 0.2, 0.16), 3)
	if a.hp <= 0.0:
		_leave_post(a)
		a.guard = false
		a.down = true
		if a == hero:
			_drop_tasks()
		_say(_j(a.title, "이", "가") + " 쓰러졌다!", 5.0)


# ------------------------------------------------------------------ the infected

func _spawn(delta: float) -> void:
	_strays()
	if _wave < _raid.size():
		var at: float = _raid[_wave].x
		var eyes := lookout()
		var early := 1.0 if eyes else 0.5
		var horde: Array[String] = _horde(_wave) if hour >= at - early else ([] as Array[String])
		if (cans or _known or eyes) and _warned < _wave and hour >= at - early:
			_warned = _wave
			if eyes:
				_spotted = _wave
				bubbles.append({"at": eyes.position + Vector2(0, -98 - eyes.lift), "text": "저기 온다!", "left": 3.0, "loud": true})
			var up := _alarm_wakes() if cans or eyes else 0
			_say(("태오가 망루에서 먼저 봤다! " if eyes else "깡통이 흔들린다! ") + "%s %s에서 %d마리%s.%s" % [clock_text(at) + "쯤" if eyes else "곧", _side_name(_wave), horde.size(), ", 무장한 놈 %d" % horde.count("d") if horde.has("d") else "", " 자던 동료 %d명이 일어났다." % up if up > 0 else ""] if cans or eyes else "무전에서 들은 무리다! 곧 %s에서 온다" % _side_name(_wave), 9.0)
			if _rush:
				_set_speed(1.0)
		if hour >= at:
			for k in horde.size():
				_foe(Vector2(clampf(_sides[_wave] + _rng.randf_range(-230, 230), 30, 930), ROAD_END + 12.0 + k * 13), horde[k])
			_wave += 1
			if _rush:
				_set_speed(1.0)
			if hero.asleep or hero.care == "rest":    # the hero wakes; the others must be woken
				hero.asleep = false
				hero.care = ""
			var sound := 0
			for a in people:
				sound += 1 if a.asleep and not a.down and a != hero else 0
			if _far_zoom == 0.0 and _zoom > 1.0:      # step back to see the whole fence
				_far_zoom = _zoom
				_zoom = 1.0
			_say(("%s 번째 무리가 온다! (%d/%d)" % [["첫", "두", "세"][_wave - 1], _wave, _raid.size()] if leaving else "길에서 감염체가 온다!") + (" 자는 사람 %d명은 깨워야 한다." % sound if sound > 0 else "") + _power_up(), 7.0)
			for b: String in ["d", "c"]:             # the first time a new kind shows up
				if horde.has(b) and not b in _met_kinds:
					_met_kinds.append(b)
					_say("무장한 감염체다! 느리지만 튼튼하고 울타리를 세게 부순다. 못판자도 안 통한다." if b == "d" else "뛰는 감염체가 섞여 있다! 약하지만 훨씬 빨리 온다.", 9.0)
					break
	if not foes.is_empty():
		_in_raid = true
	for e in foes.duplicate():
		_foe_turn(e, delta)
	if _in_raid and foes.is_empty():             # the last one may have fallen to a blade or a bolt since
		_in_raid = false
		if _far_zoom > 0.0:
			_zoom = _far_zoom
			_far_zoom = 0.0
		if leaving and _wave < _raid.size():
			_say("막아 냈다! 다음 무리가 오기 전에 울타리를 고치자. (%d/%d)" % [_wave, _raid.size()], 8.0)
		elif not leaving:
			_say("모두 물리쳤다. 또 올지도 모른다." if _wave < _raid.size() else "모두 물리쳤다. 이제 조용하다.", 7.0)


## The first wave of a night: one can of fuel runs every live fence and searchlight until morning.
func _power_up() -> String:
	var fence := slots.any(func(s: Slot) -> bool: return s.level == 5)
	var what := "전기 울타리와 탐조등" if fence and not _beams.is_empty() else ("전기 울타리" if fence else "탐조등")
	if powered or (not fence and _beams.is_empty()):
		return ""
	if int(stock["fuel"]) < 1:
		return " 연료가 없어 %s 켜지 못했다!" % _j(what, "을", "를")
	stock["fuel"] = int(stock["fuel"]) - 1
	powered = true
	return " %s 켰다. (연료 -1)" % _j(what, "을", "를")


## The cans rattle: everyone asleep gets up. Returns how many companions did.
func _alarm_wakes() -> int:
	var up := 0
	for a in people:
		if a.down or a.trip or not (a.asleep or a.care == "rest"):
			continue
		if a != hero and a.asleep:
			up += 1
			bubbles.append({"at": a.position + Vector2(0, -98), "text": "!", "left": 1.6, "loud": true})
		a.asleep = false
		a.care = ""
		a.roused = hour
		a.chore_t = 0.0
	return up


## The cans have rattled and the infected are not here yet.
func alarmed() -> bool:
	return _wave < _raid.size() and (leaving or _spotted == _wave or (cans and _warned == _wave))


func _side_name(w: int) -> String:
	return "왼쪽" if _sides[w] < 300 else ("오른쪽" if _sides[w] > 600 else "가운데")


## Who is in this wave: plain ones (a, b), from the fifth day runners (c), from the eighth armoured
## ones (d), who count for two. Settled once, so the warning tells the truth.
func _horde(w: int) -> Array[String]:
	if _mixed.has(w):
		return _mixed[w]
	var left := int(_raid[w].y)
	var out: Array[String] = []
	var heavy := 0
	if left >= 4 and ((leaving and w == _raid.size() - 1) or (day >= 8 and _rng.randf() < 0.55)):
		heavy = 1 if left < 9 else 2
	for k in heavy:
		out.append("d")
		left -= 2
	for k in left:
		out.append("c" if (day >= 5 or leaving) and _rng.randf() < 0.25 else ["a", "b"][_rng.randi() % 2])
	_mixed[w] = out
	return out


func _foe(at: Vector2, kind: String = "") -> void:
	if kind == "":
		kind = ["a", "b"][_rng.randi() % 2]
	var e := YardActor.new()
	e.setup("infected", PEOPLE + "infected/infected_%s_" % kind, at)
	e.breed = kind
	e.hp = {"c": 22.0, "d": 62.0}.get(kind, 32.0)
	e.max_hp = e.hp
	e.speed = _rng.randf_range(24.0, 34.0) * float({"c": 2.1, "d": 0.75}.get(kind, 1.0))
	e.goal = _weak_spot(at.x)
	for s in slots:
		if s.lure and _rng.randf() < 0.65:
			e.goal = s.index
	_sort.add_child(e)
	foes.append(e)
	e.path = [Vector2(e.goal * 120.0 + _rng.randf_range(14, 106), 634 + _rng.randf_range(0, 16))]


## They drift toward what is near and looks easy to get through.
func _weak_spot(x: float) -> int:
	var best := 0
	var score := 1e9
	for i in 8:
		var v := absf(x - (i * 120.0 + 60.0)) / 120.0 + slots[i].hp / 120.0 + _rng.randf() * 1.2
		if v < score:
			score = v
			best = i
	return best


func _foe_turn(e: YardActor, _delta: float) -> void:
	if e.goal >= 0:
		var s := slots[e.goal]
		if s.traps.has("nails") and e.breed != "d" and not e.nailed and e.position.y < 662.0:
			e.nailed = true
			e.speed *= 0.5
			_wear_trap(s, "nails")
			_hurt_foe(e, 10.0)
			return
		if e.moving():
			return
		e.face = "back"
		if s.level >= 0:
			if e.cool > 0.0:
				return
			e.cool = 1.1
			e.play("pound_back" if _rng.randf() < 0.6 else "pull_back", 0.8)
			s.shake = 1.0
			s.hit_at = hour
			_burst(e.position + Vector2(0, -56), Color(0.72, 0.56, 0.36), 2)
			_pop("hit_metal" if s.level >= 2 else "hit_wood", 5, 14.0, Vector2(e.position.x + _rng.randf_range(-14, 14), 566), s.level < 2)
			for a in people:
				if (a.at_slot == s.index if a.guard else (a == hero and a.position.y > 555.0 and absf(a.position.x - s.rect().get_center().x) < 60.0)) and not a.moving() and a.lift < 20.0:
					if _rng.randf() < (0.15 if a.weapon == "spear" or a.weapon == "crossbow" else 0.40):
						_hurt_person(a, 2.0)
			_hurt_slot(s, float({"c": 4.0, "d": 9.0}.get(e.breed, 5.0)))
			var cut := 0.0
			if s.level >= 3:
				cut += 3.0                # the wire cuts whoever leans on it
			if s.traps.has("spikes"):
				cut += 5.0
				_wear_trap(s, "spikes")
			if s.level == 5 and powered:       # thrown back, and a moment before it can strike again
				cut += SHOCK
				e.cool = 2.4
				_burst(e.position + Vector2(0, -50), Color(0.62, 0.90, 1.0), 9)
				if ResourceLoader.exists(ART + "fx/zap.png"):
					_pop("zap", 5, 14.0, Vector2(e.position.x, 560), false)
			if cut > 0.0:
				_hurt_foe(e, cut)
			return
		e.goal = -1
		e.path = [Vector2(e.position.x, 560)]
		return
	# inside: whoever is close by, otherwise something to smash
	var prey: YardActor = null
	var near := 130.0
	for a in people:
		var d := a.position.distance_to(e.position)
		if not a.down and not a.away and a.lift < 20.0 and d < near:
			near = d
			prey = a
	if prey == null and not _worth(e.prize):
		e.prize = _pick_prize(e)
	var at := prey.position if prey else _prize_spot(e)
	if e.position.distance_to(at) > (40.0 if prey else 8.0):
		if e.path.is_empty() or e.path[-1].distance_to(at) > 24.0:
			_walk(e, at)
		return
	e.path.clear()
	if e.cool > 0.0:
		return
	e.cool = 1.1
	e.play("attack_right" if prey else "pound_back", 0.7)
	if prey:
		e.face = "right" if prey.position.x > e.position.x else "left"
		_hurt_person(prey, 4.0)
		return
	e.face = "back"
	match String(e.prize["kind"]):
		"car":
			car_hp -= 1.6
			_burst(Vector2(e.position.x, 250), Color(0.6, 0.6, 0.62), 3)
		"tower":
			var i := int(e.prize["i"])
			tower_hp[i] -= 4.0
			_burst(tower_at[i] + Vector2(0, -30), Color(0.72, 0.56, 0.36), 3)
			if tower_hp[i] <= 0.0:
				_burst(tower_at[i] + Vector2(0, -60), Color(0.72, 0.56, 0.36), 26)
				_quake = 5.0
				_wreck_x = tower_at[i].x
				var iron := tower_lv[i] > 1
				_fell_tower(i)
				_block()
				_say("망루가 무너졌다!", 6.0)
				_rubble(Vector2(_wreck_x, TOWER_Y), iron)
		"fac":
			var x: YardFacility = e.prize["fac"]
			_burst(e.position + Vector2(0, -50), Color(0.72, 0.56, 0.36), 3)
			if x.hurt(4.0):
				_burst(x.position + Vector2(x.rect().size.x / 2.0, -30), Color(0.6, 0.5, 0.4), 20)
				_quake = 3.0
				_smashed += 1
				_say("%s 부서졌다!" % _j(x.data()["name"], "이", "가"), 6.0)


## What is left of a tower, until a new one stands there or two days pass.
func _rubble(at: Vector2, iron: bool = false) -> void:
	var s := Sprite2D.new()
	s.texture = load(ART + "defense/tower%s_broken.png" % ("2" if iron and ResourceLoader.exists(ART + "defense/tower2_broken.png") else ""))
	s.centered = false
	s.offset = Vector2(-48, -136)
	s.position = at - Vector2(0, 3)
	s.set_meta("day", day)
	_sort.add_child(s)
	_wrecks.append(s)


func _sweep(near_x: float = -999.0) -> void:
	for s in _wrecks.duplicate():
		if absf(s.position.x - near_x) < 100.0 or day - int(s.get_meta("day")) >= 2:
			_wrecks.erase(s)
			s.queue_free()


func _worth(z: Dictionary) -> bool:
	match String(z.get("kind", "")):
		"car": return true
		"tower": return towers[int(z["i"])]
		"fac": return is_instance_valid(z["fac"]) and (z["fac"] as YardFacility).ready_now()
	return false


## What an intruder goes for: near things first, but not all of them the same.
func _pick_prize(e: YardActor) -> Dictionary:
	var best := {"kind": "car"}
	var near := e.position.distance_to(Vector2(840, 300)) * _rng.randf_range(0.7, 1.4)
	for i in tower_at.size():
		if towers[i]:
			var d := (e.position.distance_to(tower_at[i]) + 120.0) * _rng.randf_range(0.7, 1.4)
			if d < near:
				near = d
				best = {"kind": "tower", "i": i}
	for x in facs:
		if x.ready_now():
			var d := e.position.distance_to(x.stand) * _rng.randf_range(0.7, 1.4)
			if d < near:
				near = d
				best = {"kind": "fac", "fac": x}
	return best


func _prize_spot(e: YardActor) -> Vector2:
	var k := float(e.get_instance_id() % 5) - 2.0
	match String(e.prize["kind"]):
		"tower": return tower_at[int(e.prize["i"])] + Vector2(k * 14.0, -30)
		"fac": return (e.prize["fac"] as YardFacility).stand + Vector2(k * 12.0, 0)
	return Vector2(844.0 + k * 22.0, 292)


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	var step := delta * _speed
	_camera(delta)
	if not ended:
		var passed := step / _pace()
		hour += passed
		_needs(passed)
		_run_trips()
		_guests()
		_run_trader()
		_omens()
		_dawn()
		_next_day()
		_work(step)
		_crew(step)
		_spawn(step)
		_fly(step)
		_burn(step)
		if _rush and not is_night() and hour >= DUSK - 0.1:
			_set_speed(1.0)
		if _bot != "" and not screens.open:
			_play_bot(step)
		_check_end()
	var through := false                      # the gate opens for the team
	for t in trips:
		for a: YardActor in t["who"]:
			through = through or (a.visible and absf(a.position.x - 420.0) < 60.0 and absf(a.position.y - 600.0) < 42.0)
	if slots[3].open != through:
		slots[3].open = through
		_dress(slots[3])
	for s in slots:
		s.shake = move_toward(s.shake, 0.0, step * 5.0)
		_creak(s, step)
	_quake = move_toward(_quake, 0.0, delta * 9.0)
	_cam.offset = Vector2(randf_range(-_quake, _quake), randf_range(-_quake, _quake)).round()
	for b in bubbles.duplicate():
		b["left"] = float(b["left"]) - delta
		b["at"] = (b["at"] as Vector2) - Vector2(0, delta * 6.0)
		if float(b["left"]) <= 0.0:
			bubbles.erase(b)
	_smoke.visible = car_hp < 45.0
	var dents := "" if car_hp > 85.0 else ("car_hurt_1" if car_hp > 50.0 else "car_hurt_2")
	if _dents.get_meta("art", "") != dents:
		_dents.set_meta("art", dents)
		_dents.texture = load(ART + "car/" + dents + ".png") if dents != "" else null
	_sweep_beams(delta)
	_light()
	_refresh_ui(delta)
	guide.tick(delta)
	var lit := guide.button()
	for b: Button in [_trip_button, _build_button]:
		b.modulate = Color(1, 1, 1).lerp(Color(1.55, 1.35, 0.85), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)) if b == lit else Color.WHITE


func _wear_trap(s: Slot, id: String) -> void:
	var was := int(s.traps[id])
	s.traps[id] = was - 1
	if was <= 1:
		s.traps.erase(id)
	if was <= 1 or was * 2 > int(TRAPS[id]["uses"]) and (was - 1) * 2 <= int(TRAPS[id]["uses"]):
		_dress_trap(s)                       # gone, or worn enough to show


func _fly(delta: float) -> void:
	for b in shots.duplicate():
		var to: Vector2 = b["to"]
		var at: Vector2 = b["at"]
		var foe: Variant = b["foe"]
		var alive := is_instance_valid(foe) and foes.has(foe)
		if alive:
			to = (foe as YardActor).position + Vector2(0, -46)
			b["to"] = to
		if at.distance_to(to) <= 620.0 * delta:
			shots.erase(b)
			if alive:
				_hurt_foe(foe as YardActor, float(b["dmg"]))
		else:
			b["at"] = at.move_toward(to, 620.0 * delta)
	for c in chips.duplicate():
		c["life"] = float(c["life"]) - delta
		c["v"] = (c["v"] as Vector2) + Vector2(0, 260) * delta
		c["at"] = (c["at"] as Vector2) + (c["v"] as Vector2) * delta
		if float(c["life"]) <= 0.0:
			chips.erase(c)


func _burst(at: Vector2, col: Color, n: int) -> void:
	for k in n:
		chips.append({"at": at, "v": Vector2(randf_range(-70, 70), randf_range(-110, -20)), "col": col.lightened(randf() * 0.2),
				"life": randf_range(0.3, 0.6)})


func _light() -> void:
	var k := clampf((hour - 18.0) / 2.5, 0.0, 1.0)
	if hour > 28.0:
		k = clampf(29.4 - hour, 0.0, 1.0)
	_tint.color = DAY.lerp(EVENING, minf(1.0, k * 2.0)) if k < 0.5 else EVENING.lerp(NIGHT, k * 2.0 - 1.0)
	for i in _lamps.size():
		var wob := 1.0 + 0.07 * sin(hour * 260.0 + i * 2.0) + 0.05 * sin(hour * 610.0 + i)
		_lamps[i].energy = float(_lamps[i].get_meta("energy")) * 0.72 * k * wob * (1.0 if not _lamps[i].has_meta("fac") or facs[int(_lamps[i].get_meta("fac"))].ready_now() else 0.0) * (1.0 if not _lamps[i].has_meta("beam") or _beams.get(_lamps[i].get_meta("beam"), {}).get("on", false) else 0.0)
	_car_glow.visible = car_stage >= 2 and k > 0.25
	for fl in _flames:
		fl.visible = k > 0.25


func _check_end() -> void:
	var standing := 0
	for a in people:
		if not a.down:
			standing += 1
	if hero.down:
		_finish(false, "기술자가 쓰러졌다.")
	elif car_hp <= 0.0:
		_finish(false, "차가 부서졌다. 떠날 방법이 없다.")
	elif leaving and _wave >= _raid.size() and foes.is_empty():
		_escape()


func cannot_depart() -> String:
	if car_stage < CAR.size():
		return "아직 다 고치지 못했다"
	if car_hp < 50.0:
		return "차가 크게 부서졌다. 먼저 펴야 한다"
	if not trips.is_empty():
		return "원정 나간 사람을 기다려야 한다"
	return "감염체부터 막아야 한다" if not foes.is_empty() else ""


## The engine starts, and the whole street hears it.
func depart() -> void:
	if leaving or ended or cannot_depart() != "":
		return
	leaving = true
	_close_menu()
	_drop_tasks()
	_raid = []
	_sides.clear()
	for w in LAST_STAND:
		_raid.append(Vector2(hour + w.x, _crowd(w.y)))
		_sides.append([200.0, 480.0, 760.0][_rng.randi() % 3])
	if flags.has("owner"):                       # he pays his debt
		_raid[0].y = ceilf(_raid[0].y * 0.5)
		stock["fire"] = int(stock["fire"]) + 2
	_wave = 0
	_mixed.clear()
	_warned = -1
	_spotted = -1
	_guest = {}
	_alarm_wakes()
	_set_speed(1.0)
	_quake = 5.0
	bubbles.append({"at": Vector2(820, 120), "text": "부르르릉!", "left": 2.6, "loud": true})
	_say("시동이 걸렸다! 소리를 듣고 온 도시가 몰려온다. 세 번 막으면 떠난다!" + (" 철물점 주인이 길 끝에서 첫 무리를 막아 주고, 화염병 두 개를 두고 갔다." if flags.has("owner") else ""), 9.0)


## Held: everyone climbs on, and the truck goes down the road.
func _escape() -> void:
	ended = true
	Engine.time_scale = 1.0
	if _bot != "":
		_finish(true, "트럭을 타고 도시를 빠져나왔다.")
		return
	_close_menu()
	_say("막아 냈다! 모두 타!", 9.0)
	var top := CanvasLayer.new()
	top.layer = 6
	add_child(top)
	var dark := ColorRect.new()
	dark.color = Color(0.02, 0.02, 0.03, 0.0)
	dark.size = Vector2(960, 540)
	top.add_child(dark)
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(dark, "color:a", 1.0, 0.8)
	tw.tween_callback(func() -> void:
		for a in people:
			a.visible = false
		if _trader_man != null:
			_trader_man.visible = false
		_dents.visible = false
		_smoke.visible = false
		_side.visible = false
		bubbles.clear()
		_zoom = 1.0
		_follow = false
		_cam_y = ROAD_END
		_cam_x = 480.0
		_car_art.position = Vector2(140, 752)      # the middle lane
		_car_glow.reparent(_car_art)
		_car_glow.position = Vector2(0, -136)
		_car_art.texture = load(ART + "car/car_drive.png")
		_car_art.hframes = 6
		var dust := Sprite2D.new()
		dust.texture = load(ART + "car/dust_drive.png")
		dust.hframes = 6
		dust.centered = false
		dust.position = Vector2(-44, -44)
		_car_art.add_child(dust)
		var roll := _car_art.create_tween().set_loops()
		roll.tween_callback(func() -> void:
			_car_art.frame = (_car_art.frame + 1) % 6
			dust.frame = (dust.frame + 1) % 6).set_delay(0.07))
	tw.tween_property(dark, "color:a", 0.0, 0.8)
	tw.tween_property(_car_art, "position:x", 1010.0, 4.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.5)
	tw.tween_callback(func() -> void:
		top.queue_free()
		var back := people.size() - 1
		_finish(true, "%s 트럭을 타고 도시를 빠져나왔다." % ("동료 %d명과 함께" % back if back > 0 else "홀로")))


func _finish(won: bool, why: String) -> void:
	ended = true
	var held := 0
	var hurt := 0
	for s in slots:
		if s.level >= 0:
			held += 1
	for a in people:
		if a.down:
			hurt += 1
	if _bot != "":
		print("RESULT %s crew=%d plans=%d made=%d facs=%d won=%s day=%d hour=%.1f held=%d down=%d car=%d stage=%d kills=%d trips=%s left=%s | %s" % [_bot, people.size() - 1, plans.size(), made.size(), facs.filter(func(x: YardFacility) -> bool: return x.ready_now()).size(), won, day, hour, held, hurt, int(car_hp), car_stage, kills, visits, stock, why + (" (leaving)" if leaving else "")])
		if DisplayServer.get_name() == "headless":
			get_tree().quit()
	_close_menu()
	var p := _panel(Color(0.09, 0.085, 0.085, 0.97), Color(0.72, 0.58, 0.36))
	p.position = Vector2(300, 150)
	p.custom_minimum_size = Vector2(360, 0)
	_ui.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(_label("탈출했다! · %d일째" % day if won else "%d일째에 무너졌다" % day, 22, Color(0.98, 0.86, 0.55) if won else Color(0.95, 0.45, 0.36)))
	v.add_child(_label(why, 14))
	v.add_child(_label("쓰러뜨린 감염체 %d · 남은 울타리 %d/8칸" % [kills, held], 14))
	v.add_child(_label("쓰러진 사람 %d명 · 차는 %s" % [hurt, _car_state()], 14))
	v.add_child(_button("다시 하기 (R)", func() -> void: get_tree().reload_current_scene()))


# ------------------------------------------------------------------ camera and mouse

## Holding the button keeps the hero coming after the mouse.
func _keep_leading() -> void:
	if _steer and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or screens.open:
		_steer = false
	if _steer:
		var at := _world_at(_pointer)
		var far := at.distance_to(hero.position)
		if far < 14.0:                           # under the mouse: wait until it is well away again
			_steer_rest = true
			hero.path.clear()
		elif far > 36.0:
			_steer_rest = false
		if not _steer_rest and (at.distance_to(_goal_at) > 2.0 or not hero.moving()):
			_lead_to(at)


func _camera(delta: float) -> void:
	_keep_leading()
	if Input.is_physical_key_pressed(KEY_E) and not screens.open and tasks.is_empty() and _speed > 0.0 and not hero.moving():
		_quick(false)
	var dir := 0.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dir -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dir += 1.0
	var across := 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		across -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		across += 1.0
	if dir != 0.0 or across != 0.0:
		_follow = false
	if _follow:                                 # the middle of what the side panel leaves free
		_cam_x = hero.position.x - _side.wide() / 2.0 / _zoom
		_cam_y = hero.position.y - 40.0 + (BOTTOM - TOP) / 2.0 / _zoom
		if not foes.is_empty() and hero.position.y > 440.0:      # look out over the road
			_cam_y += 90.0 / _zoom
	_cam_y += dir * 420.0 * delta / _zoom
	var z := move_toward(_cam.zoom.x, _zoom, delta * 6.0)
	_cam.zoom = Vector2(z, z)
	# the world shows between the two bars
	var lo := (270.0 - TOP) / _zoom
	var hi := ROAD_END - (270.0 - BOTTOM) / _zoom
	_cam_y = clampf(_cam_y, lo, hi)
	var half := 480.0 / _zoom
	_cam_x = clampf(_cam_x + across * 420.0 * delta / _zoom, half - _side.wide() / _zoom, 960.0 - half)
	_cam.position = _cam.position.lerp(Vector2(_cam_x, _cam_y), 1.0 - exp(-delta * 7.0))


## Look there; with an x, slide sideways just enough to bring it out from under the panel.
func target_mark() -> Rect2:
	return _target.body_rect() if _target != null and foes.has(_target) else Rect2()


## Jobs left half done: where, and how far along.
func left_over() -> Array:
	var out := []
	for t in tasks:
		if not at_hand(t["kind"], int(t["i"])):
			out.append([_place(t["kind"], int(t["i"])), "하다 만 일 %d%%" % int(100.0 * (1.0 - float(t["left"]) / float(t["total"])))])
	return out


## A word over the hero when E would mend what is in front.
func hint() -> String:
	if ended:
		return ""
	if sleeper_near() and not hero.moving():
		return "E  깨우기"
	if _by_trader() and not hero.moving():
		return "E  거래하기"
	if hero.moving() or hero.down or not tasks.is_empty() or _target != null:
		return ""
	for e in foes:
		if e.goal < 0 and e.position.distance_to(hero.position) < 100.0:
			return ""
	for s in slots:
		if at_hand("slot", s.index) and (s.level < 0 or s.hp < s.max_hp() * 0.95):
			if hero.weapon != "hammer":
				return "X  망치 들기"
			return "E  다시 세우기" if s.level < 0 else "E  고치기"
	for h in heaps.size():
		if heaps[h] != null and at_hand("heap", h) and foes.is_empty():
			return "E  뜯어내기" if hero.weapon == "hammer" else "X  망치 들기"
	var i := near_fac()
	if i < 0 or not foes.is_empty() or hero.asleep or hero.care != "":
		return ""
	var x := facs[i]
	if hero.weapon != "hammer" and (not x.ready_now() or (x.hp < float(x.data()["hp"]) and not x.kind in ["bed", "clinic", "stove", "rain"])):
		return "X  망치 들기"
	if not x.ready_now():
		return "E  %s %s" % [x.data()["name"], "놓기" if x.state == YardFacility.PLAN else "고치기"]
	if x.hp < float(x.data()["hp"]) and hero.weapon == "hammer":
		return "E  고치기"
	match x.kind:
		"bed", "clinic": return "E  누워서 쉬기"
		"bench", "bench2": return "E  만들기"
		"stove": return "E  밥 먹기" if hero.food < 0.85 else ""
		"rain": return "E  물 마시기" if hero.water < 0.85 else ""
	return ""


func goal_mark() -> Vector2:
	return _goal_at


func _go_to(y: float, x: float = -1.0) -> void:
	_follow = false
	_cam_y = y
	if x >= 0.0:
		var half := 480.0 / _zoom
		_cam_x = clampf(_cam_x, x - half + 110.0 / _zoom, x + half - (_side.wide() + 110.0) / _zoom)


func pick_person(i: int) -> void:
	var a := people[i]
	if not a.visible or screens.open:
		return
	if i == 0:
		_follow = true
	else:
		_go_to(a.position.y - 20.0, a.position.x)
	_picked = {"kind": "person", "i": i, "rect": a.body_rect()}
	_menu_key = ""


func _world_at(p: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * p


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		_pointer = mb.position
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_click(_world_at(mb.position))
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_steer = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
			aiming = false
			placing = ""
			if mb.pressed:
				_close_menu()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = minf(2.0, _zoom + 0.5)
			_far_zoom = 0.0
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = maxf(1.0, _zoom - 0.5)
			_far_zoom = 0.0
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_pointer = mm.position
		if _dragging:
			_follow = false
			_cam_y -= mm.relative.y / _zoom
			_cam_x -= mm.relative.x / _zoom
		mouse = _world_at(mm.position)
		_hover = {} if aiming or placing != "" else _thing_at(mouse)
	elif event is InputEventKey and event.pressed and not event.echo and screens.open:
		var k := (event as InputEventKey).keycode
		if (k == KEY_ESCAPE and screens.can_leave()) or (k == KEY_M and screens.on_map):
			screens.close()
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_SPACE:
				_follow = true
			KEY_TAB:
				_side_fold()
			KEY_R:
				if ended:
					get_tree().reload_current_scene()
			KEY_E:
				_quick(true)
			KEY_B:
				if _picked.get("kind", "") == "build":
					_close_menu()
				else:
					_build_list()
			KEY_H:
				guide.toggle()
			KEY_V:
				next_weapon()
			KEY_C:
				all_out()
			KEY_X:
				swap_hands()
			KEY_Z:
				lie_down()
			KEY_Q:
				_look_after()
			KEY_G:
				set_guard(hero, not hero.guard)
			KEY_F:
				if is_night() or leaving or not foes.is_empty():
					_aim()
			KEY_M:
				_open_map()
			KEY_ESCAPE:
				aiming = false
				placing = ""
				_close_menu()
			KEY_1: _set_speed(1.0)
			KEY_2: _set_speed(2.0)
			KEY_3: _set_speed(4.0)
			KEY_P: _set_speed(0.0 if _speed > 0.0 else 1.0)


func _side_fold() -> void:
	_side.fold()
	_folder.text = "▶" if _side.folded else "접기"
	_folder.reset_size()


## Q: the hero goes and eats or drinks, whichever is lower.
func _look_after() -> void:
	var what := "drink" if hero.water < hero.food else "eat"
	if minf(hero.water, hero.food) > 0.8:
		_say("지금은 배도 부르고 목도 마르지 않다.")
	elif int(stock["water" if what == "drink" else "food"]) <= 0:
		_say("물이 없다." if what == "drink" else "먹을 것이 없다.")
	else:
		_lead_to(hero.position)
		hero.path.clear()
		_goal_at = Vector2(-1, -1)
		hero.care = what


func _build_list() -> void:
	if ended or screens.open:
		return
	placing = ""
	_picked = {"kind": "build", "i": 0, "rect": Rect2()}
	_menu_key = ""


func _open_map() -> void:
	if not is_night() and not ended:
		screens.city()


func _thing_at(p: Vector2) -> Dictionary:
	for e in foes:
		if e.body_rect().has_point(p):
			return {"kind": "foe", "i": foes.find(e), "rect": e.body_rect()}
	if trader_here() and _trader_man.body_rect().has_point(p):
		return {"kind": "trader", "i": 0, "rect": _trader_man.body_rect()}
	for i in range(1, people.size()):
		if people[i].visible and people[i].body_rect().has_point(p):
			return {"kind": "person", "i": i, "rect": people[i].body_rect()}
	for i in tower_at.size():
		var r := Rect2(tower_at[i] + Vector2(-44, -118), Vector2(88, 88))
		if tower_at[i] != NOWHERE and r.has_point(p):
			return {"kind": "tower", "i": i, "rect": r}
	for i in facs.size():
		if facs[i].rect().has_point(p):
			return {"kind": "fac", "i": i, "rect": facs[i].rect()}
	for i in heaps.size():
		if heaps[i] != null and heap_rect(i).has_point(p):
			return {"kind": "heap", "i": i, "rect": heap_rect(i)}
	for s in slots:
		if s.rect().has_point(p):
			return {"kind": "slot", "i": s.index, "rect": s.rect()}
	if Rect2(728, 118, 226, 152).has_point(p):
		return {"kind": "car", "i": 0, "rect": Rect2(728, 118, 226, 152)}
	return {}


func _car_state() -> String:
	if car_hp >= 99.0:
		return "멀쩡하다"
	return "찌그러졌다" if car_hp > 50.0 else ("크게 부서졌다" if car_hp > 0.0 else "못 쓰게 됐다")


## The picture of what the mouse is over, and of what is picked: the overlay traces their shape.
func hover_art() -> Sprite2D:
	return _art_of(_hover)


func picked_art() -> Sprite2D:
	return _art_of(_picked)


func _art_of(t: Dictionary) -> Sprite2D:
	var i := int(t.get("i", 0))
	match String(t.get("kind", "")):
		"foe": return foes[i]._sprite if i >= 0 and i < foes.size() else null
		"person": return people[i]._sprite if i < people.size() and people[i].visible else null
		"trader": return _trader_man._sprite if _trader_man != null else null
		"tower": return _tower_art[i]
		"fac": return facs[i]._art if i < facs.size() else null
		"slot": return slots[i].sprite
		"car": return _car_art
		"heap": return heaps[i].get_child(0) as Sprite2D if heaps[i] != null else null
	return null


func _click(p: Vector2) -> void:
	if placing != "":
		put(placing, ghost_at(placing, p))
		return
	if aiming:
		_throw(p)
		return
	var t := _thing_at(p)
	if t.is_empty() or ended or screens.open:
		_close_menu()
		if not ended and not screens.open:
			_steer = true
			_steer_rest = false
			_lead_to(p)
		return
	if t["kind"] == "trader":
		_close_menu()
		_lead_to(TRADER_AT + Vector2(0, -62))
		_go_trade = true
		return
	if t["kind"] == "foe" and _picked.get("kind", "") == "person" and int(_picked["i"]) > 0:      # a companion is picked: theirs
		send_at(people[int(_picked["i"])], foes[int(t["i"])])
		_close_menu()
		return
	if t["kind"] == "foe" and hero.guard:        # stays at the post, but takes this one first
		_close_menu()
		hero.prey = foes[int(t["i"])]
		return
	if t["kind"] == "foe":
		_close_menu()
		if _draw_weapon():
			_lead_to(hero.position)
			_target = foes[int(t["i"])]
		return
	if hero.guard:                               # looking at something does not call the hero off the post
		pass
	elif t["kind"] == "fac" and facs[int(t["i"])].kind == "bed" and facs[int(t["i"])].ready_now():
		var bed := facs[int(t["i"])]                 # a bed is for lying down, now
		lie_down(bed)
		if bed.fixed and bed.hp >= float(bed.data()["hp"]):
			_close_menu()
			return
	elif t["kind"] != "person" and not (t["kind"] == "tower" and towers[int(t["i"])]) and not at_hand(t["kind"], int(t["i"])):      # work is done up close: go there
		_lead_to(_place(t["kind"], int(t["i"])))
	_picked = t
	_menu_key = ""


# ------------------------------------------------------------------ screen

func _build_ui() -> void:
	_ui.layer = 5
	add_child(_ui)
	var top := ColorRect.new()
	top.color = Color(0.063, 0.063, 0.07)
	top.size = Vector2(960, TOP)
	_ui.add_child(top)
	_clock = _label("", 14, Color(0.93, 0.86, 0.71))
	_clock.position = Vector2(10, 4)
	_ui.add_child(_clock)
	_notice = _label("", 14, Color(0.96, 0.62, 0.45))
	_notice.position = Vector2(250, 4)
	_notice.size = Vector2(530, 20)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.add_child(_notice)
	_speed_row = HBoxContainer.new()
	_speed_row.position = Vector2(796, 1)
	_speed_row.add_theme_constant_override("separation", 3)
	_ui.add_child(_speed_row)
	for s: Array in [["멈춤", 0.0], ["1배", 1.0], ["2배", 2.0], ["4배", 4.0]]:
		var b := _button(s[0], _set_speed.bind(s[1]), 12)
		b.toggle_mode = true
		b.set_meta("speed", s[1])
		_speed_row.add_child(b)
	_set_speed(1.0)
	var bar := ColorRect.new()
	bar.color = Color(0.094, 0.09, 0.098)
	bar.position = Vector2(0, 540 - BOTTOM)
	bar.size = Vector2(960, BOTTOM)
	_ui.add_child(bar)
	_stock_row = HBoxContainer.new()
	_stock_row.position = Vector2(8, 540 - BOTTOM + 8)
	_stock_row.add_theme_constant_override("separation", 1)
	_ui.add_child(_stock_row)
	_car_strip = PanelContainer.new()
	_car_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.063, 0.063, 0.07, 0.86)
	st.content_margin_left = 8
	st.content_margin_right = 8
	_car_strip.add_theme_stylebox_override("panel", st)
	_ui.add_child(_car_strip)
	var parts := HBoxContainer.new()
	parts.add_theme_constant_override("separation", 8)
	parts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_car_strip.add_child(parts)
	parts.add_child(_label("트럭", 12, Color(0.98, 0.88, 0.62)))
	for k: String in NAMES:
		var box := HBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 2)
		var ic := TextureRect.new()
		ic.texture = load(icon_of(k))
		ic.stretch_mode = TextureRect.STRETCH_KEEP
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		box.add_child(ic)
		var l := _label("", 12)
		l.add_theme_constant_override("line_spacing", -3)
		_stock_labels[k] = l
		box.visible = not RARE.has(k)
		box.add_child(l)
		(_car_strip.get_child(0) if FOR_CAR.has(k) else _stock_row).add_child(box)
	_side = YardSidebar.new()
	_side.yard = self
	_ui.add_child(_side)
	_drop_button = _button("일 비우기", _drop_tasks, 12)
	_drop_button.position = Vector2(72, TOP + 437)
	_ui.add_child(_drop_button)
	var folder := _button("접기", _side_fold, 12)
	folder.position = Vector2(4, TOP + 437)
	folder.tooltip_text = "Tab"
	_ui.add_child(folder)
	_folder = folder
	_skip = _button("저녁으로", _hurry, 13)
	_skip.position = Vector2(884, 540 - BOTTOM + 10)
	_ui.add_child(_skip)
	_all_button = _button("총공격 (C)", all_out, 13)
	_all_button.position = Vector2(872, 540 - BOTTOM + 10)
	_ui.add_child(_all_button)
	_throw_button = _button("화염병 (F)", _aim, 13)
	_throw_button.position = Vector2(796, 540 - BOTTOM + 10)
	_ui.add_child(_throw_button)
	_build_button = _button("짓기 (B)", _build_list, 13)
	_build_button.position = Vector2(732, 540 - BOTTOM + 10)
	_ui.add_child(_build_button)
	_trip_button = _button("원정 (M)", _open_map, 13)
	_trip_button.position = Vector2(808, 540 - BOTTOM + 10)
	_ui.add_child(_trip_button)
	_alert = _button("", func() -> void: _go_to(_alert_y, _alert_x), 14)
	_alert.add_theme_color_override("font_color", Color(1.0, 0.55, 0.42))
	_alert.visible = false
	_ui.add_child(_alert)


## On to the evening, or to the morning; anything that happens on the way stops it.
func _hurry() -> void:
	if foes.is_empty() and not ended and not leaving:
		_close_menu()
		_set_speed(8.0)
		_rush = true


func _set_speed(s: float) -> void:
	_rush = false
	if screens.open and s > 0.0:
		return
	_speed = s
	for a in people + foes + ([_visitor] if _visitor else []) + ([_trader_man] if _trader_man else []):
		a.process_mode = Node.PROCESS_MODE_DISABLED if s == 0.0 else Node.PROCESS_MODE_INHERIT
	Engine.time_scale = 1.0
	if s > 0.0:
		Engine.time_scale = s
		_speed = 1.0
	for b: Button in _speed_row.get_children():
		b.set_pressed_no_signal(is_equal_approx(float(b.get_meta("speed")), s))


func _say(text: String, secs: float = 4.0) -> void:
	_notice.text = text
	_said_t = secs


func _refresh_ui(delta: float) -> void:
	var h := int(hour) % 24
	_clock.text = "%d일째 · %s %02d:%02d" % [day, "밤" if is_night() else "낮", h, int(fmod(hour, 1.0) * 60.0)]
	_said_t -= delta
	if _said_t <= 0.0:
		_notice.text = ("감염체 %d" % foes.size() if not foes.is_empty() else ("탈출!" if ended and leaving else "시동을 걸었다! 버티자" if leaving else "조용하다")) if is_night() or leaving else "해가 지기까지 %d시간 %d분" % [int(DUSK - hour), int(fmod(DUSK - hour, 1.0) * 60.0)]
	for k: String in NAMES:
		var l: Label = _stock_labels[k]
		if FOR_CAR.has(k):                       # how many there are, of how many it still takes
			var need := car_needs(k)
			(l.get_parent() as Control).visible = need > 0
			l.text = "%s\n%d/%d" % [NAMES[k], int(stock[k]), need]
			l.modulate = Color(0.62, 0.90, 0.55) if int(stock[k]) >= need else Color.WHITE
			continue
		var text := "%s\n%d" % [NAMES[k], int(stock[k])]
		if l.text != text:
			l.text = text
			l.modulate = Color(1.0, 0.42, 0.34) if int(stock[k]) < (people.size() if k == "food" else 1) else Color.WHITE
		if RARE.has(k):
			(l.get_parent() as Control).visible = int(stock[k]) > 0 or (k == "bolts" and _bow() != null)
	_car_strip.visible = car_needs() > 0 and foes.is_empty() and not screens.open
	_car_strip.size = Vector2.ZERO
	_car_strip.position = Vector2(956, 540 - BOTTOM - 4) - _car_strip.get_combined_minimum_size()
	_drop_button.visible = not tasks.is_empty() and not _side.folded
	_throw_button.disabled = int(stock["fire"]) <= 0
	_throw_button.visible = is_night() or leaving or not foes.is_empty()
	_trip_button.visible = not _throw_button.visible
	_skip.text = "아침으로" if is_night() else "저녁으로"
	_skip.disabled = not foes.is_empty()
	_skip.visible = foes.is_empty() and not leaving
	_all_button.visible = not foes.is_empty()
	_refresh_alert()
	_refresh_menu()


## Two short lines for the side panel: what they are at, and the next thing worth knowing.
## What is in hand; a crossbow without bolts is only a club, and says so.
func _arms(a: YardActor) -> String:
	return String(WEAPONS[a.weapon]["name"]) + (" (볼트 없음)" if a.weapon == "crossbow" and int(stock["bolts"]) <= 0 else "")


func doing_lines(a: YardActor) -> Array[String]:
	if a.down:
		return ["쓰러졌다" if a.heal_at <= 0.0 else "누워 있음", "" if a.heal_at <= 0.0 else ("내일 일어남" if a.heal_at >= 24.0 else clock_text(a.heal_at) + " 일어남")]
	if a == hero:
		var t := _job_here()
		if not t.is_empty() and not a.moving():
			return ["%d%% %s" % [int(100.0 * (1.0 - float(t["left"]) / float(t["total"]))), _task_name(t)], "민준 도움 +20%" if lifter() else ("다음 일 %d개" % (tasks.size() - 1) if tasks.size() > 1 else "")]
		if a.care != "":
			return [("누워서 쉬는 중" if a.asleep else "누우러 가는 중") if a.care == "rest" else ("먹으러 가는 중" if a.care == "eat" else "마시러 가는 중"), "바닥을 누르면 일어남" if a.asleep else ""]
		return ["싸우는 중" if _target else ("자는 중" if a.asleep else ("가는 중" if a.moving() else (("망루 경비" if a.post >= 100 else "경비 · " + slots[a.post].title()) if a.guard and a.post >= 0 else "쉬는 중"))),
				"하다 만 일 %d개" % tasks.size() if not tasks.is_empty() else _arms(a) + ("" if gear == "" else (" (X: %s)" % WEAPONS[gear if a.weapon == "hammer" else "hammer"]["name"]))]
	for t in trips:
		if (t["who"] as Array).has(a):
			return ["원정 " + String(PLACES[t["place"]]["name"]), clock_text(float(t["back"])) + " 돌아옴"]
	if a.rally:
		return ["싸우러 나섬", "빠른 발 · 1.4배" if run_speed(a) > 92.0 else _arms(a)]
	if a.asleep and is_night():
		return ["자는 중", "경보가 울리면 일어남" if cans else "깨워야 일어남"]
	if a.care == "" and is_night() and not a.guard and not a.fighting:
		if alarmed():
			return ["경보 듣고 대기", _arms(a)]
		return ["깨어 있음", "빈 침대가 없음" if a.tired > 0.3 else _arms(a)]
	if a.helping != null and a.care == "" and not a.fighting and not a.guard:
		return ["기술자를 돕는 중" if a.helping == hero and a.who == "minjun" else "%s 돌보는 중" % _j((a.helping as YardActor).title, "을", "를"), _arms(a)]
	if a.care == "rest" and a.asleep and a.hp < a.max_hp * 0.9:
		return ["쉬면서 회복 중", clock_text(fmod(well_at(a), 24.0)) + "쯤 나음"]
	if a.care == "" and not is_night() and not a.fighting:
		return ["일하는 중" if a.chore != "" and not a.moving() else ("둘러보는 중" if a.chore == "" else "일하러 가는 중"), "경비: 밤에 돌아감" if a.guard else _arms(a)]
	if a.care != "" or a.fighting:
		return ["몸을 지키는 중" if a.fighting else {"eat": "밥 먹는 중" if fac("stove") else "통조림 먹는 중", "drink": "물 마시는 중", "rest": "쉬면서 회복 중"}[a.care], "경비: 밤에 돌아감" if a.guard else _arms(a)]
	return [("망루 경비" if a.post >= 100 else "경비 · " + slots[a.post].title()) if a.guard and a.post >= 0 else ("자는 중" if a.asleep else "쉬는 중"), _arms(a)]


## Something is happening where the player is not looking: say so at that edge; click to go there.
func _refresh_alert() -> void:
	var top := _cam.position.y - (270.0 - TOP) / _cam.zoom.y
	var low := _cam.position.y + (270.0 - BOTTOM) / _cam.zoom.y
	var text := ""
	var y := 0.0
	for s in slots:
		if hour - s.hit_at < 0.08:
			var at := s.rect().get_center().y
			if at > low or at < top:
				text = s.title() + (" 무너지기 직전!" if s.stage() == 3 else " 공격받는 중")
				y = at
				_alert_x = s.rect().get_center().x
	for e in foes:
		if e.goal < 0 and (e.position.y < top or e.position.y - 60.0 > low):
			text = "안으로 들어왔다"
			y = e.position.y
			_alert_x = e.position.x
	_alert.visible = text != "" and not ended
	if text != "":
		_alert_y = y
		_alert.text = ("▲ " if y < _cam.position.y else "▼ ") + text
		_alert.position = Vector2(480.0 + _side.wide() / 2.0 - _alert.size.x / 2.0, TOP + 6 if y < _cam.position.y else 540.0 - BOTTOM - 34)


func _close_menu() -> void:
	_picked = {}
	_menu_key = ""
	if _menu:
		_menu.queue_free()
		_menu = null


func _refresh_menu() -> void:
	if _picked.is_empty():
		return
	var i := int(_picked["i"])
	var kind := String(_picked["kind"])
	if (kind == "fac" and i >= facs.size()) or (kind == "tower" and tower_at[i] == NOWHERE) or (kind == "heap" and heaps[i] == null):
		_close_menu()
		return
	if kind == "person":
		_picked["rect"] = people[i].body_rect()
	# this very thing is being worked on and there is nothing else to choose: no menu
	if not _doing.is_empty() and _doing["kind"] == kind and int(_doing["i"]) == i and hero.hammer != "" and (kind == "heap" or (kind == "tower" and not towers[i]) or (kind == "fac" and not facs[i].ready_now())):
		_close_menu()
		return
	# walked away from it: close. Not while still on the way there.
	var there := kind != "build" and kind != "person" and at_hand(kind, i)
	if not _picked.has("from") or (there and not _picked.has("been")):
		_picked["from"] = hero.position
		if there:
			_picked["been"] = true
	var coming: bool = kind != "build" and kind != "person" and not _picked.has("been") and hero.moving() and hero.path[-1].distance_to(_place(kind, i)) < 80.0
	if not there and not coming and hero.position.distance_to(_picked["from"]) > 90.0:
		_close_menu()
		return
	var key := "%s %d %s %s %s %d" % [kind, i, stock, rack, [towers, tower_lv], tasks.size()]
	if kind == "slot":
		key += " %d %s %s %s" % [_planned(i), slots[i].hp >= slots[i].max_hp(), slots[i].traps, slots[i].lure]
	for a in people:
		key += "%d%s%s%s%s%s" % [a.post, a.down, a.guard, a.weapon, a.trip, a.heal_at]
		key += str(a.asleep)
	key += "%s %s %d " % [foes.is_empty(), leaving, trips.size()]
	key += "%d %d %s" % [car_stage, int(car_hp), kind == "person" or kind == "build" or at_hand(kind, i)]
	key += "%s %s %d" % [plans, made, armors]
	if kind == "fac":
		key += "%d %d" % [facs[i].state, int(facs[i].hp)]
	if key != _menu_key:
		_menu_key = key
		_draw_menu(kind, i)
	if _menu:
		var r: Rect2 = _picked["rect"]
		var at := (Vector2(r.get_center().x, r.position.y) - _cam.position) * _cam.zoom + Vector2(480, 270)
		if kind == "build":
			at = Vector2(700, 540)
		elif kind == "person":
			at -= Vector2(_menu.size.x / 2.0, _menu.size.y + 6.0)
		else:                                    # beside it, so the hero at work stays in sight
			var half := r.size.x * _cam.zoom.x / 2.0 + 10.0
			at.y += r.size.y * _cam.zoom.y - _menu.size.y
			at.x += half if at.x + half + _menu.size.x < 956.0 else -half - _menu.size.x
		_menu.position = at.clamp(Vector2(_side.wide() + 4, TOP + 4), Vector2(956, 540 - BOTTOM - 4) - _menu.size).round()


func _draw_menu(kind: String, i: int) -> void:
	if _menu:
		_menu.queue_free()
	_menu = _panel(Color(0.10, 0.095, 0.095, 0.96), Color(0.55, 0.45, 0.30))
	_ui.add_child(_menu)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_menu.add_child(v)
	match kind:
		"slot":
			var s := slots[i]
			v.add_child(_label("%s · %s%s" % [s.title(), LOOKS[s.level + 1], "" if s.level < 0 else " (%d/%d단계)" % [s.level + 1, LEVELS.size()]], 14, Color(0.98, 0.88, 0.62)))
			var n := _planned(i)
			if n < top_level():
				_order_button(v, String(STEPS[n + 1]["name"]), STEPS[n + 1]["cost"], "up", i)
				if STEPS[n + 1]["info"] != "":
					v.add_child(_label(String(STEPS[n + 1]["info"]), 11, Color(0.66, 0.63, 0.57)))
			elif n < LEVELS.size() - 1:
				v.add_child(_label("다음 단계: 전기 울타리. 설계도를 찾아야 한다", 11, Color(0.62, 0.74, 0.86)))
			if s.level == 5:
				v.add_child(_label("켜져 있다. 아침까지 간다" if powered else ("습격이 오면 연료 1로 모든 전기 울타리가 켜진다" if int(stock["fuel"]) > 0 else "연료가 없어 켤 수 없다"), 11, Color(0.66, 0.9, 0.86) if powered or int(stock["fuel"]) > 0 else Color(1.0, 0.72, 0.45)))
			if s.level >= 0 and s.hp < s.max_hp():
				_order_button(v, "고치기", FIX_COST, "fix", i)
			for id: String in s.traps:
				v.add_child(_label("%s · %d번 더 쓸 수 있다" % ["못 판자" if id == "nails" else "가시 말뚝", int(s.traps[id])], 11, Color(0.66, 0.9, 0.86)))
			for id: String in TRAPS:
				if _can_set(i, id):
					_order_button(v, String(TRAPS[id]["name"]), TRAPS[id]["cost"], "trap", i, id)
					if id == "lure":
						v.add_child(_label("감염체 셋 중 둘이 이 칸으로 몰려온다", 11, Color(0.66, 0.63, 0.57)))
			if i == 3 and plans.has("lure"):
				v.add_child(_label("라디오 미끼는 정문에 달 수 없다", 11, Color(0.66, 0.63, 0.57)))
			_post_buttons(v, i, "여기 경비")
		"tower":
			v.add_child(_label(TOWER_LOOKS[tower_lv[i]] + (" (%d/3단계)" % tower_lv[i] if towers[i] else ""), 14, Color(0.98, 0.88, 0.62)))
			if towers[i]:
				v.add_child(_label("위에 있으면 맞지 않는다.\n석궁은 볼트를, 다른 무기는 돌을 던진다.", 12))
				if _has_task("raise", i):
					v.add_child(_label("기술자가 강화하고 있다", 12))
				elif tower_lv[i] < 3:
					var st: Dictionary = TOWER_STEPS[tower_lv[i] - 1]
					_order_button(v, String(st["name"]), st["cost"], "raise", i)
					v.add_child(_label(String(st["info"]), 11, Color(0.66, 0.63, 0.57)))
					if not at_hand("raise", i):
						v.add_child(_button("기술자가 강화하러 가기", func() -> void: _lead_to(_place("raise", i)), 12))
				if tower_lv[i] == 3:
					v.add_child(_label("켜져 있다. 사람이 올라가 있어야 비춘다" if powered else ("습격이 오면 연료 1로 켜진다. 사람이 올라가 있어야 비춘다" if int(stock["fuel"]) > 0 else "연료가 없어 켤 수 없다"), 11, Color(0.66, 0.9, 0.86) if powered or int(stock["fuel"]) > 0 else Color(1.0, 0.72, 0.45)))
				_post_buttons(v, 100 + i, "올라가기")
			elif _has_task("tower", i):
				v.add_child(_label("짓기로 했다", 13))
			else:
				_order_button(v, "망루 짓기", TOWER_COST, "tower", i)
			v.add_child(_button("헐기" if towers[i] else "치우기", clear_away.bind("tower", i), 12))
		"build":
			v.add_child(_label("무엇을 놓을까?", 14, Color(0.98, 0.88, 0.62)))
			var list: Array[String] = ["tower"]
			for k: String in YardFacility.KINDS:
				if YardFacility.KINDS[k].has("max"):
					list.append(k)
			for k in list:
				var d: Dictionary = {"name": "망루", "cost": TOWER_COST, "max": 3, "info": "울타리 뒤에 세운다. 사람이 올라가 쏜다"} if k == "tower" else YardFacility.KINDS[k]
				var parts := PackedStringArray()
				for c: String in d["cost"]:
					parts.append("%s %d" % [NAMES[c], int(d["cost"][c])])
				var b := _button("%s  %d/%d  (%s)" % [d["name"], count(k), int(d["max"]), ", ".join(parts)], func() -> void:
					placing = k
					_close_menu()
					_say("놓을 곳을 누르세요. %s 취소: 오른쪽 버튼" % ("울타리 뒤에만 놓을 수 있다." if k == "tower" else ("마당에 놓는다." if d["out"] else "정비소 안에 놓는다.")), 8.0), 12)
				b.disabled = count(k) >= int(d["max"]) or not can_pay(d["cost"])
				v.add_child(b)
				v.add_child(_label(String(d["info"]), 10, Color(0.66, 0.63, 0.57)))
		"fac":
			var x := facs[i]
			var d := x.data()
			v.add_child(_label(String(d["name"]) + ("" if x.ready_now() else (" 자리" if x.state == YardFacility.PLAN else " · 부서짐")), 14, Color(0.98, 0.88, 0.62)))
			if _has_task("fac", i):
				v.add_child(_label("하는 중이다", 12))
			elif not x.ready_now():
				_order_button(v, "놓기" if x.state == YardFacility.PLAN else "고치기", d["cost"] if x.state == YardFacility.PLAN else d["mend"], "fac", i)
				v.add_child(_label(String(d["info"]), 11, Color(0.66, 0.63, 0.57)))
			else:
				if x.hp < float(d["hp"]):
					_order_button(v, "망가진 곳 고치기", FIX_COST, "fac", i)
				if x.kind == "bench" or x.kind == "bench2":
					var unknown := 0
					for k in CRAFT.size():
						if CRAFT[k]["at"] != x.kind or (CRAFT[k].has("once") and made.has(CRAFT[k]["id"])):
							continue
						if CRAFT[k]["id"] == "hone" and honed == day:
							continue
						if not knows(k):
							unknown += 1
							continue
						_order_button(v, String(CRAFT[k]["name"]), CRAFT[k]["cost"], "make", k)
						v.add_child(_label(String(CRAFT[k]["info"]), 11, Color(0.66, 0.63, 0.57)))
					if unknown > 0:
						v.add_child(_label("설계도가 없어 못 만드는 것 %d가지" % unknown, 11, Color(0.62, 0.74, 0.86)))
				else:
					v.add_child(_label(String(d["info"]), 11, Color(0.66, 0.63, 0.57)))
				if x.kind == "clinic" and x.ready_now():
					var o := _sleeper_of(x)
					if o != null:
						v.add_child(_label("%s 누워 있다 · 체력 %d%%" % [_j(o.title, "이", "가"), int(100.0 * o.hp / o.max_hp)] if o.asleep or o.down else "%s 오고 있다" % _j(o.title, "이", "가"), 12))
						if o.asleep and not o.down and o.hp < o.max_hp * 0.9:
							v.add_child(_label("%s쯤 다 낫는다" % clock_text(fmod(well_at(o), 24.0)), 11, Color(0.66, 0.9, 0.86)))
					v.add_child(_label("서연이 있어 1.5배 빨리 낫는다" if at_home("seoyeon") else "간호사가 있으면 더 빨리 낫는다", 11, Color(0.66, 0.9, 0.86) if at_home("seoyeon") else Color(0.66, 0.63, 0.57)))
					var hurt := people.filter(func(a: YardActor) -> bool: return a != hero and a != o and not a.trip and not a.down and a.hp < a.max_hp * 0.8)
					hurt.sort_custom(func(a: YardActor, b: YardActor) -> bool: return a.hp < b.hp)
					for a: YardActor in hurt:
						var lay := _button("%s 눕히기 (체력 %d%%)" % [a.title, int(100.0 * a.hp / a.max_hp)], func() -> void:
							heal_up(a)
							_close_menu())
						lay.disabled = not _clinic_free(a)
						v.add_child(lay)
					if hurt.is_empty() and o == null:
						v.add_child(_label("지금은 눕힐 만큼 다친 동료가 없다", 11, Color(0.66, 0.63, 0.57)))
				if x.kind == "clinic" or x.kind == "bed":
					v.add_child(_button("내가 눕기" if x.kind == "clinic" else "눕기", func() -> void:
						lie_down(x)
						_close_menu()))
				if x.kind == "stove" or x.kind == "rain":
					var eat := _button("먹기 (식량 1)" if x.kind == "stove" else "마시기 (물 1)", func() -> void:
						hero.care = "eat" if x.kind == "stove" else "drink"
						_close_menu())
					eat.disabled = int(stock["food" if x.kind == "stove" else "water"]) <= 0
					v.add_child(eat)
			if not x.fixed:
				v.add_child(_button("치우기" + (" (재료 절반 돌려받음)" if x.ready_now() else ""), clear_away.bind("fac", i), 12))
		"person":
			var a := people[i]
			v.add_child(_label("%s · %s" % [a.title, _arms(a)], 14, Color(0.98, 0.88, 0.62)))
			if a.down:
				v.add_child(_label("쓰러져 있다" if a.heal_at <= 0.0 else "누워 있다. %s에 일어난다." % ("내일 아침" if a.heal_at >= 24.0 else clock_text(a.heal_at)), 13))
				if a.heal_at > 15.5:
					var mb := _button("상처 감싸기 (천 1)", _mend.bind(a))
					mb.disabled = not can_pay(MEND)
					v.add_child(mb)
			elif a.trip:
				v.add_child(_label("원정 가는 길이다", 13))
			else:
				v.add_child(_label("상태: " + shape(a), 12))
				var bad := trouble(a)
				for l: Array in [["%s: %s" % [ROLES[a.who]["job"], ROLES[a.who]["does"]] if ROLES.has(a.who) else "", Color(0.66, 0.9, 0.86)], [bad[1] if not bad.is_empty() else "", Color(1.0, 0.72, 0.45)], [gift(a), Color(0.66, 0.9, 0.86)]]:
					if l[0] != "":
						var note := _label(screens._whole(l[0]), 11, l[1])
						note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
						note.custom_minimum_size.x = 180
						v.add_child(note)
				_care_buttons(v, a)
				if a == hero:
					if gear != "":
						v.add_child(_button(("%s 들기 (X)" % WEAPONS[gear]["name"]) if a.weapon == "hammer" else "망치 들기 (X)", swap_hands))
					else:
						v.add_child(_label("무기가 없다. 망치로는 싸울 수 없다.", 11, Color(1.0, 0.72, 0.45)))
					v.add_child(_button("눕기 (Z)", func() -> void:
						lie_down()
						_close_menu()))
				elif a.asleep:
					v.add_child(_button("깨우러 가기", go_wake.bind(a)))
				if a != hero and not foes.is_empty():
					v.add_child(_button("전투에 보내기", func() -> void:
						send_at(a, _nearest_foe(a.position))
						_close_menu()))
					v.add_child(_label("감염체를 누르면 그쪽으로 보낸다", 11, Color(0.66, 0.9, 0.86)))
				v.add_child(_button(("경비 그만두기 (G)" if a.guard else "경비 서기 (G)") if a == hero else ("경비 풀기" if a.guard else "경비 세우기"), func() -> void:
					set_guard(a, not a.guard)
					_close_menu()))
				if a.armor:
					v.add_child(_label("누빈 작업복을 입고 있다", 11, Color(0.66, 0.63, 0.57)))
				elif armors > 0:
					v.add_child(_button("누빈 작업복 입히기 (%d벌)" % armors, func() -> void:
						armors -= 1
						a.wear()
						_say("%s 누빈 작업복을 입었다. 35%% 덜 다친다." % _j(a.title, "이", "가"), 5.0)))
				for w: String in rack:
					if int(rack[w]) > 0:
						v.add_child(_button(("%s 들기 (%d개, V)" if a == hero else "%s 쥐여 주기 (%d개)") % [WEAPONS[w]["name"], int(rack[w])], give.bind(a, w)))
		"heap":
			var d: Dictionary = HEAPS[heaps[i].get_meta("kind")]
			v.add_child(_label(String(d["name"]), 14, Color(0.98, 0.88, 0.62)))
			_order_button(v, "뜯어내기", {}, "heap", i)
			v.add_child(_label("쓸 만한 재료가 나온다. 부품이 섞여 있기도 하다.", 11, Color(0.66, 0.63, 0.57)))
		"car":
			v.add_child(_label("트럭 %d/4 · %s" % [car_stage, _car_state()], 14, Color(0.98, 0.88, 0.62)))
			if _has_task("car", 0):
				v.add_child(_label("고치기로 했다", 13))
			elif car_stage < CAR.size():
				_order_button(v, String(CAR[car_stage]["name"]), CAR[car_stage]["cost"], "car", 0)
				v.add_child(_label(CAR[car_stage]["from"], 12))
			elif leaving:
				v.add_child(_label("엔진이 돌고 있다. 막아 내면 떠난다!", 13))
			else:
				var no := cannot_depart()
				var go := _button("시동 걸고 떠나기", depart, 15)
				go.disabled = no != "" or not at_hand("car", 0)
				v.add_child(go)
				v.add_child(_label(no if no != "" else "시동 소리에 감염체가 세 번 몰려온다.\n울타리와 무기를 준비하고 누르자.", 12, Color(1.0, 0.72, 0.45)))
			if car_hp < 99.0 and not _has_task("dent", 0):
				_order_button(v, "찌그러진 곳 펴기", CAR_FIX, "dent", 0)
	if kind != "person" and kind != "build" and not (kind == "tower" and towers[i]) and not at_hand(kind, i):
		var far := _label("기술자는 경비 중이다" if hero.guard else "가는 중… 가까이 가야 일할 수 있다", 12, Color(1.0, 0.72, 0.45))
		v.add_child(far)
		v.move_child(far, 1)
		if hero.guard:
			var come := _button("기술자가 가서 일하기 (경비 그만둠)", func() -> void: _lead_to(_place(kind, i)), 12)
			v.add_child(come)
			v.move_child(come, 2)
	_menu.reset_size()


func _order_button(v: VBoxContainer, text: String, cost: Dictionary, kind: String, i: int, id: String = "") -> void:
	var parts := PackedStringArray()
	for k: String in cost:
		parts.append("%s %d" % [NAMES[k], int(cost[k])])
	var b := _button("%s (%s)" % [text, ", ".join(parts)] if not parts.is_empty() else text, func() -> void:
		if order(kind, i, id):
			_close_menu())
	b.disabled = not can_pay(cost) or tasks.size() >= 8 or not at_hand(kind, i)
	v.add_child(b)


func _post_buttons(v: VBoxContainer, where: int, text: String) -> void:
	for a in people:
		if a.down or a.trip:
			continue
		if a.post == where:
			v.add_child(_button(a.title + ": 경비 풀기", func() -> void:
				set_guard(a, false)
				_close_menu()))
		else:
			v.add_child(_button("%s: %s" % [a.title, text], func() -> void:
				post_to(a, where)
				_close_menu()))


func _label(text: String, size: int, col: Color = Color(0.92, 0.90, 0.85)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, action: Callable, size: int = 13) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	for st: String in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color(0.26, 0.21, 0.15), "hover": Color(0.38, 0.30, 0.20), "pressed": Color(0.50, 0.38, 0.22), "disabled": Color(0.15, 0.145, 0.14)}[st]
		sb.border_color = Color(0.55, 0.44, 0.28) if st != "disabled" else Color(0.28, 0.27, 0.25)
		sb.set_border_width_all(1)
		sb.content_margin_left = 7
		sb.content_margin_right = 7
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(action)
	return b


func _panel(bg: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	return p


# ------------------------------------------------------------------ playing by itself (balance checks)

func _play_bot(delta: float) -> void:
	_bot_t -= delta
	if _bot_t > 0.0 or _bot == "idle":
		return
	_bot_t = 1.0
	if day > 20:
		_finish(false, "too slow")
		return
	if hour < 9.0 and cannot_depart() == "" and not leaving:
		var fit := hero.hp > 70.0
		for a in people:
			fit = fit and (not a.down or day > 9) and a.tired < 0.9
		if fit:
			depart()
			return
	var go := {"home": 0, "one": 1, "two": 2, "all": 3}[_bot] as int
	if go > 0 and not leaving and hour < 9.0 and trips.is_empty():
		var who: Array[YardActor] = []
		for a in people:
			if a != hero and cannot_go(a) == "" and a.tired < 0.8 and a.hp > 25.0:
				who.append(a)
		who.sort_custom(func(x: YardActor, y: YardActor) -> bool: return x.tired < y.tired)
		send(_bot_place(), who.slice(0, go))
	for k in range(1, people.size()):
		var a := people[k]
		if a.down:
			_mend(a)
		elif not a.trip and (hour > 18.0 or leaving) and not a.guard:
			set_guard(a, true)
		if int(rack["crossbow"]) > 0 and a.weapon != "crossbow":
			give(a, "crossbow")
		if a.weapon == "crossbow" and towers[0] and a.guard and a.post != 100:
			post_to(a, 100)
		if armors > 0 and not a.armor:
			armors -= 1
			a.wear()
	for f in foes:                             # fire where they crowd
		var crowd := 0
		for o in foes:
			if o.position.distance_to(f.position) < 60.0 and not o.moving():
				crowd += 1
		if crowd >= 4 and int(stock["fire"]) > 0 and throws.is_empty() and fires.is_empty():
			_throw(Vector2(f.position.x, 652))
			break
	if hero.down or hero.moving() or hero.care != "":
		return
	if foes.is_empty() and _want_care(hero) != "":
		_look_after()
		return
	if not _job_here().is_empty():
		return
	if not tasks.is_empty():
		if hero.weapon != "hammer":
			swap_hands()
		_lead_to(_place(tasks[0]["kind"], int(tasks[0]["i"])))
		return
	for e in foes:
		if e.goal < 0 and hero.hp > 40.0 and gear != "" and _draw_weapon():
			_target = e
			return
	for w: String in ["hatchet", "pipe", "spear", "bat"]:
		if gear == "" and int(rack[w]) > 0:
			give(hero, w)
	if gear == "" and hour < DUSK and _want("make", 2):
		return
	var worst := -1
	for s in slots:
		if s.level >= 0 and s.hp < s.max_hp() * (0.5 if is_night() else 0.95) and not _has_task("fix", s.index) and (worst < 0 or s.hp < slots[worst].hp):
			worst = s.index
	if worst >= 0 and _want("fix", worst):
		return
	for s in slots:
		if _planned(s.index) < 0 and _want("up", s.index):
			return
	if hour < DUSK and int(stock["scrap"]) > 9 and honed != day and _want("make", CRAFT.size() - 1):
		return
	if hour < DUSK and foes.is_empty():
		for h in heaps.size():
			if heaps[h] != null and _want("heap", h):
				return
	if hour < DUSK:
		if _want("car", 0) or (car_hp < 60.0 and _want("dent", 0)):
			return
		if _want("fac", 0) or _bot_put("rain", Vector2(6, 478)) or _want("fac", 2):
			return
		for i in facs.size():
			if not facs[i].fixed and _want("fac", i):
				return
		if _bot_put("tower", Vector2(540, TOWER_Y)) or (tower_at[0] != NOWHERE and _want("tower", 0)):
			return
		if (count("bed") < 2 and can_pay(YardFacility.KINDS["bed"]["cost"]) and put("bed", Vector2(16 + count("bed") * 118, 330))) or (not plans.is_empty() and _want("fac", 1)):
			return
		for k in range(4 if car_stage in [1, 3, 4] or int(stock["scrap"]) > 7 else CRAFT.size(), CRAFT.size()):
			var skip: bool = CRAFT[k]["id"] in ["bat", "hatchet", "hone"] or (CRAFT[k]["id"] == "plate" and (car_stage > 0 or int(stock["plate"]) > 1)) or (CRAFT[k]["id"] == "crossbow" and (_bow() != null or int(rack["crossbow"]) > 0)) or (CRAFT[k]["id"] == "armor" and armors > 0) or _has_task("make", k)
			if not skip and _want("make", k):
				return
		if int(stock["wood"]) > 8 and (_bot_put("garden", Vector2(80, 454)) or _bot_put("shelf", Vector2(16, 188))):
			return
		if int(stock["parts"]) > 4 and _bot_put("comms", Vector2(622, 524)):
			return
		if int(stock["fire"]) < 3 and int(stock["cloth"]) > 1 and not _has_task("make", 1) and _want("make", 1):
			return
		if car_stage > 1 and towers[0] and _want("raise", 0):
			return
		if _want("trap", 3, "spikes") or (int(stock["wood"]) > 8 and _want("trap", 4, "spikes")):
			return
	if int(stock["bolts"]) < 12 and _bow() != null and _want("make", 0):
		return
	if int(stock["wood"]) < 5 or (car_stage == 0 and day > 1 and int(stock["scrap"]) < 8):
		if not foes.is_empty() and not hero.guard and gear != "":
			set_guard(hero, true)
		return
	var save := car_stage in [0, 2] and day > 1        # scrap is for the truck first
	for want in ([1] if save else [1, 2, 3, 4]):
		for i: int in [3, 4, 2, 5, 1, 6, 0, 7]:
			if _planned(i) < want and _want("up", i):
				return
	if not foes.is_empty() and not hero.guard and gear != "":
		set_guard(hero, true)


func _bot_put(kind: String, at: Vector2) -> bool:
	var cost: Dictionary = TOWER_COST if kind == "tower" else YardFacility.KINDS[kind]["cost"]
	return count(kind) == 0 and can_pay(cost) and put(kind, ghost_at(kind, at + Vector2(40, -10)) if kind == "tower" else at)


## A bot's wish: walk there first, then order.
func _want(kind: String, i: int, id: String = "") -> bool:
	var job := _job(kind, i, id)
	if job.is_empty() or not can_pay(job["cost"]):
		return false
	if at_hand(kind, i):
		if hero.weapon != "hammer":
			swap_hands()
		return order(kind, i, id)
	_lead_to(_place(kind, i))
	return true


func _bow() -> YardActor:
	for a in people:
		if a.weapon == "crossbow":
			return a
	return null


func _bot_place() -> String:
	var to := _bot_wish()
	while not open_places.has(to):
		to = ROADS[to]
	return to


func _bot_wish() -> String:
	if help != "":
		return help
	if int(stock["food"]) < 7 or int(stock["water"]) < 4:
		return "store"
	if int(stock["wood"]) < 6 or (car_stage in [0, 2] and int(stock["scrap"]) < 5 and not open_places.has("junk")):
		return "hardware"
	var been := func(id: String) -> int: return int(visits.get(id, 0))
	if car_stage == 0 and int(stock["tire"]) < 2:
		return "junk" if been.call("junk") == 0 else "gas"
	if car_stage == 0 and int(stock["plate"]) < 2 and int(stock["scrap"]) < 10:
		return "hardware"
	if car_stage <= 1 and int(stock["battery"]) == 0:
		return "junk"
	if car_stage <= 1 and int(stock["wire"]) < 3:
		return "gas"
	if car_stage <= 2 and int(stock["engine"]) < 2:
		return "hardware" if been.call("hardware") == 2 else "junk"
	if car_stage < 3 and (int(stock["parts"]) < 5 or int(stock["scrap"]) < 6):
		return "junk"
	if car_stage >= 2 and int(stock["fuel"]) < 8:
		return "gas"
	return "store" if int(stock["food"]) < 12 else "hardware"
