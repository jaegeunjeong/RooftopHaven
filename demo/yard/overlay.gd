class_name YardOverlay
extends Node2D
## Marks over the world that must stay readable at night: health bars, bolts, chips, highlights.

var yard: Yard


func _process(_delta: float) -> void:
	queue_redraw()


func _bar(at: Vector2, w: float, k: float, col: Color) -> void:
	draw_rect(Rect2(at.x - w / 2.0 - 1, at.y - 1, w + 2, 6), Color(0.06, 0.06, 0.07, 0.9))
	draw_rect(Rect2(at.x - w / 2.0, at.y, roundf(w * clampf(k, 0.0, 1.0)), 4), col)


func _draw() -> void:
	if yard == null:
		return
	if not yard.is_night():
		for i in Yard.TOWERS.size():
			if not yard.towers[i]:          # where a tower can go
				var at := Yard.TOWERS[i]
				for k in 8:
					draw_rect(Rect2(at.x - 44 + k * 11, at.y - 88, 6, 1), Color(1, 0.92, 0.7, 0.45))
					draw_rect(Rect2(at.x - 44 + k * 11, at.y - 2, 6, 1), Color(1, 0.92, 0.7, 0.45))
					draw_rect(Rect2(at.x - 44, at.y - 88 + k * 11, 1, 6), Color(1, 0.92, 0.7, 0.45))
					draw_rect(Rect2(at.x + 43, at.y - 88 + k * 11, 1, 6), Color(1, 0.92, 0.7, 0.45))
				draw_string(ThemeDB.fallback_font, at + Vector2(-44, -40), "망루 자리", HORIZONTAL_ALIGNMENT_CENTER, 88, 12, Color(1, 0.94, 0.78, 0.7))
	for s in yard.slots:
		if s.level > 0 and (s.hp < s.max_hp() or yard.is_night()):
			var k: float = s.hp / s.max_hp()
			_bar(s.bar_at(), 52.0, k, Color(0.45, 0.68, 0.36) if k > 0.5 else (Color(0.85, 0.55, 0.22) if k > 0.25 else Color(0.86, 0.26, 0.2)))
	if yard.car_hp < 100.0:
		_bar(Vector2(838, 136), 80.0, yard.car_hp / 100.0, Color(0.42, 0.66, 0.86))
	for a in yard.people:
		if a.hp < a.max_hp and not a.down:
			_bar(a.position + Vector2(0, -92 - a.lift), 30.0, a.hp / a.max_hp, Color(0.45, 0.68, 0.36))
	for e in yard.foes:
		if e.hp < e.max_hp:
			_bar(e.position + Vector2(0, -90), 24.0, e.hp / e.max_hp, Color(0.8, 0.3, 0.24))
	for b in yard.shots:
		var tail := (b["to"] - b["at"] as Vector2).normalized() * 9.0
		draw_line(b["at"] - tail, b["at"], Color(0.95, 0.88, 0.66), 2.0)
	for c in yard.chips:
		draw_rect(Rect2((c["at"] as Vector2).round(), Vector2(3, 3)), c["col"])
	var hot := yard.hover_rect()
	if hot.size.x > 0.0:
		draw_rect(hot, Color(1.0, 0.86, 0.45, 0.9), false, 2.0)
	if yard.picked_rect().size.x > 0.0:
		draw_rect(yard.picked_rect(), Color(1.0, 1.0, 1.0, 0.95), false, 2.0)
