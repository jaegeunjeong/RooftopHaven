class_name YardActor
extends Node2D
## One person (or infected) in the yard trial. Walks a list of points; the yard decides the rest.
## Sheets: 96px cells, feet at y=88, one file per action.

const ACTIONS: Array[String] = ["walk_front", "walk_back", "walk_right", "idle_front", "idle_back", "idle_right"]

var who := ""
var title := ""
var hp := 60.0
var max_hp := 60.0
var speed := 92.0
var path: Array[Vector2] = []
var face := "front"          # what to look at when standing: front, back, right, left
var hammer := ""             # "", "back" or "right" while working
var lift := 0.0              # how high above the ground (on a tower)
var down := false
var cool := 0.0
var post := -1               # crew: slot guarded, or 100 + tower index
var goal := -1               # infected: the slot it goes for
var lunge := 0.0
var _sheets: Dictionary = {}
var _sprite := Sprite2D.new()
var _anim := randf() * 2.0
var _dir := Vector2.DOWN


func setup(p_who: String, base: String, at: Vector2) -> void:
	who = p_who
	position = at
	for a in ACTIONS:
		_sheets[a] = load(base + a + ".png")
	if who == "hero":
		_sheets["hammer_back"] = load(base + "hammer_back.png")
		_sheets["hammer_right"] = load(base + "hammer_right.png")
	_sprite.centered = false
	_sprite.region_enabled = true
	add_child(_sprite)
	_show()


func moving() -> bool:
	return not path.is_empty()


func _process(delta: float) -> void:
	_anim += delta
	cool = maxf(0.0, cool - delta)
	lunge = move_toward(lunge, 0.0, delta * 24.0)
	if down:
		path.clear()
	var left := speed * delta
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


func _show() -> void:
	var a := "idle_" + ("right" if face == "left" else face)
	var f := int(_anim / 0.8) % 2
	var flip := face == "left"
	if moving():
		f = int(_anim * speed / 9.4) % 8
		if absf(_dir.x) > absf(_dir.y):
			a = "walk_right"
			flip = _dir.x < 0.0
		else:
			a = "walk_front" if _dir.y > 0.0 else "walk_back"
	elif hammer != "":
		a = "hammer_" + hammer
		flip = false
		f = int(_anim / 0.075) % 12 if hammer == "back" else [0, 1, 1, 2, 2, 3, 4, 4, 5, 5][int(_anim / 0.09) % 10]
	_sprite.texture = _sheets[a]
	_sprite.region_rect = Rect2(f * 96, 0, 96, 96)
	_sprite.flip_h = flip
	_sprite.offset = Vector2(-48, -88)
	var push := Vector2.ZERO
	match face:
		"back": push = Vector2(0, -lunge)
		"front": push = Vector2(0, lunge)
		"right": push = Vector2(lunge, 0)
		"left": push = Vector2(-lunge, 0)
	_sprite.position = Vector2(0, -lift) + push
	_sprite.rotation = -PI / 2.0 if down else 0.0
	_sprite.modulate = Color(0.75, 0.6, 0.6) if down else Color.WHITE


func _draw() -> void:
	if lift < 4.0:
		draw_rect(Rect2(-24, -4, 48, 9), Color(0, 0, 0, 0.18))
		draw_rect(Rect2(-17, -2, 34, 5), Color(0, 0, 0, 0.16))


func body_rect() -> Rect2:
	return Rect2(position + Vector2(-20, -82 - lift), Vector2(40, 84))
