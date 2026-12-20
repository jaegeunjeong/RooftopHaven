extends Node2D
## Engine mood demo v2 (stage 3, task 3.1.1). Not part of the game.
## The rooftop sits in the middle of the city: the street far below, lower neighbour
## roofs and our building's facade, with a slow camera drift for parallax depth.
## The hero (the crafter) hammers at the workbench, hands an iron pipe to Harin,
## who leaves on an expedition, then goes back to work while night falls.
## Infected shamble along the street at night. 18 s timeline, then holds. R restarts.
##
## Record:  godot --path . --write-movie out/f.png --fixed-fps 30 --quit-after 540 res://demo/mood/mood_city.tscn
## M1 comparison (2026-12-13): add `-- --art=pixellab` to swap in the PixelLab hero, workbench,
## rain collector and campfire (tidied by tools/mockup/pixellab_prep.py into assets/ai_trial/m1,
## which stays out of git) on a roof drawn without those three (art_c/roof.png).
## 960x540 demo (2026-12-13): `-- --wide` shows the same scene at 960x540 with more city
## round it (art_w, from scene_b_export.py --wide --no-pl-props) and the PixelLab sprites.
## To record it at 960x540, put an override.cfg next to project.godot for the run (viewport
## and window 960x540; the movie writer takes the size from the project settings).

const ART := "res://demo/mood/art_b/"
const ART_C := "res://demo/mood/art_c/"
const ART_W := "res://demo/mood/art_w/"
const PL := "res://assets/ai_trial/m1/"
const LENGTH := 18.0

const DAY := Color(1.0, 1.0, 0.96)
const DUSK := Color(0.98, 0.72, 0.56)
const NIGHT := Color(0.26, 0.30, 0.44)

var t: float = 0.0
var data: Dictionary = {}

var _modulate: CanvasModulate
var _layers: Dictionary = {}               # name -> {"world": Node2D, "glow": Node2D, "factor": float}
var _lights: Array[Dictionary] = []        # {"light", "energy", "flicker", "seed", "base_pos", "always"}
var _bulb_lights: Array[PointLight2D] = []
var _bulb_dots: Node2D
var _bulbs: Array[Vector2] = []
var _emissive: Array[Sprite2D] = []
var _flame: Sprite2D
var _sparks: CPUParticles2D
var _rain: CPUParticles2D
var _splash: CPUParticles2D
var _fog: ColorRect
var _vignette: ColorRect
var _clock: Label
var _queue: Label
var _alert: PanelContainer
var _tag: Label
var _tag_left: float = 0.0
var _pipe: Sprite2D
var _pipe_from := Vector2.ZERO
var _pipe_to := Vector2.ZERO
var _pipe_t: float = -1.0
var _hero: Node2D
var _runner: Node2D
var _infected: Array[Dictionary] = []      # {"node", "from", "to", "speed", "start"}
var _font: FontFile
var _flame_timer: float = 0.0
var _queue_phase: int = 0
var _rng := RandomNumberGenerator.new()
var _wide: bool = "--wide" in OS.get_cmdline_user_args()
var _pl: bool = (_wide or "--art=pixellab" in OS.get_cmdline_user_args()) and ResourceLoader.exists(PL + "hero.png")
var _screen := Vector2(960, 540) if _wide else Vector2(640, 360)
var _ofs := Vector2.ZERO       # where scene coord (0, 0) sits on screen
var _pl_fire: Sprite2D


