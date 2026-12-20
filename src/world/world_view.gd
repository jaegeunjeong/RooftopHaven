class_name WorldView
extends Node2D
## The base drawn as a place (12/20, "visual grey-box"): the top floor where the crew lives and
## the hero crafts, and the roof (rain, comms tower, vegetable beds). Same rules as before;
## this only shows them: people walk to the bench, the stove, their beds, the door; what is
## built appears in its spot (a plain box with its name until PixelLab art exists).
## Background art: art/background/home (tools/mockup/scene_home_export.py --game).
## People: the PixelLab trial sheets in assets/ai_trial/m1 (not in git); plain figures if missing.

const BG := "res://art/background/home/"
const PEOPLE := "res://assets/ai_trial/m1/"
const AREA := Vector2(480, 270)
const LOOKS := {"crafter": "hero_x15", "nurse": "seoyeon_x15", "runner": "harin_x15"}
const OTHER_LOOKS := ["minjun_x15", "visitor1_x15", "visitor2_x15"]
const DAY_INSIDE := Color(0.78, 0.74, 0.68)
const DAY_ROOF := Color(0.95, 0.90, 0.80)
const DUSK := Color(0.94, 0.74, 0.54)
const NIGHT := Color(0.30, 0.34, 0.48)
const NIGHT_INSIDE := Color(0.22, 0.24, 0.32)

## Where each facility goes: area, rect (x, y, w, h) of its box, colour, and the spot to work at.
const SLOTS := {
	"stove": ["inside", Rect2(56, 58, 42, 40), Color(0.30, 0.30, 0.31), Vector2(77, 108)],
	"workbench_2": ["inside", Rect2(232, 62, 64, 30), Color(0.50, 0.38, 0.26), Vector2(264, 102)],
	"storage_shelf": ["inside", Rect2(38, 96, 22, 112), Color(0.42, 0.31, 0.22), Vector2(70, 150)],
	"bed": ["inside", Rect2(314, 100, 56, 30), Color(0.52, 0.44, 0.36), Vector2(342, 140)],
	"infirmary_bed": ["inside", Rect2(314, 214, 60, 30), Color(0.62, 0.62, 0.60), Vector2(344, 254)],
	"work_lamp": ["inside", Rect2(180, 46, 8, 14), Color(0.40, 0.40, 0.42), Vector2(170, 104)],
	"rat_trap": ["inside", Rect2(440, 238, 20, 12), Color(0.40, 0.34, 0.28), Vector2(440, 236)],
	"barricade": ["inside", Rect2(398, 20, 42, 40), Color(0.45, 0.33, 0.22), Vector2(404, 82)],
	"reinforced_door": ["inside", Rect2(400, 10, 38, 50), Color(0.40, 0.42, 0.44), Vector2(404, 82)],
	"nail_board": ["inside", Rect2(398, 66, 42, 10), Color(0.42, 0.32, 0.22), Vector2(392, 90)],
	"can_alarm": ["inside", Rect2(392, 4, 54, 6), Color(0.62, 0.62, 0.60), Vector2(392, 90)],
	"smoker": ["roof", Rect2(72, 132, 28, 34), Color(0.34, 0.30, 0.28), Vector2(86, 176)],
	"campfire": ["roof", Rect2(60, 186, 30, 16), Color(0.40, 0.32, 0.26), Vector2(75, 182)],
	"rain_collector_2": ["roof", Rect2(140, 70, 18, 22), Color(0.30, 0.40, 0.50), Vector2(150, 102)],
	"watch_post": ["roof", Rect2(318, 186, 26, 18), Color(0.44, 0.34, 0.24), Vector2(330, 186)],
	"watchtower": ["roof", Rect2(312, 20, 30, 60), Color(0.42, 0.34, 0.26), Vector2(328, 96)],
	"barbed_wire": ["roof", Rect2(344, 24, 8, 180), Color(0.36, 0.34, 0.32), Vector2(330, 120)],
	"comms_tower": ["roof", Rect2(290, 76, 20, 74), Color(0.48, 0.44, 0.40), Vector2(263, 190)],
	"garden": ["roof", Rect2(112, 116, 56, 30), Color(0.42, 0.31, 0.21), Vector2(140, 156)],
}
const GARDEN_AT := [Vector2(112, 116), Vector2(176, 116), Vector2(112, 160), Vector2(176, 160)]
const BED_AT := [Vector2(314, 100), Vector2(314, 140), Vector2(314, 180)]
## Spots people go to (world px, feet)
const SPOTS := {
	"bench": Vector2(146, 106), "door": Vector2(419, 66), "out": Vector2(419, 52), "stairs": Vector2(43, 68),
	"hut": Vector2(47, 74), "collector": Vector2(112, 98), "radio": Vector2(263, 190),
	"mattress": [Vector2(424, 122), Vector2(424, 194)],
	"floor_sleep": [Vector2(300, 236), Vector2(250, 244), Vector2(200, 238), Vector2(150, 230), Vector2(360, 244)],
	"rest": [Vector2(204, 182), Vector2(290, 180), Vector2(250, 214), Vector2(330, 150), Vector2(180, 140), Vector2(370, 220)],
	"guard_inside": [Vector2(392, 92), Vector2(372, 98), Vector2(352, 92), Vector2(412, 100)],
}

