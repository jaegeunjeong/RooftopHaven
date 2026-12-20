extends Node2D
## Engine mood demo v3 (2026-12-13). Not part of the game.
## Life moves indoors: the crew lives and the hero crafts on the building's top floor; the roof
## is only for what needs the sky (rain collector, comms tower, vegetable beds). People are
## shown bigger: the world is drawn 2x on a 960x540 screen (480x270 of world in view).
## Story (29 s): the hero hammers alone at the bench; a knock, two survivors come in and join
## (the opening event); then up on the roof at dusk the hero signals from the comms tower
## while the others water the beds and catch rain, and a reply comes back.
## Art: tools/mockup/scene_home_export.py -> demo/mood/art_home; people and the bench/collector
## are the PixelLab trial sprites in assets/ai_trial/m1 (not in git; recolor_sheet.py makes
## the companions from the hero).
## 12/18: wrecked and dusty ("too tidy"): sand blows in through the smashed window and across
## the roof, which now ends at a broken parapet over a sand-buried, ruined city.
## Record: put an override.cfg with a 960x540 viewport and window next to project.godot, then
##   godot --path . --write-movie out/f.png --fixed-fps 30 --quit-after 870 res://demo/mood/mood_home.tscn

## 12/20 `-- --big`: the furniture sized to the people (art_home_big, scene_home_export.py --big)
## and people about 42 tall (temporary 1.5x sheets from upscale_sheet.py until the 48px PixelLab
## ones). Opens at 2x (the whole floor); mouse wheel 2x..4x, the camera follows the hero;
## right/middle drag looks around; Space back to the hero.
var _big: bool = "--big" in OS.get_cmdline_user_args()
var ART: String = "res://demo/mood/art_home_big/" if _big else "res://demo/mood/art_home/"
const PL := "res://assets/ai_trial/m1/"
const LENGTH := 29.0
const SWITCH := 15.0          # inside -> roof (black fade 14.2 .. 15.8)
const INSIDE_LIGHT := Color(0.76, 0.72, 0.66)
const DUSK := Color(0.94, 0.74, 0.54)
const NIGHT := Color(0.32, 0.36, 0.50)

var t: float = 0.0
var data: Dictionary = {}
var _modulate: CanvasModulate
var _areas: Dictionary = {}          # "inside" / "roof" -> {"world": Node2D, "glow": Node2D, "sort": Node2D}
var _lights: Array[Dictionary] = []  # {"light", "energy", "flicker", "blink", "area", "seed", "base"}
var _window_lights: Array[PointLight2D] = []
var _people: Array[Node2D] = []
var _hero: Node2D
var _hero_roof: Node2D
var _cam: Camera2D
var _tag_at := Vector2.ZERO
var _zoom_to: float = 3.0           # 12/20: 3x by default; the wheel steps 2x..4x
var _pan := Vector2.ZERO            # drag offset from the hero (middle or right mouse)
var _door_open: Sprite2D
var _sparks: CPUParticles2D
var _rain: CPUParticles2D
var _splash: CPUParticles2D
var _dust: CPUParticles2D
var _motes: CPUParticles2D
var _fade: ColorRect
var _vignette: ColorRect
var _clock: Label
var _place: Label
var _queue: Label
var _tag: Label
var _tag_left: float = 0.0
var _font: FontFile
var _crew: int = 1
var _replied: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 5
	get_tree().root.content_scale_size = Vector2i(960, 540)
	var fits := DisplayServer.screen_get_size().x >= 1920 and DisplayServer.screen_get_size().y >= 1080
	get_window().size = Vector2i(1920, 1080) if fits else Vector2i(960, 540)
	data = JSON.parse_string(FileAccess.get_file_as_string(ART + "scene.json"))
	_font = load("res://demo/mood/art/Galmuri7.ttf")
	_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	_font.hinting = TextServer.HINTING_NONE
	_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	_cam = Camera2D.new()
	_zoom_to = 2.0
	_cam.zoom = Vector2(_zoom_to, _zoom_to)
	_cam.position = Vector2(240, 135)
	add_child(_cam)
	_modulate = CanvasModulate.new()
	add_child(_modulate)
	var glow_layer := CanvasLayer.new()
	glow_layer.layer = 1
	glow_layer.follow_viewport_enabled = true
	add_child(glow_layer)
	for name: String in ["inside", "roof"]:
		var world := Node2D.new()
		add_child(world)
		var base := Sprite2D.new()
		base.texture = load(ART + name + ".png")
		base.centered = false
		world.add_child(base)
		var sort := Node2D.new()
		sort.y_sort_enabled = true
		world.add_child(sort)
		var glow := Node2D.new()
		glow_layer.add_child(glow)
		var em := Sprite2D.new()
		em.texture = load(ART + name + "_emissive.png")
		em.centered = false
		glow.add_child(em)
		_areas[name] = {"world": world, "glow": glow, "sort": sort}
	_build_lights()
	_build_props()
	_build_people()
	_build_air()
	_build_hud()
	_apply(0.0)


