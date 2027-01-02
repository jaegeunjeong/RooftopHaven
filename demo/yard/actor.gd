class_name YardActor
extends Node2D
## One person (or infected) in the yard trial. Walks a list of points; the yard decides the rest.
## Sheets: 96px cells, feet at y=88, one file per action, as many frames as the file is wide.
## Weapons are separate pictures laid on the hands (hands.json: grip and angle for every frame).

const WEAPON := "res://art/yard/weapon/weapon_"
const LOOPS := {"hammer_back": 0.11, "hammer_right": 0.11, "fix_right": 0.11, "work_back": 0.16, "car_right": 0.16}
const SPARKS := {"hammer_back": "sparks_back", "hammer_right": "sparks_right"}

var who := ""
var title := ""
var hp := 60.0
var max_hp := 60.0
var speed := 92.0
var path: Array[Vector2] = []
var face := "front"          # what to look at when standing: front, back, right, left
var hammer := ""             # the action to loop while working ("" = not working)
var running := false
var lift := 0.0              # how high above the ground (on a tower)
var down := false
var cool := 0.0
var guard := false           # crew: only people on guard fight
var weapon := ""
var tired := 0.0             # 0 rested, 1 worn out
var food := randf_range(0.7, 0.95)
var water := randf_range(0.7, 0.95)
var trip := false            # on an expedition, from the moment they set out
var away := false            # out of sight
var care := ""               # off duty: "eat", "drink" or "rest"
var care_t := 0.0
var armor := false           # wears the padded suit: put it on with wear()
var _base := ""
var rally := false           # not a guard, but awake when the infected came: fights until it is over
var prey: Node2D             # the infected this one was told to take
var charge := false          # called out by the hero: goes any distance
var roused := -99.0          # the hour the hero woke them
var chore := ""              # daytime: the action to loop where they stand ("" = just looking)
var chore_t := 0.0
var helping: Node2D          # whom this one is looking after, or lending a hand
var chore_face := "front"
var fighting := false        # off duty but cornered
var prize := {}              # infected: what it is out to smash
var bed: Node2D              # the bed they sleep in, or are on the way to
var asleep := false          # lying in bed
var heal_at := 0.0           # hurt in bed until this hour
var slow := 1.0              # infected: dazzled by a searchlight
var healing := false         # told to lie down until they are well
var bound := 0               # the day their wounds were last dressed
var old_post := -1           # where to go back on guard after a trip
var post := -1               # crew: the piece they were given, or 100 + tower index
var at_slot := -1            # crew: the piece they are covering right now
var nailed := false          # infected: already stepped on the nails
var goal := -1               # infected: the slot it goes for
var _sheets: Dictionary = {}
var _hands: Dictionary = {}
var _sprite := Sprite2D.new()
var _held: Sprite2D
var _fist: Sprite2D           # the fingers, drawn again over the grip
var _spark := Sprite2D.new()
var _anim := randf() * 2.0
var _sideways := false
var _dir := Vector2.DOWN
var _act := ""               # a one-off action being played
var _act_t := 0.0
var _act_len := 0.5
var breed := ""               # which kind of infected
var freeze_last := false      # stay on the last frame (a body on the ground)


func setup(p_who: String, base: String, at: Vector2) -> void:
	who = p_who
	position = at
	_base = base
	for a: String in ["walk_front", "walk_back", "walk_right", "idle_front", "idle_back", "idle_right", "hammer_back", "hammer_right",
			"sparks_back", "sparks_right", "fix_right", "work_back", "car_right", "run_front", "run_back", "run_right",
			"swing_front", "swing_right", "thrust_front", "shoot_front", "throw_front", "hurt_front", "down", "sleep",
			"pound_back", "pull_back", "attack_right", "hurt_back", "hurt_right", "fall"]:
		if ResourceLoader.exists(base + a + ".png"):
			_sheets[a] = load(base + a + ".png")
	if FileAccess.file_exists(base + "hands.json"):
		_hands = JSON.parse_string(FileAccess.get_file_as_string(base + "hands.json"))
	_sprite.centered = false
	_sprite.region_enabled = true
	_sprite.offset = Vector2(-48, -88)
	add_child(_sprite)
	_spark.centered = false
	_spark.region_enabled = true
	_spark.offset = _sprite.offset
	var glow := CanvasItemMaterial.new()
	glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_spark.material = glow
	add_child(_spark)
	_show()


## The padded suit goes on, and shows in every move.
func wear() -> void:
	armor = true
	for a: String in _sheets:
		if ResourceLoader.exists(_base + "padded/" + a + ".png"):
			_sheets[a] = load(_base + "padded/" + a + ".png")
	_show()


func portrait() -> Texture2D:
	return _sheets["idle_front"]


func arm(p_weapon: String) -> YardActor:
	weapon = p_weapon
	if _held == null:
		_held = Sprite2D.new()
		add_child(_held)
		_fist = Sprite2D.new()
		_fist.centered = false
		_fist.region_enabled = true
		add_child(_fist)
	return self


func moving() -> bool:
	return not path.is_empty()


## Play an action once over what they are doing (a swing, a shot, a flinch).
func play(action: String, secs: float) -> void:
	if _sheets.has(action) and not down:
		_act = action
		_act_t = 0.0
		_act_len = secs