var area_shown: String = "inside"
var panel_width: float = 0.0          # the right-hand UI panel covers this much of the screen
var data: Dictionary = {}
var _areas: Dictionary = {}           # name -> {"world", "glow", "sort", "boxes"}
var _people: Dictionary = {}          # sid -> PersonView
var _cam: Camera2D
var _zoom_to: float = 2.0
var _pan := Vector2.ZERO
var _follow: bool = true
var _modulate: CanvasModulate
var _lights: Array[Dictionary] = []
var _font: Font
var _rain: CPUParticles2D
var _door_open: Sprite2D
var _t: float = 0.0


func _ready() -> void:
	_font = load("res://demo/mood/art/Galmuri7.ttf")
	data = JSON.parse_string(FileAccess.get_file_as_string(BG + "scene.json"))
	_cam = Camera2D.new()
	_cam.zoom = Vector2(_zoom_to, _zoom_to)
	_cam.position = AREA / 2.0
	add_child(_cam)
	_modulate = CanvasModulate.new()
	add_child(_modulate)
	var glow_layer := CanvasLayer.new()
	glow_layer.layer = 1
	glow_layer.follow_viewport_enabled = true
	add_child(glow_layer)
	for name: String in ["inside", "roof"]:
		var world := Node2D.new()
		add_child(world)
		var base := Sprite2D.new()
		base.texture = load(BG + name + ".png")
		base.centered = false
		world.add_child(base)
		var boxes := FacilityBoxes.new()
		boxes.view = self
		boxes.area = name
		world.add_child(boxes)
		var sort := Node2D.new()
		sort.y_sort_enabled = true
		world.add_child(sort)
		var glow := Node2D.new()
		glow_layer.add_child(glow)
		var em := Sprite2D.new()
		em.texture = load(BG + name + "_emissive.png")
		em.centered = false
		glow.add_child(em)
		_areas[name] = {"world": world, "glow": glow, "sort": sort, "boxes": boxes}
	var collector := Sprite2D.new()
	if ResourceLoader.exists(PEOPLE + "rain_collector.png"):
		collector.texture = load(PEOPLE + "rain_collector.png")
		collector.centered = false
		collector.offset = Vector2(-floorf(collector.texture.get_width() / 2.0), -collector.texture.get_height())
		collector.position = _v(data["roof"]["collector_feet"])
		(_areas["roof"]["sort"] as Node2D).add_child(collector)
	_door_open = Sprite2D.new()
	_door_open.texture = load(BG + "door_open.png")
	_door_open.centered = false
	_door_open.position = _v(data["inside"]["door_open_at"])
	_door_open.visible = false
	(_areas["inside"]["world"] as Node2D).add_child(_door_open)
	_build_lights()
	_rain = CPUParticles2D.new()
	_rain.amount = 260
	_rain.lifetime = 0.5
	_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain.emission_rect_extents = Vector2(260, 4)
	_rain.position = Vector2(250, -8)
	_rain.direction = Vector2(-0.2, 1.0)
	_rain.spread = 2.0
	_rain.initial_velocity_min = 560.0
	_rain.initial_velocity_max = 660.0
	_rain.color = Color(0.62, 0.70, 0.80, 0.45)
	_rain.emitting = false
	(_areas["roof"]["glow"] as Node2D).add_child(_rain)
	show_area("inside")


