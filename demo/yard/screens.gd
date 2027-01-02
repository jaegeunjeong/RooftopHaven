class_name YardScreens
extends CanvasLayer
## The windows that stop time in the yard trial: the city map, the radio, the return of a team,
## and the morning. With a bot playing they answer themselves.

const PEOPLE := "res://art/characters/"
const PLACES := "res://art/places/"
const INK := preload("res://demo/mood/art/Galmuri7.ttf")          # the pixel hand on the map
const INK_BIG := preload("res://demo/mood/art/Galmuri9.ttf")
const GOLD := Color(0.98, 0.88, 0.62)
const SOFT := Color(0.72, 0.69, 0.62)
const RED := Color(1.0, 0.5, 0.4)
## The ways from the garage, along the roads painted on the map: round the broken bridge and the two
## blocked stretches. One list per place, in map pixels.
const WAYS := {
	"store": [Vector2(310, 300), Vector2(310, 316), Vector2(196, 316), Vector2(181, 309), Vector2(174, 299), Vector2(178, 275), Vector2(181, 257), Vector2(160, 257), Vector2(150, 250)],
	"hardware": [Vector2(310, 300), Vector2(310, 316), Vector2(196, 316), Vector2(181, 309), Vector2(174, 299), Vector2(178, 275), Vector2(181, 257), Vector2(188, 246), Vector2(206, 238), Vector2(218, 228), Vector2(224, 210), Vector2(227, 190), Vector2(227, 90), Vector2(185, 90), Vector2(172, 98)],
	"mall": [Vector2(310, 300), Vector2(310, 316), Vector2(196, 316), Vector2(181, 309), Vector2(174, 299), Vector2(178, 275), Vector2(181, 257), Vector2(188, 246), Vector2(206, 238), Vector2(218, 228), Vector2(224, 210), Vector2(227, 190), Vector2(227, 172), Vector2(258, 172), Vector2(274, 163), Vector2(287, 157), Vector2(298, 153), Vector2(296, 132), Vector2(298, 109), Vector2(306, 98)],
	"gas": [Vector2(310, 300), Vector2(310, 316), Vector2(405, 316), Vector2(419, 311), Vector2(427, 300), Vector2(428, 284), Vector2(420, 268), Vector2(410, 256), Vector2(408, 246), Vector2(415, 239), Vector2(505, 239), Vector2(514, 247), Vector2(515, 262), Vector2(530, 266)],
	"junk": [Vector2(310, 300), Vector2(310, 316), Vector2(405, 316), Vector2(419, 311), Vector2(427, 300), Vector2(428, 284), Vector2(420, 268), Vector2(410, 256), Vector2(408, 246), Vector2(415, 239), Vector2(505, 239), Vector2(517, 228), Vector2(526, 213), Vector2(538, 209), Vector2(552, 208), Vector2(552, 190), Vector2(562, 184), Vector2(588, 184), Vector2(594, 176), Vector2(594, 147), Vector2(566, 146), Vector2(566, 114), Vector2(558, 102)],
}

var yard: Yard
var open := false
var _root: Control
var on_map := false              # the city map is up: M closes it again
var _free := false               # Esc closes it: nothing to answer
var _pick := "store"
var _team: Array[YardActor] = []
var _auto := -1.0                # a bot presses the first choice after this many seconds
var _auto_do := Callable()


func _process(delta: float) -> void:
	if _auto > 0.0:
		_auto -= delta
		if _auto <= 0.0 and _auto_do.is_valid():
			_auto_do.call()


func _start() -> Control:
	_free = false
	on_map = false
	if _root:
		_root.queue_free()
	if not open:
		open = true
		yard.halt(true)
	_root = Control.new()
	_root.size = Vector2(960, 540)
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.03, 0.72)
	shade.size = Vector2(960, 540)
	_root.add_child(shade)
	return _root


func can_leave() -> bool:
	return _free


func close() -> void:
	if _root:
		_root.queue_free()
		_root = null
	_auto = -1.0
	on_map = false
	if open:
		open = false
		yard.halt(false)


