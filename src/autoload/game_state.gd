extends Node
## State of the current run (autoload: GameState).
## Survivors and their four bars, automatic eating / drinking / sleeping,
## injuries, the storeroom, the work queue, daily rain water, food spoilage,
## base morale and the win / lose checks. Expeditions (Expeditions) and night
## raids (Raids) are helper objects that run on the same one-minute tick.

signal survivors_changed
signal inventory_changed
signal morale_changed(value: float)
signal warning(text: String)
signal survivor_died(survivor: Survivor)
signal run_ended(result: StringName, score: int)
signal queue_changed
signal built_changed
signal expedition_returned(report: Dictionary)
signal raid_resolved(report: Dictionary)
signal night_changed
signal raid_warning(info: Dictionary)
signal radio_asked(pending: Dictionary)
signal radio_answered(result: Dictionary)

const MIN_PER_HOUR := 60.0

var survivors: Array[Survivor] = []
var inventory: Dictionary = {}          # item id -> count
var raw_food: Array[Dictionary] = []    # {item, day} batches of anything that spoils
var durability: Dictionary = {}         # item id -> remaining uses, pooled over all copies
var tasks: Array[Dictionary] = []       # work queue, see queue_build() / queue_craft()
var cooks_today: int = 0
var blueprints: Dictionary = {}         # facility id -> true once found
var salvage_today: int = 0
var night_work: bool = false            # light up and keep working until 02:00
var lit_tonight: bool = false
var built: Dictionary = {}              # facility id -> count
var morale: float = 60.0
var morale_zero_minutes: int = 0
var trace: float = 0.0
var weather_by_day: Dictionary = {}     # day -> "clear" / "rain"
var revive_once: Dictionary = {}        # rescue options that work once a run (job -> true)
var turned_bonus: int = 0               # a bitten survivor turned: infected stronger tonight
var delegation: Dictionary = {}         # craft category -> false when the player keeps it for the crafter
var hero_name: String = ""
# 3.0.11 (04-16 통신탑 텃밭 침입 경로)
var arrivals_done: bool = true         # the two who knock on day 1 have come
var signal_chance: float = 0.0         # comms tower: chance the next signal is answered
var signal_day: int = 0                # day the last signal went out
var visitor_at: Dictionary = {}        # {"day", "minute"} someone who answered is on the way
var gardens: Array[Dictionary] = []    # one per vegetable bed: {"crop", "grown"}
var bp_misses: Dictionary = {}         # blueprint id -> early trips that came back without it
var foods_today: Dictionary = {}
var foods_yesterday: Dictionary = {}
var deaths: int = 0
var joined: int = 0
var ended: bool = false
var result: StringName = &""

var expeditions: Expeditions
var raids: Raids
var radio: Radio
var gear: Gear
var care: Care
var contacts: Contacts

var _rng := RandomNumberGenerator.new()
var _warned: Dictionary = {}


func _init() -> void:
	expeditions = Expeditions.new(self)
	raids = Raids.new(self)
	radio = Radio.new(self)
	gear = Gear.new(self)
	care = Care.new(self)
	contacts = Contacts.new(self)
	radio.asked.connect(func(p: Dictionary) -> void: radio_asked.emit(p))
	radio.answered.connect(func(r: Dictionary) -> void: radio_answered.emit(r))
	expeditions.returned.connect(func(r: Dictionary) -> void: expedition_returned.emit(r))
	contacts.returned.connect(func(r: Dictionary) -> void: expedition_returned.emit(r))
	raids.resolved.connect(func(r: Dictionary) -> void: raid_resolved.emit(r))
	raids.changed.connect(func() -> void: night_changed.emit())
	raids.warning.connect(func(i: Dictionary) -> void: raid_warning.emit(i))


func _process(delta: float) -> void:
	radio.process_real(delta)
	GameClock.radio_hold = bool(GameData.event_rules.get("pause_on_radio", true)) and not radio.pending.is_empty()


func _ready() -> void:
	if not GameData.loaded:
		push_error("GameState: GameData failed to load; the run cannot start")
		return
	new_run()
	GameClock.minute_changed.connect(_on_minute)
	GameClock.day_started.connect(_on_day_started)


## Start a fresh run from config.json. `seed_value` 0 means random.
## `name` is the crafter's name for this run ("" = pick one at random).
func new_run(seed_value: int = 0, name: String = "") -> void:
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	var cfg: Dictionary = GameData.config
	var start: Dictionary = cfg["start"]
	hero_name = name.strip_edges()
	if hero_name == "":
		hero_name = random_hero_name()
	survivors.clear()
	for s: Dictionary in start["survivors"]:
		var hero: bool = s.get("hero", false)
		var stat := float(start["stats"]) + float(GameData.job(s["job"]).get("start_bonus", 0))
		var sv := Survivor.new(survivors.size() + 1, hero_name if hero else String(s.get("name", "")), s["job"], stat)
		sv.is_hero = hero
		survivors.append(sv)
	inventory = {}
	for k: String in start["inventory"]:
		inventory[k] = int(start["inventory"][k])
	raw_food.clear()
	durability.clear()
	tasks.clear()
	cooks_today = 0
	blueprints.clear()
	bp_misses.clear()
	arrivals_done = not start.has("arrivals")
	signal_chance = 0.0
	signal_day = 0
	visitor_at = {}
	gardens.clear()
	salvage_today = 0
	night_work = false
	lit_tonight = false
	for k: String in inventory:
		_add_durability(k, count(k))
	built.clear()
	for fid: String in GameData.facilities:
		if GameData.facilities[fid].get("built_at_start", false):
			built[fid] = 1
	morale = float(cfg["morale"]["start"])
	morale_zero_minutes = 0
	trace = 0.0
	revive_once.clear()
	turned_bonus = 0
	delegation.clear()
	foods_today.clear()
	foods_yesterday.clear()
	deaths = 0
	joined = 0
	ended = false
	result = &""
	_warned.clear()
	expeditions.reset()
	raids.reset()
	radio.reset()
	contacts.reset()
	_make_weather()
	# companions start with what's listed under start.equip (the cloth bags)
	var equip: Dictionary = start.get("equip", {})
	for id: String in equip:
		var left := int(equip[id])
		for sv in survivors:
			if left <= 0:
				break
			if not sv.is_hero and gear.equip(sv, Gear.slot_of_item(id), id):
				left -= 1
	survivors_changed.emit()
	inventory_changed.emit()
	morale_changed.emit(morale)
	queue_changed.emit()
	built_changed.emit()


# ------------------------------------------------------------------ queries

func random_hero_name() -> String:
	var names: Array = GameData.config["start"].get("hero_names", [])
	if names.is_empty():
		return "Crafter"
	return tr(String(names[_rng.randi_range(0, names.size() - 1)]))


