extends Node2D
## A survivor in the mood demo. Two modes:
## - route: walk a loop of waypoints (feet positions) with pauses
## - steps: play a list of steps once ({"go": Vector2}, {"wait": s, "col": c, "flip": b},
##   {"work": s}, {"fade": s}, {"cue": name}, {"appear": s} fade in (starts hidden),
##   {"until": name} wait for release(name))
## Sprite sheet: rows = looks; columns = down, up, side0, side1, work0, work1 (16x24 each).
## Or, with use_big_sheet() (M1 PixelLab hero): 44x44 cells, rows walk south / north / east
## (8 frames each), row 3 = idle south, idle north, idle east, work0, work1; feet at y=37.
## use_big_sheet(1.5): the same layout in 66x66 cells (12/20 people about 42 tall), feet at y=56.

signal cue(name: String)
signal hammer

const CELL := Vector2i(16, 24)
const STEP_TIME := 0.16
const WORK_TIME := 0.22

var row: int = 0
var path: Array[Vector2] = []
var pauses: Array[float] = []
var steps: Array[Dictionary] = []
var speed: float = 26.0

var _sprite: Sprite2D
var _target: int = 1
var _wait: float = 0.0
var _anim: float = 0.0
var _col: int = 0
var _flip: bool = false
var _step: int = -1
var _step_left: float = 0.0
var _last_work_col: int = 4
var _big: bool = false
var _scale: float = 1.0
var _moving: bool = false
var _released: Dictionary = {}


func release(name: String) -> void:
	_released[name] = true


func use_big_sheet(scale: float = 1.0) -> void:
	_big = true
	_scale = scale
	queue_redraw()


func setup(sheet: Texture2D, look_row: int, points: Array[Vector2], waits: Array[float], start_wait: float) -> void:
	row = look_row
	path = points
	pauses = waits
	position = path[0]
	_wait = start_wait
	_make_sprite(sheet)


func setup_steps(sheet: Texture2D, look_row: int, start: Vector2, list: Array[Dictionary]) -> void:
	row = look_row
	steps = list
	position = start
	_make_sprite(sheet)
	for s: Dictionary in list:
		if s.has("appear"):
			modulate.a = 0.0
	_next_step()


func _make_sprite(sheet: Texture2D) -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = sheet
	_sprite.centered = false
	_sprite.region_enabled = true
	_sprite.offset = Vector2(-8, -22)
	add_child(_sprite)
	var occ := LightOccluder2D.new()
	var poly := OccluderPolygon2D.new()
	poly.polygon = PackedVector2Array([Vector2(-4, -2), Vector2(4, -2), Vector2(4, 1), Vector2(-4, 1)])
	occ.occluder = poly
	add_child(occ)
	_set_frame(0, false)


func _draw() -> void:
	# soft feet shadow, drawn before the sprite (children draw after the parent)
	if _big:
		var k := _scale
		draw_rect(Rect2(-9 * k, -2 * k, 18 * k, 4 * k), Color(0, 0, 0, 0.18))
		draw_rect(Rect2(-6 * k, -1 * k, 12 * k, 3 * k), Color(0, 0, 0, 0.16))
		return
	draw_rect(Rect2(-6, -1, 12, 3), Color(0, 0, 0, 0.2))
	draw_rect(Rect2(-4, -1, 8, 2), Color(0, 0, 0, 0.15))


func _process(delta: float) -> void:
	_anim += delta
	if not steps.is_empty():
		_run_steps(delta)
	elif path.size() >= 2:
		_run_route(delta)


func _run_route(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		_set_frame(2 if _col >= 2 else _col, _flip)
		return
	var goal: Vector2 = path[_target]
	if _walk_to(goal, delta):
		_wait = pauses[_target] if _target < pauses.size() else 0.0
		_target = (_target + 1) % path.size()


## Move toward goal, animating. Returns true on arrival.
func _walk_to(goal: Vector2, delta: float) -> bool:
	var to := goal - position
	var dist := to.length()
	var move := speed * delta
	_moving = true
	if dist <= move:
		position = goal
		_moving = false
		return true
	position += to / dist * move
	var phase := int(_anim / STEP_TIME) % 2
	if absf(to.x) > absf(to.y):
		_set_frame(2 + phase, to.x < 0.0, 0)
	else:
		_set_frame(0 if to.y > 0.0 else 1, false, -phase)
	return false


func _run_steps(delta: float) -> void:
	if _step >= steps.size():
		return
	var s: Dictionary = steps[_step]
	if s.has("go"):
		if _walk_to(s["go"], delta):
			_set_frame(2 if _col >= 2 and _col <= 3 else _col, _flip)
			_next_step()
	elif s.has("wait"):
		_step_left -= delta
		if _step_left <= 0.0:
			_next_step()
	elif s.has("work"):
		_step_left -= delta
		var c := 4 + int(_anim / WORK_TIME) % 2
		if c == 5 and _last_work_col == 4:
			hammer.emit()
		_last_work_col = c
		_set_frame(c, false)
		if _step_left <= 0.0:
			_set_frame(1, false)
			_next_step()
	elif s.has("fade"):
		_step_left -= delta
		modulate.a = clampf(_step_left / float(s["fade"]), 0.0, 1.0)
		if _step_left <= 0.0:
			visible = false
			_next_step()
	elif s.has("appear"):
		_step_left -= delta
		modulate.a = clampf(1.0 - _step_left / float(s["appear"]), 0.0, 1.0)
		if _step_left <= 0.0:
			_next_step()
	elif s.has("until"):
		if _released.has(String(s["until"])):
			_next_step()


func _next_step() -> void:
	_step += 1
	while _step < steps.size():
		var s: Dictionary = steps[_step]
		if s.has("cue"):
			cue.emit(String(s["cue"]))
			_step += 1
			continue
		if s.has("wait"):
			_step_left = float(s["wait"])
			if s.has("col"):
				_set_frame(int(s["col"]), bool(s.get("flip", false)))
		elif s.has("work"):
			_step_left = float(s["work"])
		elif s.has("fade"):
			_step_left = float(s["fade"])
		elif s.has("appear"):
			_step_left = float(s["appear"])
			_set_frame(int(s.get("col", 0)), false)
		return


func _set_frame(col: int, flip: bool, bob: int = 0) -> void:
	_col = col
	_flip = flip
	if _big:
		var f := int(_anim / 0.1) % 8
		var cell := Vector2i(0, 3)
		match col:
			0:
				cell = Vector2i(f, 0) if _moving else Vector2i(0, 3)
			1:
				cell = Vector2i(f, 1) if _moving else Vector2i(1, 3)
			2, 3:
				cell = Vector2i(f, 2) if _moving else Vector2i(2, 3)
			4, 5:
				cell = Vector2i(col - 1, 3)
		var c := roundf(44.0 * _scale)
		_sprite.region_rect = Rect2(cell.x * c, cell.y * c, c, c)
		_sprite.flip_h = flip
		_sprite.offset = Vector2(-roundf(22.0 * _scale), -roundf(37.0 * _scale))
		return
	_sprite.region_rect = Rect2(col * CELL.x, row * CELL.y, CELL.x, CELL.y)
	_sprite.flip_h = flip
	_sprite.offset = Vector2(-8, -22 + bob)