func _ready() -> void:
	if get_tree().root.content_scale_size.x != 640 and not "--wide" in OS.get_cmdline_user_args():
		get_tree().root.content_scale_size = Vector2i(640, 360)   # these demos were made for 640x360
	_rng.seed = 7
	if _wide:
		get_tree().root.content_scale_size = Vector2i(960, 540)
		var fits := DisplayServer.screen_get_size().x >= 1920 and DisplayServer.screen_get_size().y >= 1080
		get_window().size = Vector2i(1920, 1080) if fits else Vector2i(960, 540)
	data = JSON.parse_string(FileAccess.get_file_as_string((ART_W if _wide else ART) + "scene.json"))
	var o: Array = data.get("offset", [0, 0])
	_ofs = Vector2(float(o[0]), float(o[1]))
	_font = load("res://demo/mood/art/Galmuri7.ttf")
	_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	_font.hinting = TextServer.HINTING_NONE
	_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	_modulate = CanvasModulate.new()
	add_child(_modulate)
	var glow_layer := CanvasLayer.new()
	glow_layer.layer = 1
	add_child(glow_layer)
	var par: Dictionary = data["parallax"]
	for name: String in ["street", "neighbours", "roof"]:
		var world := Node2D.new()
		world.z_index = ["street", "neighbours", "roof"].find(name) * 10 - 30
		add_child(world)
		var glow := Node2D.new()
		glow_layer.add_child(glow)
		_layers[name] = {"world": world, "glow": glow, "factor": float(par[name])}
		var m := float(data["margin"])
		var spr := Sprite2D.new()
		spr.texture = load(_art_dir(name) + name + ".png")
		spr.centered = false
		spr.position = Vector2(-m, -m) - _ofs
		world.add_child(spr)
		var em := Sprite2D.new()
		em.texture = load(_art_dir(name) + name + "_emissive.png")
		em.centered = false
		em.position = Vector2(-m, -m) - _ofs
		glow.add_child(em)
		_emissive.append(em)
	_build_lights()
	if _pl:
		_build_pl_props()
	_build_people()
	_build_infected()
	_build_glow_bits()
	_build_air_layer()
	_build_hud()
	_apply(0.0)


# ------------------------------------------------------------------ build

func _art_dir(name: String) -> String:
	if _wide:
		return ART_W
	return ART_C if _pl and name == "roof" else ART


func _world(name: String) -> Node2D:
	return _layers[name]["world"]


func _glow(name: String) -> Node2D:
	return _layers[name]["glow"]


func _build_lights() -> void:
	var tex := _light_texture()
	for r: Array in data["occluders"]:
		var occ := LightOccluder2D.new()
		var poly := OccluderPolygon2D.new()
		var x := float(r[0])
		var y := float(r[1])
		var w := float(r[2])
		var h := float(r[3])
		poly.polygon = PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])
		occ.occluder = poly
		_world("roof").add_child(occ)
	for pair: Array in [["lights", "roof", false], ["street_lights", "street", true], ["neighbour_lights", "neighbours", true]]:
		for l: Dictionary in data[pair[0]]:
			var p := PointLight2D.new()
			p.texture = tex
			var pos: Array = l["pos"]
			p.position = Vector2(float(pos[0]), float(pos[1]))
			p.texture_scale = float(l["radius"]) * 2.0 / 128.0
			var c: Array = l["color"]
			p.color = Color(float(c[0]), float(c[1]), float(c[2]))
			p.energy = 0.0
			p.shadow_enabled = bool(l.get("shadow", false))
			p.shadow_color = Color(0, 0, 0, 0.6)
			p.shadow_filter = Light2D.SHADOW_FILTER_NONE
			_world(pair[1]).add_child(p)
			_lights.append({"light": p, "energy": float(l["energy"]), "flicker": float(l["flicker"]),
					"seed": _rng.randf() * 100.0, "base_pos": p.position, "always": pair[2]})
	for b: Array in data["bulbs"]:
		_bulbs.append(Vector2(float(b[0]), float(b[1])))
	var i := 0
	while i < _bulbs.size():
		var group := _bulbs.slice(i, min(i + 3, _bulbs.size()))
		var mid := Vector2.ZERO
		for v: Vector2 in group:
			mid += v
		mid /= float(group.size())
		var p := PointLight2D.new()
		p.texture = tex
		p.position = mid + Vector2(0, 6)
		p.texture_scale = 60.0 / 128.0
		p.color = Color(1.0, 0.82, 0.52)
		p.energy = 0.0
		_world("roof").add_child(p)
		_bulb_lights.append(p)
		i += 3


