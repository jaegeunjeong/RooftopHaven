extends Node2D
## Engine mood demo (stage 3, task 3.1.1). Not part of the game.
## Puts the option-A mockup art into Godot and adds what a still image can't:
## 2D lights and shadows, a flickering campfire, day -> dusk -> night colour,
## drifting fog, rain, embers and walking survivors. Runs an 18 s timeline,
## then holds the night. R restarts.
##
## Record:  godot --path . --write-movie out/frame.png --fixed-fps 30 --quit-after 540 res://demo/mood/mood_demo.tscn

const ART := "res://demo/mood/art/"
const LENGTH := 18.0

const DAY := Color(1.0, 1.0, 0.96)
const DUSK := Color(0.98, 0.72, 0.56)
const NIGHT := Color(0.26, 0.30, 0.44)

var t: float = 0.0
var data: Dictionary = {}

var _modulate: CanvasModulate
var _lights: Array[Dictionary] = []      # {"light", "energy", "flicker", "seed", "base_pos"}
var _bulb_lights: Array[PointLight2D] = []
var _bulb_dots: Node2D
var _bulbs: Array[Vector2] = []
var _emissive: Sprite2D
var _flame: Sprite2D
var _embers: CPUParticles2D
var _rain: CPUParticles2D
var _splash: CPUParticles2D
var _fog: ColorRect
var _vignette: ColorRect
var _clock: Label
var _alert: PanelContainer
var _font: FontFile
var _flame_timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if get_tree().root.content_scale_size.x != 640 and not "--wide" in OS.get_cmdline_user_args():
		get_tree().root.content_scale_size = Vector2i(640, 360)   # these demos were made for 640x360
	_rng.seed = 7
	data = JSON.parse_string(FileAccess.get_file_as_string(ART + "scene.json"))
	_font = load(ART + "Galmuri7.ttf")
	_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	_font.hinting = TextServer.HINTING_NONE
	_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	_build_world()
	_build_glow_layer()
	_build_air_layer()
	_build_hud()
	_apply(0.0)


# ------------------------------------------------------------------ build

func _build_world() -> void:
	_modulate = CanvasModulate.new()
	add_child(_modulate)
	var roof := Sprite2D.new()
	roof.texture = load(ART + "roof_albedo.png")
	roof.centered = false
	roof.z_index = -10
	add_child(roof)
	for r: Array in data["occluders"]:
		var occ := LightOccluder2D.new()
		var poly := OccluderPolygon2D.new()
		var x := float(r[0])
		var y := float(r[1])
		var w := float(r[2])
		var h := float(r[3])
		poly.polygon = PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])
		occ.occluder = poly
		add_child(occ)
	var tex := _light_texture()
	for l: Dictionary in data["lights"]:
		var p := PointLight2D.new()
		p.texture = tex
		var pos: Array = l["pos"]
		p.position = Vector2(float(pos[0]), float(pos[1]))
		p.texture_scale = float(l["radius"]) * 2.0 / 128.0
		var c: Array = l["color"]
		p.color = Color(float(c[0]), float(c[1]), float(c[2]))
		p.energy = 0.0
		p.shadow_enabled = bool(l["shadow"])
		p.shadow_color = Color(0, 0, 0, 0.6)
		p.shadow_filter = Light2D.SHADOW_FILTER_NONE
		p.blend_mode = Light2D.BLEND_MODE_ADD
		add_child(p)
		_lights.append({"light": p, "energy": float(l["energy"]), "flicker": float(l["flicker"]),
				"seed": _rng.randf() * 100.0, "base_pos": p.position})
	# string bulbs: one light per three bulbs keeps the light count low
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
		p.texture_scale = 64.0 / 128.0
		p.color = Color(1.0, 0.82, 0.52)
		p.energy = 0.0
		add_child(p)
		_bulb_lights.append(p)
		i += 3
	_add_walkers()