# ------------------------------------------------------------------ build

func _build_lights() -> void:
	var tex := _light_texture()
	for area: String in ["inside", "roof"]:
		for l: Dictionary in data[area]["lights"]:
			var p := PointLight2D.new()
			p.texture = tex
			var pos: Array = l["pos"]
			p.position = Vector2(float(pos[0]), float(pos[1]))
			p.texture_scale = float(l["radius"]) * 2.0 / 128.0
			var c: Array = l["color"]
			p.color = Color(float(c[0]), float(c[1]), float(c[2]))
			(_areas[area]["world"] as Node2D).add_child(p)
			_lights.append({"light": p, "energy": float(l["energy"]), "flicker": float(l["flicker"]),
					"blink": bool(l.get("blink", false)), "area": area, "seed": _rng.randf() * 100.0, "base": p.position})
	for w: Array in data["inside"]["windows"]:
		var p := PointLight2D.new()
		p.texture = tex
		p.position = Vector2(float(w[0]), float(w[1]))
		p.texture_scale = 170.0 / 128.0
		p.color = Color(0.86, 0.92, 1.0)
		p.energy = 0.55
		(_areas["inside"]["world"] as Node2D).add_child(p)
		_window_lights.append(p)


func _build_props() -> void:
	var ins: Dictionary = data["inside"]
	if not bool(ins.get("code_bench", false)):
		_prop("inside", PL + "workbench.png", _v(ins["bench_feet"]))
	_prop("roof", PL + "rain_collector.png", _v(data["roof"]["collector_feet"]))
	_door_open = Sprite2D.new()
	_door_open.texture = load(ART + "door_open.png")
	_door_open.centered = false
	_door_open.position = _v(ins["door_open_at"])
	_door_open.visible = false
	(_areas["inside"]["world"] as Node2D).add_child(_door_open)
	_sparks = _particles(_v(ins["bench_feet"]) + Vector2(0, -22), 14, 0.35, Vector2(2, 1), Vector2(0, -1), 70.0, 30.0, 60.0, Vector2(0, 160))
	_sparks.one_shot = true
	_sparks.emitting = false
	_sparks.color = Color(1.0, 0.8, 0.4)
	_sparks.z_index = 50
	(_areas["inside"]["glow"] as Node2D).add_child(_sparks)


