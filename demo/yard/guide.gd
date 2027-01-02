class_name YardGuide
extends Node
## The hero thinks aloud (2027-01-01): no tutorial windows. One line over the head when something new
## matters, a small note of the next thing to do, and a mark over it. H turns it off for good.

const FILE := "user://yard_trial.cfg"

var yard: Yard
var on := true
var line := ""                           # what the hero is saying, for the overlay
var left := 0.0
var _wait := 1.2                         # a breath before the next line
var _step := ""                          # the thing to do now
var _said := {}
var _did := {}
var _pill: PanelContainer
var _what: Label

## The first things worth doing, in order: what the hero says, the note, and the key.
const STEPS: Array[Dictionary] = [
	{"id": "bench", "say": "우선 안에 있는 시설부터 고쳐 보자.\n작업대가 있어야 뭐든 만들지.", "do": "부서진 작업대 고치기 · 가까이 가서 E"},
	{"id": "send", "say": "나 혼자 다 할 수는 없어.\n%s에게 재료를 구해 달라고 하자.", "do": "동료를 원정 보내기 · M"},
	{"id": "heap", "say": "마당의 잡동사니를 정리하면\n쓸 만한 자원을 더 얻을 수 있을 거야.", "do": "마당의 더미 뜯기 · 가까이 가서 E"},
	{"id": "weapon", "say": "망치로는 못 싸워.\n작업대에서 무기를 하나 만들어 두자.", "do": "작업대에서 무기 만들기 · 작업대 누르기"},
	{"id": "bed", "say": "밤에 누울 곳이 없네.\n침대부터 하나 놓자.", "do": "침대 놓기 · 짓기 B"},
	{"id": "fence", "say": "울타리가 너무 낡았어.\n해 지기 전에 한 칸이라도 덧대자.", "do": "울타리 한 칸 보강하기 · 울타리 누르기"},
	{"id": "stove", "say": "찬 통조림은 이제 질렸어.\n화로를 고치면 배가 더 든든할 거야.", "do": "화로 고치기 · 가까이 가서 E"},
	{"id": "cans", "say": "놈들이 언제 올지 모르니 불안해.\n깡통을 매달아 두면 미리 알 수 있을 거야.", "do": "작업대에서 깡통 경보 만들기"},
	{"id": "rain", "say": "물이 금방 떨어지겠어.\n빗물통을 놓아 두자.", "do": "빗물통 놓기 · 짓기 B"},
	{"id": "garden", "say": "먹을 것도 직접 길러야 해.\n마당에 텃밭을 만들자.", "do": "텃밭 놓기 · 짓기 B"},
]
## Said once, the first time each comes up.
const MOMENTS := {
	"dusk": "해가 진다. 오늘은 울타리를 지킬까,\n침대에서 쉴까? (경비 G, 눕기 Z)",
	"raid": "놈들이 온다! 무기를 들자.\n동료도 모두 불러야 해. (X, 총공격 C)",
	"broken": "울타리가 뚫렸어!\n안으로 들어온 놈부터 막아야 해.",
	"mend": "울타리에 금이 갔네.\n아침에 꼭 고쳐 두자.",
	"hurt": "다친 사람이 있네. 누르면\n상처를 감싸거나 눕힐 수 있어.",
	"food": "먹을 게 얼마 안 남았어.\n편의점에 사람을 보내야겠다.",
	"water": "물이 떨어져 가.\n빗물통을 더 놓거나 구해 와야 해.",
	"wheel": "바퀴를 구했어!\n트럭에 달아 보자.",
	"battery": "배터리다!\n이제 트럭에 불이 들어오겠어.",
	"plan": "설계도를 얻었어.\n작업대에서 새로운 걸 만들 수 있겠는데?",
	"fire": "화염병은 몰려 있을 때 던지자.\n감염체를 누르면 돼. (F)",
	"comms": "통신탑을 세우면 밖의 소식을\n들을 수 있을 텐데. (짓기 B)",
	"ready": "다 됐어. 시동만 걸면 떠날 수 있어.\n울타리부터 단단히 해 두자.",
}


func setup(p_yard: Yard, ui: Node) -> void:
	yard = p_yard
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		on = cfg.get_value("guide", "on", true)
	_pill = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.065, 0.06, 0.88)
	box.border_color = Color(0.55, 0.42, 0.24)
	box.border_width_left = 3
	box.content_margin_left = 9
	box.content_margin_right = 9
	box.content_margin_top = 3
	box.content_margin_bottom = 4
	_pill.add_theme_stylebox_override("panel", box)
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill.visible = false
	ui.add_child(_pill)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill.add_child(v)
	_what = yard._label("", 13, Color(0.98, 0.88, 0.62))
	v.add_child(_what)
	v.add_child(yard._label("H 안내 끄기", 10, Color(0.60, 0.57, 0.52)))


func toggle() -> void:
	on = not on
	line = ""
	left = 0.0
	_step = ""
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value("guide", "on", on)
	cfg.save(FILE)
	yard._say("안내를 켰다. 다시 끄려면 H." if on else "안내를 껐다. 다시 켜려면 H.", 4.0)


## Something the yard cannot be asked about later.
func did(what: String) -> void:
	_did[what] = true


