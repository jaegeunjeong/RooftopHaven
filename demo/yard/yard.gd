class_name Yard
extends Node2D
## Trial of the new concept (12/27): an abandoned garage on the ground. One afternoon to build,
## one night to hold. Not wired to the main game. Run: res://demo/yard/yard.tscn
## Map 960x700 seen through 960x540 (28px top bar, 48px bottom bar): one map, scroll freely.
## `-- --bot=idle|fence|ground|smart --seed=N` plays by itself and prints the result.

const ART := "res://demo/yard/art/"
const HERO := "res://art/characters/hero/hero_"
const HOUR := 20.0                       # real seconds per game hour
const START := 14.0
const DUSK := 20.0
const DAWN := 29.0                       # 05:00 next morning
const TOP := 28.0
const BOTTOM := 48.0
const MAX_HP: Array[float] = [0.0, 60.0, 110.0, 170.0]
const STEPS: Array[Dictionary] = [
	{"name": "판자 치기", "cost": {"wood": 2}, "secs": 5.0},
	{"name": "철판 덧대기", "cost": {"scrap": 2, "wood": 1}, "secs": 6.0},
	{"name": "철조망 두르기", "cost": {"scrap": 1, "rope": 1}, "secs": 6.0},
]
const TOWER_COST := {"wood": 4, "scrap": 1}
const TOWER_SECS := 9.0
const FIX_COST := {"wood": 1}
const FIX_SECS := 3.0
const FIX_HP := 45.0
const BOLT_COST := {"scrap": 1}
const BOLT_SECS := 4.0
const BOLTS := 8
const NAMES := {"wood": "목재", "scrap": "고철", "rope": "끈", "bolts": "볼트"}
const TOWERS: Array[Vector2] = [Vector2(180, 568), Vector2(540, 568), Vector2(806, 568)]
const LIFT := 72.0
const BENCH := Vector2(172, 184)
const WAVES: Array[Dictionary] = [       # hour, how many at the front, how many in the alley
	{"at": 20.8, "front": 3, "alley": 0}, {"at": 22.5, "front": 5, "alley": 0},
	{"at": 24.0, "front": 3, "alley": 3}, {"at": 25.8, "front": 7, "alley": 2},
	{"at": 27.2, "front": 6, "alley": 3},
]
const DAY := Color(1.0, 0.97, 0.90)
const EVENING := Color(0.86, 0.62, 0.48)
const NIGHT := Color(0.44, 0.48, 0.64)


## One piece of the line: fence 0-7 (3 is the gate), 8 is the alley.
class Slot extends RefCounted:
	var index := 0
	var level := 0
	var hp := 0.0
	var sprite: Sprite2D
	var shake := 0.0
	var hit_at := -100.0

	func max_hp() -> float:
		return MAX_HP[level] if level > 0 else 1.0

	func alley() -> bool:
		return index == 8

	func rect() -> Rect2:
		return Rect2(864, 380, 46, 150) if alley() else Rect2(index * 120.0 + 2, 540, 116, 62)

	func bar_at() -> Vector2:
		return Vector2(888, 370) if alley() else Vector2(index * 120.0 + 60, 528)

	func title() -> String:
		if alley():
			return "골목"
		return "정문" if index == 3 else "울타리 %d" % (index + 1 if index < 3 else index)

	func art() -> String:
		return ("alley_" if alley() else ("gate_" if index == 3 else "fence_")) + str(level)

	func work_at() -> Vector2:
		return Vector2(836, 470) if alley() else Vector2(index * 120.0 + 34, 576)

	func guard_at() -> Vector2:
		return Vector2(838, 500) if alley() else Vector2(index * 120.0 + 84, 578)


