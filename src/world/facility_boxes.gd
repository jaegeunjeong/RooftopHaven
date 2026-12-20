class_name FacilityBoxes
extends Node2D
## Built facilities drawn in their spots as plain boxes with a name (12/20). Placeholders until
## the PixelLab pictures: the size and place are right, the look is not. A few have a little
## shape of their own (beds, vegetable beds, the tower, the door barricades).

var view: WorldView
var area: String = "inside"


func _draw() -> void:
	if view == null:
		return
	var font := view.font()
	for fid: String in WorldView.SLOTS:
		var slot: Array = WorldView.SLOTS[fid]
		if slot[0] != area:
			continue
		var n := int(GameState.built.get(fid, 0))
		# a build under way shows as a dashed outline
		var building := false
		for t: Dictionary in GameState.tasks:
			if t["kind"] == "build" and t["id"] == fid:
				building = true
		if n <= 0 and not building:
			continue
		var r: Rect2 = slot[1]
		var c: Color = slot[2]
		var name := GameData.display_name(GameData.facility(fid))
		match fid:
			"garden":
				for i in maxi(n, 1):
					var at: Vector2 = WorldView.GARDEN_AT[min(i, WorldView.GARDEN_AT.size() - 1)]
					_garden(Rect2(at, r.size), c, i, building and i >= n)
				continue
			"bed":
				for i in maxi(n, 1):
					var at: Vector2 = WorldView.BED_AT[min(i, WorldView.BED_AT.size() - 1)]
					_bed(Rect2(at, r.size), c, building and i >= n)
				continue
			"comms_tower":
				_tower(r, c, building and n <= 0, font)
				continue
			"barricade":
				_boards(r, c, n, building and n <= 0)
				continue
		if building and n <= 0:
			_dashed(r)
			draw_string(font, r.position + Vector2(1, r.size.y / 2.0 + 3), name, HORIZONTAL_ALIGNMENT_LEFT, r.size.x + 40, 8, Color(1, 0.9, 0.6, 0.7))
			continue
		_box(r, c)
		draw_string(font, r.position + Vector2(2, minf(r.size.y, 12.0) - 2), name, HORIZONTAL_ALIGNMENT_LEFT, maxf(r.size.x, 40.0), 8, Color(1, 0.96, 0.86, 0.9))


func _box(r: Rect2, c: Color) -> void:
	var front := minf(10.0, r.size.y * 0.35)
	draw_rect(Rect2(r.position + Vector2(3, 3), r.size), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y - front)), c.lightened(0.08))
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - front), Vector2(r.size.x, front)), c.darkened(0.25))
	draw_rect(r, Color(0.08, 0.07, 0.08), false, 1.0)


func _dashed(r: Rect2) -> void:
	var col := Color(1.0, 0.85, 0.5, 0.8)
	var p := r.position
	var e := r.end
	for x in range(int(p.x), int(e.x), 6):
		draw_line(Vector2(x, p.y), Vector2(min(x + 3, e.x), p.y), col)
		draw_line(Vector2(x, e.y), Vector2(min(x + 3, e.x), e.y), col)
	for y in range(int(p.y), int(e.y), 6):
		draw_line(Vector2(p.x, y), Vector2(p.x, min(y + 3, e.y)), col)
		draw_line(Vector2(e.x, y), Vector2(e.x, min(y + 3, e.y)), col)


func _garden(r: Rect2, c: Color, i: int, building: bool) -> void:
	if building:
		_dashed(r)
		return
	_box(r, c)
	draw_rect(Rect2(r.position + Vector2(3, 3), r.size - Vector2(6, 12)), Color(0.24, 0.18, 0.14))
	if i >= GameState.gardens.size():
		return
	var plot: Dictionary = GameState.gardens[i]
	var crop := String(plot["crop"])
	if crop == "":
		return
	var days := int(GameData.config["garden"]["crops"][crop]["days"])
	var k := (float(plot["grown"]) + 0.5) / float(days)
	var green := Color(0.42, 0.62, 0.34) if crop == "sprouts" else Color(0.34, 0.52, 0.30)
	for j in 4:
		var at := r.position + Vector2(9 + j * 12, 10 + (j % 2) * 5)
		var sz := 1.5 + 3.0 * k
		draw_circle(at, sz, green)
		if crop == "potato" and k > 0.7:
			draw_circle(at + Vector2(1, 1), 1.2, Color(0.70, 0.60, 0.40))


func _bed(r: Rect2, c: Color, building: bool) -> void:
	if building:
		_dashed(r)
		return
	draw_rect(Rect2(r.position + Vector2(3, 3), r.size), Color(0, 0, 0, 0.3))
	draw_rect(r, c.darkened(0.2))
	draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(12, r.size.y - 4)), Color(0.75, 0.72, 0.65))
	draw_rect(Rect2(r.position + Vector2(16, 2), Vector2(r.size.x - 18, r.size.y - 4)), Color(0.45, 0.40, 0.52))
	draw_rect(r, Color(0.08, 0.07, 0.08), false, 1.0)


func _tower(r: Rect2, c: Color, building: bool, font: Font) -> void:
	if building:
		_dashed(r)
		draw_string(font, r.position + Vector2(-10, r.size.y / 2.0), GameData.display_name(GameData.facility("comms_tower")), HORIZONTAL_ALIGNMENT_LEFT, 60, 8, Color(1, 0.9, 0.6, 0.7))
		return
	var base := Vector2(r.position.x + r.size.x / 2.0, r.end.y)
	var top := Vector2(base.x, r.position.y)
	for a: Vector2 in [Vector2(-28, -10), Vector2(30, -14), Vector2(22, 30)]:
		draw_line(top + Vector2(0, 16), base + a, Color(0.15, 0.15, 0.16))
	draw_rect(Rect2(base + Vector2(-12, 3), Vector2(40, 8)), Color(0, 0, 0, 0.3))
	for y in range(int(top.y), int(base.y), 1):
		var half := 2.0 + 4.0 * (y - top.y) / (base.y - top.y)
		draw_rect(Rect2(base.x - half, y, 1, 1), c.lightened(0.15))
		draw_rect(Rect2(base.x + half, y, 1, 1), c.darkened(0.2))
		if (y - int(top.y)) % 10 == 0:
			draw_line(Vector2(base.x - half, y), Vector2(base.x + half, y), c)
	draw_rect(Rect2(top + Vector2(-1, -10), Vector2(2, 10)), c.lightened(0.3))
	draw_circle(top + Vector2(6, 14), 4.0, Color(0.62, 0.62, 0.60))
	# the radio box the signal is sent from
	draw_rect(Rect2(250, 150, 26, 24), Color(0.27, 0.27, 0.29))
	draw_rect(Rect2(250, 150, 26, 24), Color(0.08, 0.07, 0.08), false, 1.0)
	draw_rect(Rect2(254, 154, 8, 4), Color(0.15, 0.18, 0.15))


func _boards(r: Rect2, c: Color, n: int, building: bool) -> void:
	if building:
		_dashed(r)
		return
	for i in mini(maxi(n, 1), 2):
		for k in 3:
			var y := r.position.y + 8 + k * 12 + i * 5
			draw_rect(Rect2(r.position.x - 2, y, r.size.x + 4, 5), c.lightened(0.05 * k))
			draw_rect(Rect2(r.position.x - 2, y, r.size.x + 4, 5), Color(0.08, 0.07, 0.08), false, 1.0)
