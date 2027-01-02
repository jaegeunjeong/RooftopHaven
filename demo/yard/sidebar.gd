class_name YardSidebar
extends Control
## Everyone at a glance, down the left side: face, what they are doing, and four gauges.
## Tab folds it to faces and thin gauges. Click a card to go to that person.

const WIDE := 148.0
const THIN := 46.0
const GAUGES: Array[Array] = [["체력", Color(0.50, 0.72, 0.38)], ["배부름", Color(0.86, 0.60, 0.28)], ["수분", Color(0.36, 0.62, 0.80)], ["기운", Color(0.82, 0.76, 0.42)]]
const LOW := Color(0.93, 0.32, 0.24)
const WARN := Color(1.0, 0.68, 0.38)
const INK := Color(0.93, 0.90, 0.84)
const SOFT := Color(0.68, 0.65, 0.58)

var yard: Yard
var folded := false
var _t := 0.0
var _hot := -1
var _was: Array[float] = []             # health a moment ago, to flash when someone is hit
var _flash: Array[float] = []
var _faces: Array[Texture2D] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = Vector2(0, Yard.TOP)
	mouse_exited.connect(func() -> void: _hot = -1)
	_fit()


func wide() -> float:
	return THIN if folded else WIDE


func fold() -> void:
	folded = not folded
	_fit()


func _fit() -> void:
	size = Vector2(wide(), 540.0 - Yard.TOP - Yard.BOTTOM)


func _tall() -> float:
	return 66.0 if folded else (100.0 if yard.people.size() < 5 else 82.0)


func _card(i: int) -> Rect2:
	return Rect2(3, 4 + i * (_tall() + 4.0), wide() - 7.0, _tall())


func _process(delta: float) -> void:
	_t += delta
	while _faces.size() < yard.people.size():      # someone joined
		var a := yard.people[_faces.size()]
		_faces.append(a.portrait())
		_was.append(a.hp)
		_flash.append(1.0 if _faces.size() > 2 else 0.0)
	for i in yard.people.size():
		var hp := yard.people[i].hp
		if hp < _was[i] - 0.5:
			_flash[i] = 0.5
		_was[i] = hp
		_flash[i] = maxf(0.0, _flash[i] - delta)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hot = -1
		for i in yard.people.size():
			if _card(i).has_point((event as InputEventMouseMotion).position):
				_hot = i
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		for i in yard.people.size():
			if _card(i).has_point((event as InputEventMouseButton).position):
				yard.pick_person(i)
	accept_event()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.068, 0.072, 0.94))
	draw_rect(Rect2(size.x - 1, 0, 1, size.y), Color(0.45, 0.36, 0.24))
	for i in _faces.size():
		_draw_card(i, yard.people[i])


func _draw_card(i: int, a: YardActor) -> void:
	var r := _card(i)
	var back := Color(0.125, 0.12, 0.12)
	if _flash[i] > 0.0:
		back = back.lerp(Color(0.55, 0.12, 0.10), _flash[i] * 1.6)
	elif a.down:
		back = Color(0.20, 0.10, 0.095)
	draw_rect(r, back)
	draw_rect(r, Color(1.0, 0.86, 0.45) if i == _hot else Color(0.33, 0.28, 0.21), false, 1.0)
	var pale := Color(0.5, 0.5, 0.52) if a.away or a.down else Color.WHITE
	draw_texture_rect_region(yard.people[i].portrait(), Rect2(r.position + Vector2(0 if folded else 3, 2), Vector2(38, 34)), Rect2(29, 6, 38, 34), pale)
	var gauges := [a.hp / a.max_hp, a.food, a.water, 1.0 - a.tired]
	var bad := yard.trouble(a)
	var job: String = Yard.ROLES[a.who]["job"] if Yard.ROLES.has(a.who) else ""
	if folded:
		if not bad.is_empty():
			draw_circle(r.position + Vector2(r.size.x - 6, 7), 3.0, WARN)
		for g in 4:
			_gauge(Rect2(r.position + Vector2(3, 39 + g * 6), Vector2(r.size.x - 6, 4)), gauges[g], GAUGES[g][1])
		return
	var font := ThemeDB.fallback_font
	var room := r.size.x - 47.0
	var tight := yard.people.size() > 4
	draw_string(font, r.position + Vector2(44, 12 if tight else 15), a.title, HORIZONTAL_ALIGNMENT_LEFT, room, 13, Color(0.98, 0.88, 0.62))
	if bad.is_empty() and job != "":
		var from := 44.0 + font.get_string_size(a.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 5.0
		draw_string(font, r.position + Vector2(from, 12 if tight else 15), job, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, SOFT)
	if not bad.is_empty():                       # why they cannot be sent out, next to the name
		var w := font.get_string_size(bad[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var at := Vector2(r.end.x - w - 7, r.position.y + (2 if tight else 5))
		draw_rect(Rect2(at - Vector2(3, 0), Vector2(w + 6, 12)), Color(WARN, 0.22))
		draw_string(font, at + Vector2(0, 10), bad[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, WARN)
	var lines := yard.doing_lines(a)
	for k in lines.size():
		draw_string(font, r.position + Vector2(44, (24 if tight else 28) + k * (11 if tight else 12)), _cut(font, lines[k], room), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, LOW if a.down else (INK if k == 0 else SOFT))
	for g in 4:
		var y := r.position.y + (41 + g * 10 if tight else 45 + g * 13)
		draw_string(font, Vector2(r.position.x + 5, y + 8), GAUGES[g][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, LOW if float(gauges[g]) < 0.25 else SOFT)
		_gauge(Rect2(r.position.x + 40, y + 1, r.size.x - 46, 6), gauges[g], GAUGES[g][1])


func _gauge(r: Rect2, k: float, col: Color) -> void:
	draw_rect(r.grow(1.0), Color(0.04, 0.04, 0.045))
	if k < 0.25:                                 # running out: red and blinking
		col = LOW if fmod(_t, 0.9) < 0.55 else LOW.darkened(0.45)
	draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * clampf(k, 0.0, 1.0)), r.size.y)), col)


func _cut(font: Font, s: String, room: float) -> String:
	if font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x <= room:
		return s
	while s.length() > 1 and font.get_string_size(s + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > room:
		s = s.left(-1)
	return s + "…"