func _by_itself(what: Callable, secs: float) -> void:
	_auto = -1.0
	if yard.bot_playing():
		_auto = secs if DisplayServer.get_name() != "headless" else 0.01
		_auto_do = what


func _box(at: Vector2, size: Vector2) -> VBoxContainer:
	var p := yard._panel(Color(0.10, 0.095, 0.095, 0.98), Color(0.62, 0.50, 0.32))
	p.position = at
	p.custom_minimum_size = size
	_root.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	p.resized.connect(_fit.bind(p))
	return v


## A long story must not push the button off the screen: the window goes up, and then gives up its picture.
func _fit(p: Control) -> void:
	var tall := p.size.y
	if tall > 524.0 and p.has_meta("spare"):
		(p.get_meta("spare") as Control).hide()
		p.remove_meta("spare")
		p.set_deferred("size", Vector2.ZERO)
	elif p.position.y + tall > 530.0:
		p.position.y = maxf(6.0, 530.0 - tall)


func _text(v: Container, s: String, size: int = 13, col: Color = Color(0.92, 0.90, 0.85), wide: float = 0.0) -> Label:
	var l := yard._label(s, size, col)
	if wide > 0.0:
		l.text = _whole(s)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wide
	v.add_child(l)
	return l


## Korean breaks between any two letters; glue the words so lines end at spaces.
func _whole(s: String) -> String:
	var out := ""
	for i in s.length():
		out += s[i]
		if i + 1 < s.length() and s[i] != " " and s[i + 1] != " ":
			out += "\u2060"
	return out


func _picture(parent: Node, tex: Texture2D, crop: Rect2 = Rect2(), scale: float = 1.0) -> TextureRect:
	var t := TextureRect.new()
	var use := tex
	if crop.size.x > 0.0:
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = crop
		use = a
	t.texture = use
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = use.get_size() * scale
	t.size = t.custom_minimum_size
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


# ------------------------------------------------------------------ the city map

## Dots along a road. What lies behind the team (up to `done`, 0-1) is a full line.
func _way(left: Vector2, way: Array, done: float, col: Color) -> void:
	var art := Control.new()
	art.position = left
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var all := _length(way)
	art.draw.connect(func() -> void:
		var at := 0.0
		while at <= all:
			var p := _along(way, at / all).round()
			if at / all <= done:
				art.draw_rect(Rect2(p - Vector2(2, 2), Vector2(5, 5)), Color(1.0, 0.93, 0.74, 0.85))
			at += 2.0
		at = 0.0
		while at <= all:
			var p := _along(way, at / all).round()
			if at / all <= done:
				art.draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), col)
				at += 2.0
			else:
				art.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.93, 0.74, 0.7))
				art.draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), col)
				at += 7.0)
	_root.add_child(art)


func _length(way: Array) -> float:
	var all := 0.0
	for k in range(1, way.size()):
		all += (way[k] as Vector2).distance_to(way[k - 1])
	return all


func _along(way: Array, part: float) -> Vector2:
	var to_go := clampf(part, 0.0, 1.0) * _length(way)
	for k in range(1, way.size()):
		var step := (way[k] as Vector2).distance_to(way[k - 1])
		if to_go <= step:
			return (way[k - 1] as Vector2).lerp(way[k], to_go / step)
		to_go -= step
	return way[-1]