func _build_people() -> void:
	var sheet: Texture2D = load(ART + "survivors.png")
	var script: GDScript = load("res://demo/mood/walker.gd")
	var door: Array = data["door"]
	var door_pos := Vector2(float(door[0]), float(door[1]) + 10)
	# hero: hammer at the bench, hand the pipe to Harin, back to work
	_hero = _walker(script)
	var hero_steps: Array[Dictionary] = [
		{"work": 3.6}, {"cue": "pipe_done"}, {"wait": 0.3, "col": 0},
		{"go": Vector2(234, 132)}, {"wait": 0.2, "col": 2},
		{"cue": "hand"}, {"wait": 1.2, "col": 2},
		{"go": Vector2(234, 114)}, {"wait": 0.2, "col": 1}, {"cue": "next_job"},
		{"work": 30.0},
	]
	if _pl:
		_hero.call("use_big_sheet")
		_hero.call("setup_steps", load(PL + "hero.png"), 0, Vector2(234, 114), hero_steps)
	else:
		_hero.call("setup_steps", sheet, 0, Vector2(234, 114), hero_steps)
	_hero.connect("cue", _on_cue)
	_hero.connect("hammer", _on_hammer)
	# Harin (runner): waits for the pipe, then leaves through the stairwell door
	_runner = _walker(script)
	var runner_steps: Array[Dictionary] = [
		{"wait": 3.9, "col": 1}, {"go": Vector2(254, 132)}, {"wait": 1.8, "col": 2, "flip": true},
		{"cue": "leave"}, {"go": Vector2(200, 132)}, {"go": Vector2(door_pos.x, 132)}, {"go": door_pos},
		{"wait": 0.2, "col": 1}, {"fade": 0.6},
	]
	_runner.call("setup_steps", sheet, 1, Vector2(254, 150), runner_steps)
	_runner.connect("cue", _on_cue)
	# Seoyeon (nurse) and the civilian guard walk their rounds
	var nurse := _walker(script)
	var npts: Array[Vector2] = [Vector2(440, 142), Vector2(440, 178), Vector2(380, 180), Vector2(380, 252), Vector2(440, 252), Vector2(440, 178)]
	var nwait: Array[float] = [2.0, 0.0, 1.2, 0.0, 0.0, 0.0]
	nurse.call("setup", sheet, 2, npts, nwait, 0.0)
	var guard := _walker(script)
	var gpts: Array[Vector2] = [Vector2(424, 196), Vector2(424, 272), Vector2(510, 272), Vector2(424, 272)]
	var gwait: Array[float] = [1.5, 0.0, 2.0, 0.0]
	guard.call("setup", sheet, 3, gpts, gwait, 1.0)


## PixelLab workbench, rain collector and campfire, feet where the drawn ones stood.
func _build_pl_props() -> void:
	for p: Array in [["workbench", Vector2(235, 106)], ["rain_collector", Vector2(496, 106)], ["campfire", Vector2(330, 212)]]:
		var s := Sprite2D.new()
		s.texture = load(PL + String(p[0]) + ".png")
		s.centered = false
		var size: Vector2 = s.texture.get_size()
		s.position = (p[1] as Vector2) - Vector2(floorf(size.x / 2.0), size.y)
		_world("roof").add_child(s)
		if p[0] == "campfire":
			_pl_fire = s


func _walker(script: GDScript) -> Node2D:
	var w := Node2D.new()
	w.set_script(script)
	_world("roof").add_child(w)
	return w


func _build_infected() -> void:
	var tex: Texture2D = load(ART + "infected.png")
	var k := 0
	for path: Array in data["infected_paths"]:
		for j in 2:
			var s := Sprite2D.new()
			s.texture = tex
			s.hframes = 2
			s.centered = false
			s.offset = Vector2(-4, -9)
			s.visible = false
			_world("street").add_child(s)
			var a: Array = path[0]
			var b: Array = path[1]
			_infected.append({"node": s, "from": Vector2(float(a[0]), float(a[1])), "to": Vector2(float(b[0]), float(b[1])),
					"speed": 7.0 + float(k % 3) * 2.0, "start": 9.0 + float(k) * 0.9 + float(j) * 2.5})
			k += 1