func _prop(area: String, path: String, feet: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = load(path)
	s.centered = false
	var size: Vector2 = s.texture.get_size()
	s.offset = Vector2(-floorf(size.x / 2.0), -size.y)
	s.position = feet
	(_areas[area]["sort"] as Node2D).add_child(s)


func _build_people() -> void:
	var script: GDScript = load("res://demo/mood/walker.gd")
	var ins: Dictionary = data["inside"]
	var door := _v(ins["door"])
	var work := _v(ins["hero_work"])
	# --- inside: the hero alone at the bench; a knock; two survivors come in
	_hero = _person(script, "inside", "hero", work, [
		{"work": 2.0}, {"cue": "knock"}, {"wait": 0.5, "col": 0},
		{"go": Vector2(300, 112)}, {"go": door + Vector2(-26, 36)}, {"wait": 0.3, "col": 1},
		{"cue": "open"}, {"wait": 2.4, "col": 2},
		{"cue": "joined"}, {"wait": 1.4, "col": 2},
		{"go": Vector2(300, 112)}, {"go": work}, {"wait": 0.2, "col": 1},
		{"work": 30.0},
	])
	_hero.connect("cue", _on_cue)
	_hero.connect("hammer", _on_hammer)
	_person(script, "inside", "seoyeon", door, [
		{"until": "open"}, {"appear": 0.4, "col": 0}, {"go": door + Vector2(0, 30)}, {"go": door + Vector2(4, 44)},
		{"wait": 2.8, "col": 2, "flip": true},
		{"go": Vector2(376, 128)}, {"go": Vector2(376, 166)}, {"wait": 30.0, "col": 2},
	])
	_person(script, "inside", "minjun", door, [
		{"until": "open"}, {"wait": 0.6}, {"appear": 0.4, "col": 0}, {"go": door + Vector2(0, 24)}, {"go": door + Vector2(26, 40)},
		{"wait": 2.6, "col": 2, "flip": true},
		{"go": Vector2(300, 150)}, {"go": Vector2(296, 196)}, {"wait": 30.0, "col": 1},
	])
	# --- roof: the hero at the comms box, Seoyeon waters the beds, Minjun minds the rain drums
	var rf: Dictionary = data["roof"]
	var hut := _v(rf["hut_door"])
	var radio := _v(rf["radio"])
	var h2 := _person(script, "roof", "hero", hut, [
		{"wait": 0.4, "col": 0}, {"go": Vector2(hut.x, 110)}, {"go": Vector2(radio.x, 110)}, {"go": radio + Vector2(0, 14)},
		{"wait": 0.3, "col": 1}, {"cue": "signal"}, {"work": 5.0}, {"cue": "reply"}, {"wait": 30.0, "col": 1},
	])
	h2.connect("cue", _on_cue)
	_hero_roof = h2
	var bp: Array[Vector2] = []
	for a: Array in rf["seoyeon_route"]:
		bp.append(_v(a))
	_route(script, "roof", "seoyeon", bp, [1.6, 1.6, 0.0, 1.6, 1.6, 0.0], 0.0)
	var mp: Array[Vector2] = []
	for a: Array in rf["minjun_route"]:
		mp.append(_v(a))
	_route(script, "roof", "minjun", mp, [2.2, 0.0, 1.0, 0.0], 0.8)


func _person(script: GDScript, area: String, look: String, start: Vector2, list: Array) -> Node2D:
	var w := Node2D.new()
	w.set_script(script)
	(_areas[area]["sort"] as Node2D).add_child(w)
	w.call("use_big_sheet", 1.5 if _big else 1.0)
	w.set("speed", 76.0 if _big else 62.0)
	var steps: Array[Dictionary] = []
	for s: Dictionary in list:
		steps.append(s)
	w.call("setup_steps", load(PL + look + ("_x15" if _big else "") + ".png"), 0, start, steps)
	_people.append(w)
	return w


func _route(script: GDScript, area: String, look: String, pts: Array[Vector2], waits: Array[float], start_wait: float) -> void:
	var w := Node2D.new()
	w.set_script(script)
	(_areas[area]["sort"] as Node2D).add_child(w)
	w.call("use_big_sheet", 1.5 if _big else 1.0)
	w.set("speed", 48.0 if _big else 40.0)
	w.call("setup", load(PL + look + ("_x15" if _big else "") + ".png"), 0, pts, waits, start_wait)
	_people.append(w)


func _build_air() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	layer.scale = Vector2(2, 2)
	add_child(layer)
	_rain = _particles(Vector2(250, -8), 260, 0.45, Vector2(270, 4), Vector2(-0.2, 1.0), 2.0, 560.0, 660.0, Vector2.ZERO)
	_rain.preprocess = 0.5
	_rain.texture = _streak_texture()
	_rain.particle_flag_align_y = true
	_rain.color = Color(0.62, 0.70, 0.80, 0.5)
	_rain.emitting = false
	layer.add_child(_rain)
	_splash = _particles(Vector2(240, 145), 70, 0.18, Vector2(236, 125), Vector2(0, -1), 60.0, 6.0, 14.0, Vector2(0, 60))
	_splash.texture = _pixel_texture(2, 1)
	_splash.color = Color(0.70, 0.78, 0.86, 0.6)
	_splash.emitting = false
	layer.add_child(_splash)
	# wind-blown sand across the roof, and dust hanging in the light indoors
	_dust = _particles(Vector2(500, 135), 160, 3.2, Vector2(4, 140), Vector2(-1.0, 0.08), 6.0, 120.0, 190.0, Vector2(0, 6))
	_dust.preprocess = 3.0
	_dust.texture = _pixel_texture(2, 1)
	_dust.color_ramp = _ramp(Color(0.86, 0.76, 0.56, 0.0), Color(0.80, 0.70, 0.50, 0.55))
	layer.add_child(_dust)
	var sw := _v(data["inside"]["sand_window"])
	_motes = _particles(sw + Vector2(-20, 50), 70, 5.0, Vector2(70, 50), Vector2(0.3, 1.0), 40.0, 2.0, 6.0, Vector2(0, 1))
	_motes.preprocess = 5.0
	_motes.color = Color(0.95, 0.88, 0.70, 0.45)
	layer.add_child(_motes)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	layer.scale = Vector2(2, 2)
	add_child(layer)
	_vignette = ColorRect.new()
	_vignette.size = Vector2(480, 270)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://demo/mood/vignette.gdshader")
	_vignette.material = mat
	layer.add_child(_vignette)
	var panel := _panel(Color(0.07, 0.075, 0.086), Color(0.31, 0.31, 0.30))
	panel.position = Vector2(4, 252)
	layer.add_child(panel)
	_clock = _label("", Color(0.84, 0.82, 0.75))
	panel.add_child(_clock)
	var pp := _panel(Color(0.07, 0.075, 0.086), Color(0.42, 0.34, 0.22))
	pp.position = Vector2(4, 236)
	layer.add_child(pp)
	_place = _label("", Color(1.0, 0.88, 0.62))
	pp.add_child(_place)
	var qp := _panel(Color(0.07, 0.075, 0.086), Color(0.42, 0.34, 0.22))
	qp.position = Vector2(330, 206)
	qp.custom_minimum_size = Vector2(146, 0)
	layer.add_child(qp)
	_queue = _label("", Color(0.84, 0.82, 0.75))
	qp.add_child(_queue)
	_tag = _label("", Color(1.0, 0.92, 0.72))
	_tag.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.06))
	_tag.add_theme_constant_override("outline_size", 2)
	_tag.visible = false
	layer.add_child(_tag)
	_fade = ColorRect.new()
	_fade.size = Vector2(480, 270)
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)