## The team's faces on the road, where they should be by now: out, a while searching, and back.
func _team_on_map(left: Vector2, t: Dictionary, faces: bool) -> void:
	var way: Array = WAYS[t["place"]]
	var k := clampf((yard.hour - float(t["left_at"])) / maxf(0.1, float(t["back"]) - float(t["left_at"])), 0.0, 1.0)
	var home := k > 0.6
	var part := minf(k / 0.4, 1.0) if not home else (1.0 - k) / 0.4
	if not faces:
		_way(left, way, part, Color(0.72, 0.16, 0.10))
		return
	var who: Array = t["who"]
	var at := (left + _along(way, part)).round()
	if k >= 0.4 and not home:                # there: above the place, not over its name
		at = left + (Yard.PLACES[t["place"]]["map"] as Vector2) + Vector2(0, -26)
	var wide := who.size() * 25.0 + 3.0
	var art := Control.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = Vector2(clampf(at.x - wide / 2.0, 14.0, 648.0 - wide), at.y - 36.0).round()
	var tip := at - art.position
	art.draw.connect(func() -> void:
		art.draw_colored_polygon(PackedVector2Array([tip + Vector2(-5, -9), tip + Vector2(5, -9), tip]), Color(0.10, 0.08, 0.07))
		art.draw_rect(Rect2(-1, -1, wide + 2, 29), Color(0.10, 0.08, 0.07))
		art.draw_rect(Rect2(0, 0, wide, 27), GOLD, false, 1.0)
		for n in who.size():
			var box := Rect2(2 + n * 25, 2, 23, 23)
			art.draw_rect(box, Color(0.30, 0.25, 0.20))
			art.draw_texture_rect_region((who[n] as YardActor).portrait(), box, Rect2(36, 7, 23, 23)))
	_root.add_child(art)
	var word := _tag("", "%s · %s 귀환" % ["가는 중" if k < 0.4 else ("뒤지는 중" if not home else "오는 중"), yard.clock_text(float(t["back"]))], false, int(t["left_at"] * 60.0))
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(word)
	word.position = Vector2(clampf(at.x - word.size.x / 2.0, 14.0, 648.0 - word.size.x), art.position.y - word.size.y - 2.0).round()


## A scrap of old paper with ink on it, pinned to the map. The chosen one is ringed in red pencil.
func _tag(title: String, small: String, chosen: bool, seed_from: int) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for st: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var wide := INK_BIG.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var more := INK.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x if small != "" else 0.0
	b.size = Vector2(wide + (more + 4.0 if small != "" else 0.0) + 12.0, 15.0 if title != "" else 13.0).round()
	if title == "":
		wide = -4.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_from
	var bite: Array[int] = []                # how far each side is torn in, pixel by pixel
	for k in 300:
		bite.append([0, 0, 0, 1, 1, 2][rng.randi() % 6])
	b.draw.connect(func() -> void:
		var w := int(b.size.x)
		var h := int(b.size.y)
		var hot := b.is_hovered()
		var paper := Color(0.98, 0.88, 0.68) if chosen or hot else Color(0.92, 0.78, 0.56)
		var edge := Color(0.37, 0.23, 0.13)
		for pass_no in 3:                    # shadow, edge, paper
			var grow := 1 if pass_no < 2 else 0
			var off := Vector2(1, 2) if pass_no == 0 else Vector2.ZERO
			var col: Color = [Color(0.10, 0.06, 0.03, 0.45), edge, paper][pass_no]
			for y in range(-grow, h + grow):
				var row := clampi(y, 0, h - 1)
				var from := bite[row / 2] + (1 if row == 0 or row == h - 1 else 0) - grow
				var to := w - bite[40 + row / 2] - (1 if row == 0 or row == h - 1 else 0) + grow
				b.draw_rect(Rect2(off + Vector2(from, y), Vector2(to - from, 1)), col)
		for k in 9:                          # stains and a crease
			var at := Vector2(4 + bite[100 + k] * 7 + k * w / 9.0, 3 + (k * 5) % (h - 6)).round()
			b.draw_rect(Rect2(at, Vector2(1 + bite[120 + k], 1)), Color(0.58, 0.42, 0.24, 0.35))
		var ink := Color(0.56, 0.13, 0.08) if chosen else Color(0.24, 0.14, 0.08)
		b.draw_string(INK_BIG, Vector2(6, 11), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ink)
		if small != "":
			b.draw_string(INK, Vector2(10.0 + wide, 11 if title != "" else 10), small, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.30, 0.17, 0.09))
		if chosen:
			b.draw_rect(Rect2(5, h - 2, w - 11, 1), ink))
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	return b