func _add_walkers() -> void:
	var sheet: Texture2D = load(ART + "survivors.png")
	var script: GDScript = load("res://demo/mood/walker.gd")
	# feet positions; chosen to stay on open floor
	var routes: Array = [
		[0, [Vector2(214, 114), Vector2(214, 162), Vector2(150, 162), Vector2(150, 236), Vector2(214, 236), Vector2(214, 162)],
				[2.5, 0.0, 0.0, 1.2, 0.0, 0.0], 0.5],
		[1, [Vector2(300, 254), Vector2(392, 254), Vector2(392, 190), Vector2(300, 188)],
				[3.0, 0.6, 0.0, 1.0], 1.5],
		[2, [Vector2(486, 150), Vector2(486, 222), Vector2(420, 222), Vector2(420, 290), Vector2(486, 290), Vector2(486, 222)],
				[2.0, 0.0, 1.5, 0.0, 0.0, 0.0], 0.0],
	]
	for r: Array in routes:
		var w := Node2D.new()
		w.set_script(script)
		add_child(w)
		var pts: Array[Vector2] = []
		pts.assign(r[1])
		var waits: Array[float] = []
		waits.assign(r[2])
		w.call("setup", sheet, int(r[0]), pts, waits, float(r[3]))


func _build_glow_layer() -> void:
	# lit things live on their own layer so the night tint doesn't dim them
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_emissive = Sprite2D.new()
	_emissive.texture = load(ART + "roof_emissive.png")
	_emissive.centered = false
	layer.add_child(_emissive)
	_bulb_dots = Node2D.new()
	_bulb_dots.draw.connect(_draw_bulbs)
	layer.add_child(_bulb_dots)
	var cf: Array = data["campfire"]
	var fire := Vector2(float(cf[0]), float(cf[1]))
	_flame = Sprite2D.new()
	_flame.texture = load(ART + "flame.png")
	_flame.hframes = 4
	_flame.centered = false
	_flame.position = fire + Vector2(-5, -15)
	layer.add_child(_flame)
	_embers = CPUParticles2D.new()
	_embers.position = fire + Vector2(0, -8)
	_embers.amount = 36
	_embers.lifetime = 2.2
	_embers.preprocess = 2.0
	_embers.texture = _pixel_texture(1, 1)
	_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_embers.emission_rect_extents = Vector2(4, 1)
	_embers.direction = Vector2(0, -1)
	_embers.spread = 25.0
	_embers.initial_velocity_min = 10.0
	_embers.initial_velocity_max = 34.0
	_embers.gravity = Vector2(6, -6)
	_embers.angular_velocity_min = 0.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.45, 1.0))
	ramp.set_color(1, Color(1.0, 0.35, 0.1, 0.0))
	_embers.color_ramp = ramp
	layer.add_child(_embers)


func _build_air_layer() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	_fog = ColorRect.new()
	_fog.size = Vector2(640, 360)
	_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://demo/mood/fog.gdshader")
	mat.set_shader_parameter("noise_a", _noise(3, 0.010))
	mat.set_shader_parameter("noise_b", _noise(11, 0.022))
	var roof: Array = data["roof"]
	mat.set_shader_parameter("roof_rect", Vector4(float(roof[0]), float(roof[1]), float(roof[2]), float(roof[3])))
	_fog.material = mat
	layer.add_child(_fog)
	_rain = CPUParticles2D.new()
	_rain.position = Vector2(360, -10)
	_rain.amount = 320
	_rain.lifetime = 0.5
	_rain.preprocess = 0.5
	_rain.texture = _streak_texture()
	_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain.emission_rect_extents = Vector2(380, 4)
	_rain.direction = Vector2(-0.22, 1.0)
	_rain.spread = 2.0
	_rain.initial_velocity_min = 640.0
	_rain.initial_velocity_max = 760.0
	_rain.gravity = Vector2.ZERO
	_rain.particle_flag_align_y = true
	_rain.color = Color(0.62, 0.70, 0.80, 0.55)
	_rain.emitting = false
	layer.add_child(_rain)
	_splash = CPUParticles2D.new()
	_splash.position = Vector2(320, 192)
	_splash.amount = 70
	_splash.lifetime = 0.18
	_splash.texture = _pixel_texture(2, 1)
	_splash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_splash.emission_rect_extents = Vector2(296, 152)
	_splash.direction = Vector2(0, -1)
	_splash.spread = 60.0
	_splash.initial_velocity_min = 6.0
	_splash.initial_velocity_max = 14.0
	_splash.gravity = Vector2(0, 60)
	_splash.color = Color(0.70, 0.78, 0.86, 0.6)
	_splash.emitting = false
	layer.add_child(_splash)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_vignette = ColorRect.new()
	_vignette.size = Vector2(640, 360)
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
	_alert = _panel(Color(0.16, 0.06, 0.055), Color(0.78, 0.34, 0.26))
	_alert.position = Vector2(400, 330)
	_alert.add_child(_label("경비: 멀리서 신음 소리… 감염체가 온다", Color(0.94, 0.78, 0.70)))
	_alert.modulate.a = 0.0
	layer.add_child(_alert)