func hero() -> Survivor:
	for s in survivors:
		if s.is_hero:
			return s
	return null


## The crafter is out on an expedition: no crafting, no radio at the base, nobody to wake everyone.
func hero_away() -> bool:
	var h := hero()
	return h != null and h.is_alive() and not h.at_base


## Nobody but the crafter left alive (04-15 혼자 남음). Not before the day-1 knock: help is coming.
func is_alone() -> bool:
	var h := hero()
	if h == null or not h.is_alive() or not arrivals_done:
		return false
	for s in survivors:
		if s != h and s.is_alive():
			return false
	return true


func count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))


func living() -> Array[Survivor]:
	var out: Array[Survivor] = []
	for s in survivors:
		if s.is_alive():
			out.append(s)
	return out


func weather_today() -> String:
	return String(weather_by_day.get(GameClock.day, "clear"))


## Food in the storeroom expressed as days for the current group.
func food_days() -> float:
	var food_points := 0.0
	for id: String in inventory:
		var it: Dictionary = GameData.item(id)
		if it.get("category", "") in ["food", "consumable"] and it.has("food"):
			food_points += float(it["food"]) * count(id)
	for batch in raw_food:
		if batch["item"] == "ingredients":
			food_points += 20.0  # two ingredients make a 40-point soup
	return food_points / max(1.0, _daily_need("food") * living().size())


func water_days() -> float:
	var water_points := 30.0 * (count("clean_water") + count("bottled_water"))
	water_points += 30.0 * min(count("dirty_water"), int(durability.get("water_filter", 0)))
	return water_points / max(1.0, _daily_need("water") * living().size())


func _daily_need(stat: String) -> float:
	var d: Dictionary = GameData.config["stats"]["decay_per_hour"][stat]
	var a: Dictionary = GameData.config["auto"]
	var sleep_h := float((24 - int(a["sleep_from_hour"])) + int(a["wake_hour"]))
	var work_h := float(int(a["work_to_hour"]) - int(a["work_from_hour"]))
	return float(d["sleep"]) * sleep_h + float(d["work"]) * work_h + float(d["rest"]) * (24.0 - sleep_h - work_h)


# ------------------------------------------------------------------ inventory

func add_item(item_id: String, n: int = 1) -> void:
	if n <= 0:
		return
	if _spoils(item_id):
		for i in n:
			raw_food.append({"item": item_id, "day": GameClock.day})
	_add_durability(item_id, n)
	inventory[item_id] = count(item_id) + n
	inventory_changed.emit()


func take_item(item_id: String, n: int = 1) -> bool:
	if count(item_id) < n:
		return false
	inventory[item_id] = count(item_id) - n
	if GameData.item(item_id).has("durability"):
		var per := int(GameData.item(item_id)["durability"])
		durability[item_id] = min(int(durability.get(item_id, 0)), count(item_id) * per)
	if _spoils(item_id):
		for i in n:
			for j in raw_food.size():
				if raw_food[j]["item"] == item_id:
					raw_food.remove_at(j)
					break
	inventory_changed.emit()
	return true


func _spoils(item_id: String) -> bool:
	return GameData.item(item_id).get("spoil_days") != null


func _add_durability(item_id: String, n: int) -> void:
	var it: Dictionary = GameData.item(item_id)
	if it.has("durability") and n > 0:
		durability[item_id] = int(durability.get(item_id, 0)) + int(it["durability"]) * n


## Use one durability point of a tool. When a copy wears out it leaves the storeroom.
func wear(item_id: String, uses: int = 1) -> void:
	if count(item_id) <= 0:
		return
	var per := int(GameData.item(item_id).get("durability", 1))
	durability[item_id] = max(0, int(durability.get(item_id, 0)) - uses)
	var left := int(ceil(float(durability[item_id]) / float(per)))
	if left < count(item_id):
		inventory[item_id] = left
		_warn("WARN_BROKE", null, {"item": GameData.display_name(GameData.item(item_id))})
		inventory_changed.emit()


## Storeroom slots in use / available (stack of `stack` per slot).
func storage_used() -> int:
	var stack := int(GameData.config["storage"]["stack"])
	var used := 0
	for id: String in inventory:
		used += int(ceil(float(count(id)) / float(stack)))
	return used


func storage_capacity() -> int:
	var shelf := int(GameData.facility("storage_shelf").get("effects", {}).get("storage_slots", 20))
	return int(GameData.config["storage"]["base_slots"]) + shelf * int(built.get("storage_shelf", 0))


func defense_from_facilities() -> int:
	var total := 0
	for fid: String in built:
		var f: Dictionary = GameData.facility(fid)
		if f.get("kind", "") == "defense":
			total += int(f.get("effects", {}).get("defense", 0)) * int(built[fid])
	return total


# ------------------------------------------------------------------ building & crafting

## Why something can't be started right now ("" means it can).
func build_blocker(fid: String) -> String:
	var f: Dictionary = GameData.facility(fid)
	if f.is_empty() or f.get("built_at_start", false):
		return "REASON_NOT_BUILDABLE"
	if f.has("max_count") and int(built.get(fid, 0)) + _queued(fid) >= int(f["max_count"]):
		return "REASON_BUILT_MAX"
	if f.get("blueprint", false) and not blueprints.has(fid):
		return "REASON_NEED_BLUEPRINT"
	for req: String in f.get("requires", []):
		if GameData.items.has(req) and count(req) <= 0:
			return "REASON_NEED_TOOL:" + req
		if GameData.facilities.has(req) and int(built.get(req, 0)) <= 0:
			return "REASON_NEED_FACILITY:" + req
	return _missing(f.get("cost", {}))


func craft_blocker(rid: String) -> String:
	var r: Dictionary = GameData.recipes.get(rid, {})
	if r.is_empty():
		return "REASON_NOT_BUILDABLE"
	var station := String(r.get("station", ""))
	if not _has_station(station):
		return "REASON_NEED_STATION:" + station
	if r.has("uses_durability") and count(String(r["uses_durability"])) <= 0:
		return "REASON_NEED_TOOL:" + String(r["uses_durability"])
	if r.has("salvage") and salvage_today + _queued(rid) >= int(r["salvage"]["per_day"]):
		return "REASON_SALVAGE_DONE"
	if r.has("salvage") and count("hammer") <= 0:
		return "REASON_NEED_TOOL:hammer"
	var m := _missing(r.get("inputs", {}))
	if m != "":
		return m
	if int(r.get("fuel", 0)) > 0 and count("fuel") + count("wood") < int(r["fuel"]):
		return "REASON_NEED_FUEL"
	return ""


# ------------------------------------------------------------------ 3.0.11: the knock, comms tower, vegetable beds