# ------------------------------------------------------------------ story cues

func _on_cue(name: String) -> void:
	var door := _v(data["inside"]["door"])
	match name:
		"knock":
			_show_tag("똑똑… 누군가 문을 두드린다", door + Vector2(-96, -10))
		"open":
			_door_open.visible = true
			for p in _people:
				p.call("release", "open")
		"joined":
			_crew = 3
			_show_tag("서연, 민준이 합류했다 (생존자 3명)", door + Vector2(-150, 64), 2.6)
		"signal":
			_show_tag("통신탑: 주변에 신호를 보낸다", _v(data["roof"]["radio"]) + Vector2(-80, -60), 2.4)
		"reply":
			_replied = true
			_show_tag("무전: \"여기 둘 더 있다. 내일 찾아가겠다\"", _v(data["roof"]["radio"]) + Vector2(-190, -60), 4.0)


func _on_hammer() -> void:
	if t < SWITCH:
		_sparks.restart()
		_sparks.emitting = true


func _show_tag(text: String, at: Vector2, secs: float = 1.8) -> void:
	_tag.text = text
	_tag_at = at
	_tag.position = at
	_tag.visible = true
	_tag_left = secs


# ------------------------------------------------------------------ timeline

func _process(delta: float) -> void:
	t += delta
	_apply(delta)
	if Input.is_key_pressed(KEY_R):
		get_tree().reload_current_scene()


func _apply(delta: float) -> void:
	var on_roof := t >= SWITCH
	_follow(_hero_roof if on_roof else _hero, delta, absf(t - SWITCH) < 0.05 or t < 0.05)
	(_areas["inside"]["world"] as Node2D).visible = not on_roof
	(_areas["inside"]["glow"] as Node2D).visible = not on_roof
	(_areas["roof"]["world"] as Node2D).visible = on_roof
	(_areas["roof"]["glow"] as Node2D).visible = on_roof
	for p in _people:
		p.set_process(p.get_parent() == _areas["roof" if on_roof else "inside"]["sort"])
	_fade.color.a = clampf(1.0 - absf(t - SWITCH) / 0.8, 0.0, 1.0)
	# light: a dim indoor afternoon; on the roof dusk into night
	var n := smoothstep(SWITCH, SWITCH + 8.0, t) if on_roof else 0.0
	_modulate.color = INSIDE_LIGHT if not on_roof else DUSK.lerp(NIGHT, n)
	for d: Dictionary in _lights:
		var light: PointLight2D = d["light"]
		var s := float(d["seed"])
		var f := float(d["flicker"])
		var wobble := sin(t * 11.0 + s) * 0.5 + sin(t * 23.0 + s * 2.0) * 0.3 + sin(t * 4.1 + s) * 0.2
		var lit := 0.75 if d["area"] == "inside" else lerpf(0.4, 1.0, n)
		light.energy = float(d["energy"]) * lit * (1.0 + f * wobble)
		if bool(d["blink"]):
			light.energy *= 1.0 if fmod(t, 1.2) < 0.5 else 0.15
	for w in _window_lights:
		w.energy = 0.55
	if _tag_left > 0.0:
		_tag_left -= delta
		_tag.visible = _tag_left > 0.0
	_dust.emitting = on_roof
	_dust.visible = on_roof
	_motes.visible = not on_roof
	var raining := t > SWITCH + 6.0
	_rain.emitting = raining
	_splash.emitting = raining
	_rain.modulate.a = smoothstep(SWITCH + 6.0, SWITCH + 8.5, t) * 0.8
	_splash.modulate.a = _rain.modulate.a
	(_vignette.material as ShaderMaterial).set_shader_parameter("strength", 0.28 if not on_roof else lerpf(0.22, 0.5, n))
	var minutes := 15 * 60 + 10 + int(t / SWITCH * 50.0) if not on_roof else 18 * 60 + 40 + int((t - SWITCH) / (LENGTH - SWITCH) * 110.0)
	var weather := "비" if raining else ("모래바람" if on_roof else "흐림")
	_clock.text = "DAY 2   %02d:%02d   %s   생존자 %d" % [floori(minutes / 60.0), minutes % 60, weather, _crew]
	_place.text = "옥상 — 빗물 · 통신탑 · 텃밭" if on_roof else "7층 — 생활 · 제작"
	_queue.text = _queue_text(on_roof)


