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
	var beat := yard.beat()
	if beat >= 0.0:                          # the ring closes on the hammer: E when they meet
		var c := yard.hero.position + Vector2(0, -108)
		var near := absf(beat - 0.7) <= Yard.SWEET
		draw_arc(c, 8.0, 0.0, TAU, 20, Color(0.06, 0.05, 0.05, 0.8), 5.0)
		draw_arc(c, 8.0, 0.0, TAU, 20, Color(1.0, 0.86, 0.5) if near else Color(0.72, 0.62, 0.45), 2.5)
		if beat < 0.7 + Yard.SWEET:
			draw_arc(c, 8.0 + maxf(0.0, 0.7 - beat) * 26.0, 0.0, TAU, 28, Color(1.0, 0.72, 0.35, 0.35 + beat * 0.7), 1.5)
		if yard._ring > 0.0:
			draw_arc(c, 8.0 + (1.0 - yard._ring) * 16.0, 0.0, TAU, 28, Color(1.0, 0.95, 0.75, yard._ring), 3.0)
		var need := yard.need_hits(yard._job_here())
		for k in need:                       # good blows so far
			draw_circle(c + Vector2((k - (need - 1) / 2.0) * 9.0, 17), 3.4, Color(0.06, 0.05, 0.05, 0.85))
			draw_circle(c + Vector2((k - (need - 1) / 2.0) * 9.0, 17), 2.2, Color(1.0, 0.82, 0.4) if yard._hits > k else Color(0.36, 0.32, 0.28))
		_word(c + Vector2(22, 5), "E", Color(1.0, 0.94, 0.75) if near else Color(0.7, 0.65, 0.55))
	var go := yard.goal_mark()
	if go.x >= 0.0:                          # where the hero is headed
		var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		draw_set_transform(go, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 9.0 + k * 3.0, 0.0, TAU, 20, Color(1.0, 0.9, 0.6, 0.85), 2.0)
		draw_set_transform(Vector2.ZERO)
	var spot := yard.guide.spot()
	if spot.x >= 0.0:                        # the next thing to do
		var up := spot + Vector2(0, -6.0 - 5.0 * absf(sin(Time.get_ticks_msec() * 0.004)))
		draw_colored_polygon(PackedVector2Array([up + Vector2(-9, -12), up + Vector2(9, -12), up + Vector2(0, 3)]), Color(0.06, 0.05, 0.05, 0.9))
		draw_colored_polygon(PackedVector2Array([up + Vector2(-6, -10), up + Vector2(6, -10), up]), Color(1.0, 0.82, 0.4))
	if yard.guide.line != "":
		_speech(yard.hero.position + Vector2(0, -98 - yard.hero.lift - (36 if yard.beat() >= 0.0 else (18 if yard.hint() != "" else 0))), yard.guide.line, minf(1.0, yard.guide.left * 3.0))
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
		var m := yard.fire_at(yard.mouse)
		var ok := m != Vector2.INF
		if not ok:
			m = yard.mouse
		draw_set_transform(m, 0.0, Vector2(1.0, 0.37))      # where the fire will spread
		draw_circle(Vector2.ZERO, 60.0, Color(1.0, 0.5, 0.15, 0.22) if ok else Color(0.7, 0.3, 0.3, 0.12))
		draw_arc(Vector2.ZERO, 60.0, 0.0, TAU, 40, Color(1.0, 0.6, 0.2, 0.9) if ok else Color(0.7, 0.3, 0.3, 0.7), 2.5)
		draw_set_transform(Vector2.ZERO)
	for c in yard.chips:
		draw_rect(Rect2((c["at"] as Vector2).round(), Vector2(3, 3)), c["col"])
	var picked := yard.picked_art()
	var hot := yard.hover_art()
	if hot != null and hot != picked:
		_trace(hot, Color(1.0, 0.84, 0.48, 0.85))
	if picked != null:                       # breathes a little, like lamplight
		_trace(picked, Color(1.0, 0.93, 0.72, 0.82 + 0.18 * sin(Time.get_ticks_msec() * 0.005)))


