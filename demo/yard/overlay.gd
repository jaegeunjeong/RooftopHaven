class_name YardOverlay
extends Node2D
## Marks over the world that must stay readable at night: the infected's health, bolts, chips, highlights.

var yard: Yard


var _ghost := ""
var _ghost_at := Vector2.ZERO
var _ghost_ok := false
var _pic: Texture2D                      # kept, or it is gone before it is drawn


func _process(_delta: float) -> void:
	queue_redraw()


func _bar(at: Vector2, w: float, k: float, col: Color) -> void:
	draw_rect(Rect2(at.x - w / 2.0 - 1, at.y - 1, w + 2, 6), Color(0.06, 0.06, 0.07, 0.9))
	draw_rect(Rect2(at.x - w / 2.0, at.y, roundf(w * clampf(k, 0.0, 1.0)), 4), col)


func _word(at: Vector2, s: String, col: Color) -> void:
	var font := ThemeDB.fallback_font
	var wide := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string_outline(font, at - Vector2(wide / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 5, Color(0.05, 0.04, 0.04))
	draw_string(font, at - Vector2(wide / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)


func _draw() -> void:
	if yard == null:
		return
	if yard.placing != "":                   # the ghost under the mouse
		var at := yard.ghost_at(yard.placing, yard.mouse)
		var tower := yard.placing == "tower"
		_pic = load("res://art/yard/defense/tower_back.png") if tower else YardFacility.picture(yard.placing, YardFacility.READY, 1)
		if at != _ghost_at or yard.placing != _ghost:
			_ghost_at = at
			_ghost = yard.placing
			_ghost_ok = yard.can_put(_ghost, at)
		draw_texture(_pic, at + (Vector2(-48, -138) if tower else Vector2(0, 4 - _pic.get_height())), Color(0.7, 1.0, 0.7, 0.75) if _ghost_ok else Color(1.0, 0.4, 0.35, 0.7))
	var prey := yard.target_mark()
	if prey.size.x > 0.0:                    # who the hero is after
		var m := prey.get_center() + Vector2(0, 40)
		draw_set_transform(m, 0.0, Vector2(1.0, 0.45))
		draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 24, Color(1.0, 0.36, 0.25, 0.95), 2.5)
		draw_set_transform(Vector2.ZERO)
	for o in yard.ordered():                 # who the companions were sent after
		draw_set_transform(o.get_center() + Vector2(0, 40), 0.0, Vector2(1.0, 0.45))
		draw_arc(Vector2.ZERO, 28.0, 0.0, TAU, 24, Color(0.35, 0.85, 0.8, 0.95), 2.5)
		draw_set_transform(Vector2.ZERO)
	for l: Array in yard.left_over():
		_word(l[0] + Vector2(0, -34), l[1], Color(1.0, 0.86, 0.5))
	if yard.hint() != "":
		_word(yard.hero.position + Vector2(0, -90), yard.hint(), Color(1.0, 0.94, 0.75))
	var go := yard.goal_mark()
	if go.x >= 0.0:                          # where the hero is headed
		var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		draw_set_transform(go, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 9.0 + k * 3.0, 0.0, TAU, 20, Color(1.0, 0.9, 0.6, 0.85), 2.0)
		draw_set_transform(Vector2.ZERO)
	for e in yard.foes:
		if e.hp < e.max_hp:
			_bar(e.position + Vector2(0, -90), 24.0, e.hp / e.max_hp, Color(0.8, 0.3, 0.24))
	for b in yard.shots:
		var tail := (b["to"] - b["at"] as Vector2).normalized() * 9.0
		if b["stone"]:
			draw_rect(Rect2((b["at"] as Vector2).round() - Vector2(2, 2), Vector2(4, 4)), Color(0.7, 0.68, 0.64))
		else:
			draw_line(b["at"] - tail, b["at"], Color(0.95, 0.88, 0.66), 2.0)
	for b in yard.throws:
		var u := float(b["t"])
		var at: Vector2 = (b["from"] as Vector2).lerp(b["to"], u) - Vector2(0, sin(u * PI) * 60.0)
		draw_rect(Rect2(at.round() - Vector2(3, 3), Vector2(6, 6)), Color(1.0, 0.7, 0.25))
	var font := ThemeDB.fallback_font
	for b in yard.bubbles:
		var size := 17 if b["loud"] else 14
		var wide := font.get_string_size(b["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at: Vector2 = (b["at"] as Vector2 - Vector2(wide / 2.0, 0)).round()
		var fade := minf(1.0, float(b["left"]) * 2.0)
		draw_string_outline(font, at, b["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.05, 0.04, 0.04, fade))
		draw_string(font, at, b["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1.0, 0.45, 0.32, fade) if b["loud"] else Color(1.0, 0.9, 0.7, fade))
	if yard.aiming:
		var m := yard.mouse
		var ok := m.y >= 604.0
		draw_rect(Rect2(m + Vector2(-60, -22), Vector2(120, 44)), Color(1.0, 0.6, 0.2, 0.9) if ok else Color(0.7, 0.3, 0.3, 0.7), false, 2.0)
	for c in yard.chips:
		draw_rect(Rect2((c["at"] as Vector2).round(), Vector2(3, 3)), c["col"])
	var hot := yard.hover_rect()
	if hot.size.x > 0.0:
		draw_rect(hot, Color(1.0, 0.86, 0.45, 0.9), false, 2.0)
	if yard.picked_rect().size.x > 0.0:
		draw_rect(yard.picked_rect(), Color(1.0, 1.0, 1.0, 0.95), false, 2.0)