func _process(delta: float) -> void:
	_anim += delta
	cool = maxf(0.0, cool - delta)
	if _act != "":
		_act_t += delta
		if _act_t >= _act_len and not freeze_last:
			_act = ""
	if down:
		path.clear()
	var left := speed * slow * delta
	while left > 0.0 and not path.is_empty():
		var to := path[0] - position
		if to.length() <= left:
			left -= to.length()
			position = path.pop_front()
		else:
			_dir = to.normalized()
			position += _dir * left
			left = 0.0
	_show()
	queue_redraw()


func _frames(a: String) -> int:
	return int((_sheets[a] as Texture2D).get_width() / 96.0)


func _show() -> void:
	var a := "idle_" + ("right" if face == "left" else face)
	var f := int(_anim / 0.8) % 2
	var flip := face == "left"
	if asleep and not moving():
		a = "sleep"
		f = int(_anim / 1.6) % _frames(a)
		flip = false
	elif down:
		a = "down" if _sheets.has("down") else "idle_front"
		f = 0
	elif moving():
		var lean := 0.72 if _sideways else 1.38      # near the diagonal, stay as they are: no flicker
		_sideways = absf(_dir.x) > absf(_dir.y) * lean
		if _sideways:
			a = "walk_right"
			flip = _dir.x < 0.0
		else:
			a = "walk_front" if _dir.y > 0.0 else "walk_back"
		var stride := 110.0 if breed == "c" else 75.0      # pixels covered by one full stride
		if running and _sheets.has(a.replace("walk", "run")):
			a = a.replace("walk", "run")
			stride = 104.0
		f = int(_anim * speed / stride * _frames(a)) % _frames(a)
	elif _act != "":
		a = _act
		f = mini(_frames(a) - 1, int(_act_t / _act_len * _frames(a)))
	elif hammer != "":
		a = hammer
		flip = false
		f = int(_anim / float(LOOPS[a])) % _frames(a)
	elif not _sheets.has(a):
		a = a.replace("idle", "walk")        # the infected have no idle: they sway on the spot
		f = int(_frames(a) * 0.3) + int(_anim / 0.6) % 2
	_spark.visible = a == hammer and SPARKS.has(a) and _sheets.has(SPARKS[a])
	if _spark.visible:
		_spark.texture = _sheets[SPARKS[a]]
		_spark.region_rect = Rect2(f * 96, 0, 96, 96)
	_sprite.texture = _sheets[a]
	_sprite.region_rect = Rect2(f * 96, 0, 96, 96)
	_sprite.flip_h = flip
	_sprite.position = Vector2(0, -lift)
	var fallen := down and not _sheets.has("down")
	_sprite.rotation = -PI / 2.0 if fallen else 0.0
	_sprite.modulate = Color(0.8, 0.65, 0.62) if down else Color.WHITE
	_hold(a, f, flip)


## How a thing hangs in the hand of someone who is not striking: head down in front and behind,
## pointing forward from the side and rising with the arm. A spear stands upright, or level.
func _carry(a: String, x: float) -> float:
	var side := a.ends_with("right")
	if weapon == "crossbow":
		return 0.0
	if weapon == "spear":
		return 90.0 + (48.0 - x) * 0.4 if side else 0.0
	if side:
		return 118.0 - (x - 48.0) * 1.3
	return 188.0 if a.ends_with("front") else 172.0


func _hold(a: String, f: int, flip: bool) -> void:
	if _held == null:
		return
	_held.visible = (guard or trip or fighting) and not (asleep and not moving()) and not down and a != hammer and _hands.has(a) and not (a.ends_with("back") and not a.begins_with("walk") and not a.begins_with("idle") and not a.begins_with("run")) and a != "throw_front"
	_fist.visible = false
	if not _held.visible:
		return
	var hand: Dictionary = _hands[a][f]["right"]
	var at := Vector2(float(hand["x"]) - 48.0, float(hand["y"]) - 88.0)
	var turn := deg_to_rad(float(hand["angle"]))
	var art := weapon
	var easy := a.begins_with("walk") or a.begins_with("idle") or a.begins_with("run") or a.begins_with("hurt")
	if easy:
		turn = deg_to_rad(_carry(a, float(hand["x"])))
	if a == "thrust_front" or a == "shoot_front":      # held in both hands, pointing at the road
		art = weapon + "_front"
		turn = 0.0
	elif weapon == "crossbow" and a.ends_with("right"):
		art = "crossbow_right"
		turn = 0.0
	_held.texture = load(WEAPON + art + ".png")
	_held.position = Vector2(-at.x if flip else at.x, at.y - lift)
	_held.rotation = -turn if flip else turn
	_held.flip_h = flip
	move_child(_held, 0 if a.ends_with("back") else _spark.get_index())      # seen from behind, the body hides it
	if easy and not a.ends_with("back"):
		var at_px := Vector2(float(hand["x"]) - 4.0, float(hand["y"]) - 4.0)
		_fist.visible = true
		_fist.texture = _sheets[a]
		_fist.region_rect = Rect2(f * 96 + at_px.x, at_px.y, 9, 9)
		_fist.flip_h = flip
		_fist.position = Vector2(39.0 - at_px.x if flip else at_px.x - 48.0, at_px.y - 88.0 - lift)


func _draw() -> void:
	if lift < 4.0 and not (asleep and not moving()):
		draw_rect(Rect2(-24, -4, 48, 9), Color(0, 0, 0, 0.18))
		draw_rect(Rect2(-17, -2, 34, 5), Color(0, 0, 0, 0.16))


func body_rect() -> Rect2:
	return Rect2(position + Vector2(-20, -82 - lift), Vector2(40, 84))