var slots: Array[Slot] = []
var towers: Array[bool] = [false, false, false]
var tower_men: Array[YardActor] = [null, null, null]
var people: Array[YardActor] = []
var foes: Array[YardActor] = []
var shots: Array[Dictionary] = []
var chips: Array[Dictionary] = []
var stock := {"wood": 22, "scrap": 15, "rope": 3, "bolts": 12}
var tasks: Array[Dictionary] = []        # {"kind", "i", "left", "total"}
var car_hp := 100.0
var hour := START
var ended := false
var kills := 0
var hero: YardActor
var _wave := 0
var _picked := {}
var _hover := {}
var _bot := ""
var _bot_t := 0.0
var _rng := RandomNumberGenerator.new()
var _sort := Node2D.new()
var _cam := Camera2D.new()
var _cam_y := 0.0
var _zoom := 1.0
var _dragging := false
var _tint := CanvasModulate.new()
var _lamps: Array[PointLight2D] = []
var _tower_art: Array[Sprite2D] = []
var _rails: Array[Sprite2D] = []
var _ui := CanvasLayer.new()
var _clock: Label
var _notice: Label
var _stock_row: HBoxContainer
var _stock_labels: Dictionary = {}
var _speed_row: HBoxContainer
var _menu: PanelContainer
var _menu_key := ""
var _queue: Label
var _alert: Button
var _alert_y := 0.0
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
	map.texture = load(ART + "map.png")
	map.centered = false
	add_child(map)
	add_child(_tint)
	_sort.y_sort_enabled = true
	add_child(_sort)
	var first: Array[int] = [0, 0, 1, 1, 0, 1, 0, 0, 0]
	for i in 9:
		var s := Slot.new()
		s.index = i
		s.level = first[i]
		s.hp = MAX_HP[s.level]
		s.sprite = Sprite2D.new()
		s.sprite.centered = false
		_sort.add_child(s.sprite)
		slots.append(s)
		_dress(s)
	for i in TOWERS.size():
		var t := Sprite2D.new()
		t.texture = load(ART + "tower_site.png")
		t.centered = false
		t.offset = Vector2(-44, -116)
		t.position = TOWERS[i] - Vector2(0, 2)
		t.modulate.a = 0.0
		_sort.add_child(t)
		_tower_art.append(t)
		var r := Sprite2D.new()
		r.texture = load(ART + "tower_rail.png")
		r.centered = false
		r.offset = Vector2(-44, -118)
		r.position = TOWERS[i] + Vector2(0, 2)
		r.visible = false
		_sort.add_child(r)
		_rails.append(r)
	hero = _person("hero", "기술자", HERO, Vector2(200, 230))
	_person("seoyeon", "서연", ART + "seoyeon_", Vector2(320, 430))
	_person("harin", "하린", ART + "harin_", Vector2(420, 440))
	for l: Array in [[Vector2(366, 536), 1.0, 170.0], [Vector2(474, 536), 1.0, 170.0], [Vector2(62, 536), 0.8, 130.0],
			[Vector2(690, 536), 0.8, 130.0], [Vector2(850, 400), 0.9, 140.0], [Vector2(225, 105), 0.9, 150.0],
			[Vector2(458, 168), 0.9, 170.0], [Vector2(838, 150), 0.6, 130.0]]:
		_lamp(l[0], l[1], l[2])
	add_child(_cam)
	_cam.position = Vector2(480, 0)
	_cam_y = 242.0
	var over := CanvasLayer.new()
	over.follow_viewport_enabled = true
	add_child(over)
	var marks := YardOverlay.new()
	marks.yard = self
	over.add_child(marks)
	_build_ui()
	_say("해가 지기 전에 울타리를 막으세요. 노란 테두리가 뜨는 곳을 누르면 됩니다.", 9.0)


func is_night() -> bool:
	return hour >= DUSK


# ------------------------------------------------------------------ setting up

func _person(who: String, title: String, base: String, at: Vector2) -> YardActor:
	var a := YardActor.new()
	a.setup(who, base, at)
	a.title = title
	_sort.add_child(a)
	people.append(a)
	return a


func _lamp(at: Vector2, energy: float, radius: float) -> void:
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
	p.color = Color(1.0, 0.72, 0.42)
	p.set_meta("energy", energy)
	add_child(p)
	_lamps.append(p)


func _dress(s: Slot) -> void:
	s.sprite.texture = load(ART + s.art() + ".png")
	s.sprite.offset = Vector2(0, -150) if s.alley() else Vector2(0, -58)
	s.sprite.position = Vector2(864, 530) if s.alley() else Vector2(s.index * 120.0, 598)


# ------------------------------------------------------------------ walking

func _in_garage(p: Vector2) -> bool:
	return p.x < 716.0 and p.y < 362.0


