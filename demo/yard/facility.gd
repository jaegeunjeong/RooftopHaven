class_name YardFacility
extends Node2D
## One piece of equipment in the garage or the yard. Position: left end of its floor line.
## No gauge: it shakes and sheds chips when hit, looks worn when half gone, and falls apart.

enum { PLAN, BROKEN, READY }          # PLAN: only marked out, nothing paid yet

const ART := "res://art/yard/facility/"
const BENCH_ART := "res://art/facilities/workbench/"
## cost: to put it up new, mend: to bring a broken one back, feet: the ground it takes (from the position),
## out: yard only / garage only, max: how many. The fixed ones have no "max": they are there from the start, broken.
const KINDS := {
	"bench": {"name": "작업대", "mend": {"wood": 3}, "secs": 8.0, "hp": 60.0, "feet": Rect2(0, -16, 156, 32), "stand": Vector2(78, 1),
			"info": "무기와 도구를 만든다"},
	"bench2": {"name": "기계 작업대", "mend": {"scrap": 4, "wood": 1}, "secs": 9.0, "hp": 60.0, "feet": Rect2(0, -16, 156, 32), "stand": Vector2(80, 0),
			"info": "설계도로 새 장비를 만든다"},
	"stove": {"name": "화로", "mend": {"scrap": 3}, "secs": 8.0, "hp": 60.0, "feet": Rect2(4, -16, 88, 32), "stand": Vector2(48, 4),
			"info": "따뜻하게 먹으면 훨씬 든든하다"},
	"bed": {"name": "침대", "cost": {"wood": 3, "cloth": 1}, "mend": {"wood": 2, "cloth": 1}, "secs": 6.0, "hp": 40.0, "feet": Rect2(8, -38, 112, 40),
			"out": false, "max": 5, "info": "바닥에서 자는 것보다 두 배 빨리 회복한다"},
	"rain": {"name": "빗물통", "cost": {"wood": 3, "scrap": 1, "cloth": 1}, "mend": {"wood": 2}, "secs": 9.0, "hp": 40.0, "feet": Rect2(4, -34, 72, 36),
			"out": true, "max": 2, "info": "아침마다 물 3"},
	"garden": {"name": "텃밭", "cost": {"wood": 3}, "mend": {"wood": 2}, "secs": 8.0, "hp": 40.0, "feet": Rect2(4, -38, 120, 40),
			"out": true, "max": 2, "info": "이틀 뒤부터 아침마다 식량 2"},
	"shelf": {"name": "선반", "cost": {"wood": 4}, "mend": {"wood": 2}, "secs": 7.0, "hp": 40.0, "feet": Rect2(6, -16, 68, 18),
			"out": false, "max": 1, "info": "원정에서 가져온 짐을 15% 더 챙긴다"},
	"clinic": {"name": "치료 침대", "cost": {"scrap": 3, "cloth": 2}, "mend": {"scrap": 1, "cloth": 1}, "secs": 9.0, "hp": 40.0, "feet": Rect2(10, -16, 124, 18),
			"out": false, "max": 1, "info": "다친 사람이 빨리 낫는다"},
	"comms": {"name": "통신탑", "cost": {"scrap": 4, "parts": 2}, "mend": {"scrap": 2}, "secs": 12.0, "hp": 50.0, "feet": Rect2(26, -20, 44, 22),
			"out": true, "max": 1, "info": "습격을 미리 알고, 생존자를 만나기 쉽다"},
}

var kind := ""
var state := BROKEN
var fixed := false
var working := false                 # being built or mended right now
var hp := 0.0
var born := 0                        # the day it was finished (gardens grow)
var stand := Vector2.ZERO            # where a person stands to use it or work on it
var skin := 1                        # which blanket
var shake := 0.0
var _art := Sprite2D.new()
var _glow: Sprite2D
var _day := 1


func setup(p_kind: String, at: Vector2, p_state: int, p_skin: int = 1) -> void:
	kind = p_kind
	position = at
	state = p_state
	skin = p_skin
	hp = float(data()["hp"]) if state == READY else 0.0
	_art.centered = false
	add_child(_art)
	if kind == "stove" or kind == "bench" or kind == "comms":
		_glow = Sprite2D.new()
		_glow.texture = load(BENCH_ART + "workbench_emissive.png" if kind == "bench" else ART + ("stove_fire" if kind == "stove" else "comms_light") + ".png")
		_glow.centered = false
		var m := CanvasItemMaterial.new()
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_glow.material = m
		_art.add_child(_glow)
	look(1)


func data() -> Dictionary:
	return KINDS[kind]


func ready_now() -> bool:
	return state == READY


func feet() -> Rect2:
	var f: Rect2 = data()["feet"]
	return Rect2(position + f.position, f.size)


func rect() -> Rect2:
	var size := _art.texture.get_size()
	var trim := 10.0 if kind != "stove" else 96.0        # not the whole pipe
	return Rect2(position + Vector2(8, trim - size.y + 4), Vector2(size.x - 16, size.y - trim - 4))


static func picture(k: String, p_state: int, p_skin: int = 1, age: int = 0) -> Texture2D:
	var done := p_state == READY
	match k:
		"bench": return load(BENCH_ART + ("workbench" if done else "workbench_broken") + ".png")
		"bed": return load(ART + ("bed_%d" % p_skin if done else "bed_building") + ".png")
		"garden": return load(ART + ("garden_0" if not done or age <= 0 else ("garden_potato_1" if age == 1 else "garden_potato_2")) + ".png")
		"shelf": return load(ART + ("shelf_1" if done else "shelf_0") + ".png")
		"rain", "comms": return load(ART + k + ("" if done else "_broken") + ".png")
	return load(ART + k + ("" if done else "_building") + ".png")


func look(day: int) -> void:
	_day = day
	if working and kind != "garden" and kind != "shelf":
		_art.texture = load(BENCH_ART + "workbench_building.png" if kind == "bench" else ART + kind + "_building.png")
	else:
		_art.texture = picture(kind, READY if state == PLAN else state, skin, day - born)
	_art.offset = Vector2(0, 4 - _art.texture.get_height())
	if _glow:
		_glow.offset = _art.offset
		_glow.visible = state == READY and not working
	# broken things are dull and dirty; what is only marked out is a ghost
	modulate = Color(1, 1, 1, 0.42) if state == PLAN and not working else Color.WHITE
	_art.modulate = Color(0.62, 0.57, 0.52) if state == BROKEN and not working else (Color(0.86, 0.80, 0.76) if hp < float(data()["hp"]) * 0.5 and state == READY else Color.WHITE)
	_art.rotation = 0.07 if state == BROKEN and kind == "shelf" and not working else 0.0


func finish(day: int) -> void:
	working = false
	if state != READY:
		born = day
	state = READY
	hp = float(data()["hp"])
	look(day)


## True when this blow was the last.
func hurt(dmg: float) -> bool:
	hp -= dmg
	shake = 1.0
	if hp > 0.0:
		look(_day)
		return false
	state = BROKEN
	hp = 0.0
	look(_day)
	return true


func _process(delta: float) -> void:
	shake = move_toward(shake, 0.0, delta * 4.0)
	_art.position.x = roundf(sin(Time.get_ticks_msec() * 0.07) * shake * 2.0)