func show_area(name: String) -> void:
	area_shown = name
	for a: String in _areas:
		(_areas[a]["world"] as Node2D).visible = a == name
		(_areas[a]["glow"] as Node2D).visible = a == name


func people_on(name: String) -> int:
	var n := 0
	for p: PersonView in _people.values():
		if p.area == name and p.visible:
			n += 1
	return n


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	_t += delta
	_sync_people()
	_update_light(delta)
	_update_camera(delta)
	(_areas["inside"]["boxes"] as Node2D).queue_redraw()
	(_areas["roof"]["boxes"] as Node2D).queue_redraw()


func _sync_people() -> void:
	var seen: Dictionary = {}
	var rest_i := 0
	var guard_i := 0
	var sleep_i := 0
	var door_busy := false
	for s: Survivor in GameState.survivors:
		seen[s.id] = true
		if s.life == Survivor.Life.DEAD or s.life == Survivor.Life.LEFT:
			if _people.has(s.id):
				(_people[s.id] as PersonView).visible = false
			continue
		var p: PersonView = _people.get(s.id)
		if p == null:
			p = _make_person(s)
		var want := _where(s, rest_i, guard_i, sleep_i)
		if want["pose"] == "rest":
			rest_i += 1
		elif want["pose"] == "guard":
			guard_i += 1
		elif want["pose"] == "sleep":
			sleep_i += 1
		if want["pose"] == "away" or want.get("leaving", false):
			door_busy = door_busy or p.visible
		_move(p, String(want["area"]), want["at"], String(want["pose"]), String(want.get("face", "south")))
	for sid: int in _people.keys():
		if not seen.has(sid):
			(_people[sid] as Node).queue_free()
			_people.erase(sid)
	_door_open.visible = door_busy


## Decide where a survivor should be and how they stand, from what the rules say they do.
func _where(s: Survivor, rest_i: int, guard_i: int, sleep_i: int) -> Dictionary:
	if s.life == Survivor.Life.COLLAPSED:
		return {"area": "inside", "at": _pick(SPOTS["mattress"], s.id), "pose": "down"}
	if not s.at_base or s.activity == Survivor.Activity.EXPEDITION:
		return {"area": "inside", "at": SPOTS["out"], "pose": "away", "leaving": true}
	var t: Dictionary = GameState.task_of(s)
	if not t.is_empty():
		match String(t["kind"]):
			"signal":
				return {"area": "roof", "at": SPOTS["radio"], "pose": "work", "face": "north"}
			"build":
				var slot: Array = SLOTS.get(String(t["id"]), [])
				if slot.is_empty():
					return {"area": "inside", "at": SPOTS["bench"], "pose": "work", "face": "north"}
				return {"area": slot[0], "at": slot[3], "pose": "work", "face": "north"}
			"treat":
				var who := GameState._survivor(int(t.get("sid", 0)))
				var at: Vector2 = _pick(SPOTS["mattress"], who.id if who else 0)
				return {"area": "inside", "at": at + Vector2(-26, 4), "pose": "work", "face": "east"}
			_:
				var station := "workbench"
				if t["kind"] == "craft":
					station = String(GameData.recipes[t["id"]].get("station", "workbench"))
				if station == "stove" and int(GameState.built.get("stove", 0)) > 0:
					return {"area": "inside", "at": SLOTS["stove"][3], "pose": "work", "face": "north"}
				if station == "workbench_2" and int(GameState.built.get("workbench_2", 0)) > 0:
					return {"area": "inside", "at": SLOTS["workbench_2"][3], "pose": "work", "face": "north"}
				if station == "smoker" and int(GameState.built.get("smoker", 0)) > 0:
					return {"area": "roof", "at": SLOTS["smoker"][3], "pose": "work", "face": "north"}
				return {"area": "inside", "at": SPOTS["bench"], "pose": "work", "face": "north"}
	if s.activity == Survivor.Activity.SLEEP:
		var beds := int(GameState.built.get("bed", 0))
		if sleep_i < beds:
			return {"area": "inside", "at": BED_AT[min(sleep_i, BED_AT.size() - 1)] + Vector2(28, 18), "pose": "sleep"}
		var k := sleep_i - beds
		var mats: Array = SPOTS["mattress"]
		if k < mats.size():
			return {"area": "inside", "at": mats[k], "pose": "sleep"}
		return {"area": "inside", "at": _pick(SPOTS["floor_sleep"], k), "pose": "sleep"}
	if s.guard and GameState._on_watch(GameClock.hour):
		return {"area": "inside", "at": _pick(SPOTS["guard_inside"], guard_i), "pose": "guard", "face": "north"}
	# free time: sit at the table, stand about; drift to another spot every couple of hours
	var spots: Array = SPOTS["rest"]
	var i := (rest_i + s.id + GameClock.hour / 2) % spots.size()
	return {"area": "inside", "at": spots[i], "pose": "rest", "face": "south" if i % 2 == 0 else "east"}