## Day 1, 16:00: the two the crafter will live with knock on the door (04-16).
func arrive_start_crew() -> Array[Survivor]:
	var out: Array[Survivor] = []
	if arrivals_done:
		return out
	arrivals_done = true
	var arr: Dictionary = GameData.config["start"]["arrivals"]
	var names: PackedStringArray = []
	for a: Dictionary in arr["survivors"]:
		var stat := float(arr["stats"]) + float(GameData.job(a["job"]).get("start_bonus", 0))
		var sv := Survivor.new(_next_survivor_id(), String(a["name"]), a["job"], stat)
		sv.joined_day = GameClock.day
		survivors.append(sv)
		var bring: Dictionary = arr.get("bring", {})
		for id: String in bring:
			add_item(id, int(bring[id]))
			if not gear.equip(sv, Gear.slot_of_item(id), id):
				pass  # stays in the storeroom
		names.append(tr(sv.name_key))
		out.append(sv)
	change_morale(float(GameData.config["morale"]["daily"]["big_success"]))
	_warn("WARN_KNOCK", null, {"names": ", ".join(names)})
	survivors_changed.emit()
	inventory_changed.emit()
	return out


func _signal_cfg() -> Dictionary:
	return GameData.facility("comms_tower").get("effects", {}).get("signal", {})


func signal_blocker() -> String:
	if int(built.get("comms_tower", 0)) <= 0:
		return "REASON_NO_TOWER"
	if signal_day == GameClock.day or _queued("signal") > 0:
		return "REASON_SIGNAL_DONE"
	if not visitor_at.is_empty():
		return "REASON_SIGNAL_WAIT"
	var alive := 0
	for sv in survivors:
		if sv.is_alive():
			alive += 1
	if alive >= int(GameData.config["recruit"]["max_people"]):
		return "REASON_FULL"
	var c := _signal_cfg()
	if GameClock.hour < int(c["from_hour"]) or GameClock.hour >= int(c["to_hour"]):
		return "REASON_SIGNAL_HOURS"
	return ""


func signal_chance_now() -> float:
	return signal_chance if signal_chance > 0.0 else float(_signal_cfg().get("chance", 0.35))


func queue_signal() -> bool:
	if signal_blocker() != "":
		return false
	signal_day = GameClock.day
	_add_task({"kind": "signal", "id": "signal", "spent": {}, "fuel": "",
			"total": float(_signal_cfg()["minutes"]), "done": 0.0, "worker": 0})
	return true


func _finish_signal() -> void:
	var c := _signal_cfg()
	trace += float(c["trace"])
	var p := signal_chance_now()
	if _rng.randf() < p:
		var hours: Array = c["arrive_hours"]
		var minute := _rng.randi_range(int(hours[0]) * 60, int(hours[1]) * 60)
		visitor_at = {"day": GameClock.day + 1, "minute": minute}
		signal_chance = float(c["chance"])
		_warn("WARN_SIGNAL_OK", null, {"time": "%02d:%02d" % [minute / 60, minute % 60]})
	else:
		signal_chance = minf(float(c["max"]), p + float(c["step"]))
		_warn("WARN_SIGNAL_NONE", null, {"p": int(round(signal_chance * 100))})


## Every minute: the day-1 knock, and whoever answered the signal.
func _tick_visitors() -> void:
	if not arrivals_done:
		var arr: Dictionary = GameData.config["start"]["arrivals"]
		if GameClock.day > int(arr["day"]) or (GameClock.day == int(arr["day"]) and GameClock.hour >= int(arr["hour"])):
			arrive_start_crew()
	if not visitor_at.is_empty():
		var now := GameClock.hour * 60 + GameClock.minute
		if GameClock.day > int(visitor_at["day"]) or (GameClock.day == int(visitor_at["day"]) and now >= int(visitor_at["minute"])):
			visitor_at = {}
			join()


func plant_blocker(plot: int) -> String:
	if plot < 0 or plot >= gardens.size():
		return "REASON_NOT_BUILDABLE"
	if String(gardens[plot]["crop"]) != "":
		return "REASON_BUSY"
	if count("seeds") <= 0:
		return "REASON_NO_SEEDS"
	return ""


func plant(plot: int, crop: String) -> bool:
	if plant_blocker(plot) != "" or not GameData.config["garden"]["crops"].has(crop):
		return false
	take_item("seeds", 1)
	gardens[plot] = {"crop": crop, "grown": 0}
	inventory_changed.emit()
	return true


## Every morning: water the beds (rain does it for free), grow a day, harvest what is ripe.
func _tick_gardens(rain: bool) -> void:
	var g: Dictionary = GameData.config["garden"]
	var dry := false
	for plot in gardens:
		var crop := String(plot["crop"])
		if crop == "":
			continue
		if not rain:
			var water: Dictionary = g["water"]
			var ok := true
			for id: String in water:
				if count(id) < int(water[id]):
					ok = false
			if not ok:
				dry = true
				continue
			for id: String in water:
				take_item(id, int(water[id]))
		plot["grown"] = int(plot["grown"]) + 1
		var c: Dictionary = g["crops"][crop]
		if int(plot["grown"]) >= int(c["days"]):
			var harvest: Dictionary = c["harvest"]
			for id: String in harvest:
				add_item(id, int(harvest[id]))
				_warn("WARN_HARVEST", null, {"item": GameData.display_name(GameData.item(id)), "n": int(harvest[id])})
			plot["crop"] = ""
			plot["grown"] = 0
	if dry:
		_warn("WARN_GARDEN_DRY", null)


func _queued(id: String) -> int:
	var n := 0
	for t in tasks:
		if t["id"] == id:
			n += 1
	return n


## A light source for night work: the work lamp is free, the campfire burns one fuel or wood a night.
func light_source() -> String:
	for fid: String in ["work_lamp", "campfire"]:
		if int(built.get(fid, 0)) > 0:
			if fid == "campfire" and count("fuel") + count("wood") <= 0:
				continue
			return fid
	return ""


func set_night_work(on: bool) -> void:
	night_work = on
	night_changed.emit()


## 22:00: light up for night work (costs trace and maybe fuel), before the raid roll.
func _light_up() -> void:
	lit_tonight = false
	if not night_work:
		return
	var src := light_source()
	if src == "":
		_warn("WARN_NO_LIGHT", null)
		return
	var eff: Dictionary = GameData.facility(src).get("effects", {})
	if int(eff.get("fuel_per_night", 0)) > 0:
		take_item("fuel" if count("fuel") > 0 else "wood", int(eff["fuel_per_night"]))
	trace += float(eff.get("trace_per_night", 1))
	lit_tonight = true
	_warn("WARN_LIT", null, {"item": GameData.display_name(GameData.facility(src))})


func _has_station(station: String) -> bool:
	for fid: String in built:
		if int(built[fid]) > 0 and GameData.facility(fid).get("effects", {}).get("station", "") == station:
			return true
	return false