## A place on the map: its building standing on the clearing, and a small plate under it. Places
## nobody knows the way to are only a dark shape.
func _site(id: String, pl: Dictionary, known: bool, left: Vector2) -> Button:
	var art := PLACES + "site_%s.png" % pl["icon"]
	var words := "%s · %d시간" % [pl["name"], int(yard.trip_hours(id))] if known else "?"
	if not ResourceLoader.exists(art):       # no picture yet: the plain plate
		words = words.replace(" · ", "\n")
	var b: Button
	if not ResourceLoader.exists(art):
		b = yard._button(words, func() -> void: city(id), 12 if known else 15)
		b.toggle_mode = true
		b.set_pressed_no_signal(id == _pick)
		_root.add_child(b)
		if known:
			b.icon = load(PLACES + "marker_%s.png" % pl["icon"])
		b.reset_size()
		b.position = (left + (pl["map"] as Vector2) - b.size / 2.0).round()
		return b
	b = _tag(String(pl["name"]) if known else "?", "%d시간" % int(yard.trip_hours(id)) if known else "", id == _pick, hash(id))
	b.pressed.connect(func() -> void: city(id))
	_root.add_child(b)
	var tex: Texture2D = load(art)
	var pic := TextureButton.new()
	pic.texture_normal = tex
	pic.pressed.connect(func() -> void: city(id))
	var foot := left + (pl["map"] as Vector2) + Vector2(0, 14)
	pic.position = (foot - Vector2(tex.get_width() / 2.0, tex.get_height() - 3.0)).round()
	var calm := Color.WHITE if known else Color(0.24, 0.17, 0.12, 0.88)
	pic.modulate = calm
	pic.mouse_entered.connect(func() -> void: pic.modulate = Color(1.18, 1.14, 1.05) if known else Color(0.38, 0.28, 0.2, 0.92))
	pic.mouse_exited.connect(func() -> void: pic.modulate = calm)
	_root.add_child(pic)
	_root.move_child(pic, b.get_index())     # the plate lies over its foot
	b.position = (foot + Vector2(-b.size.x / 2.0, 0)).round()
	return b