## Walk there; changing area goes by the stairs (inside) and the hut door (roof).
func _move(p: PersonView, area: String, at: Vector2, pose: String, face: String) -> void:
	if pose == "away":
		if p.area != "inside":
			_go_area(p, "inside")
			return
		p.target = at
		p.pose = "rest"
		if p.arrived():
			p.visible = false
		return
	if not p.visible:   # back from outside: in through the door
		p.visible = true
		p.area = "inside"
		_reparent(p, "inside")
		p.place(SPOTS["out"])
	if p.area != area:
		_go_area(p, area)
		return
	p.target = at
	p.pose = pose if p.arrived() else "rest"
	p.face = face


func _go_area(p: PersonView, area: String) -> void:
	var exit_at: Vector2 = SPOTS["stairs"] if p.area == "inside" else SPOTS["hut"]
	p.target = exit_at
	p.pose = "rest"
	if p.arrived():
		p.area = area
		_reparent(p, area)
		p.place(SPOTS["hut"] if area == "roof" else SPOTS["stairs"])


func _reparent(p: PersonView, area: String) -> void:
	var sort: Node2D = _areas[area]["sort"]
	if p.get_parent() != sort:
		p.get_parent().remove_child(p)
		sort.add_child(p)


func _make_person(s: Survivor) -> PersonView:
	var look: String = LOOKS.get(s.job, OTHER_LOOKS[s.id % OTHER_LOOKS.size()])
	var sheet: Texture2D = null
	if ResourceLoader.exists(PEOPLE + look + ".png"):
		sheet = load(PEOPLE + look + ".png")
	var p := PersonView.new()
	p.setup(s.id, sheet, tr(s.name_key) if not s.name_key.is_empty() else "", _font,
			Color(0.8, 0.6, 0.3) if s.is_hero else Color(0.5, 0.6, 0.7))
	(_areas["inside"]["sort"] as Node2D).add_child(p)
	p.area = "inside"
	if s.is_hero:
		p.place(SPOTS["bench"])
	else:
		p.place(SPOTS["out"])   # newcomers walk in through the door
	_people[s.id] = p
	return p


# ------------------------------------------------------------------ light

func _build_lights() -> void:
	var tex := _light_texture()
	for area: String in ["inside", "roof"]:
		for l: Dictionary in data[area]["lights"]:
			var p := PointLight2D.new()
			p.texture = tex
			var pos: Array = l["pos"]
			p.position = Vector2(float(pos[0]), float(pos[1]))
			p.texture_scale = float(l["radius"]) * 2.0 / 128.0
			var c: Array = l["color"]
			p.color = Color(float(c[0]), float(c[1]), float(c[2]))
			(_areas[area]["world"] as Node2D).add_child(p)
			_lights.append({"light": p, "name": String(l["name"]), "energy": float(l["energy"]),
					"flicker": float(l["flicker"]), "blink": bool(l.get("blink", false)), "area": area, "seed": randf() * 100.0})