func _build_glow_bits() -> void:
	var roof := _glow("roof")
	_bulb_dots = Node2D.new()
	_bulb_dots.draw.connect(_draw_bulbs)
	roof.add_child(_bulb_dots)
	var cf: Array = data["campfire"]
	var fire := Vector2(float(cf[0]), float(cf[1]))
	_flame = Sprite2D.new()
	_flame.texture = load(ART + "flame.png")
	_flame.hframes = 4
	_flame.centered = false
	_flame.position = fire + Vector2(-5, -15)
	roof.add_child(_flame)
	var embers := _particles(fire + Vector2(0, -8), 36, 2.2, Vector2(4, 1), Vector2(0, -1), 25.0, 10.0, 34.0, Vector2(6, -6))
	embers.preprocess = 2.0
	embers.color_ramp = _ramp(Color(1.0, 0.85, 0.45, 1.0), Color(1.0, 0.35, 0.1, 0.0))
	roof.add_child(embers)
	_sparks = _particles(Vector2(236, 84), 10, 0.35, Vector2(2, 1), Vector2(0, -1), 70.0, 20.0, 45.0, Vector2(0, 160))
	_sparks.one_shot = true
	_sparks.explosiveness = 1.0
	_sparks.emitting = false
	_sparks.color_ramp = _ramp(Color(1.0, 0.95, 0.7, 1.0), Color(1.0, 0.6, 0.2, 0.0))
	roof.add_child(_sparks)
	var car: Array = data["street_lights"][0]["pos"]
	var smoke := _particles(Vector2(float(car[0]), float(car[1])), 14, 3.0, Vector2(4, 2), Vector2(0.3, -1), 20.0, 4.0, 10.0, Vector2(2, -2))
	smoke.preprocess = 3.0
	smoke.color_ramp = _ramp(Color(1.0, 0.55, 0.2, 0.9), Color(1.0, 0.3, 0.1, 0.0))
	_glow("street").add_child(smoke)
	_pipe = Sprite2D.new()
	_pipe.texture = load(ART + "pipe.png")
	_pipe.visible = false
	_world("roof").add_child(_pipe)
	_pipe.z_index = 5


func _build_air_layer() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	_fog = ColorRect.new()
	_fog.size = _screen
	_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://demo/mood/fog.gdshader")
	mat.set_shader_parameter("noise_a", _noise(3, 0.010))
	mat.set_shader_parameter("noise_b", _noise(11, 0.022))
	_fog.material = mat
	layer.add_child(_fog)
	var k := _screen.x / 640.0
	_rain = _particles(Vector2(360, -10) * k, int(340 * k * k), 0.5, Vector2(380, 4) * k, Vector2(-0.22, 1.0), 2.0, 640.0, 760.0, Vector2.ZERO)
	_rain.preprocess = 0.5
	_rain.texture = _streak_texture()
	_rain.particle_flag_align_y = true
	_rain.color = Color(0.62, 0.70, 0.80, 0.55)
	_rain.emitting = false
	layer.add_child(_rain)
	_splash = _particles(_screen / 2.0, int(80 * k * k), 0.18, _screen / 2.0, Vector2(0, -1), 60.0, 6.0, 14.0, Vector2(0, 60))
	_splash.texture = _pixel_texture(2, 1)
	_splash.color = Color(0.70, 0.78, 0.86, 0.6)
	_splash.emitting = false
	layer.add_child(_splash)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_vignette = ColorRect.new()
	_vignette.size = _screen
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://demo/mood/vignette.gdshader")
	_vignette.material = mat
	layer.add_child(_vignette)
	var panel := _panel(Color(0.07, 0.075, 0.086), Color(0.31, 0.31, 0.30))
	panel.position = Vector2(6, 4)
	layer.add_child(panel)
	_clock = _label("", Color(0.84, 0.82, 0.75))
	panel.add_child(_clock)
	var qp := _panel(Color(0.07, 0.075, 0.086), Color(0.42, 0.34, 0.22))
	qp.position = Vector2(_screen.x - 170, 4)
	qp.custom_minimum_size = Vector2(164, 0)
	layer.add_child(qp)
	_queue = _label("", Color(0.84, 0.82, 0.75))
	qp.add_child(_queue)
	_alert = _panel(Color(0.16, 0.06, 0.055), Color(0.78, 0.34, 0.26))
	_alert.position = Vector2(372, 332) + (_screen - Vector2(640, 360))
	_alert.add_child(_label("경비: 거리에서 감염체가 몰려온다", Color(0.94, 0.78, 0.70)))
	_alert.modulate.a = 0.0
	layer.add_child(_alert)
	_tag = _label("", Color(1.0, 0.92, 0.72))
	_tag.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.06))
	_tag.add_theme_constant_override("outline_size", 2)
	_tag.visible = false
	layer.add_child(_tag)