func _missing(cost: Dictionary) -> String:
	for id: String in cost:
		if count(id) < int(cost[id]):
			return "REASON_NEED_ITEM:%s:%d" % [id, int(cost[id]) - count(id)]
	return ""


## Queue a facility. Materials are set aside now and returned if cancelled.
func queue_build(fid: String) -> bool:
	if build_blocker(fid) != "":
		return false
	var f: Dictionary = GameData.facility(fid)
	var cost: Dictionary = f.get("cost", {})
	for id: String in cost:
		take_item(id, int(cost[id]))
	var hours := float(f.get("build_hours", GameData.config["build"]["hours"].get(f.get("tier", "early"), 2)))
	_add_task({"kind": "build", "id": fid, "spent": cost.duplicate(), "fuel": "",
			"total": hours * MIN_PER_HOUR, "done": 0.0, "worker": 0})
	return true


func queue_craft(rid: String) -> bool:
	if craft_blocker(rid) != "":
		return false
	var r: Dictionary = GameData.recipes[rid]
	var spent: Dictionary = r.get("inputs", {}).duplicate()
	for id: String in spent:
		take_item(id, int(spent[id]))
	var fuel_used := ""
	if int(r.get("fuel", 0)) > 0:
		fuel_used = "fuel" if count("fuel") > 0 else "wood"
		take_item(fuel_used, int(r["fuel"]))
	_add_task({"kind": "craft", "id": rid, "spent": spent, "fuel": fuel_used,
			"total": float(r.get("minutes", 30)), "done": 0.0, "worker": 0})
	return true


func cancel_task(index: int) -> void:
	if index < 0 or index >= tasks.size():
		return
	var t: Dictionary = tasks[index]
	for id: String in t["spent"]:
		add_item(id, int(t["spent"][id]))
	if t["fuel"] != "":
		add_item(t["fuel"], 1)
	if t["kind"] == "signal":
		signal_day = 0
	_release_worker(t)
	tasks.remove_at(index)
	queue_changed.emit()


func task_name(t: Dictionary) -> String:
	if t["kind"] == "signal":
		return tr("TASK_SIGNAL")
	if t["kind"] == "build":
		return GameData.display_name(GameData.facility(t["id"]))
	if t["kind"] == "repair":
		return tr("TASK_REPAIR").format({"item": GameData.display_name(GameData.item(t["id"]))})
	if t["kind"] == "treat":
		var who := _survivor(int(t["sid"]))
		var what := String(t["id"])
		return tr("TASK_TREAT").format({"name": tr(who.name_key) if who else "?",
				"item": GameData.display_name(GameData.item(what)) if GameData.items.has(what) else tr("TREAT_AMPUTATE")})
	return GameData.display_name(GameData.recipes[t["id"]])


## Craft category of a task ("" for builds). Repairs count as "repair".
func task_category(t: Dictionary) -> String:
	if t["kind"] == "repair":
		return "repair"
	if t["kind"] == "treat":
		return "treat"
	if t["kind"] == "signal":
		return "signal"
	if t["kind"] == "craft":
		return String(GameData.recipes[t["id"]].get("category", ""))
	return ""


func is_delegated(category: String) -> bool:
	return bool(delegation.get(category, true))


func set_delegated(category: String, on: bool) -> void:
	delegation[category] = on
	for t in tasks:
		var w := _survivor(int(t["worker"]))
		if w and not w.is_hero and task_category(t) == category and not on:
			_release_worker(t)
	queue_changed.emit()


## Categories a companion at the base could take over right now: category -> [survivor].
func delegates_present() -> Dictionary:
	var out: Dictionary = {}
	for s in survivors:
		if s.is_hero or not s.is_active() or not s.at_base:
			continue
		for c: String in GameData.job(s.job).get("delegates", []):
			if not out.has(c):
				out[c] = []
			out[c].append(s)
	return out


## How fast this survivor would do this task (0 = not theirs to do). 04-15 rules:
## the crafter does everything; a companion only does life items (slower unless
## it's their trade), what has been handed over to their job, or the rest of a
## build once the crafter has set it up.
func task_mult(s: Survivor, t: Dictionary) -> float:
	var hc: Dictionary = GameData.config["hero"]
	if t["kind"] == "treat":
		return care.treat_mult(s, t)
	if t["kind"] == "signal":
		return 1.0   # anyone can work the radio
	if s.is_hero:
		return 1.0
	if s.amputated and t["kind"] != "craft":
		return 0.0
	if t["kind"] == "build":
		return float(hc["companion_build_mult"]) if float(t["done"]) >= float(hc["build_setup_minutes"]) else 0.0
	var job: Dictionary = GameData.job(s.job)
	var cat := task_category(t)
	if t["kind"] == "repair":
		return float(job.get("delegate_mult", hc["delegate_mult"])) if job.get("delegates", []).has("repair") and is_delegated("repair") else 0.0
	var rec: Dictionary = GameData.recipes[t["id"]]
	if not rec.get("hero_only", false) and is_delegated(cat):
		var tags: Array = [cat] + Array(rec.get("tags", []))
		for d: String in job.get("delegates", []):
			if tags.has(d):
				return float(job.get("delegate_mult", hc["delegate_mult"]))
	if rec.get("life", false):
		return 1.0 if rec.get("life_jobs", []).has(s.job) else float(hc["life_craft_mult"])
	return 0.0


func task_of(s: Survivor) -> Dictionary:
	for t in tasks:
		if int(t["worker"]) == s.id:
			return t
	return {}


func _add_task(t: Dictionary) -> void:
	tasks.append(t)
	queue_changed.emit()
	inventory_changed.emit()


func _release_worker(t: Dictionary) -> void:
	for s in survivors:
		if s.id == int(t["worker"]) and s.activity == Survivor.Activity.WORK:
			s.activity = Survivor.Activity.REST
	t["worker"] = 0


func _can_work(s: Survivor) -> bool:
	var auto: Dictionary = GameData.config["auto"]
	var hour := GameClock.hour
	var night := hour >= int(auto["sleep_from_hour"]) or hour < int(auto["wake_hour"])
	if night and lit_tonight and (hour >= int(auto["sleep_from_hour"]) or hour < int(GameData.night["night_work"]["until_hour"])):
		night = false  # working by the light
	return s.is_active() and s.at_base and not night and s.forced_sleep_minutes <= 0 \
			and s.stamina >= float(auto["sleep_if_stamina_below"]) \
			and s.health >= min(float(GameData.config["stats"]["bands"]["caution"]), s.max_health * 0.5) \
			and s.activity != Survivor.Activity.EXPEDITION


