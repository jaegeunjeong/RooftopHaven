class_name Care
extends RefCounted
## Collapse, rescue and death (04-15 쓰러짐·살리기·죽음). Owned by GameState.
## Health 0 = collapse. What hurt them last decides the cause, and each cause
## has its own window (golden time) and its own ways back: who can do it and
## with what. The crafter can only be saved by a nurse or a doctor (or an
## adrenaline shot). Every rescue costs 20 max health for the rest of the run.

var gs: Node


func _init(state: Node) -> void:
	gs = state


func cfg() -> Dictionary:
	return GameData.config["collapse"]


func cause_cfg(cause: String) -> Dictionary:
	return cfg()["causes"].get(cause, cfg()["causes"]["weak"])


## Minutes before a collapsed survivor dies.
func golden_minutes(s: Survivor) -> int:
	var c := cause_cfg(s.collapse_cause)
	var h := float(c.get("hours", 6))
	if s.at_base and int(gs.built.get("infirmary_bed", 0)) > 0:
		h *= float(cfg()["infirmary_golden_mult"])
	if s.is_hero and _someone(s, "doctor") != null:
		h *= float(cfg()["doctor_hero_golden_mult"])
	return int(h * 60.0)


func minutes_left(s: Survivor) -> int:
	return max(0, golden_minutes(s) - s.collapsed_minutes)


## Health hit 0: collapse (or die at once if they've been brought back too often).
func collapse(s: Survivor) -> void:
	if s.life != Survivor.Life.OK:
		return
	s.collapse_cause = s.harm if s.harm != "" else "weak"
	if s.max_health < float(cfg()["die_if_max_below"]):
		die(s, "CAUSE_AFTEREFFECT")
		return
	s.life = Survivor.Life.COLLAPSED
	s.collapsed_minutes = 0
	s.free_minutes = 0
	s.guard = false
	var t: Dictionary = gs.task_of(s)
	if not t.is_empty():
		gs._release_worker(t)
	gs.warn("WARN_COLLAPSED_CAUSE", s, {"cause": tr_cause(s.collapse_cause), "h": TranslationServer.translate("HM_H").format({"h": int(golden_minutes(s) / 60.0)})})
	try_revive(s)


func tick_collapsed(s: Survivor) -> void:
	s.collapsed_minutes += 1
	try_revive(s)
	if s.life != Survivor.Life.COLLAPSED:
		return
	if s.collapsed_minutes >= golden_minutes(s):
		die(s, "COLLAPSE_" + s.collapse_cause.to_upper())


func die(s: Survivor, cause_key: String) -> void:
	if s.life == Survivor.Life.DEAD:
		return
	s.life = Survivor.Life.DEAD
	s.cause_of_death = cause_key
	s.guard = false
	s.bitten_minutes = -1
	for slot: String in s.gear.keys():
		gs.gear.unequip(s, slot)  # their gear stays at the base
	gs.deaths += 1
	gs.change_morale(float(GameData.config["morale"]["daily"]["death"]))
	gs.warn("WARN_DIED", s, {"cause": tr(cause_key)})
	gs.survivor_died.emit(s)
	if s.is_hero:
		gs._end(&"hero_died")


func tr_cause(cause: String) -> String:
	return TranslationServer.translate("COLLAPSE_" + cause.to_upper())


## Look for someone at the base who can bring them back, with the items for it.
func try_revive(s: Survivor) -> void:
	if not s.at_base or s.life != Survivor.Life.COLLAPSED:
		return
	var c := cause_cfg(s.collapse_cause)
	if c.has("free"):
		_try_free(s, c)
		return
	if c.get("needs_fire", false) and gs.light_source() == "":
		return
	for opt: Dictionary in c.get("options", []):
		var who := String(opt["who"])
		if s.is_hero and not cfg()["hero_whos"].has(who):
			continue
		if opt.get("once", false) and gs.revive_once.has(who):
			continue
		var rescuer := _someone(s, who)
		if rescuer == null:
			continue
		var pay := _resolve_items(opt.get("items", {}))
		if pay.is_empty() and not Dictionary(opt.get("items", {})).is_empty():
			continue
		for id: String in pay:
			gs.take_item(id, int(pay[id]))
		if opt.get("once", false):
			gs.revive_once[who] = true
		var chance := float(opt.get("chance", 1.0))
		if gs._rng.randf() >= chance:
			gs.warn("WARN_REVIVE_FAILED", s, {"who": TranslationServer.translate(rescuer.name_key)})
			continue
		_bring_back(s, rescuer, pay)
		return
	# last resort for the crafter: an adrenaline shot, any companion can give it
	if s.is_hero and gs.count("adrenaline") > 0:
		var anyone := _someone(s, "any")
		if anyone:
			gs.take_item("adrenaline")
			_bring_back(s, anyone, {"adrenaline": 1})