# ------------------------------------------------------------------ story cues

func _on_cue(name: String) -> void:
	match name:
		"pipe_done":
			_queue_phase = 1
		"hand":
			_pipe_from = _hero.position + Vector2(4, -12)
			_pipe_to = _runner.position + Vector2(-4, -12)
			_pipe_t = 0.0
			_pipe.visible = true
			_show_tag("쇠파이프 → 하린", _hero.position + Vector2(-30, -40))
		"leave":
			_show_tag("하린: 편의점 다녀올게요", _runner.position + Vector2(-40, -40))
		"next_job":
			_queue_phase = 2


func _on_hammer() -> void:
	_sparks.restart()
	_sparks.emitting = true


func _show_tag(text: String, at: Vector2) -> void:
	_tag.text = text
	_tag.position = at + _offset("roof")
	_tag.visible = true
	_tag_left = 1.8


# ------------------------------------------------------------------ timeline

func _process(delta: float) -> void:
	t += delta
	_apply(delta)
	if Input.is_key_pressed(KEY_R):
		get_tree().reload_current_scene()


func _offset(name: String) -> Vector2:
	var drift := Vector2(sin(t * 0.33) * 10.0, sin(t * 0.21 + 1.0) * 4.0)
	var f := float(_layers[name]["factor"])
	return (drift * f).round() + _ofs