## Give waiting tasks to free hands, stop work at night. Life items and handed-over
## work go to companions first so the crafter stays free for the rest.
func _assign_work() -> void:
	var changed := false
	for t in tasks:
		var w := _survivor(int(t["worker"]))
		if w and (not _can_work(w) or task_mult(w, t) <= 0.0):
			_release_worker(t)
			changed = true
	for t in tasks:
		if int(t["worker"]) != 0:
			continue
		var best: Survivor = null
		var best_score := 0.0
		for s in survivors:
			if not _can_work(s) or not task_of(s).is_empty():
				continue
			var m := task_mult(s, t)
			if m <= 0.0:
				continue
			# companions first for their own kind of work; the crafter first for builds
			var score := m + (0.5 if not s.is_hero and t["kind"] != "build" else 0.0) + (0.5 if s.is_hero and t["kind"] == "build" else 0.0)
			if best == null or score > best_score:
				best = s
				best_score = score
		if best:
			t["worker"] = best.id
			best.activity = Survivor.Activity.WORK
			changed = true
	if changed:
		queue_changed.emit()


## Idle companions at the base lend a hand on the crafter's build (x1.5).
func _build_helpers() -> int:
	var n := 0
	for s in survivors:
		if s.is_hero or not _can_work(s) or not task_of(s).is_empty() or s.guard and _on_watch(GameClock.hour):
			continue
		if s.activity == Survivor.Activity.REST:
			n += 1
	return n


func _work_speed(s: Survivor) -> float:
	var speed := 1.0
	if s.amputated:
		speed *= float(GameData.config["collapse"]["bite"]["amputated_work_mult"])
	var mc: Dictionary = GameData.config["morale"]
	if morale >= float(mc["high"]):
		speed *= float(mc["high_work_mult"])
	elif morale < float(mc["low"]):
		speed *= float(mc["low_work_mult"])
	var de: Dictionary = GameData.config["stats"]["danger_effects"]
	var caution := float(GameData.config["stats"]["bands"]["caution"])
	if s.food < caution:
		speed *= float(de["food_work_mult"])
	if s.water < caution:
		speed *= float(de["water_work_mult"])
	if s.injury == "light":
		speed *= float(GameData.injuries["light"]["work_mult"])
	elif s.injury == "serious":
		speed *= float(GameData.injuries["serious"]["work_mult"])
	return speed


func _progress_work() -> void:
	var finished: Array[Dictionary] = []
	var helpers := _build_helpers()
	for t in tasks:
		var w := _survivor(int(t["worker"]))
		if w == null:
			continue
		var m := task_mult(w, t)
		if w.is_hero and t["kind"] == "build" and helpers > 0 and float(t["done"]) >= float(GameData.config["hero"]["build_setup_minutes"]):
			m *= float(GameData.config["hero"]["build_help_mult"])
			helpers -= 1
		t["done"] = float(t["done"]) + _work_speed(w) * m
		if float(t["done"]) >= float(t["total"]):
			finished.append(t)
	for t in finished:
		_finish_task(t)
	if not finished.is_empty():
		queue_changed.emit()


func _finish_task(t: Dictionary) -> void:
	var worker := _survivor(int(t["worker"]))
	_release_worker(t)
	tasks.erase(t)
	if t["kind"] == "treat":
		care.finish_treat(t, worker)
	elif t["kind"] == "signal":
		_finish_signal()
	elif t["kind"] == "repair":
		gear.finish_repair(t, worker)
	elif t["kind"] == "build":
		var fid: String = t["id"]
		built[fid] = int(built.get(fid, 0)) + 1
		raids.on_built(fid)
		if GameData.facility(fid).get("effects", {}).get("garden", false):
			gardens.append({"crop": "", "grown": 0})
		for req: String in GameData.facility(fid).get("requires", []):
			if GameData.items.has(req):
				wear(req)
		trace += float(GameData.night["trace"]["sources"]["build"])
		built_changed.emit()
		_warn("WARN_BUILT", worker, {"item": task_name(t)})
	else:
		var r: Dictionary = GameData.recipes[t["id"]]
		var out: Dictionary = r.get("output", {})
		if r.has("salvage"):
			out = {_salvage_roll(r["salvage"]): 1}
			salvage_today += 1
			if salvage_today == 1:
				trace += float(r["salvage"].get("trace_first", 1))
			wear("hammer")
			t["salvaged"] = out.keys()[0]
		for id: String in out:
			add_item(id, int(out[id]))
		if r.has("uses_durability"):
			wear(String(r["uses_durability"]))
		if r.get("station", "") == "stove":
			cooks_today += 1
			if cooks_today == 3:
				trace += float(GameData.night["trace"]["sources"]["cooks_3_per_day"])
		if t.has("salvaged"):
			_warn("WARN_SALVAGED", worker, {"item": GameData.display_name(GameData.item(t["salvaged"]))})
		else:
			_warn("WARN_CRAFTED", worker, {"item": task_name(t)})
	# small chance of hurting yourself while working
	if worker and worker.injury == "":
		var b: Dictionary = GameData.config["build"]
		var p := float(b["accident_chance"])
		if worker.stamina < float(GameData.config["stats"]["bands"]["caution"]):
			p = float(b["accident_chance_tired"])
		if _rng.randf() < p:
			worker.injury = "light"
			change_morale(float(GameData.config["morale"]["daily"]["injury"]))
			_warn("WARN_ACCIDENT", worker)


func _salvage_roll(cfg: Dictionary) -> String:
	var w: Dictionary = cfg["weights"]
	var total := 0
	for k: String in w:
		total += int(w[k])
	var roll := _rng.randi_range(1, total)
	for k: String in w:
		roll -= int(w[k])
		if roll <= 0:
			return k
	return String(w.keys()[0])


func _survivor(sid: int) -> Survivor:
	for s in survivors:
		if s.id == sid:
			return s
	return null


# ------------------------------------------------------------------ clock

func _on_minute(_day: int, _hour: int, _minute: int) -> void:
	advance_minute()