## Close-up: keep the hero in view, inside the 480x270 area; tags stay pinned to the world.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_to = minf(4.0, _zoom_to + 1.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_to = maxf(2.0, _zoom_to - 1.0)
			if _zoom_to <= 2.0:
				_pan = Vector2.ZERO
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			_pan -= mm.relative / _cam.zoom.x
	elif event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_SPACE:
		_pan = Vector2.ZERO             # back to the hero


func _follow(who: Node2D, delta: float, snap: bool) -> void:
	var z := move_toward(_cam.zoom.x, _zoom_to, delta * 4.0)
	_cam.zoom = Vector2(z, z)
	var half := Vector2(960, 540) / _cam.zoom / 2.0
	var target := (who.position + Vector2(0, -12) + _pan).clamp(half, Vector2(480, 270) - half)
	_cam.position = target if snap else _cam.position.lerp(target, 1.0 - exp(-delta * 3.0))
	if _tag.visible:
		var p := (_tag_at - _cam.position) * _cam.zoom.x / 2.0 + Vector2(240, 135)
		p.x = clampf(p.x, 4.0, 476.0 - _tag.size.x)
		p.y = clampf(p.y, 4.0, 200.0)
		_tag.position = p


func _queue_text(on_roof: bool) -> String:
	if not on_roof:
		return "주인공 할 일\n▶ 쇠파이프  %s\n  붕대 ×2\n  화분 상자" % _bar(t / SWITCH)
	var water := 3 + int(maxf(0.0, t - SWITCH - 5.0) * 0.6)
	var lines := PackedStringArray(["옥상"])
	lines.append("▶ 통신탑 신호 (주인공)" + ("  응답!" if _replied else ""))
	lines.append("▶ 텃밭 물 주기 (서연)")
	lines.append("▶ 빗물 %d / 12 L (민준)" % min(water, 12))
	lines.append("  토마토 수확까지 2일")
	return "\n".join(lines)


func _bar(p: float) -> String:
	var full := int(round(clampf(p, 0.0, 1.0) * 10.0))
	return "■".repeat(full) + "□".repeat(10 - full)


# ------------------------------------------------------------------ helpers

func _v(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func _particles(pos: Vector2, amount: int, life: float, extents: Vector2, dir: Vector2, spread: float,
		vmin: float, vmax: float, gravity: Vector2) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = life
	p.texture = _pixel_texture(1, 1)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = extents
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = gravity
	return p


func _ramp(a: Color, b: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	return g


func _light_texture() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.8, 0.8, 0.8, 1), Color(0.25, 0.25, 0.25, 1), Color(0, 0, 0, 1)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	return tex


func _pixel_texture(w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return ImageTexture.create_from_image(img)


func _streak_texture() -> ImageTexture:
	var img := Image.create(1, 5, false, Image.FORMAT_RGBA8)
	for y in 5:
		img.set_pixel(0, y, Color(1, 1, 1, 0.25 + 0.15 * float(y)))
	return ImageTexture.create_from_image(img)


func _panel(bg: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 2
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	return p


func _label(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", color)
	return l