# ------------------------------------------------------------------ timeline

func _process(delta: float) -> void:
	t += delta
	_apply(delta)
	if Input.is_key_pressed(KEY_R):
		t = 0.0


## 0-4 s day, 4-9 s dusk into night, 10 s rain starts, 13.5 s the watch hears something.
func _apply(delta: float) -> void:
	var n := smoothstep(4.0, 9.0, t)                     # 0 day .. 1 night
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
		light.energy = float(d["energy"]) * lit * (1.0 + f * wobble)
		if f > 0.15:
			var bp: Vector2 = d["base_pos"]
			light.position = bp + Vector2(round(sin(t * 9.0 + s)), round(cos(t * 7.0 + s) * 0.6))
	for i in _bulb_lights.size():
		var on := 1.0 if t > 7.0 + float(i) * 0.18 else 0.0
		_bulb_lights[i].energy = 0.55 * on * lit
	_bulb_dots.queue_redraw()
	_emissive.modulate.a = lerpf(0.35, 1.0, lit)
	_flame_timer -= delta
	if _flame_timer <= 0.0:
		_flame.frame = (_flame.frame + 1 + _rng.randi_range(0, 2)) % 4
		_flame_timer = 0.09
	var raining := t > 10.0
	_rain.emitting = raining
	_splash.emitting = raining
	_rain.modulate.a = smoothstep(10.0, 12.5, t)
	_splash.modulate.a = _rain.modulate.a
	var mat := _fog.material as ShaderMaterial
	mat.set_shader_parameter("time_s", t)
	mat.set_shader_parameter("density", lerpf(0.22, 0.42, n) + 0.08 * _rain.modulate.a)
	mat.set_shader_parameter("fog_color", Color(0.69, 0.70, 0.69).lerp(Color(0.20, 0.24, 0.30), n))
	(_vignette.material as ShaderMaterial).set_shader_parameter("strength", lerpf(0.16, 0.48, n))
	var minutes := 15 * 60 + int(t / LENGTH * (8.0 * 60.0 + 40.0))
	minutes = min(minutes, 23 * 60 + 40)
	var weather := "비" if raining else "맑음"
	_clock.text = "DAY 6   %02d:%02d   %s   사기 54   흔적 7" % [floori(minutes / 60.0), minutes % 60, weather]
	var a := smoothstep(13.5, 14.0, t)
	_alert.modulate.a = a * (0.75 + 0.25 * sin(t * 8.0))


func _draw_bulbs() -> void:
	var lit := smoothstep(5.5, 8.5, t)
	for i in _bulbs.size():
		var on := t > 7.0 + floorf(float(i) / 3.0) * 0.18
		var c := Color(1.0, 0.86, 0.55) if on and lit > 0.0 else Color(0.35, 0.33, 0.28)
		_bulb_dots.draw_rect(Rect2(_bulbs[i] + Vector2(0, -1), Vector2(1, 2)), c)


# ------------------------------------------------------------------ helpers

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
