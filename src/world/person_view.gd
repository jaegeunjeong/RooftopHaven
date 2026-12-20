class_name PersonView
extends Node2D
## One survivor drawn in the world (12/20 visual grey-box). The world view tells it where to be
## and what pose to hold; it walks there in a straight line and plays the PixelLab sheet.
## Sheet layout (1.5x temporary sheets, 66px cells): rows walk south / north / east (8 frames),
## row 3 = idle south, idle north, idle east, work0, work1. Feet at y=56.

const CELL := 66
const FOOT := Vector2(33, 56)
const SPEED := 46.0          # world px per real second

var sid: int = 0
var area: String = "inside"
var target := Vector2.ZERO
var pose: String = "rest"    # rest, work, sleep, guard, down, away
var face: String = "south"   # south, north, east, west
var _sprite: Sprite2D
var _anim: float = 0.0
var _moving: bool = false
var _dir := Vector2.DOWN
var _label: String = ""
var _font: Font
var _fallback: Color = Color(0.7, 0.6, 0.4)


func setup(p_sid: int, sheet: Texture2D, label: String, font: Font, tint: Color) -> void:
	sid = p_sid
	_label = label
	_font = font
	_fallback = tint
	if sheet:
		_sprite = Sprite2D.new()
		_sprite.texture = sheet
		_sprite.centered = false
		_sprite.region_enabled = true
		_sprite.offset = -FOOT
		add_child(_sprite)
	_set_cell(Vector2i(0, 3), false)


func place(at: Vector2) -> void:
	position = at
	target = at


func arrived() -> bool:
	return position.distance_to(target) < 0.6


func _process(delta: float) -> void:
	_anim += delta
	var to := target - position
	_moving = to.length() > 0.6
	if _moving:
		var step := minf(to.length(), SPEED * delta)
		_dir = to.normalized()
		position += _dir * step
	_update_frame()
	queue_redraw()


func _update_frame() -> void:
	var f := int(_anim / 0.1) % 8
	if _moving:
		if absf(_dir.x) > absf(_dir.y):
			_set_cell(Vector2i(f, 2), _dir.x < 0.0)
		else:
			_set_cell(Vector2i(f, 0 if _dir.y > 0.0 else 1), false)
		rotation = 0.0
		modulate = Color.WHITE
		return
	match pose:
		"work":
			_set_cell(Vector2i(3 + int(_anim / 0.18) % 2, 3), false)
		"sleep":
			_set_cell(Vector2i(0, 3), false)
		"down":
			_set_cell(Vector2i(0, 3), false)
		_:
			match face:
				"north": _set_cell(Vector2i(1, 3), false)
				"east": _set_cell(Vector2i(2, 3), false)
				"west": _set_cell(Vector2i(2, 3), true)
				_: _set_cell(Vector2i(0, 3), false)
	rotation = -PI / 2.0 if pose == "sleep" or pose == "down" else 0.0
	modulate = Color(1.0, 0.55, 0.5) if pose == "down" else Color.WHITE


func _set_cell(c: Vector2i, flip: bool) -> void:
	if _sprite == null:
		return
	_sprite.region_rect = Rect2(c.x * CELL, c.y * CELL, CELL, CELL)
	_sprite.flip_h = flip


func _draw() -> void:
	if pose != "sleep" and pose != "down":
		draw_rect(Rect2(-13, -3, 26, 6), Color(0, 0, 0, 0.18))
		draw_rect(Rect2(-9, -2, 18, 4), Color(0, 0, 0, 0.14))
	if _sprite == null:   # no PixelLab sheet on this machine: a plain figure
		draw_rect(Rect2(-7, -40, 14, 40), _fallback)
		draw_rect(Rect2(-5, -48, 10, 9), Color(0.85, 0.7, 0.55))
	if pose == "sleep" and int(_anim * 1.5) % 2 == 0:
		draw_string(_font, Vector2(14, -22), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.9, 0.9, 1.0, 0.8))
	if _label != "" and pose != "sleep":
		draw_string(_font, Vector2(-30, -58 if _sprite else -52), _label, HORIZONTAL_ALIGNMENT_CENTER, 60, 8, Color(1.0, 0.95, 0.85, 0.85))