## One in-game minute for everyone. Tests call this directly.
func advance_minute() -> void:
	if ended:
		return
	var cfg: Dictionary = GameData.config
	var stats: Dictionary = cfg["stats"]
	var auto: Dictionary = cfg["auto"]
	var hour := GameClock.hour
	var sleep_time := hour >= int(auto["sleep_from_hour"]) or hour < int(auto["wake_hour"])
	var beds := _sleep_spots()
	var spot := 0
	_assign_work()
	for s in survivors:
		if s.life == Survivor.Life.COLLAPSED:
			care.tick_collapsed(s)
			care.tick_bite(s)
			continue
		if not s.is_active():
			continue
		# what is this survivor doing this minute?
		if s.forced_sleep_minutes > 0:
			s.activity = Survivor.Activity.SLEEP
			s.forced_sleep_minutes -= 1
		elif s.activity == Survivor.Activity.EXPEDITION:
			pass  # set by the expedition step
		elif not task_of(s).is_empty():
			s.activity = Survivor.Activity.WORK
		elif s.guard and _on_watch(hour) and s.stamina > 5.0:
			s.activity = Survivor.Activity.REST  # night watch: stays up
		elif sleep_time or (s.activity == Survivor.Activity.SLEEP and s.stamina < 80.0) \
				or s.stamina < float(auto["sleep_if_stamina_below"]):
			s.activity = Survivor.Activity.SLEEP
		else:
			s.activity = Survivor.Activity.REST
		var key := _activity_key(s.activity)
		var decay: Dictionary = stats["decay_per_hour"]
		var food_loss := float(decay["food"][key]) / MIN_PER_HOUR
		var water_loss := float(decay["water"][key]) / MIN_PER_HOUR
		var stamina_loss := float(decay["stamina"][key]) / MIN_PER_HOUR
		if s.job == "runner":
			stamina_loss *= float(GameData.job("runner").get("stamina_decay_mult", 1.0))
		if s.activity == Survivor.Activity.EXPEDITION:
			water_loss *= expeditions.water_decay_mult(s)
			stamina_loss *= expeditions.stamina_decay_mult(s)
		if s.upset_minutes > 0:
			water_loss += float(GameData.injuries["upset"]["extra_water_per_hour"]) / MIN_PER_HOUR
			s.upset_minutes -= 1
			s.health += float(GameData.config["collapse"]["upset_health_per_hour"]) / MIN_PER_HOUR
			s.harm = "poison"
		s.food = max(0.0, s.food - food_loss)
		s.water = max(0.0, s.water - water_loss)
		s.stamina = max(0.0, s.stamina - stamina_loss)
		if s.activity == Survivor.Activity.SLEEP:
			var gain := float(stats["sleep_gain_floor"])
			if spot < beds.size():
				gain = beds[spot]
			spot += 1
			if s.injury == "infected":
				gain *= float(GameData.injuries["infected"]["sleep_gain_mult"])
			s.stamina = min(100.0, s.stamina + gain / MIN_PER_HOUR)
		elif s.stamina <= 0.0:
			# passed out from exhaustion
			s.forced_sleep_minutes = int(float(stats["stamina_zero"]["sleep_hours"]) * MIN_PER_HOUR)
			change_morale(float(stats["stamina_zero"]["morale"]))
			_warn("WARN_EXHAUSTED", s)
		# eat and drink when low (only at the base)
		if s.at_base:
			if s.food < float(auto["eat_below"]):
				_eat(s)
			if s.water < float(auto["drink_below"]):
				_drink(s)
		# health
		var zero: Dictionary = stats["at_zero_health_per_hour"]
		var damage := 0.0
		if s.food <= 0.0:
			damage += float(zero["food"])
		if s.water <= 0.0:
			damage += float(zero["water"])
		if damage > 0.0:
			s.health -= damage / MIN_PER_HOUR
			s.cause_of_death = "CAUSE_STARVATION"
			s.harm = "weak"
			_warn("WARN_STARVING", s)
		else:
			var heal: Dictionary = stats["natural_heal"]
			var resting := s.activity == Survivor.Activity.REST or s.activity == Survivor.Activity.SLEEP
			if resting and s.injury == "" and s.food >= float(heal["needs_food"]) and s.water >= float(heal["needs_water"]):
				s.health = min(s.max_health, s.health + float(heal["per_hour"]) / MIN_PER_HOUR)
		_tick_injury(s)
		care.tick_bite(s)
		s.health = min(s.health, s.max_health)
		if s.health <= 0.0 and s.life == Survivor.Life.OK:
			s.health = 0.0
			_collapse(s)
	_progress_work()
	_tick_visitors()
	expeditions.tick()
	contacts.tick()
	radio.tick()
	if GameClock.hour == int(GameData.night.get("raid_check_hour", 22)) and GameClock.minute == 0:
		_light_up()
	raids.tick()
	_tick_morale()
	_check_end()
	survivors_changed.emit()


func _activity_key(a: Survivor.Activity) -> String:
	match a:
		Survivor.Activity.SLEEP:
			return "sleep"
		Survivor.Activity.WORK:
			return "work"
		Survivor.Activity.EXPEDITION:
			return "expedition"
	return "rest"


## Sleep gains per spot, best first: sleeping bags, then beds, then floor.
func _sleep_spots() -> Array[float]:
	var spots: Array[float] = []
	for i in count("sleeping_bag"):
		spots.append(float(GameData.item("sleeping_bag").get("sleep_gain", 8)))
	var bed_gain := float(GameData.facility("bed").get("effects", {}).get("sleep_gain", 7))
	for i in int(built.get("bed", 0)) + int(built.get("infirmary_bed", 0)):
		spots.append(bed_gain)
	return spots


## People at the base tonight without a bed or a sleeping bag.
func floor_sleepers() -> int:
	var n := 0
	for s in survivors:
		if s.is_active() and s.at_base:
			n += 1
	return max(0, n - _sleep_spots().size())


func _eat(s: Survivor) -> void:
	# cooked food that spoils goes first, then canned food (cold)
	for id: String in ["heated_can", "meat_skewer", "veggie_soup", "canned_food", "ration"]:
		if count(id) > 0:
			var it: Dictionary = GameData.item(id)
			take_item(id)
			s.food = min(100.0, s.food + float(it.get("food", 0)))
			s.water = min(100.0, s.water + float(it.get("water", 0)))
			foods_today[id] = true
			return
	_warn("WARN_NO_FOOD", null)


func _drink(s: Survivor) -> void:
	for id: String in ["clean_water", "bottled_water"]:
		if count(id) > 0:
			take_item(id)
			s.water = min(100.0, s.water + float(GameData.item(id).get("water", 30)))
			return
	if count("dirty_water") > 0:
		take_item("dirty_water")
		var dirty: Dictionary = GameData.item("dirty_water")
		s.water = min(100.0, s.water + float(dirty.get("water", 30)))
		if int(durability.get("water_filter", 0)) > 0:
			durability["water_filter"] = int(durability["water_filter"]) - 1  # filtered on the spot
		elif _rng.randf() < float(dirty.get("sickness", {}).get("chance", 0.4)):
			s.upset_minutes = int(float(GameData.injuries["upset"]["hours"]) * MIN_PER_HOUR)
			_warn("WARN_UPSET", s)
		return
	_warn("WARN_NO_WATER", null)


# ------------------------------------------------------------------ injuries

## Give a survivor an injury (a worse one replaces a lighter one).
func injure(s: Survivor, kind: String) -> void:
	if not s.is_alive():
		return
	var order := {"": 0, "light": 1, "serious": 2, "infected": 3}
	change_morale(float(GameData.config["morale"]["daily"]["injury"]))
	if s.injury != "" and int(order.get(kind, 0)) <= int(order.get(s.injury, 0)):
		if s.injury == "light" and kind == "light":
			kind = "serious"  # hurt again on top of a light injury
		else:
			return
	s.injury = kind
	s.injury_minutes = 0
	s.splinted = false
	s.disinfect_doses = 0
	_warn("WARN_INJ_" + kind.to_upper(), s)
	_ask_treatment(s)


