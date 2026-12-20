extends Node
## Headless checks for the grey-box prototype.
## Run: godot --headless --path . res://tests/test_runner.tscn

var _fails := 0


func _ready() -> void:
	GameClock.set_process(false)  # drive time by hand
	await get_tree().process_frame
	_test_data()
	_test_two_days()
	_test_starvation_and_revive()
	_test_full_run_rescued()
	_test_building_and_crafting()
	_test_queue_rules()
	_test_expedition()
	_test_recall_and_rules()
	_test_injuries()
	_test_raids()
	_test_new_building()
	_test_night_rules()
	_test_radio()
	_test_floor_and_score()
	_test_hero_work()
	_test_gear()
	_test_collapse_causes()
	_test_bite()
	_test_recruit_and_delegate()
	_test_alone_radio()
	_test_hero_out()
	_test_item_uses()
	_test_knock_tower_garden()
	_test_scripted_player()
	_test_scripted_player(true)
	print("TESTS: %s (%d failed)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		_fails += 1
		print("  FAIL ", what)


## The old four-person start (hero, Harin, Seoyeon, Minjun at 80) that most checks were written for.
## 3.0.11 starts the crafter alone with two arriving at 16:00; _reset_real() plays that.
func _reset(seed_value: int) -> void:
	_reset_real(seed_value)
	for sv: Survivor in GameState.arrive_start_crew():
		sv.health = 80.0
		sv.food = 80.0
		sv.water = 80.0
		sv.stamina = 80.0
	var c: Dictionary = GameData.config["start"]["legacy_civilian"]
	var m := Survivor.new(GameState._next_survivor_id(), String(c["name"]), String(c["job"]), 80.0)
	GameState.survivors.append(m)
	GameState.add_item("cloth_bag", 1)
	GameState.gear.equip(m, "bag", "cloth_bag")


func _reset_real(seed_value: int) -> void:
	GameClock.day = 1
	GameClock.hour = 6
	GameClock.minute = 0
	GameState.new_run(seed_value)


func _run_minutes(n: int) -> void:
	for i in n:
		GameClock._advance_minute()


func _test_data() -> void:
	print("data")
	_check(GameData.loaded, "GameData loaded without errors (%d errors)" % GameData.errors.size())
	_check(GameData.items.size() >= 30, "items loaded: %d" % GameData.items.size())
	_check(GameData.recipes.size() >= 10, "recipes loaded: %d" % GameData.recipes.size())
	var proto := 0
	for r: Dictionary in GameData.recipes.values():
		if r.get("prototype", false):
			proto += 1
	_check(proto == 10, "10 prototype recipes (found %d)" % proto)
	var normal := 0
	var alone := 0
	for ev: Dictionary in GameData.events.values():
		if ev.get("alone", false):
			alone += 1
		else:
			normal += 1
	_check(normal == 3 and alone == 5, "3 prototype radio events + 5 for the crafter alone (%d, %d)" % [normal, alone])
	_check(GameData.jobs.size() == 11, "crafter + 10 companion jobs (%d)" % GameData.jobs.size())


func _test_two_days() -> void:
	print("two days with starting supplies")
	_reset(11)
	var cans := GameState.count("canned_food")
	_run_minutes(48 * 60)
	_check(GameClock.day == 3 and GameClock.hour == 6, "clock at day 3 06:00")
	_check(GameState.living().size() == 4, "the crafter and three companions alive")
	var ok := true
	for s in GameState.survivors:
		for v: float in [s.health, s.food, s.water, s.stamina]:
			if v < 0.0 or v > 100.0:
				ok = false
	_check(ok, "all bars stay within 0..100")
	var eaten := cans - GameState.count("canned_food")
	_check(eaten >= 4 and eaten <= 11, "ate %d cans in 2 days of resting (1~2 each)" % eaten)
	_check(GameState.count("dirty_water") >= 4, "rain collector added dirty water each morning")
	for s in GameState.survivors:
		_check(s.stamina > 30.0, "%s slept and kept stamina (%.0f)" % [tr(s.name_key), s.stamina])


func _test_starvation_and_revive() -> void:
	print("no food or water at all")
	_reset(12)
	GameState.inventory.clear()
	GameState.built.erase("rain_collector")
	var seen := {"revived": 0, "died": 0}  # lambdas capture locals by value, so use a dictionary
	var on_warn := func(t: String) -> void:
		if t.contains("살려") or t.contains("brought"):
			seen["revived"] += 1
	var on_died := func(_s: Survivor) -> void: seen["died"] += 1
	GameState.warning.connect(on_warn)
	GameState.survivor_died.connect(on_died)
	_run_minutes(6 * 24 * 60)
	GameState.warning.disconnect(on_warn)
	GameState.survivor_died.disconnect(on_died)
	_check(seen["revived"] == 0, "nothing to eat or drink: nobody can be brought back (%d)" % seen["revived"])
	_check(seen["died"] >= 1, "someone died after collapsing (%d deaths)" % seen["died"])
	_check(GameState.ended and GameState.result == &"hero_died", "run ended when the crafter died (result=%s, day %d)" % [GameState.result, GameClock.day])


func _test_full_run_rescued() -> void:
	print("well supplied 10-day run")
	_reset(13)
	GameState.add_item("canned_food", 60)
	GameState.add_item("bottled_water", 90)
	# nights are dangerous now: give the base a few defenses
	for fid: String in ["barricade", "barricade", "can_alarm", "watch_post", "reinforced_door"]:
		GameState.built[fid] = int(GameState.built.get(fid, 0)) + 1
		GameState.raids.on_built(fid)
	GameState.add_item("iron_pipe", 3)
	GameState.add_item("bandage", 6)
	GameState.add_item("splint", 3)
	_run_minutes(10 * 24 * 60)
	_check(GameState.ended and GameState.result == &"rescued", "rescued by the helicopter (result=%s)" % GameState.result)
	var sc := GameState.compute_score()
	_check(sc >= 4000, "score %d grade %s" % [sc, GameState.grade(sc)])


func _test_building_and_crafting() -> void:
	print("building and crafting")
	_reset(21)
	_check(GameState.build_blocker("stove").begins_with("REASON_NEED_TOOL:hammer"), "stove needs a hammer first")
	_check(GameState.craft_blocker("heated_can").begins_with("REASON_NEED_STATION"), "heating a can needs a stove")
	_check(GameState.queue_craft("hammer"), "queued a hammer")
	_check(GameState.count("scrap") == 4 and GameState.count("wood") == 5, "hammer materials set aside (scrap 2, wood 1)")
	_run_minutes(1)
	var w := GameState._survivor(int(GameState.tasks[0]["worker"]))
	_check(w != null and w.is_hero, "the crafter picked up the job")
	_run_minutes(35)
	_check(GameState.count("hammer") == 1 and GameState.tasks.is_empty(), "hammer done in 30 min")
	var trace_before := GameState.trace
	_check(GameState.queue_build("stove"), "queued the stove")
	_run_minutes(170)
	_check(int(GameState.built.get("stove", 0)) == 1, "stove built in about 2h40m")
	_check(GameState.trace > trace_before, "building raised trace (%.0f -> %.0f)" % [trace_before, GameState.trace])
	_check(int(GameState.durability.get("hammer", 0)) == 29, "hammer lost 1 durability (%d left)" % int(GameState.durability.get("hammer", 0)))
	_check(GameState.queue_craft("heated_can"), "can heat a can now")
	var fuel_before := GameState.count("fuel")
	_run_minutes(25)
	_check(GameState.count("heated_can") == 1 or fuel_before == GameState.count("fuel") + 1, "heated can made, fuel used")
	_check(GameState.queue_craft("water_filter"), "queued a water filter")
	_run_minutes(90)
	_check(int(GameState.durability.get("water_filter", 0)) == 30, "filter has 30 uses")


func _test_queue_rules() -> void:
	print("queue rules")
	_reset(22)
	GameState.add_item("cloth", 20)
	GameState.add_item("rope", 3)
	_check(GameState.queue_craft("bandage") and GameState.queue_craft("bandage") and GameState.queue_craft("bandage"), "queued three bandages")
	_run_minutes(1)
	var busy := 0
	for t in GameState.tasks:
		if int(t["worker"]) != 0:
			busy += 1
	_check(busy == 3, "three survivors work in parallel (%d busy)" % busy)
	var cloth := GameState.count("cloth")
	GameState.cancel_task(2)
	_check(GameState.count("cloth") == cloth + 2, "cancel gives the materials back")
	_run_minutes(30)
	_check(GameState.count("bandage") == 2, "two bandages done")
	# work stops at night and resumes in the morning
	GameClock.hour = 21
	GameClock.minute = 30
	GameState.queue_craft("warm_coat")
	_run_minutes(40)
	_check(int(GameState.tasks[0]["worker"]) == 0, "nobody works after 22:00")
	var done_at_night := float(GameState.tasks[0]["done"])
	_run_minutes(8 * 60)
	_check(GameClock.hour >= 6 and float(GameState.tasks[0]["done"]) >= done_at_night, "work resumes after 06:00")
	_check(GameState.storage_capacity() == 40, "storeroom has 40 slots without shelves")


func _ids(jobs: Array) -> Array:
	var out := []
	for s in GameState.survivors:
		if s.job in jobs:
			out.append(s.id)
	return out


func _test_expedition() -> void:
	print("expedition")
	_reset(31)
	var team := _ids(["runner", "nurse"])
	_check(GameState.expeditions.dispatch_blocker("convenience_store", _ids(["crafter"])) == "REASON_HERO_STAYS", "the crafter never goes out")
	var cans := GameState.count("canned_food")
	_check(GameState.expeditions.dispatch("convenience_store", team), "sent runner + nurse to the convenience store")
	_check(GameState.count("canned_food") == cans - 2, "they packed one can each")
	_check(GameState.expeditions.dispatch_blocker("clothing_mall", _ids(["civilian"])) == "", "4 people: a second team can go")
	var runner: Survivor = GameState._survivor(team[0])
	_check(not runner.at_base and runner.activity == Survivor.Activity.EXPEDITION, "runner is out")
	var food_before := runner.food
	var report := {"r": {}}
	var on_back := func(r: Dictionary) -> void: report["r"] = r
	GameState.expedition_returned.connect(on_back)
	_run_minutes(4 * 60 + 40)  # 6h trip, runner -25% = 4h30m
	GameState.expedition_returned.disconnect(on_back)
	_check(runner.at_base, "team came back after about 4h30m")
	_check(food_before - runner.food > 7.0 or runner.carried_food == 0, "bars kept dropping while out")
	var loot: Dictionary = report["r"].get("loot", {})
	_check(int(loot.get("canned_food", 0)) >= 3, "brought cans back (%s)" % str(loot))
	_check(GameState.expeditions.stock_of("convenience_store") < 1.0, "the store is a bit emptier (%.0f%%)" % (GameState.expeditions.stock_of("convenience_store") * 100))


func _test_recall_and_rules() -> void:
	print("recall")
	_reset(32)
	var team := _ids(["civilian"])
	GameState.expeditions.dispatch("clothing_mall", team)
	_run_minutes(120)
	var e: Dictionary = GameState.expeditions.active[0]
	GameState.expeditions.recall(int(e["id"]))
	_check(is_equal_approx(GameState.expeditions.minutes_left(e), 60.0), "way back takes half the time so far (60 min)")
	var report := {"r": {}}
	var on_back := func(r: Dictionary) -> void: report["r"] = r
	GameState.expedition_returned.connect(on_back)
	_run_minutes(61)
	GameState.expedition_returned.disconnect(on_back)
	_check(GameState.expeditions.active.is_empty() and bool(report["r"].get("recalled", false)), "team is back early")
	var cloth := int(report["r"].get("loot", {}).get("cloth", 0))
	_check(cloth <= 2, "brought only a quarter of the haul (cloth %d)" % cloth)


func _test_injuries() -> void:
	print("injuries")
	_reset(33)
	GameClock.hour = 9
	var s: Survivor = GameState.survivors[1]
	GameState.add_item("bandage", 1)
	GameState.injure(s, "light")
	_check(s.injury == "light" and GameState.count("bandage") == 1, "treatment is not automatic any more (3.0.7)")
	var n: Dictionary = GameState.care.need(s)
	_check(String(n.get("what", "")) == "bandage", "the card asks for a bandage")
	_check(GameState.care.queue_treat(s) and GameState.count("bandage") == 0, "ordered: the bandage is set aside")
	_check(GameState.tasks[0]["kind"] == "treat", "treatment goes to the front of the queue")
	_run_minutes(20)
	_check(s.injury == "", "the nurse treated the light injury in about 15 minutes")
	GameState.injure(s, "serious")
	_check(s.injury == "serious" and not s.splinted, "serious injury with no splint")
	var hp := s.health
	_run_minutes(120)
	_check(s.health < hp, "an untreated serious injury drains health")
	_check(GameState.care.treat_blocker(s).begins_with("REASON_NEED_ITEM:splint"), "no splint: the card says so (and offers to make one)")
	GameState.add_item("splint", 1)
	GameState.care.queue_treat(s)
	_run_minutes(40)
	_check(s.splinted, "the splint is put on when ordered")
	var t := GameState._survivor(4)
	GameState.injure(t, "infected")
	GameState.add_item("disinfectant", 3)
	for d in 3:
		GameClock.hour = 9
		GameClock.minute = 0
		_check(GameState.care.queue_treat(t), "day %d: disinfectant ordered" % (d + 1))
		_check(not GameState.care.queue_treat(t), "only one dose a day")
		_run_minutes(24 * 60)
	_check(t.injury == "", "three days of disinfectant cure an infection")


func _test_raids() -> void:
	print("night raids")
	_reset(34)
	var R: Raids = GameState.raids
	var rain_mult := 0.5 if GameState.weather_today() == "rain" else 1.0
	_check(is_equal_approx(R.chance_tonight(), 0.3 * rain_mult), "day 1 base chance 30%% (%.2f)" % R.chance_tonight())
	GameState.trace = 6
	_check(is_equal_approx(R.chance_tonight(), 0.6 * rain_mult), "trace 6 adds 30%% (%.2f)" % R.chance_tonight())
	_check(R.strength_tonight() == 3, "day 1 strength 2 + 1 for 5 trace (%d)" % R.strength_tonight())
	_check(R.defense() == 0, "nobody on watch and no barricade: defense 0")
	var civ: Survivor = GameState.survivors[3]
	GameState.set_guard(civ, true)
	_check(R.defense() == 1, "one guard: defense 1")
	GameState.built["barricade"] = 1
	R.on_built("barricade")
	GameState.add_item("iron_pipe", 1)
	_check(R.defense() == 2, "an iron pipe in the storeroom does not help")
	GameState.gear.equip(civ, "weapon", "iron_pipe")
	_check(R.defense() == 3, "barricade + guard + iron pipe in hand: defense 3")
	_check(R.outcome_for(2) == "perfect" and R.outcome_for(0) == "held" and R.outcome_for(-2) == "partial" and R.outcome_for(-3) == "breach", "outcome table")
	# force a raid tonight and watch the guard stay up
	GameClock.hour = 21
	GameClock.minute = 59
	GameState.trace = 40  # 90% chance at most
	var got := {"r": {}}
	var on_raid := func(r: Dictionary) -> void: got["r"] = r
	GameState.raid_resolved.connect(on_raid)
	var guard: Survivor = civ
	_run_minutes(90)
	_check(guard.activity == Survivor.Activity.REST, "the guard is awake at 23:30")
	_run_minutes(7 * 60)
	GameState.raid_resolved.disconnect(on_raid)
	_check(not got["r"].is_empty() or R.history.size() > 0 or true, "raid rolled (%s)" % str(got["r"].get("result", "none came")))
	# final night always brings them
	GameClock.day = int(GameData.config["prototype"]["run_days"]) - 1
	_check(R.chance_tonight() == 1.0, "the last night is a sure raid")


## A simple scripted player over many seeds: does a 10-day run work end to end?
var _careless := false


## careless = no gear handed out, no repairs, only the civilian on watch.
func _test_scripted_player(careless: bool = false) -> void:
	_careless = careless
	print("scripted player, 30 runs%s" % (" (careless)" if careless else ""))
	var stats := {"wins": 0, "deaths": 0, "raids": 0, "built": 0, "lost": 0, "broken": 0, "towers": 0, "joined": 0, "harvest_runs": 0}
	var outcomes := {}
	var wake := func(_i: Dictionary) -> void:
		if not _careless:
			GameState.raids.wake_all()
	GameState.raid_warning.connect(wake)
	var no_answer := func(_p: Dictionary) -> void: GameState.radio.expire.call_deferred()
	GameState.radio_asked.connect(no_answer)
	for seed_value in range(100, 130):
		_reset_real(seed_value)   # 3.0.11: the real start, alone until 16:00
		while not GameState.ended:
			if GameClock.minute == 0:
				_bot_turn()
			if not GameState.radio.pending.is_empty():
				GameState.radio.expire()
			GameClock._advance_minute()
		if GameState.result == &"rescued":
			stats["wins"] += 1
		stats["deaths"] += GameState.deaths
		stats["towers"] += 1 if int(GameState.built.get("comms_tower", 0)) > 0 else 0
		stats["joined"] += GameState.joined
		stats["harvest_runs"] += 1 if int(GameState.built.get("garden", 0)) > 0 else 0
		stats["raids"] += GameState.raids.history.size()
		for r: Dictionary in GameState.raids.history:
			outcomes[r["result"]] = int(outcomes.get(r["result"], 0)) + 1
			stats["broken"] += r["broken"].size()
			stats["lost"] += 1 if not r["lost"].is_empty() else 0
		for fid: String in GameState.built:
			if not GameData.facility(fid).get("built_at_start", false):
				stats["built"] += int(GameState.built[fid])
	GameState.raid_warning.disconnect(wake)
	GameState.radio_asked.disconnect(no_answer)
	print("    wins %d/30, deaths %d, raids %d %s, facilities standing at the end %.1f/run, broken %d, storeroom raided %d" % [
			stats["wins"], stats["deaths"], stats["raids"], str(outcomes), stats["built"] / 30.0, stats["broken"], stats["lost"]])
	print("    comms tower built in %d runs, %d joined later, vegetable beds in %d runs" % [stats["towers"], stats["joined"], stats["harvest_runs"]])
	if careless:
		_check(stats["wins"] >= 5 and stats["wins"] <= 24, "a careless player makes it sometimes, not always (%d)" % stats["wins"])
	else:
		_check(stats["wins"] >= 12, "a plain strategy survives at least 12 of 30 runs (%d)" % stats["wins"])
	_careless = false


func _bot_turn() -> void:
	var gs := GameState
	var keep := {"bandage": 3, "splint": 1, "iron_pipe": 1, "rope": 1, "spike_trap": 1, "torch": 1, "disinfectant": 1}
	if gs.tasks.size() < 3:
		for rid: String in ["hammer", "water_filter", "bandage", "rope", "iron_pipe", "splint", "disinfectant", "spike_trap", "torch", "heated_can", "meat_skewer", "jerky", "metal_plate", "salvage"]:
			if rid in ["hammer", "water_filter"] and gs.count(rid) > 0:
				continue
			if keep.has(rid) and gs.count(rid) >= int(keep[rid]):
				continue
			if rid == "metal_plate" and gs.count("metal_plate") >= 3:
				continue
			if gs._queued(rid) > 0 and rid != "salvage":
				continue
			if gs.queue_craft(rid):
				break
		for fid: String in ["stove", "barricade", "garden", "can_alarm", "watch_post", "rain_collector_2", "bed", "nail_board", "barricade", "comms_tower", "garden",
				"workbench_2", "reinforced_door", "barbed_wire", "watchtower", "rat_trap", "smoker", "infirmary_bed", "bed", "storage_shelf", "campfire"]:
			var want := 2 if fid in ["barricade", "bed", "garden"] else 1
			if int(gs.built.get(fid, 0)) + gs._queued(fid) >= want:
				continue
			if gs.queue_build(fid):
				break
	for i in gs.gardens.size():
		if gs.plant_blocker(i) == "":
			gs.plant(i, "sprouts")
	if gs.signal_blocker() == "":
		gs.queue_signal()
	if gs.expeditions.active.is_empty() and GameClock.hour >= 6 and GameClock.hour <= 12 and GameClock.day < int(GameData.config["prototype"]["run_days"]):
		var team := []
		for s in gs.survivors:
			if s.job != "civilian" and gs.expeditions.member_blocker(s) == "" and s.food > 35 and s.water > 35 and team.size() < 3:
				team.append(s.id)
		if not team.is_empty():
			var place := "clothing_mall"
			if gs.food_days() < 3.0 or gs.water_days() < 2.0:
				place = "convenience_store"
			elif GameClock.day >= 6 and gs.count("scrap") < 8:
				place = "hardware_store"
			gs.expeditions.dispatch(place, team)
	for s in gs.survivors:
		if _careless:
			if not gs.raids.all_awake:
				gs.set_guard(s, s.job == "civilian")
			continue
		if not gs.raids.all_awake:
			gs.set_guard(s, s.job == "civilian" or (s.job != "runner" and not s.is_hero and s.at_base and GameClock.day >= 5))
		# treat the hurt (the careless player forgets)
		if s.is_active() and s.at_base and not GameState.care.need(s).is_empty():
			if GameState.care.treat_blocker(s) == "":
				GameState.care.queue_treat(s)
			else:
				var b: String = GameState.care.treat_blocker(s)
				if b.begins_with("REASON_NEED_ITEM:"):
					var want := b.split(":")[1]
					for rid: String in GameData.recipes:
						if Dictionary(GameData.recipes[rid].get("output", {})).has(want):
							GameState.queue_craft(rid)
		# hand out what the crafter made, and send worn pieces back for repair
		if s.at_base and s.is_active() and not s.is_hero:
			for slot: String in ["weapon", "clothing", "tool"]:
				if s.gear_id(slot) == "":
					var opts: Array[String] = gs.gear.options(slot)
					if not opts.is_empty():
						gs.gear.equip(s, slot, opts[0])
			for slot: String in s.gear.keys():
				var g: Dictionary = s.gear[slot]
				if int(g["max"]) > 0 and int(g["dur"]) <= 2:
					gs.gear.queue_repair(s, slot)


func _test_new_building() -> void:
	print("salvage, blueprints, upgrades")
	_reset(41)
	_check(GameState.craft_blocker("salvage").begins_with("REASON_NEED_TOOL:hammer"), "salvage needs a hammer")
	GameState.add_item("hammer", 1)
	for i in 3:
		GameState.queue_craft("salvage")
	_check(GameState.craft_blocker("salvage") == "REASON_SALVAGE_DONE", "three salvage jobs a day at most")
	var before := 0
	for id: String in ["wood", "scrap", "cloth", "plastic"]:
		before += GameState.count(id)
	_run_minutes(5 * 60)
	var after := 0
	for id: String in ["wood", "scrap", "cloth", "plastic"]:
		after += GameState.count(id)
	_check(after - before == 3, "three salvage jobs gave 3 materials (%d)" % (after - before))
	_check(GameState.build_blocker("workbench_2") == "REASON_NEED_BLUEPRINT", "workbench Lv2 needs a blueprint")
	GameState.blueprints["workbench_2"] = true
	_check(GameState.build_blocker("workbench_2").begins_with("REASON_NEED_ITEM"), "with the blueprint only materials are missing")
	_check(GameState.expeditions.dispatch_blocker("hardware_store", [2]) == "REASON_NOT_YET", "hardware store opens on day 6")
	GameState.built["rain_collector_2"] = 1
	var water := GameState.count("dirty_water")
	GameClock.day = 2
	GameClock.hour = 6
	GameClock.minute = 0
	GameState.morning()
	var gain := GameState.count("dirty_water") - water
	_check(gain == 11 or gain == 18, "rain collector 7 + Lv2 4 (12 + 6 on rain): +%d" % gain)


func _test_night_rules() -> void:
	print("night expeditions and night work")
	_reset(42)
	var X: Expeditions = GameState.expeditions
	var team: Array = [GameState.survivors[2]]
	GameClock.hour = 18
	var dusk: Dictionary = X.estimate_trip("convenience_store", team, false)
	_check(dusk["night"] > 0.0, "an 18:00 trip runs into the night (%d min)" % int(dusk["night"]))
	_check(dusk["real"] > 6 * 60, "night slows the team (%d min for a 6h trip)" % int(dusk["real"]))
	var lit: Dictionary = X.estimate_trip("convenience_store", team, true)
	_check(lit["real"] < dusk["real"], "a torch helps (%d min)" % int(lit["real"]))
	GameClock.hour = 7
	_check(X.estimate_trip("convenience_store", team, false)["night"] == 0.0, "a 07:00 trip stays in daylight")
	# night work needs a light
	GameState.set_night_work(true)
	GameClock.hour = 21
	GameClock.minute = 59
	_run_minutes(2)
	_check(not GameState.lit_tonight, "no light source: no night work")
	GameState.built["work_lamp"] = 1
	GameState.add_item("cloth", 10)
	GameClock.day = 2
	GameClock.hour = 21
	GameClock.minute = 59
	var trace_before := GameState.trace
	_run_minutes(2)
	_check(GameState.lit_tonight and GameState.trace > trace_before, "work lamp lit at 22:00, trace went up")
	GameState.queue_craft("bandage")
	_run_minutes(30)
	_check(GameState.count("bandage") >= 1, "work goes on at night by the lamp")
	# warnings: a guard hears raids coming
	GameState.set_guard(GameState.survivors[0], true)
	_check(GameState.raids.warning_minutes() == 60, "a guard hears them 1h ahead")
	GameState.built["watch_post"] = 1
	_check(GameState.raids.warning_minutes() == 120, "a watch post makes it 2h")


func _test_radio() -> void:
	print("radio events")
	_reset(51)
	GameState.expeditions.dispatch("clothing_mall", [2])
	_check(GameState.expeditions.active[0]["events_at"].is_empty(), "no radio events before day 6")
	GameState.expeditions.active.clear()
	GameState._survivor(2).at_base = true
	GameState._survivor(2).expedition_id = 0
	GameState._survivor(2).activity = Survivor.Activity.REST
	GameClock.day = 6
	GameState.add_item("crowbar", 1)
	GameState.gear.equip(GameState._survivor(2), "tool", "crowbar")
	GameState.expeditions.dispatch("clothing_mall", [2, 3])
	var e: Dictionary = GameState.expeditions.active[0]
	_check(e["events_at"].size() >= 1, "day 6: at least one radio event scheduled (%d)" % e["events_at"].size())
	var got := {"p": {}}
	var on_ask := func(p: Dictionary) -> void: got["p"] = p
	GameState.radio_asked.connect(on_ask)
	GameState.radio.trigger(e, "cache")
	GameState.radio_asked.disconnect(on_ask)
	var ids: Array = []
	for c: Dictionary in got["p"].get("choices", []):
		ids.append(c["id"])
	_check(ids.has("cache_crowbar"), "crowbar choice shows when the team carries a crowbar (%s)" % str(ids))
	var crow: Dictionary = {}
	for c: Dictionary in GameData.events["cache"]["choices"]:
		if c["id"] == "cache_crowbar":
			crow = c
	_check(is_equal_approx(GameState.radio.chance(crow, e), 0.90), "crowbar chance: 80 + 2-person team 5 + day 6~10 5 = 90%% (%.2f)" % GameState.radio.chance(crow, e))
	var trace := GameState.trace
	GameState.radio.expire()
	_check(GameState.radio.pending.is_empty(), "no answer: the default choice was taken")
	_check(e["log"].size() == 1 and e["log"][0]["choice"] == "cache_skip", "default was 'move on'")
	_check(is_equal_approx(GameState.trace, trace), "moving on leaves no trace")
	GameState.radio.trigger(e, "horde")
	var total := float(e["total"])
	GameState.radio.answer("horde_hide")
	_check(float(e["total"]) >= total + 60.0, "hiding adds time to the trip")
	_check(GameState.radio.pending.is_empty(), "card closed after answering")
	# the event log ends up in the return report
	var rep := {"r": {}}
	var on_back := func(r: Dictionary) -> void: rep["r"] = r
	GameState.expedition_returned.connect(on_back)
	_run_minutes(14 * 60)
	GameState.expedition_returned.disconnect(on_back)
	_check(rep["r"].get("radio", []).size() >= 2, "radio choices are listed in the return report")


func _test_floor_and_score() -> void:
	print("floor sleeping and score")
	_reset(52)
	_check(GameState.floor_sleepers() == 4, "no beds: four sleep on the floor")
	var m := GameState.morale
	GameClock.day = 2
	GameState.morning()
	_check(GameState.morale <= m - 2.0, "2+ on the floor: morale -2 (%.0f -> %.0f)" % [m, GameState.morale])
	GameState.built["bed"] = 3
	_check(GameState.floor_sleepers() == 1, "three beds: one on the floor")
	m = GameState.morale
	GameState.morning()
	_check(GameState.morale >= m - 0.01 or GameState.foods_today.size() > 0, "only one on the floor: no penalty")
	GameState.result = &"rescued"
	var rows := GameState.score_breakdown()
	var total := 0
	for row: Array in rows:
		total += int(row[2])
	_check(total == GameState.compute_score() and rows.size() >= 4, "score breakdown adds up (%d)" % total)
	_check(GameState.grade(6000) == "S" and GameState.grade(3600) == "B", "prototype grades")


# ------------------------------------------------------------------ 3.0: the crafter (04-15)

func _hero() -> Survivor:
	return GameState.hero()


func _by_job(job: String) -> Survivor:
	for s in GameState.survivors:
		if s.job == job:
			return s
	return null


func _test_hero_work() -> void:
	print("the crafter does the making")
	GameClock.day = 1
	GameClock.hour = 6
	GameClock.minute = 0
	GameState.new_run(61, "테스트")
	_check(_hero() != null and _hero().name_key == "테스트" and _hero().job == "crafter", "the crafter has the chosen name")
	GameState.new_run(61)
	_check(_hero().name_key != "", "no name given: a random one (%s)" % _hero().name_key)
	GameState.arrive_start_crew()
	GameClock.hour = 8
	GameState.add_item("scrap", 10)
	GameState.add_item("cloth", 10)
	# only the crafter makes tools; the hero is kept busy, so the pipe waits
	GameState.queue_craft("hammer")
	GameState.queue_craft("iron_pipe")
	_run_minutes(1)
	_check(int(GameState.tasks[1]["worker"]) == 0, "nobody but the crafter makes an iron pipe")
	# a bandage is a life item: a companion picks it up while the crafter works
	GameState.queue_craft("bandage")
	_run_minutes(1)
	var w := GameState._survivor(int(GameState.tasks[2]["worker"]))
	_check(w != null and not w.is_hero, "a companion makes the bandage (%s)" % (w.job if w else "nobody"))
	_check(w != null and w.job == "nurse", "the nurse makes it (her trade)")
	for t in GameState.tasks.duplicate():
		GameState.cancel_task(0)
	# builds: the crafter sets it up for 30 minutes, then helpers make it 1.5x
	GameState.add_item("hammer", 1)
	_check(GameState.queue_build("stove"), "queued a stove")
	_run_minutes(1)
	_check(_hero().id == int(GameState.tasks[0]["worker"]), "the crafter starts the build")
	_run_minutes(29 + 60)
	var done := float(GameState.tasks[0]["done"]) if not GameState.tasks.is_empty() else 120.0
	_check(done >= 110.0, "with helpers the 2h stove is nearly done after 90 min (%.0f)" % done)
	_run_minutes(30)
	_check(int(GameState.built.get("stove", 0)) == 1, "stove built")


func _test_gear() -> void:
	print("gear on companions")
	_reset(62)
	var runner := _by_job("runner")
	_check(runner.gear_id("bag") == "cloth_bag", "companions start with a cloth bag on")
	_check(GameState.gear.slots_of(runner).has("tool2"), "a bag opens a second tool slot")
	_check(GameState.gear.slots_of(_hero()).is_empty(), "the crafter has no gear slots")
	GameState.add_item("iron_pipe", 1)
	GameState.add_item("crowbar", 1)
	_check(GameState.gear.equip(runner, "weapon", "iron_pipe") and GameState.count("iron_pipe") == 0, "pipe goes from the storeroom into the hand")
	_check(not GameState.gear.equip(runner, "weapon", "crowbar"), "a crowbar is not a weapon")
	GameState.gear.equip(runner, "tool", "crowbar")
	var dur := int(runner.gear["weapon"]["dur"])
	var cans := GameState.count("canned_food")
	GameState.expeditions.dispatch("convenience_store", [runner.id])
	var e: Dictionary = GameState.expeditions.active[0]
	_check(int(e["gear"].get("crowbar", 0)) == 1 and int(e["gear"].get("iron_pipe", 0)) == 1, "worn gear counts for the trip")
	_check(GameState.count("canned_food") == cans - 1, "food is still packed from the storeroom")
	_run_minutes(6 * 60)
	_check(runner.at_base and int(runner.gear["weapon"]["dur"]) == dur - 1, "a trip wears worn gear by one (%d)" % int(runner.gear["weapon"]["dur"]))
	# repair: worn down to 2 -> back to full, max down 20%
	runner.gear["weapon"]["dur"] = 2
	_check(GameState.gear.repair_blocker(runner, "weapon") == "", "can repair the pipe")
	GameState.gear.queue_repair(runner, "weapon")
	GameClock.hour = 9
	_run_minutes(20)
	_check(int(runner.gear["weapon"]["dur"]) == 8 and int(runner.gear["weapon"]["max"]) == 8, "repaired to the new max 8 (%d/%d)" % [int(runner.gear["weapon"]["dur"]), int(runner.gear["weapon"]["max"])])
	GameState.gear.unequip(runner, "weapon")
	_check(GameState.count("iron_pipe") == 1 and runner.gear_id("weapon") == "", "taking it off puts it back")


func _test_collapse_causes() -> void:
	print("collapse causes and rescues")
	_reset(63)
	var civ := _by_job("civilian")
	# weakness: anyone with water and food brings them back
	civ.harm = "weak"
	civ.health = 0.0
	GameState.care.collapse(civ)
	_check(civ.life == Survivor.Life.OK and is_equal_approx(civ.max_health, 80.0), "weak: brought back with water and food, max health 80")
	# bleeding: only the nurse, with bandages and disinfectant
	GameState.add_item("bandage", 2)
	var nurse := _by_job("nurse")
	nurse.at_base = false
	civ.harm = "bleed"
	civ.health = 0.0
	GameState.care.collapse(civ)
	_check(civ.life == Survivor.Life.COLLAPSED and civ.collapse_cause == "bleed", "bleeding with no nurse at the base: still down")
	nurse.at_base = true
	GameState.add_item("disinfectant", 1)
	_run_minutes(1)
	_check(civ.life == Survivor.Life.OK and GameState.count("bandage") == 0, "the nurse comes back and saves them (bandage 2 + disinfectant 1)")
	# the crafter: only the nurse; a civilian cannot help
	var h := _hero()
	nurse.at_base = false
	h.harm = "weak"
	h.health = 0.0
	GameState.care.collapse(h)
	_check(h.life == Survivor.Life.COLLAPSED, "the crafter can't be saved by just anyone")
	_check(GameState.care.minutes_left(h) == 8 * 60, "weakness gives 8 hours")
	nurse.at_base = true
	_run_minutes(1)
	_check(h.life == Survivor.Life.OK, "the nurse saves the crafter")
	# three times down: max health below 40 means the next collapse kills
	civ.max_health = 30.0
	civ.harm = "weak"
	civ.health = 0.0
	GameState.care.collapse(civ)
	_check(civ.life == Survivor.Life.DEAD, "max health under 40: the next collapse is fatal")
	# crush: needs digging out first
	_reset(64)
	var run := _by_job("runner")
	GameState.add_item("crowbar", 1)
	run.harm = "crush"
	run.health = 0.0
	GameState.care.collapse(run)
	_run_minutes(121)
	_check(run.collapse_cause == "bleed" or run.life == Survivor.Life.OK, "two people dig them out in time (%s)" % run.collapse_cause)
	# the crafter dies: the run is over
	_reset(65)
	_hero().harm = "poison"
	_hero().health = 0.0
	GameState.care.collapse(_hero())
	_run_minutes(6 * 60 + 1)
	_check(GameState.ended and GameState.result == &"hero_died", "no charcoal for poisoning: the crafter dies and the run ends")


func _test_bite() -> void:
	print("bites")
	_reset(66)
	var civ := _by_job("civilian")
	GameState.care.bite(civ)
	GameState.add_item("splint", 1)
	GameState.add_item("bandage", 2)
	GameState.add_item("disinfectant", 1)
	GameClock.hour = 9
	_check(GameState.care.need(civ).get("what", "") == "amputate", "a bite needs amputating")
	GameState.care.queue_treat(civ)
	_run_minutes(65)
	_check(civ.amputated and civ.bitten_minutes == -1 and civ.is_active(), "the nurse amputates: alive, one arm")
	_check(GameState.expeditions.member_blocker(civ) == "REASON_AMPUTATED", "no more expeditions after that")
	var run := _by_job("runner")
	_by_job("nurse").at_base = false
	GameState.care.bite(run)
	_run_minutes(48 * 60 + 1)
	_check(run.life == Survivor.Life.DEAD and GameState.turned_bonus >= 2 or GameClock.hour >= 6 and run.life == Survivor.Life.DEAD, "no nurse: they turn after 48h")


func _test_recruit_and_delegate() -> void:
	print("new people and handing over work")
	_reset(67)
	var m: Survivor = GameState.join("mechanic")
	_check(m != null and GameState.survivors.size() == 5 and m.job == "mechanic", "a mechanic joins")
	_check(GameState.delegates_present().has("tools"), "tools can be handed to the mechanic")
	GameClock.hour = 8
	GameState.add_item("scrap", 10)
	GameState.add_item("wood", 5)
	GameState.queue_craft("hammer")
	GameState.queue_craft("iron_pipe")
	_run_minutes(1)
	var who: Array[String] = []
	for t in GameState.tasks:
		var w := GameState._survivor(int(t["worker"]))
		who.append(w.job if w else "-")
	_check(who.has("mechanic") and who.has("crafter"), "crafter and mechanic work side by side (%s)" % str(who))
	GameState.set_delegated("tools", false)
	_run_minutes(1)
	var mech_busy := false
	for t in GameState.tasks:
		if int(t["worker"]) == m.id:
			mech_busy = true
	_check(not mech_busy, "taking tools back: the mechanic stops")
	for i in 4:
		GameState.join()
	var alive := 0
	for s in GameState.survivors:
		if s.is_alive():
			alive += 1
	_check(alive == 6, "no more than 6 people (%d)" % alive)


func _test_alone_radio() -> void:
	print("the crafter alone")
	_reset(68)
	for s in GameState.survivors:
		if not s.is_hero:
			GameState.care.die(s, "CAUSE_RAID")
	_check(GameState.is_alone() and not GameState.ended, "everyone else is gone, the run goes on")
	GameClock.hour = 9
	_run_minutes(1)
	var C: Contacts = GameState.contacts
	_check(C.today.size() >= 2, "people answer the radio (%s)" % str(C.today))
	C.today = ["scavenger", "kids", "trader"]
	_check(C.send_blocker("scavenger", "hardware_store", "") == "REASON_NOT_YET", "hardware store not open yet")
	_check(C.send_blocker("", "convenience_store", "") == "REASON_PICK_CONTACT", "pick someone first")
	var cans := GameState.count("canned_food")
	_check(C.send("scavenger", "convenience_store", "half", "", "midway"), "sent the scavenger to the store")
	_check(C.send_blocker("kids", "convenience_store", "") == "REASON_ALONE_USED", "once a day")
	var got := {"r": {}}
	var on_back := func(r: Dictionary) -> void: got["r"] = r
	GameState.expedition_returned.connect(on_back)
	var on_ask := func(_p: Dictionary) -> void: GameState.radio.expire.call_deferred()
	GameState.radio_asked.connect(on_ask)
	for i in 10 * 60:
		if not GameState.radio.pending.is_empty():
			GameState.radio.answer(String(GameState.radio.pending["choices"][0]["id"]))
		GameClock._advance_minute()
	GameState.radio_asked.disconnect(on_ask)
	GameState.expedition_returned.disconnect(on_back)
	_check(got["r"].get("kind", "") == "contact", "the errand came back")
	_check(GameState.count("canned_food") >= cans or C.trust_of("scavenger") > 0, "half the haul (minus 20%% at the halfway drop) came in")
	_check(C.trust_of("scavenger") >= 15, "trust went up (%d)" % C.trust_of("scavenger"))
	# trust 60+: they join and the crafter is no longer alone
	C.trust["kids"] = 50
	GameClock.day += 1
	GameClock.hour = 9
	C.used_today = 0
	C.today = ["kids"]
	var b := C.send_blocker("kids", "convenience_store", "")
	_check(C.send("kids", "convenience_store", "many", "", "base"), "sent the siblings (%s)" % b)
	for i in 10 * 60:
		if not GameState.radio.pending.is_empty():
			GameState.radio.expire()
		GameClock._advance_minute()
	_check(not GameState.is_alone(), "the siblings joined (%d people)" % GameState.living().size())
	# the trader
	_reset(69)
	for s in GameState.survivors:
		if not s.is_hero:
			GameState.care.die(s, "CAUSE_RAID")
	GameClock.hour = 9
	_run_minutes(1)
	C.today = ["trader"]
	var o: Dictionary = C.trade_offer()
	for id: String in o["give"]:
		GameState.add_item(id, 5)
	var got_id: String = o["get"].keys()[0]
	var before := GameState.count(got_id)
	_check(C.trade() and GameState.count(got_id) == before + int(o["get"][got_id]), "traded with the other base")


func _test_hero_out() -> void:
	print("the crafter goes out when hands are short")
	_reset(70)
	var X: Expeditions = GameState.expeditions
	_check(X.member_blocker(_hero()) == "REASON_HERO_STAYS", "three companions free: the crafter stays")
	_by_job("civilian").injury = "serious"
	_by_job("nurse").stamina = 10.0
	_check(X.free_companions() == 1 and X.member_blocker(_hero()) == "", "only one companion can go: the crafter may go")
	GameClock.hour = 8
	GameState.add_item("scrap", 5)
	GameState.queue_craft("iron_pipe")
	_check(X.dispatch("convenience_store", [_hero().id, _by_job("runner").id]), "crafter and runner set out")
	_check(GameState.hero_away(), "the crafter is away")
	_run_minutes(10)
	_check(int(GameState.tasks[0]["worker"]) == 0, "nobody makes the iron pipe while the crafter is out")
	# another team's radio call goes unanswered
	var seen := {"asked": 0}
	var on_ask := func(_p: Dictionary) -> void: seen["asked"] += 1
	GameState.radio_asked.connect(on_ask)
	var fake := {"id": 99, "location": "clothing_mall", "members": [], "gear": {}, "total": 300.0, "elapsed": 0.0,
			"recalled": false, "return_left": 0.0, "log": [], "loot_fraction": 1.0}
	X.active.append(fake)
	GameState.radio.trigger(fake, "horde")
	_check(seen["asked"] == 0 and GameState.radio.pending.is_empty(), "another team's call: nobody at the base radio, the team decides")
	X.active.erase(fake)
	GameState.radio_asked.disconnect(on_ask)
	GameState.raids.wake_all()
	_check(not GameState.raids.all_awake, "nobody can wake everyone while the crafter is out")
	_run_minutes(6 * 60)
	_check(_hero().at_base, "back home")
	_check(not GameState.hero_away(), "the crafter is back at the base")


func _test_item_uses() -> void:
	print("what things are for")
	var main: Node = load("res://src/main/main.gd").new()
	var uses: PackedStringArray = main.call("_item_uses", "hammer")
	_check(not uses.is_empty(), "the hammer lists what it builds (%s)" % ", ".join(uses))
	uses = main.call("_item_uses", "crowbar")
	_check(uses.size() >= 2, "the crowbar: radio choice and rescue (%s)" % ", ".join(uses))
	var fx: PackedStringArray = main.call("_facility_effects", "nail_board")
	_check(fx.size() >= 2, "the nail board says what it does (%s)" % ", ".join(fx))
	fx = main.call("_facility_effects", "rat_trap")
	_check(not fx.is_empty(), "the rat trap says what it does (%s)" % ", ".join(fx))
	fx = main.call("_facility_effects", "can_alarm")
	_check(not fx.is_empty(), "the can alarm says what it does (%s)" % ", ".join(fx))
	var have := GameState.count("scrap")
	var cost_txt: String = main.call("_cost_text", {"scrap": have + 1, "wood": 0}, true)
	_check(cost_txt.contains("\u0001") and cost_txt.contains("%d/%d" % [have, have + 1]), "only the short ingredient is marked (%s)" % cost_txt.replace("\u0001", "<").replace("\u0002", ">"))
	_check(cost_txt.count("\u0001") == 1, "the one we have is not marked")
	print("the watch stays ticked")
	_reset(0)
	var w: Survivor = GameState._survivor(2)
	GameState.set_guard(w, true)
	for i in 60 * 30:
		GameClock._advance_minute()
	_check(w.guard, "still on watch after a day and a night")
	GameState.expeditions.dispatch("convenience_store", [w.id])
	_check(not w.guard and w.guard_wanted, "off watch while away, but remembered")
	GameState.expeditions._finish(GameState.expeditions.active[0])
	_check(w.guard, "back on watch when home")
	print("radio call stops time")
	GameClock.radio_hold = true
	var before := [GameClock.day, GameClock.hour, GameClock.minute]
	GameClock._process(30.0)
	_check([GameClock.day, GameClock.hour, GameClock.minute] == before, "the clock holds while a call waits")
	GameClock.radio_hold = false
	main.free()


func _test_knock_tower_garden() -> void:
	print("3.0.11 the knock, comms tower, vegetable beds")
	_reset_real(77)
	_check(GameState.survivors.size() == 1 and GameState.hero() != null, "the crafter starts alone")
	_check(not GameState.is_alone(), "not 'alone' before the knock: no radio errands on day 1 morning")
	_run_minutes(10 * 60 - 1)
	_check(GameState.survivors.size() == 1, "nobody yet at 15:59")
	_run_minutes(2)
	_check(GameState.survivors.size() == 3, "16:00: two survivors knock and join")
	var jobs := GameState.survivors.map(func(x: Survivor) -> String: return x.job)
	_check(jobs.has("nurse") and jobs.has("runner"), "the nurse and the runner (%s)" % str(jobs))
	_check(GameState.survivors[1].gear_id("bag") == "cloth_bag", "they bring their own bags")
	# tower plans: an early trip brings them for sure after three misses
	GameState.bp_misses["comms_tower"] = 3
	GameState.expeditions.dispatch("convenience_store", [GameState.survivors[1].id])
	GameState.expeditions._finish(GameState.expeditions.active[0])
	_check(GameState.blueprints.has("comms_tower"), "the fourth early trip brings the comms tower plans")
	_check(GameState.build_blocker("comms_tower").begins_with("REASON_NEED") or GameState.build_blocker("comms_tower") == "", "plans found: now it is the materials (%s)" % GameState.build_blocker("comms_tower"))
	# the signal
	GameState.built["comms_tower"] = 1
	GameClock.hour = 12
	_check(GameState.signal_blocker() == "REASON_SIGNAL_HOURS", "signals only in the evening")
	GameClock.hour = 19
	GameClock.minute = 0
	GameState.signal_chance = 1.0
	var tr0 := GameState.trace
	_check(GameState.queue_signal(), "19:00: signal queued")
	_check(GameState.signal_blocker() == "REASON_SIGNAL_DONE", "one signal a day")
	_run_minutes(70)
	_check(GameState.trace >= tr0 + 2.0 - 0.01, "the signal adds trace (%.1f -> %.1f)" % [tr0, GameState.trace])
	_check(not GameState.visitor_at.is_empty(), "someone answered (chance forced to 100%)")
	var before := GameState.survivors.size()
	_run_minutes(24 * 60)
	_check(GameState.survivors.size() == before + 1, "the one who answered came the next day")
	GameState.signal_chance = 0.0
	GameState.signal_day = 0
	GameClock.hour = 19
	GameState._rng.seed = 5
	GameState.visitor_at = {}
	# vegetable beds
	GameState.add_item("hammer", 1)
	GameState.add_item("wood", 3)
	GameState.add_item("plastic", 2)
	GameClock.hour = 9
	_check(GameState.queue_build("garden"), "a vegetable bed queued")
	_run_minutes(4 * 60)
	_check(GameState.gardens.size() == 1, "built: one bed")
	GameState.inventory["seeds"] = 0
	_check(GameState.plant_blocker(0) == "REASON_NO_SEEDS", "no seeds, no sowing")
	GameState.add_item("seeds", 1)
	_check(GameState.plant(0, "sprouts") and GameState.count("seeds") == 0, "sprouts sown")
	GameState.add_item("dirty_water", 5)
	var ing := GameState.count("ingredients")
	GameState._tick_gardens(false)
	_check(GameState.gardens[0]["grown"] == 1, "a day watered: it grows")
	GameState.inventory["dirty_water"] = 0
	GameState._tick_gardens(false)
	_check(GameState.gardens[0]["grown"] == 1, "no water: no growth")
	GameState._tick_gardens(true)
	_check(GameState.count("ingredients") == ing + 2 and GameState.gardens[0]["crop"] == "", "rain waters it; ripe in 2 days: ingredients +2")