## A warm line along the outer edge of a picture, instead of a box around it.
func _trace(sprite: Sprite2D, col: Color) -> void:
	if sprite.texture == null:
		return
	var from := sprite.region_rect if sprite.region_enabled else Rect2(Vector2.ZERO, sprite.texture.get_size())
	var line := _outline(sprite.texture, Rect2i(from))
	var box := sprite.get_rect().grow(2.0)
	if sprite.flip_h:
		box.size.x = -box.size.x
	draw_set_transform_matrix(get_global_transform().affine_inverse() * sprite.get_global_transform())
	draw_texture_rect(line, box, false, col)
	draw_set_transform_matrix(Transform2D.IDENTITY)


var _lines := {}                         # picture and part of it -> its outline


## Only what can be reached from outside counts, so gaps between the boards stay clean.
func _outline(tex: Texture2D, part: Rect2i) -> Texture2D:
	var key := "%d %s" % [tex.get_rid().get_id(), part]
	if _lines.has(key):
		return _lines[key]
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img = img.get_region(part)
	img.convert(Image.FORMAT_RGBA8)
	var px := img.get_data()
	var w := part.size.x + 4
	var h := part.size.y + 4
	var mark := PackedByteArray()            # 0 inside, 1 outside, 2 on the line, 3 its soft rim
	mark.resize(w * h)
	var todo := PackedInt32Array([0])
	mark[0] = 1
	while not todo.is_empty():
		var at := todo[-1]
		todo.resize(todo.size() - 1)
		var x := at % w
		var y := at / w
		for n: int in [at - 1 if x > 0 else -1, at + 1 if x < w - 1 else -1, at - w if y > 0 else -1, at + w if y < h - 1 else -1]:
			if n < 0 or mark[n] != 0:
				continue
			var nx := n % w - 2
			var ny := n / w - 2
			if nx >= 0 and ny >= 0 and nx < part.size.x and ny < part.size.y and px[(ny * part.size.x + nx) * 4 + 3] > 0:
				continue
			mark[n] = 1
			todo.append(n)
	for step: int in [2, 3]:                 # grow outward, one pixel at a time
		for y in h:
			for x in w:
				var at := y * w + x
				if mark[at] != 1:
					continue
				var next := 0 if step == 2 else 2
				if (x > 0 and mark[at - 1] == next) or (x < w - 1 and mark[at + 1] == next) or (y > 0 and mark[at - w] == next) or (y < h - 1 and mark[at + w] == next):
					mark[at] = step
	var out := PackedByteArray()
	out.resize(w * h * 4)
	for at in w * h:
		if mark[at] >= 2:
			out[at * 4] = 255
			out[at * 4 + 1] = 255
			out[at * 4 + 2] = 255
			out[at * 4 + 3] = 255 if mark[at] == 2 else 90
	_lines[key] = ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out))
	return _lines[key]


## The hero thinking aloud: a dark card with a tail, over the head.
func _speech(tip: Vector2, words: String, fade: float) -> void:
	var font := ThemeDB.fallback_font
	var rows := words.split("\n")
	var wide := 0.0
	for w in rows:
		wide = maxf(wide, font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
	var size := Vector2(wide + 20.0, rows.size() * 17.0 + 11.0)
	var at := Vector2(clampf(tip.x - size.x / 2.0, 6.0, 954.0 - size.x), tip.y - size.y - 9.0).round()
	draw_rect(Rect2(at - Vector2(1, 1), size + Vector2(2, 2)), Color(0.58, 0.45, 0.27, fade))
	draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, -9), tip + Vector2(7, -9), tip]), Color(0.58, 0.45, 0.27, fade))
	draw_rect(Rect2(at, size), Color(0.085, 0.078, 0.072, 0.95 * fade))
	draw_colored_polygon(PackedVector2Array([tip + Vector2(-5, -10), tip + Vector2(5, -10), tip + Vector2(0, -2)]), Color(0.085, 0.078, 0.072, fade))
	for k in rows.size():
		draw_string(font, at + Vector2(10, 18 + k * 17), rows[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.97, 0.92, 0.80, fade))
