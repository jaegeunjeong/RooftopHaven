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
	s.guard = s.guard_wanted and s.at_base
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


## Every minute for a bitten survivor: they turn unless the nurse amputates in time (a treatment, see below).
func tick_bite(s: Survivor) -> void:
	if s.bitten_minutes < 0:
		return
	s.bitten_minutes += 1
	var b: Dictionary = cfg()["bite"]
	if s.bitten_minutes >= int(float(b["hours"]) * 60.0):
		s.bitten_minutes = -1
		gs.turned_bonus += int(b["turned_strength"])
		gs.warn("WARN_TURNED", s)
		die(s, "CAUSE_TURNED")


# ------------------------------------------------------------------ treatment (3.0.7)
# Treating the hurt is a job the player orders, not something that happens on
# its own: the card says what is needed, the player presses "treat", and the
# nurse (or the crafter) walks over and spends a while on it.

const TREAT := {
	"bandage": {"items": {"bandage": 1}, "minutes": 15, "who": "any"},
	"splint": {"items": {"splint": 1}, "minutes": 30, "who": "medic"},
	"disinfectant": {"items": {"disinfectant": 1}, "minutes": 20, "who": "medic"},
	"antibiotics": {"items": {"antibiotics": 1}, "minutes": 10, "who": "medic"},
	"amputate": {"items": {"splint": 1, "bandage": 2, "disinfectant": 1}, "minutes": 60, "who": "nurse"},
}


## What this survivor needs next, or {} if nothing (or nothing more today).
## {"what", "items", "minutes", "who", "step", "steps"}
func need(s: Survivor) -> Dictionary:
	if not s.is_active():
		return {}
	var what := ""
	var step := 0
	var steps := 0
	if s.bitten_minutes >= 0:
		what = "amputate"
	else:
		match s.injury:
			"light":
				what = "bandage"
			"serious":
				if not s.splinted:
					what = "splint"
			"infected":
				steps = int(GameData.injuries["infected"]["cure"]["disinfectant_days"])
				step = s.disinfect_doses + 1
				if gs.count("antibiotics") > 0:
					what = "antibiotics"
				elif s.last_dose_day != GameClock.day:
					what = "disinfectant"
	if what == "":
		return {}
	var out: Dictionary = TREAT[what].duplicate(true)
	out["what"] = what
	out["step"] = step
	out["steps"] = steps
	return out


## "" when it can be queued now, otherwise why not.
func treat_blocker(s: Survivor) -> String:
	var n := need(s)
	if n.is_empty():
		return "REASON_NOT_BUILDABLE"
	if not s.at_base:
		return "REASON_NOT_AT_BASE"
	for t: Dictionary in gs.tasks:
		if t["kind"] == "treat" and int(t["sid"]) == s.id:
			return "REASON_BUILT_MAX"
	var m: String = gs._missing(n["items"])
	if m != "":
		return m
	if _medic_for(s, String(n["who"])) == null:
		return "REASON_NO_MEDIC:" + String(n["who"])
	return ""


func queue_treat(s: Survivor) -> bool:
	if treat_blocker(s) != "":
		return false
	var n := need(s)
	for id: String in n["items"]:
		gs.take_item(id, int(n["items"][id]))
	var t := {"kind": "treat", "id": String(n["what"]), "sid": s.id, "spent": n["items"], "fuel": "",
			"total": float(n["minutes"]), "done": 0.0, "worker": 0}
	gs.tasks.insert(0, t)   # the hurt come first
	gs.queue_changed.emit()
	gs.inventory_changed.emit()
	return true


## Can this worker do this treatment? (0 = no)
func treat_mult(w: Survivor, t: Dictionary) -> float:
	if int(t["sid"]) == w.id:
		return 0.0
	var who := String(TREAT.get(String(t["id"]), {}).get("who", "any"))
	var medic := w.job == "nurse" or w.job == "doctor"
	match who:
		"nurse":
			return 1.0 if medic else 0.0
		"medic":
			return 1.0 if medic or w.is_hero else 0.0
	return 1.0 if medic or w.is_hero else 0.7


## Someone at the base who could do it (ignoring whether they are busy).
func _medic_for(s: Survivor, who: String) -> Survivor:
	for x in gs.survivors:
		if x == s or not x.is_active() or not x.at_base:
			continue
		var medic: bool = x.job == "nurse" or x.job == "doctor"
		if who == "nurse" and medic or who == "medic" and (medic or x.is_hero) or who == "any":
			return x
	return null


func finish_treat(t: Dictionary, worker: Survivor) -> void:
	var s: Survivor = gs._survivor(int(t["sid"]))
	if s == null or not s.is_alive():
		return
	var what := String(t["id"])
	var heal_mult: float = float(GameData.job("nurse").get("treat_mult", 1.0)) if worker and (worker.job == "nurse" or worker.job == "doctor") else 1.0
	var item_name: String = GameData.display_name(GameData.item(what)) if GameData.items.has(what) else TranslationServer.translate("TREAT_AMPUTATE")
	match what:
		"bandage":
			if s.injury == "light":
				s.injury = ""
			s.health = min(s.max_health, s.health + float(GameData.item("bandage").get("health", 15)) * heal_mult)
		"splint":
			s.splinted = true
		"disinfectant":
			s.last_dose_day = GameClock.day
			s.disinfect_doses += 1
			if s.disinfect_doses >= int(GameData.injuries["infected"]["cure"]["disinfectant_days"]):
				s.injury = ""
				gs.warn("WARN_CURED", s)
		"antibiotics":
			if s.injury == "infected":
				s.injury = ""
				gs.warn("WARN_CURED", s)
		"amputate":
			s.bitten_minutes = -1
			s.amputated = true
			s.max_health = max(0.0, s.max_health - float(cfg()["max_health_loss"]))
			s.health = min(s.health, s.max_health)
			gs.warn("WARN_AMPUTATED", s)
			return
	gs.warn("WARN_TREATED_BY", s, {"who": TranslationServer.translate(worker.name_key) if worker else "-", "item": item_name})