func city(pick: String = "") -> void:
	if pick != "":
		_pick = pick
	if not open:
		_team.clear()
	_start()
	_free = true
	on_map = true
	var left := Vector2(12, 92)
	var head := yard._label("%d일째 %s · 어디로 보낼까?" % [yard.day, yard.clock_text(yard.hour)], 17, GOLD)
	head.position = Vector2(14, 60)
	_root.add_child(head)
	var map := _picture(_root, load(PLACES + "city_map.png"))
	map.position = left
	var busy := false
	for t in yard.trips:
		busy = busy or t["place"] == _pick
	if yard.open_places.has(_pick) and not busy:         # the way they would take
		_way(left, WAYS[_pick], 0.0, Color(0.36, 0.20, 0.12, 0.75))
	for t in yard.trips:                     # teams out there: the roads under the buildings, the faces over
		_team_on_map(left, t, false)
	for id: String in Yard.PLACES:
		var pl: Dictionary = Yard.PLACES[id]
		var known := yard.open_places.has(id)
		var b := _site(id, pl, known, left)
		if id == yard.help or id == yard.news:           # only today
			var mark := _picture(_root, load(PLACES + ("mark_help.png" if id == yard.help else "mark_goods.png")))
			var at := Vector2(b.position.x + b.size.x - 16.0, b.position.y - (48.0 if ResourceLoader.exists(PLACES + "site_%s.png" % pl["icon"]) else 24.0)).round()
			mark.position = at
			var bob := mark.create_tween().set_loops()       # it bobs so the eye finds it
			bob.tween_property(mark, "position:y", at.y - 4.0, 0.45).set_trans(Tween.TRANS_SINE)
			bob.tween_property(mark, "position:y", at.y, 0.45).set_trans(Tween.TRANS_SINE)
	for t in yard.trips:
		_team_on_map(left, t, true)
	var pl: Dictionary = Yard.PLACES[_pick]
	var v := _box(Vector2(660, 34), Vector2(290, 0))
	if not yard.open_places.has(_pick):          # nobody knows the way yet
		_text(v, "아직 길을 모르는 곳", 17, GOLD)
		_picture(v, load(PLACES + "place_%s.png" % pl["icon"]), Rect2(24, 34, 272, 128)).modulate = Color(0.10, 0.10, 0.13)
		var before: String = Yard.ROADS[_pick]
		_text(v, "%s 다녀오면 이쪽 길을 찾을 수 있다." % yard._j(Yard.PLACES[before]["name"], "을", "를") if yard.open_places.has(before) else "가까운 곳부터 하나씩 길을 찾아야 한다.", 13, SOFT, 272)
		if not yard._road_heard:
			_text(v, "통신탑을 세우면 무전으로 길 하나를 바로 들을 수 있다.", 12, SOFT, 272)
		v.add_child(yard._button("닫기", close, 14))
		return
	_text(v, String(pl["name"]), 17, GOLD)
	_picture(v, load(PLACES + "place_%s.png" % pl["icon"]), Rect2(24, 34, 272, 128))
	_text(v, String(pl["info"]), 12, SOFT, 272)
	_text(v, "위험: %s%s" % [["낮음", "보통", "높음"][int(pl["danger"])], " · 털어서 적게 남음. 며칠 두면 다시 찬다" if float(yard.emptied.get(_pick, 0.0)) > 0.4 else ""], 12,
			RED if int(pl["danger"]) == 2 else SOFT)
	if _pick == yard.help:
		_text(v, "도와 달라는 무전이 왔다. 구하면 추가 보상이 있다. 한 시간 더 걸린다.", 12, Color(1.0, 0.62, 0.5), 272)
	elif _pick == yard.news:
		_text(v, "오늘은 물건이 훨씬 많다고 한다.", 12, GOLD, 272)
	_text(v, "누구를 보낼까?", 13, GOLD)
	for i in range(1, yard.people.size()):
		var a := yard.people[i]
		var why := yard.cannot_go(a)
		var b := yard._button("%s · %s · %s" % [a.title, Yard.WEAPONS[a.weapon]["name"], why if why != "" else yard.shape(a)], func() -> void:
			if _team.has(a):
				_team.erase(a)
			else:
				_team.append(a)
			city())
		b.toggle_mode = true
		b.disabled = why != ""
		b.set_pressed_no_signal(_team.has(a))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = ("■ " if _team.has(a) else "□ ") + b.text
		v.add_child(b)
	for a: YardActor in _team:                   # what the base does without meanwhile
		_text(v, "%s 나가면 %s" % [yard._j(a.title, "이", "가"), Yard.ROLES[a.who]["lost"]], 11, SOFT, 272)
	var back := yard.hour + yard.trip_hours(_pick, _team)
	var late := back > Yard.DUSK
	_text(v, "돌아오는 때: %s쯤%s" % [yard.clock_text(back), " (해가 진 뒤!)" if late else ""], 12, RED if late else SOFT)
	_text(v, "통신탑이 있어 도중에 무전을 할 수 있다." if yard.fac("comms") else "통신탑이 없어 떠나면 연락이 안 된다. 원정대가 알아서 판단한다.", 11, SOFT, 272)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	var go := yard._button("보내기", func() -> void:
		var who := _team.duplicate()
		close()
		yard.send(_pick, who), 14)
	go.disabled = _team.is_empty() or yard.hour > Yard.LAST_LEAVE
	row.add_child(go)
	row.add_child(yard._button("닫기", close, 14))
	if yard.hour > Yard.LAST_LEAVE:
		_text(v, "오늘은 늦었다. 내일 아침에 보내자.", 12, RED)


# ------------------------------------------------------------------ the radio