func tick(delta: float) -> void:
	if not on or yard._bot != "" or yard.ended or yard.screens.open:
		_pill.visible = false
		return
	left = maxf(0.0, left - delta)
	if left <= 0.0:
		line = ""
		_wait -= delta
	var now := _next()
	if now != _step:
		_step = now
		_wait = maxf(_wait, 0.8)
	_pill.visible = _step != ""
	if _step != "":
		var words := "할 일: " + String(_data(_step)["do"])
		if _what.text != words:
			_what.text = words
			_pill.reset_size()
			_pill.position = Vector2(960.0 - _pill.size.x - 8.0, Yard.TOP + 8.0)
	if left > 0.0 or _wait > 0.0 or yard.hero.down or yard.hero.asleep:
		return
	for id in _moments():                    # what is happening now comes before what to do
		if not _said.has(id):
			_speak(id, MOMENTS[id])
			return
	if _step != "" and not _said.has(_step):
		var say := String(_data(_step)["say"])
		_speak(_step, say % yard.people[1].title if say.contains("%s") else say)


func _speak(id: String, words: String) -> void:
	_said[id] = true
	line = words
	left = 6.0
	_wait = 2.5


func _data(id: String) -> Dictionary:
	for s in STEPS:
		if s["id"] == id:
			return s
	return {}


## The first thing not done yet that can be done right now.
func _next() -> String:
	if not yard.foes.is_empty() or yard.leaving or (yard.is_night() and yard.day > 1) or yard.day > 4:
		return ""
	for s in STEPS:
		if not _done(s["id"]) and _can(s["id"]):
			return s["id"]
	return ""


func _done(id: String) -> bool:
	match id:
		"send": return not yard.trips.is_empty() or not yard.visits.is_empty()
		"heap": return _did.has("heap")
		"weapon": return yard.gear != ""
		"cans": return yard.cans
		"fence":
			for s in yard.slots:
				if s.level > 0:
					return true
			return false
		"bench", "stove": return yard.fac(id) != null
	return yard.fac(id) != null or _did.has(id)


func _can(id: String) -> bool:
	match id:
		"send":
			return yard.hour < Yard.LAST_LEAVE and yard.people.size() > 1 and yard.cannot_go(yard.people[1]) == ""
		"heap":
			return _heap() >= 0
		"weapon":
			return yard.fac("bench") != null and int(yard.stock["scrap"]) >= 2
		"cans":
			return yard.fac("bench") != null and int(yard.stock["scrap"]) >= 1 and int(yard.stock["rope"]) >= 1
		"fence":
			return int(yard.stock["wood"]) >= 4
		"bench", "stove":
			return yard.can_pay(YardFacility.KINDS[id]["mend"])
	return yard.can_pay(YardFacility.KINDS[id]["cost"]) or yard.count(id) > 0


func _heap() -> int:
	var best := -1
	for i in yard.heaps.size():
		if yard.heaps[i] != null and (best < 0 or yard.heaps[i].position.distance_to(yard.hero.position) < yard.heaps[best].position.distance_to(yard.hero.position)):
			best = i
	return best


func _moments() -> Array[String]:
	var out: Array[String] = []
	if not yard.foes.is_empty():
		out.append("raid")
		for s in yard.slots:
			if s.level < 0:
				out.append("broken")
				break
		if int(yard.stock["fire"]) > 0 and yard.foes.size() >= 3:
			out.append("fire")
		return out
	if yard.is_night():
		if yard.hour < 21.5:
			out.append("dusk")
		return out
	if yard.car_stage >= Yard.CAR.size():
		out.append("ready")
	if yard.car_stage == 0 and int(yard.stock["tire"]) > 1:
		out.append("wheel")
	if yard.car_stage <= 1 and int(yard.stock["battery"]) > 0:
		out.append("battery")
	if not yard.plans.is_empty():
		out.append("plan")
	if yard.day > 1:
		for s in yard.slots:
			if s.level >= 0 and s.stage() > 0:
				out.append("mend")
				break
	if yard.people.any(func(a: YardActor) -> bool: return not a.trip and not a.down and a.hp < a.max_hp * 0.6):
		out.append("hurt")
	if int(yard.stock["food"]) <= 3:
		out.append("food")
	if int(yard.stock["water"]) <= 3:
		out.append("water")
	if yard.day >= 3 and yard.count("comms") == 0 and yard.can_pay(YardFacility.KINDS["comms"]["cost"]):
		out.append("comms")
	return out


## Where the mark hangs, or nowhere (x < 0) when the thing to do is a key.
func spot() -> Vector2:
	if not on or _step == "" or not _pill.visible:
		return Vector2(-1, -1)
	var i := -1
	match _step:
		"bench", "stove", "weapon", "cans":
			for k in yard.facs.size():
				if yard.facs[k].kind == ("stove" if _step == "stove" else "bench"):
					i = k
		"heap":
			var h := _heap()
			return yard.heap_rect(h).get_center() + Vector2(0, -34) if h >= 0 else Vector2(-1, -1)
		"fence":
			return yard.slots[2].rect().get_center() + Vector2(0, -44)
	if i < 0:
		return Vector2(-1, -1)
	var r := yard.facs[i].rect()
	return Vector2(r.get_center().x, r.position.y - 4.0)


## The button to light up, if the thing to do is behind one.
func button() -> Button:
	if not on or not _pill.visible:
		return null
	return yard._trip_button if _step == "send" else (yard._build_button if _step in ["bed", "rain", "garden"] else null)