func _nurse_at_base() -> bool:
	for n in survivors:
		if (n.job == "nurse" or n.job == "doctor") and n.is_active() and n.at_base:
			return true
	return false


## Tell the player someone needs treating (treatment itself is ordered on the card, see Care).
func _ask_treatment(s: Survivor) -> void:
	var n: Dictionary = care.need(s)
	if n.is_empty() or not s.at_base:
		return
	var what := String(n["what"])
	_warn("WARN_NEEDS_TREAT", s, {"item": GameData.display_name(GameData.item(what)) if GameData.items.has(what) else tr("TREAT_AMPUTATE")})


func _tick_injury(s: Survivor) -> void:
	if s.injury == "":
		return
	s.injury_minutes += 1
	if s.at_base and s.injury != "infected" and int(built.get("infirmary_bed", 0)) > 0:
		s.injury_minutes += int(GameData.facility("infirmary_bed")["effects"].get("heal_speed", 2.0)) - 1
	var inj: Dictionary = GameData.injuries
	if s.injury_minutes % (6 * 60) == 0:
		_ask_treatment(s)
	match s.injury:
		"light":
			var l: Dictionary = inj["light"]
			if s.injury_minutes % 1440 == 0 and _rng.randf() < float(l["infection_chance_per_day"]):
				_set_infected(s)
			elif s.injury_minutes >= int(float(l["heals_days"]) * 1440.0):
				s.injury = ""
		"serious":
			var r: Dictionary = inj["serious"]
			if s.splinted:
				if s.injury_minutes >= int(float(r["heals_days_with_splint"]) * 1440.0):
					s.injury = ""
			else:
				s.health += float(r["health_per_hour"]) / MIN_PER_HOUR
				s.cause_of_death = "CAUSE_INJURY"
				s.harm = "bleed"
				if s.injury_minutes == int(float(r["infection_after_hours"]) * MIN_PER_HOUR) and _rng.randf() < float(r["infection_chance"]):
					_set_infected(s)
		"infected":
			var f: Dictionary = inj["infected"]
			s.health += float(f["health_per_hour"]) / MIN_PER_HOUR
			s.cause_of_death = "CAUSE_INFECTION"
			s.harm = "infection"
			if s.disinfect_doses == 0 and s.injury_minutes >= int(float(f["collapse_after_days"]) * 1440.0):
				s.health = 0.0


func _set_infected(s: Survivor) -> void:
	s.injury = "infected"
	s.injury_minutes = 0
	s.disinfect_doses = 0
	_warn("WARN_INJ_INFECTED", s)
	_ask_treatment(s)


## Night watch hours (22:00-04:00).
func _on_watch(hour: int) -> bool:
	return hour >= int(GameData.config["auto"]["sleep_from_hour"]) or hour < 4


func set_guard(s: Survivor, on: bool) -> void:
	s.guard = on and s.is_active() and s.at_base
	s.guard_wanted = on
	night_changed.emit()


# ------------------------------------------------------------------ collapse & death

## Collapse and rescue live in Care (src/survivor/care.gd).
func _collapse(s: Survivor) -> void:
	care.collapse(s)


func _try_revive(s: Survivor) -> void:
	care.try_revive(s)


# ------------------------------------------------------------------ new people

## A new survivor joins (expedition rescue, a visitor, or a radio contact).
func join(job_id: String = "", hurt: bool = false) -> Survivor:
	var rc: Dictionary = GameData.config["recruit"]
	var alive := 0
	for s in survivors:
		if s.is_alive():
			alive += 1
	if alive >= int(rc["max_people"]):
		return null
	if job_id == "" or job_id == "random":
		job_id = _roll_job()
	var names: Array = rc["names"]
	var used: Dictionary = {}
	for s in survivors:
		used[s.name_key] = true
	var name_key := String(names[_rng.randi_range(0, names.size() - 1)])
	for n: String in names:
		if not used.has(n):
			name_key = n
			break
	var stat := float(rc["start_stats"]) + float(GameData.job(job_id).get("start_bonus", 0))
	var sv := Survivor.new(_next_survivor_id(), name_key, job_id, stat)
	sv.joined_day = GameClock.day
	survivors.append(sv)
	if hurt or _rng.randf() < float(rc["hurt_chance"]):
		sv.injury = "light"
	joined += 1
	_warn("WARN_JOINED", sv, {"job": GameData.display_name(GameData.job(job_id))})
	survivors_changed.emit()
	return sv


func _next_survivor_id() -> int:
	var m := 0
	for s in survivors:
		m = max(m, s.id)
	return m + 1


## Jobs not yet at the base are twice as likely; civilians 20%; doctor and electrician from mid game.
func _roll_job() -> String:
	var rc: Dictionary = GameData.config["recruit"]
	if _rng.randf() < float(rc["civilian_share"]):
		return "civilian"
	var have: Dictionary = {}
	for s in survivors:
		if s.is_alive():
			have[s.job] = true
	var weights: Dictionary = {}
	var total := 0.0
	for j: String in rc["jobs"]:
		if rc["mid_jobs"].has(j) and GameClock.day < int(rc["mid_from_day"]):
			continue
		var w := float(rc["jobs"][j]) * (1.0 if have.has(j) else float(rc["unseen_job_weight"]))
		weights[j] = w
		total += w
	var roll := _rng.randf() * total
	for j: String in weights:
		roll -= float(weights[j])
		if roll <= 0.0:
			return j
	return "civilian"


# ------------------------------------------------------------------ morale, days, end of run

func change_morale(delta: float) -> void:
	morale = clamp(morale + delta, 0.0, 100.0)
	morale_changed.emit(morale)


func _tick_morale() -> void:
	if morale <= 0.0:
		morale_zero_minutes += 1
	else:
		morale_zero_minutes = 0


func _on_day_started(_day: int) -> void:
	pass  # the daily update runs at 06:00 instead, see _morning()