## 0-4 s day, 4-9 s dusk into night, 10 s rain, 9-18 s infected on the street, 13.5 s alert.
func _apply(delta: float) -> void:
	for name: String in _layers:
		var off := _offset(name)
		(_layers[name]["world"] as Node2D).position = off
		(_layers[name]["glow"] as Node2D).position = off
	var n := smoothstep(4.0, 9.0, t)
	var col: Color
	if n < 0.5:
		col = DAY.lerp(DUSK, smoothstep(0.0, 0.5, n))
	else:
		col = DUSK.lerp(NIGHT, smoothstep(0.5, 1.0, n))
	_modulate.color = col
	var lit := smoothstep(5.5, 8.5, t)
	for d: Dictionary in _lights:
		var light: PointLight2D = d["light"]
		var s := float(d["seed"])
		var f := float(d["flicker"])
		var wobble := sin(t * 11.0 + s) * 0.5 + sin(t * 23.0 + s * 2.0) * 0.3 + sin(t * 4.1 + s) * 0.2
		var on := lerpf(0.35, 1.0, lit) if bool(d["always"]) else lit
		light.energy = float(d["energy"]) * on * (1.0 + f * wobble)
		if f > 0.15:
			var bp: Vector2 = d["base_pos"]
			light.position = bp + Vector2(round(sin(t * 9.0 + s)), round(cos(t * 7.0 + s) * 0.6))
	for i in _bulb_lights.size():
		var on := 1.0 if t > 7.0 + float(i) * 0.18 else 0.0
		_bulb_lights[i].energy = 0.55 * on * lit
	_bulb_dots.queue_redraw()
	for em in _emissive:
		em.modulate.a = lerpf(0.35, 1.0, lit)
	if _pl:
		_flame.visible = false
		_pl_fire.modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.25, 1.05, 0.85), 0.5 + 0.5 * sin(t * 13.0))
	_flame_timer -= delta
	if _flame_timer <= 0.0:
		_flame.frame = (_flame.frame + 1 + _rng.randi_range(0, 2)) % 4
		_flame_timer = 0.09
	# hand-over: the pipe arcs from the hero to Harin
	if _pipe_t >= 0.0:
		_pipe_t += delta / 0.6
		var k := clampf(_pipe_t, 0.0, 1.0)
		_pipe.position = _pipe_from.lerp(_pipe_to, k) + Vector2(0, -sin(k * PI) * 8.0)
		if _pipe_t >= 1.0:
			_pipe.visible = false
			_pipe_t = -1.0
	if _tag_left > 0.0:
		_tag_left -= delta
		_tag.visible = _tag_left > 0.0
	# infected shamble along the street at night
	for z: Dictionary in _infected:
		var node: Sprite2D = z["node"]
		var since := t - float(z["start"])
		node.visible = since > 0.0
		if since > 0.0:
			var from: Vector2 = z["from"]
			var to: Vector2 = z["to"]
			var dist := from.distance_to(to)
			var k := fposmod(since * float(z["speed"]), dist) / dist
			node.position = from.lerp(to, k).round()
			node.frame = int(since * 3.0) % 2
			node.flip_h = to.x < from.x
	var raining := t > 10.0
	_rain.emitting = raining
	_splash.emitting = raining
	_rain.modulate.a = smoothstep(10.0, 12.5, t)
	_splash.modulate.a = _rain.modulate.a
	var mat := _fog.material as ShaderMaterial
	var roof: Array = data["roof"]
	var ro := _offset("roof")
	mat.set_shader_parameter("roof_rect", Vector4(float(roof[0]) + ro.x, float(roof[1]) - 12.0 + ro.y, float(roof[2]) + ro.x, float(roof[3]) + 8.0 + ro.y))
	mat.set_shader_parameter("time_s", t)
	mat.set_shader_parameter("density", lerpf(0.2, 0.34, n) + 0.06 * _rain.modulate.a)
	mat.set_shader_parameter("fog_color", Color(0.69, 0.70, 0.69).lerp(Color(0.20, 0.24, 0.30), n))
	(_vignette.material as ShaderMaterial).set_shader_parameter("strength", lerpf(0.16, 0.48, n))
	var minutes := 15 * 60 + int(t / LENGTH * (8.0 * 60.0 + 40.0))
	minutes = min(minutes, 23 * 60 + 40)
	var weather := "비" if raining else "맑음"
	_clock.text = "DAY 6   %02d:%02d   %s   사기 54   흔적 7" % [floori(minutes / 60.0), minutes % 60, weather]
	_queue.text = _queue_text()
	var a := smoothstep(13.5, 14.0, t)
	_alert.modulate.a = a * (0.75 + 0.25 * sin(t * 8.0))


func _queue_text() -> String:
	var lines := PackedStringArray(["주인공 할 일"])
	if _queue_phase == 0:
		lines.append("▶ 쇠파이프 (하린)  " + _bar(0.55 + t / 3.6 * 0.45))
		lines.append("  방수 판초 (서연)")
		lines.append("  붕대 ×2")
	elif _queue_phase == 1:
		lines.append("✔ 쇠파이프 → 하린")
		lines.append("  방수 판초 (서연)")
		lines.append("  붕대 ×2")
	else:
		lines.append("▶ 방수 판초 (서연)  " + _bar((t - 6.5) / 14.0))
		lines.append("  붕대 ×2")
		lines.append("  못 판자")
	return "\n".join(lines)


func _bar(p: float) -> String:
	var full := int(round(clampf(p, 0.0, 1.0) * 10.0))
	return "■".repeat(full) + "□".repeat(10 - full)


func _draw_bulbs() -> void:
	var lit := smoothstep(5.5, 8.5, t)
	for i in _bulbs.size():
		var on := t > 7.0 + floorf(float(i) / 3.0) * 0.18
		var c := Color(1.0, 0.86, 0.55) if on and lit > 0.0 else Color(0.35, 0.33, 0.28)
		_bulb_dots.draw_rect(Rect2(_bulbs[i] + Vector2(0, -1), Vector2(1, 2)), c)


# ------------------------------------------------------------------ helpers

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


func _noise(seed_value: int, freq: float) -> NoiseTexture2D:
	var fn := FastNoiseLite.new()
	fn.seed = seed_value
	fn.frequency = freq
	fn.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.noise = fn
	tex.width = 256
	tex.height = 256
	tex.seamless = true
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
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	return p


func _label(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", color)
	return l