func radio(t: Dictionary, ev: Dictionary) -> void:
	_start()
	var a := yard.speaker(t, ev)
	var pl: Dictionary = Yard.PLACES[t["place"]]
	var v := _box(Vector2(310, 58), Vector2(340, 0))
	_text(v, "무전 · %s의 %s" % [pl["name"], a.title], 15, GOLD)
	_event_picture(v, YardEvents.picture(ev), t["place"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_picture(row, a.portrait(), Rect2(28, 5, 40, 36), 2.0)
	_text(row, "“%s”" % ev["text"], 14, Color(0.95, 0.93, 0.88), 232)
	for p: Dictionary in yard.picks_for(t, ev):
		var b := yard._button(_pick_text(p), _answer.bind(t, ev, p), 14)
		b.disabled = not yard.can_pay(p.get("cost", {}))
		if p.has("who") or p.has("has"):           # only because of who went, or what was found before
			b.add_theme_color_override("font_color", GOLD)
			b.add_theme_color_override("font_hover_color", GOLD)
		v.add_child(b)
	_by_itself(func() -> void: _answer(t, ev, yard.bot_choice(t, ev)), 3.5)


## "서연: 숨소리를 듣고 안다 (천 1)"
func _pick_text(p: Dictionary) -> String:
	var pay := PackedStringArray()
	for id: String in p.get("cost", {}):
		pay.append("%s %d" % [Yard.NAMES[id], int(p["cost"][id])])
	return ("%s: " % Yard.FOLK[p["who"]]["title"] if p.has("who") else "") + String(p["b"]) + (" (%s)" % ", ".join(pay) if not pay.is_empty() else "")


## The picture of an event; until there is one, the place.
func _event_picture(v: Node, path: String, place: String) -> void:
	_picture(v, load(path if ResourceLoader.exists(path) else PLACES + "place_%s.png" % Yard.PLACES[place]["icon"]))


func _answer(t: Dictionary, ev: Dictionary, p: Dictionary) -> void:
	var said := yard.answer(t, ev, p)
	_start()
	var v := _box(Vector2(310, 120), Vector2(340, 0))
	_text(v, "무전 · " + yard.speaker(t, ev, p).title, 15, GOLD)
	_event_picture(v, YardEvents.picture(ev), t["place"])
	_text(v, "“%s”" % said, 14, Color(0.95, 0.93, 0.88), 320)
	if t["facts"] != "":
		_text(v, t["facts"], 12, GOLD, 320)
	v.add_child(yard._button("알겠다", close, 14))
	_by_itself(close, 2.0)


## The trader at the gate: what he gives for what.
func trade() -> void:
	_start()
	_free = true
	var v := _box(Vector2(300, 70), Vector2(370, 0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	_picture(row, load(PEOPLE + "trader/idle_front.png"), Rect2(14, 4, 70, 50), 1.5)
	var side := VBoxContainer.new()
	row.add_child(side)
	_text(side, "떠돌이 상인", 16, GOLD)
	_text(side, "“필요한 게 있으면 골라 봐. 해 지기 전에는 떠나야 해.”", 13, Color(0.95, 0.93, 0.88), 235)
	var deals: Array = yard.trader["deals"]
	for k in deals.size():
		var d: Dictionary = deals[k]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		v.add_child(line)
		_goods(line, d["give"], RED if not yard.can_pay(d["give"]) and not d["done"] else Color(0.92, 0.90, 0.85))
		_text(line, "→", 16, GOLD)
		if d.has("plan"):
			_picture(line, load("res://art/items/blueprint.png"))
			_text(line, "설계도: " + String(Yard.PLANS[d["plan"]]["name"]), 12, Color(0.75, 0.88, 1.0))
		else:
			_goods(line, d["get"], Color(0.92, 0.90, 0.85))
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(gap)
		var b := yard._button("끝" if d["done"] else "바꾸기", func() -> void:
			yard.deal(k)
			trade())
		b.disabled = d["done"] or not yard.can_pay(d["give"]) or (d.has("plan") and yard.plans.has(d["plan"]))
		line.add_child(b)
	v.add_child(yard._button("그만 보기", close, 14))
	_by_itself(close, 2.0)


func _goods(row: Container, what: Dictionary, col: Color) -> void:
	for k: String in what:
		_picture(row, load(yard.icon_of(k)))
		_text(row, "%s %d" % [Yard.NAMES[k], int(what[k])], 12, col)


## A stranger at the gate.
func guest(who: String) -> void:
	_start()
	var f: Dictionary = Yard.FOLK[who]
	var v := _box(Vector2(310, 120), Vector2(340, 0))
	_text(v, "정문에 사람이 서 있다", 16, GOLD)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	_picture(row, load(PEOPLE + who + "/idle_front.png"), Rect2(20, 4, 56, 86), 2.0)
	var side := VBoxContainer.new()
	row.add_child(side)
	_text(side, "%s · %s" % [f["title"], Yard.WEAPONS[f["weapon"]]["name"]], 14, GOLD)
	_text(side, "“데려와 줘서 고마워요. 여기 있어도 될까요? %s”" % f["says"], 14, Color(0.95, 0.93, 0.88), 200)
	_text(side, "%s: %s." % [Yard.ROLES[who]["job"], Yard.ROLES[who]["does"]], 12, Color(0.66, 0.9, 0.86), 200)
	_text(side, "식구가 늘면 하루에 식량과 물이 1씩 더 든다. 지금 식량 %d, 물 %d." % [int(yard.stock["food"]), int(yard.stock["water"])], 12, SOFT, 200)
	var pick := func(yes: bool) -> void:
		close()
		yard.let_in(yes)
	v.add_child(yard._button("들어오게 한다", pick.bind(true), 14))
	v.add_child(yard._button("돌려보낸다", pick.bind(false), 14))
	_by_itself(pick.bind(true), 3.5)


# ------------------------------------------------------------------ back home, and the morning

func returned(t: Dictionary, loot: Dictionary, notes: Array[String], plan: String = "") -> void:
	_start()
	var v := _box(Vector2(310, 84), Vector2(340, 0))
	var names := PackedStringArray()
	for a: YardActor in t["who"]:
		names.append(a.title)
	_text(v, "%s, %s에서 돌아왔다" % [", ".join(names), Yard.PLACES[t["place"]]["name"]], 16, GOLD)
	var told: String = t.get("pic", "")           # no radio: the story is told here, with its picture
	var pic := _picture(v, load(told if ResourceLoader.exists(told) else PLACES + "place_%s.png" % Yard.PLACES[t["place"]]["icon"]), Rect2(0, 40, 320, 90))
	v.get_parent().set_meta("spare", pic)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 14)
	v.add_child(g)
	for k: String in loot:
		var row := HBoxContainer.new()
		_picture(row, load(yard.icon_of(k)))
		_text(row, "%s\n+%d" % [Yard.NAMES[k], int(loot[k])], 12)
		g.add_child(row)
	if plan != "":                               # a blueprint: pale lines on blue paper
		var paper := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.13, 0.24, 0.38)
		st.border_color = Color(0.55, 0.72, 0.88)
		st.set_border_width_all(1)
		st.set_content_margin_all(6)
		paper.add_theme_stylebox_override("panel", st)
		v.add_child(paper)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		paper.add_child(row)
		_picture(row, load("res://art/items/blueprint.png"))
		_picture(row, load("res://art/items/%s.png" % Yard.PLANS[plan]["icon"])).modulate = Color(0.75, 0.9, 1.0)
		_text(row, "설계도: %s\n%s" % [Yard.PLANS[plan]["name"], Yard.PLANS[plan]["info"]], 12, Color(0.86, 0.94, 1.0), 264)
	for n in notes:
		_text(v, n, 14 if n.contains("가는 길을 찾았다") else 12, GOLD if n.contains("가는 길을 찾았다") else SOFT, 320)
	v.add_child(yard._button("창고에 넣기", close, 14))
	_by_itself(close, 3.0)


func morning(title: String, lines: Array[String], button: String, then: Callable = Callable()) -> void:
	_start()
	var v := _box(Vector2(270, 130), Vector2(420, 0))
	_text(v, title, 20, GOLD)
	for l in lines:
		_text(v, l, 14, Color(0.92, 0.90, 0.85), 400)
	var done := func() -> void:
		close()
		if then.is_valid():
			then.call()
	v.add_child(yard._button(button, done, 14))
	_by_itself(done, 3.0)