## Runs once every in-game morning (06:00): rain water, spoilage, morale from
## yesterday's meals, trace decay.
func morning() -> void:
	var cfg: Dictionary = GameData.config
	var day := GameClock.day
	var rain := weather_today() == "rain"
	# rain collectors (Lv2 adds on top)
	for fid: String in built:
		var eff: Dictionary = GameData.facility(fid).get("effects", {})
		var daily: Dictionary = eff.get("daily_rain" if rain else "daily", {})
		for id: String in daily:
			add_item(id, int(daily[id]) * int(built[fid]))
	_tick_gardens(rain)
	salvage_today = 0
	lit_tonight = false
	raids.morning()
	# spoilage
	var kept: Array[Dictionary] = []
	var spoiled := 0
	for batch in raw_food:
		var life_days := int(GameData.item(batch["item"]).get("spoil_days", 99))
		if day - int(batch["day"]) < life_days:
			kept.append(batch)
		else:
			spoiled += 1
			inventory[batch["item"]] = max(0, count(batch["item"]) - 1)
	raw_food = kept
	if spoiled > 0:
		_warn("WARN_SPOILED", null)
	cooks_today = 0
	expeditions.morning()
	# morale from yesterday's meals
	var md: Dictionary = cfg["morale"]["daily"]
	if foods_today.size() >= 2:
		change_morale(float(md["two_food_kinds"]))
	elif foods_today.size() == 1 and foods_today.keys() == foods_yesterday.keys():
		change_morale(float(md["same_food_two_days"]))
	foods_yesterday = foods_today.duplicate()
	foods_today.clear()
	var fl: Dictionary = cfg["morale"].get("floor_sleepers", {})
	if not fl.is_empty() and floor_sleepers() >= int(fl["min"]):
		change_morale(float(fl["morale"]))
		_warn("WARN_FLOOR", null, {"n": floor_sleepers()})
	# trace decay
	var tr_cfg: Dictionary = GameData.night["trace"]
	trace = max(0.0, trace - float(tr_cfg["morning_decay"]) - (float(tr_cfg["rain_extra_decay"]) if rain else 0.0))
	# facilities that produce something every morning (rat trap); their smell counts for today
	for fid: String in built:
		var eff: Dictionary = GameData.facility(fid).get("effects", {})
		var dr: Dictionary = eff.get("daily_random", {})
		for id: String in dr:
			for k in int(built[fid]):
				add_item(id, _rng.randi_range(int(dr[id][0]), int(dr[id][1])) + _job_bonus("rat_trap_add"))
		trace += float(eff.get("daily_trace", 0)) * int(built[fid])
	turned_bonus = 0
	# a visitor at the door (from day 3)
	var rc: Dictionary = cfg["recruit"]
	if day >= int(rc["visitor_from_day"]) and not is_alone() and _rng.randf() < float(rc["visitor_chance"]):
		join()
	contacts.morning()
	# morale zero: someone may leave (never the crafter: that is the base falling apart)
	if morale <= 0.0 and _rng.randf() < float(cfg["morale"]["zero_leave_chance"]):
		var here := living().filter(func(x: Survivor) -> bool: return x.is_active() and not x.is_hero)
		if not here.is_empty():
			var gone: Survivor = here[_rng.randi_range(0, here.size() - 1)]
			gone.life = Survivor.Life.LEFT
			_warn("WARN_LEFT", gone)
	inventory_changed.emit()


## Sum of a job field over active companions at the base (e.g. the farmer's extra rat).
func _job_bonus(field: String) -> int:
	var n := 0
	for s in survivors:
		if s.is_active() and s.at_base:
			n += int(GameData.job(s.job).get(field, 0))
	return n


func _check_end() -> void:
	if GameClock.minute == 0 and GameClock.hour == int(GameData.config["auto"]["wake_hour"]):
		morning()
	if living().is_empty():
		_end(&"wiped_out")
		return
	var zero_limit := int(float(GameData.config["morale"]["zero_lose_hours"]) * MIN_PER_HOUR)
	if morale_zero_minutes >= zero_limit:
		_end(&"base_collapsed")
		return
	var proto: Dictionary = GameData.config["prototype"]
	if GameClock.day >= int(proto["run_days"]) and GameClock.hour >= int(proto["helicopter_hour"]):
		_end(&"rescued")


func _end(r: StringName) -> void:
	if ended:
		return
	ended = true
	result = r
	run_ended.emit(r, compute_score())


## Score lines for the result screen: [label key, count, points].
func score_breakdown() -> Array:
	var sc: Dictionary = GameData.score
	var won := result == &"rescued"
	var days := int(GameData.config["prototype"]["run_days"]) if won else GameClock.day
	var rows: Array = [["SCORE_DAYS", days, days * int(sc["per_day"])]]
	if won:
		rows.append(["SCORE_WIN", 1, int(sc["win"])])
		var boarded := 0
		for s in survivors:
			if s.is_active() and s.at_base:
				boarded += 1
		rows.append(["SCORE_BOARDED", boarded, boarded * int(sc["per_boarded"])])
	if joined > 0:
		rows.append(["SCORE_JOINED", joined, joined * int(sc["per_joined"])])
	if deaths > 0:
		rows.append(["SCORE_DEATHS", deaths, deaths * int(sc["per_death"])])
	var fw := 0
	var mats := 0
	for id: String in inventory:
		var cat := String(GameData.item(id).get("category", ""))
		if cat in ["food", "water", "food_raw"]:
			fw += count(id)
		elif cat == "material":
			mats += count(id)
	rows.append(["SCORE_FOOD_WATER", fw, fw * int(sc["per_food_water"])])
	rows.append(["SCORE_MATERIALS", mats, mats * int(sc["per_material"])])
	if not blueprints.is_empty():
		rows.append(["SCORE_BLUEPRINTS", blueprints.size(), blueprints.size() * int(sc["per_blueprint"])])
	return rows


## Score formula from score.json (helicopter boarding = active survivors at the base).
func compute_score() -> int:
	var total := 0
	for row: Array in score_breakdown():
		total += int(row[2])
	return total


static func grade(score_value: int) -> String:
	for g: Array in GameData.score.get("prototype_grades", GameData.score["grades"]):
		if score_value >= int(g[1]):
			return String(g[0])
	return "C"


# ------------------------------------------------------------------ helpers

func _make_weather() -> void:
	weather_by_day.clear()
	var odds: Dictionary = GameData.weather["prototype"]
	var block: Array = GameData.weather["block_days"]
	var day := 1
	var total_days := int(GameData.config["prototype"]["run_days"]) + 1
	while day <= total_days:
		var roll := _rng.randf() * (float(odds["clear"]) + float(odds["rain"]))
		var w := "clear" if roll < float(odds["clear"]) else "rain"
		for i in _rng.randi_range(int(block[0]), int(block[1])):
			weather_by_day[day] = w
			day += 1


func warn(key: String, s: Survivor, extra: Dictionary = {}) -> void:
	_warn(key, s, extra)


## Warnings fire once per survivor per in-game hour so the log stays readable.
func _warn(key: String, s: Survivor, extra: Dictionary = {}) -> void:
	var tag := "%s:%d:%d:%d:%s" % [key, s.id if s else 0, GameClock.day, GameClock.hour, extra.get("item", "")]
	if _warned.has(tag) and extra.is_empty():
		return
	_warned[tag] = true
	var fields := {"name": tr(s.name_key) if s else ""}
	fields.merge(extra)
	warning.emit(tr(key).format(fields))
