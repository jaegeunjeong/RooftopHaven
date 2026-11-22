extends Node2D
## A survivor walking a loop of waypoints (feet positions) with short pauses.
## Sprite sheet: rows = looks, columns = down, up, side0, side1 (16x24 each).

const CELL := Vector2i(16, 24)
const STEP_TIME := 0.16

var row: int = 0
var path: Array[Vector2] = []
var pauses: Array[float] = []
var speed: float = 26.0

var _sprite: Sprite2D
var _target: int = 1
var _wait: float = 0.0
var _anim: float = 0.0
var _col: int = 0
var _flip: bool = false


func setup(sheet: Texture2D, look_row: int, points: Array[Vector2], waits: Array[float], start_wait: float) -> void:
	row = look_row
	path = points
	pauses = waits
	position = path[0]
	_wait = start_wait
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
	for i in 3:
		var w := 7.0 - float(i) * 1.5
		draw_rect(Rect2(-w, -1.0 + float(i) * 0.0, w * 2.0, 3.0 - float(i)), Color(0, 0, 0, 0.18))


func _process(delta: float) -> void:
	if path.size() < 2:
		return
	if _wait > 0.0:
		_wait -= delta
		_set_frame(2 if _col >= 2 else _col, _flip, 0)
		return
	var goal: Vector2 = path[_target]
	var to := goal - position
	var dist := to.length()
	var move := speed * delta
	if dist <= move:
		position = goal
		_wait = pauses[_target] if _target < pauses.size() else 0.0
		_target = (_target + 1) % path.size()
	else:
		position += to / dist * move
	_anim += delta
	var phase := int(_anim / STEP_TIME) % 2
	if absf(to.x) > absf(to.y):
		_set_frame(2 + phase, to.x < 0.0, 0)
	else:
		_set_frame(0 if to.y > 0.0 else 1, false, -phase)


func _set_frame(col: int, flip: bool, bob: int = 0) -> void:
	_col = col
	_flip = flip
	_sprite.region_rect = Rect2(col * CELL.x, row * CELL.y, CELL.x, CELL.y)
	_sprite.flip_h = flip
	_sprite.offset = Vector2(-8, -22 + bob)