func _route(from: Vector2, to: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var a_in := _in_garage(from)
	var b_in := _in_garage(to)
	if a_in and from.y < 215.0:
		out.append(Vector2(from.x, 224))
	if a_in != b_in:
		var door: Array[Vector2] = [Vector2(350, 230), Vector2(350, 392)]
		if b_in:
			door.reverse()
		out.append_array(door)
	if b_in and to.y < 215.0:
		out.append(Vector2(to.x, 224))
	if not a_in and not b_in and (from.y < 380.0) != (to.y < 380.0):
		out.append(Vector2(760, 392))
	out.append(to)
	return out


func _walk(a: YardActor, to: Vector2) -> void:
	if a.position.distance_to(to) > 2.0:
		a.path = _route(a.position, to)


# ------------------------------------------------------------------ the hero's jobs

func can_pay(cost: Dictionary) -> bool:
	for k: String in cost:
		if int(stock[k]) < int(cost[k]):
			return false
	return true


func _pay(cost: Dictionary) -> void:
	for k: String in cost:
		stock[k] = int(stock[k]) - int(cost[k])


## Everything is paid for when the order is given, and handed back if the order is dropped.
func order(kind: String, i: int) -> bool:
	if hero.down or ended or tasks.size() >= 6:
		return false
	var cost := {}
	var secs := 0.0
	match kind:
		"up":
			if _planned(i) >= 3:
				return false
			cost = STEPS[_planned(i)]["cost"]
			secs = float(STEPS[_planned(i)]["secs"])
		"fix":
			if slots[i].level == 0 or slots[i].hp >= slots[i].max_hp():
				return false
			cost = FIX_COST
			secs = FIX_SECS
		"tower":
			if towers[i] or _has_task("tower", i):
				return false
			cost = TOWER_COST
			secs = TOWER_SECS
		"bolts":
			cost = BOLT_COST
			secs = BOLT_SECS
	if not can_pay(cost):
		return false
	_pay(cost)
	var t := {"kind": kind, "i": i, "left": secs, "total": secs, "cost": cost}
	if kind == "fix" and is_night() and tasks.size() > 1:
		tasks.insert(1, t)               # at night a repair jumps the queue
	else:
		tasks.append(t)
	return true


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
		for k: String in t["cost"]:
			stock[k] = int(stock[k]) + int(t["cost"][k])
	tasks.clear()
	hero.hammer = ""


func _task_name(t: Dictionary) -> String:
	var i := int(t["i"])
	match String(t["kind"]):
		"up": return slots[i].title() + " 단단히 하기"
		"fix": return slots[i].title() + " 고치기"
		"tower": return "망루 %d 짓기" % (i + 1)
	return "볼트 만들기"


func _work(delta: float) -> void:
	hero.hammer = ""
	if hero.down:
		return
	if tasks.is_empty():
		# nothing to do and something got in: the hero cannot fight, so back into the garage
		if not _in_garage(hero.position) and not hero.moving():
			for e in foes:
				if e.goal < 0:
					_walk(hero, Vector2(240, 226))
					break
		return
	var t := tasks[0]
	var i := int(t["i"])
	var at := BENCH
	var way := "back"
	if t["kind"] == "tower":
		at = TOWERS[i] + Vector2(-52, 4)
		way = "right"
	elif t["kind"] != "bolts":
		at = slots[i].work_at()
		way = "right"
	if hero.position.distance_to(at) > 2.0:
		if hero.path.is_empty() or hero.path[-1] != at:
			_walk(hero, at)
		return
	hero.hammer = way
	t["left"] = float(t["left"]) - delta
	if t["kind"] == "tower":
		_tower_art[i].modulate.a = 1.0
	if float(t["left"]) > 0.0:
		return
	tasks.pop_front()
	hero.hammer = ""
	hero.face = "front"
	match String(t["kind"]):
		"up":
			var s := slots[i]
			var lost := s.max_hp() - s.hp if s.level > 0 else 0.0
			s.level = mini(3, s.level + 1)
			s.hp = maxf(20.0, MAX_HP[s.level] - lost)
			_dress(s)
			_burst(s.rect().get_center(), Color(0.8, 0.66, 0.44), 8)
		"fix":
			if slots[i].level > 0:
				slots[i].hp = minf(slots[i].max_hp(), slots[i].hp + FIX_HP)
		"tower":
			towers[i] = true
			_tower_art[i].texture = load(ART + "tower.png")
			_rails[i].visible = true
			_say("망루가 섰습니다. 누르면 사람을 올릴 수 있습니다.")
		"bolts":
			stock["bolts"] = int(stock["bolts"]) + BOLTS


# ------------------------------------------------------------------ the crew

func post_to(a: YardActor, where: int) -> void:
	if a.down:
		return
	_leave_post(a)
	a.post = where
	if where >= 100:
		if tower_men[where - 100] != null:
			_leave_post(tower_men[where - 100])
		tower_men[where - 100] = a
		_walk(a, TOWERS[where - 100])
	elif where >= 0:
		_walk(a, slots[where].guard_at())


func _leave_post(a: YardActor) -> void:
	for i in tower_men.size():
		if tower_men[i] == a:
			tower_men[i] = null
	a.post = -1
	a.lift = 0.0


func _crew(delta: float) -> void:
	for a in people:
		if a == hero or a.down:
			continue
		var on_tower := a.post >= 100 and not a.moving() and a.position.distance_to(TOWERS[a.post - 100]) < 3.0
		a.lift = move_toward(a.lift, LIFT if on_tower else 0.0, delta * 90.0)
		if a.post < 100 and _chase(a):
			continue
		if a.moving():
			continue
		if a.post >= 0 and a.post < 100:
			a.face = "right" if a.post == 8 else "front"
		elif on_tower:
			a.face = "front"
		if a.cool > 0.0:
			continue
		if on_tower and a.lift >= LIFT:
			_shoot(a)
		else:
			_strike(a, 17.0, 1.0)


## Whoever is on the ground goes for the nearest one that got in, then back to their place.
func _chase(a: YardActor) -> bool:
	var prey: YardActor = null
	var near := 420.0
	for e in foes:
		var d := e.position.distance_to(a.position)
		if e.goal < 0 and d < near:
			near = d
			prey = e
	if prey:
		if near > 46.0:
			if a.path.is_empty() or a.path[-1].distance_to(prey.position) > 24.0:
				_walk(a, prey.position)
			return true
		a.path.clear()
		return false
	if a.post >= 0 and not a.moving():
		_walk(a, slots[a.post].guard_at())
		return a.moving()
	return false


func _shoot(a: YardActor) -> void:
	var from := a.position + Vector2(0, -a.lift - 50)
	var best: YardActor = null
	var near := 330.0
	for e in foes:
		var d := e.position.distance_to(a.position)
		if d < near and e.position.y < 700.0 and e.position.x < 956.0:
			near = d
			best = e
	if best == null:
		return
	var bolt := int(stock["bolts"]) > 0
	if bolt:
		stock["bolts"] = int(stock["bolts"]) - 1
	a.cool = 1.5
	a.face = "right" if best.position.x > a.position.x + 60 else ("left" if best.position.x < a.position.x - 60 else "front")
	shots.append({"at": from, "to": best.position + Vector2(0, -46), "foe": best, "dmg": 16.0 if bolt else 8.0})


func _strike(a: YardActor, dmg: float, cool: float) -> void:
	for e in foes:
		if absf(e.position.x - a.position.x) < 74.0 and absf(e.position.y - a.position.y) < 74.0:
			a.cool = cool
			a.lunge = 7.0
			if absf(e.position.x - a.position.x) > absf(e.position.y - a.position.y):
				a.face = "right" if e.position.x > a.position.x else "left"
			else:
				a.face = "front" if e.position.y > a.position.y else "back"
			_hurt_foe(e, dmg)
			return


func _hurt_foe(e: YardActor, dmg: float) -> void:
	if not foes.has(e):
		return
	e.hp -= dmg
	_burst(e.position + Vector2(0, -44), Color(0.45, 0.42, 0.36), 4)
	if e.hp <= 0.0:
		kills += 1
		foes.erase(e)
		e.queue_free()


func _hurt_person(a: YardActor, dmg: float) -> void:
	if a.down:
		return
	a.hp -= dmg
	_burst(a.position + Vector2(0, -44 - a.lift), Color(0.62, 0.2, 0.16), 3)
	if a.hp <= 0.0:
		_leave_post(a)
		a.down = true
		if a == hero:
			_drop_tasks()
		_say(a.title + "이(가) 쓰러졌다!", 5.0)


# ------------------------------------------------------------------ the infected

func _spawn(delta: float) -> void:
	if _wave < WAVES.size() and hour >= float(WAVES[_wave]["at"]):
		var w := WAVES[_wave]
		_wave += 1
		for k in int(w["front"]):
			_foe(Vector2(_rng.randf_range(40, 920), 712 + k * 16), false)
		for k in int(w["alley"]):
			_foe(Vector2(984 + k * 34, _rng.randf_range(420, 510)), true)
		_say("골목과 길에서 감염체가 온다!" if int(w["alley"]) > 0 else "길에서 감염체가 온다!")
	for e in foes:
		_foe_turn(e, delta)


func _foe(at: Vector2, by_alley: bool) -> void:
	var e := YardActor.new()
	e.setup("infected", ART + "infected_", at)
	e.hp = 32.0
	e.max_hp = 32.0
	e.speed = _rng.randf_range(24.0, 34.0)
	e.goal = 8 if by_alley else _weak_spot(at.x)
	_sort.add_child(e)
	foes.append(e)
	var s := slots[e.goal]
	if by_alley:
		e.path = [Vector2(922 + _rng.randf_range(0, 14), clampf(at.y, 410, 520))]
	else:
		e.path = [Vector2(s.index * 120.0 + _rng.randf_range(18, 102), 634 + _rng.randf_range(0, 14))]


## They drift toward what is near and looks easy to get through.
func _weak_spot(x: float) -> int:
	var best := 0
	var score := 1e9
	for i in 8:
		var v := absf(x - (i * 120.0 + 60.0)) / 120.0 + slots[i].hp / 110.0 + _rng.randf() * 1.2
		if v < score:
			score = v
			best = i
	return best


func _foe_turn(e: YardActor, _delta: float) -> void:
	if e.goal >= 0:
		if e.moving():
			return
		var s := slots[e.goal]
		e.face = "left" if s.alley() else "back"
		if s.level > 0:
			if e.cool > 0.0:
				return
			e.cool = 1.1
			e.lunge = 6.0
			s.hp -= 5.0
			s.shake = 1.0
			s.hit_at = hour
			_burst(e.position + (Vector2(-26, -50) if s.alley() else Vector2(0, -56)), Color(0.72, 0.56, 0.36), 3)
			for a in people:
				if a.post == s.index and not a.moving() and _rng.randf() < 0.45:
					_hurt_person(a, 2.0)
			if s.level == 3:
				e.hp -= 3.0              # the wire cuts whoever leans on it
				if e.hp <= 0.0:
					e.hp = 0.1
					_hurt_foe.call_deferred(e, 1.0)
			if s.hp <= 0.0:
				s.level = 0
				s.hp = 0.0
				_dress(s)
				_burst(s.rect().get_center(), Color(0.72, 0.56, 0.36), 26)
				_say(s.title() + "이(가) 뚫렸다!", 5.0)
			return
		e.goal = -1
		e.path = [Vector2(830, e.position.y) if s.alley() else Vector2(e.position.x, 560)]
		return
	# inside: whoever is on the ground nearby, otherwise the car
	var prey: YardActor = null
	var near := 260.0
	for a in people:
		var d := a.position.distance_to(e.position)
		if not a.down and a.lift < 20.0 and not _in_garage(a.position) and d < near:
			near = d
			prey = a
	var at := prey.position if prey else Vector2(800 + (e.get_instance_id() % 5) * 22, 300)
	if e.position.distance_to(at) > 40.0:
		if e.path.is_empty() or e.path[-1].distance_to(at) > 30.0:
			_walk(e, at)
		return
	e.path.clear()
	if e.cool > 0.0:
		return
	e.cool = 1.1
	e.lunge = 6.0
	if prey:
		e.face = "right" if prey.position.x > e.position.x else "left"
		_hurt_person(prey, 5.0)
	else:
		e.face = "back"
		car_hp -= 2.0
		_burst(Vector2(e.position.x, 250), Color(0.6, 0.6, 0.62), 3)


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	var step := delta * _speed
	_camera(delta)
	if not ended:
		hour += step / HOUR
		_work(step)
		_crew(step)
		_spawn(step)
		_fly(step)
		if _bot != "":
			_play_bot(step)
		_check_end()
	for s in slots:
		s.shake = move_toward(s.shake, 0.0, step * 5.0)
		var base := Vector2(864, 530) if s.alley() else Vector2(s.index * 120.0, 598)
		s.sprite.position = base + Vector2(sin(hour * 900.0) * 2.0 * s.shake, 0).round()
	_light()
	_refresh_ui(delta)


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
		_lamps[i].energy = float(_lamps[i].get_meta("energy")) * k * wob


func _check_end() -> void:
	var standing := 0
	for a in people:
		if not a.down:
			standing += 1
	if hero.down:
		_finish(false, "기술자가 쓰러졌다.")
	elif car_hp <= 0.0:
		_finish(false, "차가 부서졌다. 떠날 방법이 없다.")
	elif hour >= DAWN:
		_finish(true, "해가 떴다. 감염체가 물러간다.")
	elif standing == 0:
		_finish(false, "모두 쓰러졌다.")


func _finish(won: bool, why: String) -> void:
	ended = true
	var held := 0
	var hurt := 0
	for s in slots:
		if s.level > 0:
			held += 1
	for a in people:
		if a.down:
			hurt += 1
	if _bot != "":
		print("RESULT %s won=%s hour=%.1f held=%d down=%d car=%d kills=%d left=%s towers=%s | %s" % [_bot, won, hour, held, hurt, int(car_hp), kills, stock, towers, why])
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
	v.add_child(_label("하룻밤을 버텼다" if won else "버티지 못했다", 22, Color(0.98, 0.86, 0.55) if won else Color(0.95, 0.45, 0.36)))
	v.add_child(_label(why, 14))
	v.add_child(_label("쓰러뜨린 감염체 %d · 남은 울타리 %d/9칸" % [kills, held], 14))
	v.add_child(_label("쓰러진 사람 %d명 · 차 상태 %d%%" % [hurt, maxi(0, int(car_hp))], 14))
	v.add_child(_button("다시 하기 (R)", func() -> void: get_tree().reload_current_scene()))


# ------------------------------------------------------------------ camera and mouse

func _camera(delta: float) -> void:
	var dir := 0.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dir -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dir += 1.0
	if _bot == "" and get_window().has_focus() and dir == 0.0:
		var m := get_viewport().get_mouse_position()
		if m.y <= 3.0:
			dir = -1.0
		elif m.y >= 537.0:
			dir = 1.0
	_cam_y += dir * 420.0 * delta / _zoom
	var z := move_toward(_cam.zoom.x, _zoom, delta * 6.0)
	_cam.zoom = Vector2(z, z)
	# the world shows between the two bars
	var lo := (270.0 - TOP) / _zoom
	var hi := 700.0 - (270.0 - BOTTOM) / _zoom
	_cam_y = clampf(_cam_y, lo, hi)
	var half := 480.0 / _zoom
	var x := clampf(_cam.position.x, half, 960.0 - half)
	if _zoom > 1.0 and not _dragging:
		if Input.is_physical_key_pressed(KEY_A):
			x -= 420.0 * delta / _zoom
		if Input.is_physical_key_pressed(KEY_D):
			x += 420.0 * delta / _zoom
	_cam.position = Vector2(clampf(x, half, 960.0 - half), lerpf(_cam.position.y, _cam_y, 1.0 - exp(-delta * 12.0)))


func _go_to(y: float) -> void:
	_cam_y = y


func _world_at(p: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * p


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_click(_world_at(mb.position))
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
			if mb.pressed:
				_close_menu()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = 2.0
			_cam.position.x = _world_at(mb.position).x
			_cam_y = _world_at(mb.position).y
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = 1.0
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			_cam_y -= mm.relative.y / _zoom
			_cam.position.x -= mm.relative.x / _zoom
		_hover = _thing_at(_world_at(mm.position))
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_SPACE:
				_go_to(hero.position.y - 20.0)
			KEY_R:
				if ended:
					get_tree().reload_current_scene()
			KEY_ESCAPE:
				_close_menu()
			KEY_1: _set_speed(1.0)
			KEY_2: _set_speed(2.0)
			KEY_3: _set_speed(4.0)
			KEY_P: _set_speed(0.0 if _speed > 0.0 else 1.0)


func _thing_at(p: Vector2) -> Dictionary:
	if Rect2(98, 68, 150, 118).has_point(p):
		return {"kind": "bench", "i": 0, "rect": Rect2(98, 68, 150, 118)}
	for i in TOWERS.size():
		var r := Rect2(TOWERS[i] + Vector2(-44, -118), Vector2(88, 88))
		if r.has_point(p):
			return {"kind": "tower", "i": i, "rect": r}
	for s in slots:
		if s.rect().has_point(p):
			return {"kind": "slot", "i": s.index, "rect": s.rect()}
	if Rect2(728, 118, 226, 152).has_point(p):
		return {"kind": "car", "i": 0, "rect": Rect2(728, 118, 226, 152)}
	return {}


func hover_rect() -> Rect2:
	return _hover.get("rect", Rect2())


func picked_rect() -> Rect2:
	return _picked.get("rect", Rect2())


func _click(p: Vector2) -> void:
	var t := _thing_at(p)
	if t.is_empty() or ended:
		_close_menu()
		return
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
	_stock_row.position = Vector2(10, 540 - BOTTOM + 7)
	_stock_row.add_theme_constant_override("separation", 14)
	_ui.add_child(_stock_row)
	for k: String in NAMES:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 5)
		var ic := ColorRect.new()
		ic.custom_minimum_size = Vector2(26, 26)
		ic.color = {"wood": Color(0.55, 0.39, 0.25), "scrap": Color(0.49, 0.49, 0.51), "rope": Color(0.74, 0.62, 0.43), "bolts": Color(0.80, 0.76, 0.62)}[k]
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		box.add_child(ic)
		var l := _label("", 12)
		l.add_theme_constant_override("line_spacing", -3)
		_stock_labels[k] = l
		box.add_child(l)
		_stock_row.add_child(box)
	_queue = _label("", 13, Color(0.86, 0.80, 0.66))
	_queue.position = Vector2(440, 540 - BOTTOM + 5)
	_queue.size = Vector2(320, 40)
	_ui.add_child(_queue)
	var drop := _button("일 비우기", _drop_tasks, 13)
	drop.position = Vector2(776, 540 - BOTTOM + 10)
	_ui.add_child(drop)
	var skip := _button("밤으로", func() -> void:
		if hour < DUSK:
			hour = DUSK, 13)
	skip.position = Vector2(868, 540 - BOTTOM + 10)
	_ui.add_child(skip)
	_alert = _button("", func() -> void: _go_to(_alert_y), 14)
	_alert.add_theme_color_override("font_color", Color(1.0, 0.55, 0.42))
	_alert.visible = false
	_ui.add_child(_alert)


func _set_speed(s: float) -> void:
	_speed = s
	for a in people + foes:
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
	_clock.text = "%s %02d:%02d" % ["밤" if is_night() else "낮", h, int(fmod(hour, 1.0) * 60.0)]
	_said_t -= delta
	if _said_t <= 0.0:
		_notice.text = "감염체 %d" % foes.size() if is_night() else "해가 지기까지 %d시간 %d분" % [int(DUSK - hour), int(fmod(DUSK - hour, 1.0) * 60.0)]
	for k: String in NAMES:
		var l: Label = _stock_labels[k]
		var text := "%s\n%d" % [NAMES[k], int(stock[k])]
		if l.text != text:
			l.text = text
			l.modulate = Color(1.0, 0.42, 0.34) if int(stock[k]) == 0 else Color.WHITE
	if tasks.is_empty():
		_queue.text = "기술자: 쉬는 중"
	else:
		var t := tasks[0]
		_queue.text = "기술자: %s  %d%%\n다음: %s" % [_task_name(t), int(100.0 * (1.0 - float(t["left"]) / float(t["total"]))),
				_task_name(tasks[1]) + (" 외 %d" % (tasks.size() - 2) if tasks.size() > 2 else "") if tasks.size() > 1 else "없음"]
	_refresh_alert()
	_refresh_menu()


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
				text = s.title() + " 공격받는 중"
				y = at
	for e in foes:
		if e.goal < 0 and (e.position.y < top or e.position.y - 60.0 > low):
			text = "안으로 들어왔다"
			y = e.position.y
	_alert.visible = text != "" and not ended
	if text != "":
		_alert_y = y
		_alert.text = ("▲ " if y < _cam.position.y else "▼ ") + text
		_alert.position = Vector2(480.0 - _alert.size.x / 2.0, TOP + 6 if y < _cam.position.y else 540.0 - BOTTOM - 34)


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
	var key := "%s %d %s %s %s %d %s" % [_picked["kind"], i, stock, towers, tasks.size(), _planned(i) if _picked["kind"] == "slot" else 0,
			slots[i].hp >= slots[i].max_hp() if _picked["kind"] == "slot" else false]
	for a in people:
		key += "%d%s" % [a.post, a.down]
	if key != _menu_key:
		_menu_key = key
		_draw_menu(String(_picked["kind"]), i)
	if _menu:
		var r: Rect2 = _picked["rect"]
		var at := (Vector2(r.get_center().x, r.position.y) - _cam.position) * _cam.zoom + Vector2(480, 270)
		at -= Vector2(_menu.size.x / 2.0, _menu.size.y + 6.0)
		_menu.position = at.clamp(Vector2(4, TOP + 4), Vector2(956, 540 - BOTTOM - 4) - _menu.size).round()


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
			var state: String = ["무너져 있음", "판자", "철판", "철조망"][s.level]
			v.add_child(_label("%s · %s%s" % [s.title(), state, "  %d/%d" % [int(s.hp), int(s.max_hp())] if s.level > 0 else ""], 14, Color(0.98, 0.88, 0.62)))
			var n := _planned(i)
			if n < 3:
				_order_button(v, String(STEPS[n]["name"]), STEPS[n]["cost"], "up", i)
			if s.level > 0 and s.hp < s.max_hp():
				_order_button(v, "고치기", FIX_COST, "fix", i)
			_post_buttons(v, i, "여기 지키기")
		"tower":
			v.add_child(_label("망루 %d%s" % [i + 1, "" if towers[i] else " 자리"], 14, Color(0.98, 0.88, 0.62)))
			if towers[i]:
				v.add_child(_label("위에서 볼트를 쏜다. 감염체가 닿지 못한다.", 12))
				_post_buttons(v, 100 + i, "올라가기")
			elif _has_task("tower", i):
				v.add_child(_label("짓기로 했다", 13))
			else:
				_order_button(v, "망루 짓기", TOWER_COST, "tower", i)
		"bench":
			v.add_child(_label("작업대", 14, Color(0.98, 0.88, 0.62)))
			_order_button(v, "볼트 %d개" % BOLTS, BOLT_COST, "bolts", 0)
		"car":
			v.add_child(_label("고장 난 차 · %d%%" % maxi(0, int(car_hp)), 14, Color(0.98, 0.88, 0.62)))
			v.add_child(_label("고쳐서 이 도시를 떠날 차. 오늘 밤은 지키기만 하면 된다.", 12))
	_menu.reset_size()


func _order_button(v: VBoxContainer, text: String, cost: Dictionary, kind: String, i: int) -> void:
	var parts := PackedStringArray()
	for k: String in cost:
		parts.append("%s %d" % [NAMES[k], int(cost[k])])
	var b := _button("%s (%s)" % [text, ", ".join(parts)], func() -> void: order(kind, i))
	b.disabled = not can_pay(cost) or tasks.size() >= 6
	v.add_child(b)


func _post_buttons(v: VBoxContainer, where: int, text: String) -> void:
	for a in people:
		if a == hero or a.down:
			continue
		if a.post == where:
			v.add_child(_button(a.title + ": 자리 비우기", func() -> void:
				_leave_post(a)
				_walk(a, Vector2(360 if a.who == "harin" else 300, 440))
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
	if _bot == "smart" and hour < DUSK:
		if not towers[1] and not _has_task("tower", 1):
			order("tower", 1)
			return
		if not towers[2] and not _has_task("tower", 2) and _count_built() >= 5:
			order("tower", 2)
			return
	if tasks.size() < 2:
		var worst := -1
		for s in slots:
			if s.level > 0 and s.hp < s.max_hp() * 0.6 and not _has_task("fix", s.index) and (worst < 0 or s.hp < slots[worst].hp):
				worst = s.index
		if worst >= 0 and order("fix", worst):
			return
		for want in [1, 2, 3]:
			for i: int in [3, 8, 4, 2, 5, 6, 1, 7, 0]:
				if _planned(i) < want and (not is_night() or slots[i].level == 0) and order("up", i):
					return
		if _bot == "smart" and int(stock["bolts"]) < 14:
			order("bolts", 0)
	if _bot != "fence":
		for k in 2:
			var a := people[1 + k]
			if a.down:
				continue
			if towers[1 + k]:
				if a.post != 101 + k:
					post_to(a, 101 + k)
			elif a.post < 0:
				post_to(a, 3 if k == 0 else 8)


func _count_built() -> int:
	var n := 0
	for s in slots:
		if _planned(s.index) > 0:
			n += 1
	return n