## Day and night from the game clock; the stove only glows once it is built.
func _update_light(_delta: float) -> void:
	var h := GameClock.hour + GameClock.minute / 60.0
	var night := 0.0
	if h >= 20.0 or h < 5.0:
		night = 1.0
	elif h >= 17.0:
		night = (h - 17.0) / 3.0
	elif h < 7.0:
		night = 1.0 - (h - 5.0) / 2.0
	var day_col := DAY_INSIDE if area_shown == "inside" else DAY_ROOF
	var night_col := NIGHT_INSIDE if area_shown == "inside" else NIGHT
	var dusk_k := clampf(1.0 - absf(night - 0.5) * 2.0, 0.0, 1.0) if h >= 12.0 else 0.0
	_modulate.color = day_col.lerp(night_col, night).lerp(DUSK * day_col, dusk_k * 0.5)
	for d: Dictionary in _lights:
		var light: PointLight2D = d["light"]
		var s := float(d["seed"])
		var wob := sin(_t * 11.0 + s) * 0.5 + sin(_t * 23.0 + s * 2.0) * 0.3 + sin(_t * 4.1 + s) * 0.2
		var on := 0.4 + 0.6 * night
		match String(d["name"]):
			"stove":
				on = 1.0 if int(GameState.built.get("stove", 0)) > 0 else 0.0
			"shaft":
				on = 1.0 - night
			"tower_lamp":
				on = (1.0 if fmod(_t, 1.2) < 0.5 else 0.15) if int(GameState.built.get("comms_tower", 0)) > 0 else 0.0
			"radio":
				on = 1.0 if int(GameState.built.get("comms_tower", 0)) > 0 else 0.0
		light.energy = float(d["energy"]) * on * (1.0 + float(d["flicker"]) * wob)
	_rain.emitting = area_shown == "roof" and GameState.weather_today() == "rain"


# ------------------------------------------------------------------ camera

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_to = minf(4.0, _zoom_to + 1.0)
			_follow = true
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_to = maxf(2.0, _zoom_to - 1.0)
			if _zoom_to <= 2.0:
				_pan = Vector2.ZERO
				_follow = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			_pan -= mm.relative / _cam.zoom.x
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_SPACE:
			_pan = Vector2.ZERO
			_follow = true


func _update_camera(delta: float) -> void:
	var z := move_toward(_cam.zoom.x, _zoom_to, delta * 4.0)
	_cam.zoom = Vector2(z, z)
	# the part of the screen left of the panel shows the world
	var view := Vector2(960.0 - panel_width, 540.0) / z
	_cam.offset = Vector2(panel_width / 2.0 / z, 0.0)
	var target := AREA / 2.0
	if _follow:
		var h := GameState.hero()
		if h and _people.has(h.id):
			var p: PersonView = _people[h.id]
			if p.area == area_shown and p.visible:
				target = p.position + Vector2(0, -20)
	target += _pan
	var lo := view / 2.0
	var hi := AREA - view / 2.0
	target.x = AREA.x / 2.0 if lo.x > hi.x else clampf(target.x, lo.x, hi.x)
	target.y = AREA.y / 2.0 if lo.y > hi.y else clampf(target.y, lo.y, hi.y)
	_cam.position = _cam.position.lerp(target, 1.0 - exp(-delta * 4.0))


# ------------------------------------------------------------------ helpers

func _pick(list: Array, i: int) -> Vector2:
	return list[posmod(i, list.size())]


func _v(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func _light_texture() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.8, 0.8, 0.8, 1), Color(0.25, 0.25, 0.25, 1), Color(0, 0, 0, 1)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	return tex


func font() -> Font:
	return _font