func _bring_back(s: Survivor, rescuer: Survivor, pay: Dictionary) -> void:
	s.life = Survivor.Life.OK
	var hp := float(cfg()["revive_health"])
	if int(gs.built.get("infirmary_bed", 0)) > 0:
		hp = float(cfg()["revive_health_infirmary"])
	s.max_health = max(0.0, s.max_health - float(cfg()["max_health_loss"]))
	s.health = min(hp, s.max_health)
	s.revives += 1
	s.collapsed_minutes = 0
	s.harm = ""
	if s.injury == "infected" and s.collapse_cause == "infection":
		s.injury = ""
	if s.injury == "serious" and s.collapse_cause == "bleed":
		s.splinted = true
	var items: PackedStringArray = []
	for id: String in pay:
		items.append("%s %d" % [GameData.display_name(GameData.item(id)), int(pay[id])])
	gs.warn("WARN_REVIVED_BY", s, {"who": TranslationServer.translate(rescuer.name_key),
			"item": ", ".join(items) if not items.is_empty() else "-"})
	gs.warn("WARN_AFTEREFFECT", s, {"n": int(s.max_health)})


## Crush: dig them out first (mechanic 30 min, or two people 2h, with a crowbar).
func _try_free(s: Survivor, c: Dictionary) -> void:
	var f: Dictionary = c["free"]
	if gs.count(String(f["tool"])) <= 0 and not _anyone_wears(String(f["tool"])):
		return
	var need := -1
	if _someone(s, "mechanic") != null:
		need = int(f["mechanic_minutes"])
	elif _helpers(s) >= 2:
		need = int(f["two_people_minutes"])
	if need < 0:
		return
	s.free_minutes += 1
	if s.free_minutes >= need:
		s.collapse_cause = String(c.get("then", "bleed"))
		s.collapsed_minutes = 0
		gs.warn("WARN_FREED", s)
		try_revive(s)


func _anyone_wears(item_id: String) -> bool:
	for x in gs.survivors:
		if x.is_active() and x.at_base and x.has_gear(item_id):
			return true
	return false


func _helpers(s: Survivor) -> int:
	var n := 0
	for x in gs.survivors:
		if x != s and x.is_active() and x.at_base:
			n += 1
	return n


## Someone active at the base with this job ("any" = anyone, the crafter included).
func _someone(s: Survivor, who: String) -> Survivor:
	for x in gs.survivors:
		if x == s or not x.is_active() or not x.at_base:
			continue
		if who == "any" or x.job == who:
			return x
	return null


## Turn {"water": 2, "food": 1, "bandage": 2} into real items in stock, or {} if short.
func _resolve_items(want: Dictionary) -> Dictionary:
	var groups: Dictionary = cfg()["groups"]
	var pay: Dictionary = {}
	for key: String in want:
		var n := int(want[key])
		if groups.has(key):
			for id: String in groups[key]:
				var have: int = gs.count(id) - int(pay.get(id, 0))
				var take: int = min(have, n)
				if take > 0:
					pay[id] = int(pay.get(id, 0)) + take
					n -= take
				if n <= 0:
					break
		else:
			var take2: int = min(gs.count(key) - int(pay.get(key, 0)), n)
			if take2 > 0:
				pay[key] = int(pay.get(key, 0)) + take2
				n -= take2
		if n > 0:
			return {}
	return pay


# ------------------------------------------------------------------ bites

func bite(s: Survivor) -> void:
	if s.bitten_minutes >= 0 or not s.is_alive():
		return
	s.bitten_minutes = 0
	gs.warn("WARN_BITTEN", s)


## Every minute for a bitten survivor: amputate when the nurse has the kit, or turn.
func tick_bite(s: Survivor) -> void:
	if s.bitten_minutes < 0:
		return
	s.bitten_minutes += 1
	var b: Dictionary = cfg()["bite"]
	if s.at_base and s.bitten_minutes % 60 == 0:
		var am: Dictionary = b["amputate"]
		if _someone(s, String(am["who"])) != null:
			var pay := _resolve_items(am["items"])
			if not pay.is_empty():
				for id: String in pay:
					gs.take_item(id, int(pay[id]))
				s.bitten_minutes = -1
				s.amputated = true
				s.max_health = max(0.0, s.max_health - float(cfg()["max_health_loss"]))
				s.health = min(s.health, s.max_health)
				gs.warn("WARN_AMPUTATED", s)
				return
	if s.bitten_minutes >= int(float(b["hours"]) * 60.0):
		s.bitten_minutes = -1
		gs.turned_bonus += int(b["turned_strength"])
		gs.warn("WARN_TURNED", s)
		die(s, "CAUSE_TURNED")
