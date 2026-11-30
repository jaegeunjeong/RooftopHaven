class_name Gear
extends RefCounted
## Equipment slots on companions (04-15 장비 보급). Owned by GameState.
## The crafter makes gear; the player puts it on a companion. Each piece keeps
## its own durability, loses one use per expedition and goes back to the
## crafter (or a mechanic) for repair. Expeditions take only what is worn,
## plus food, water and a bandage from the storeroom.

var gs: Node


func _init(state: Node) -> void:
	gs = state


func cfg() -> Dictionary:
	return GameData.config["gear"]


## Slots this survivor has (a bag opens a second tool slot).
func slots_of(s: Survivor) -> Array[String]:
	var out: Array[String] = []
	if s.is_hero:
		return out
	for slot: String in cfg()["slots"]:
		out.append(slot)
	var bag := s.gear_id("bag")
	if bag != "" and GameData.item(bag).get("extra_tool_slot", false):
		out.append(String(cfg()["bag_extra_slot"]))
	return out


## Which slot an item goes into ("" = can't be worn). tool2 takes tools.
static func slot_of_item(item_id: String) -> String:
	return String(GameData.item(item_id).get("slot", ""))


func fits(item_id: String, slot: String) -> bool:
	var want := slot_of_item(item_id)
	if want == "":
		return false
	return want == slot or (slot == String(cfg()["bag_extra_slot"]) and want == "tool")


## Items in the storeroom that could go into this slot.
func options(slot: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in gs.inventory:
		if gs.count(id) > 0 and fits(id, slot):
			out.append(id)
	return out


func equip(s: Survivor, slot: String, item_id: String) -> bool:
	if s == null or not s.is_alive() or not slots_of(s).has(slot) or not fits(item_id, slot) or gs.count(item_id) <= 0:
		return false
	if not s.at_base:
		return false
	unequip(s, slot)
	var max_d := int(GameData.item(item_id).get("durability", 0))
	var dur := max_d
	if max_d > 0:
		# take a fair share of the pooled uses left on this kind of item
		var pool := int(gs.durability.get(item_id, max_d * gs.count(item_id)))
		dur = clampi(int(round(float(pool) / max(1, gs.count(item_id)))), 1, max_d)
		gs.durability[item_id] = max(0, pool - dur)
	gs.take_item(item_id)
	s.gear[slot] = {"id": item_id, "dur": dur, "max": max_d, "repairs": 0}
	gs.survivors_changed.emit()
	return true


func unequip(s: Survivor, slot: String) -> void:
	if not s.gear.has(slot):
		return
	var g: Dictionary = s.gear[slot]
	s.gear.erase(slot)
	var id := String(g["id"])
	gs.inventory[id] = gs.count(id) + 1
	if int(g["max"]) > 0:
		gs.durability[id] = int(gs.durability.get(id, 0)) + int(g["dur"])
	# a second tool slot closes with the bag
	if slot == "bag" and s.gear.has(String(cfg()["bag_extra_slot"])):
		unequip(s, String(cfg()["bag_extra_slot"]))
	gs.inventory_changed.emit()
	gs.survivors_changed.emit()


## Count of worn items by id for a team (used like the old packed gear).
func worn_counts(members: Array) -> Dictionary:
	var out: Dictionary = {}
	for s: Survivor in members:
		for slot: String in s.gear:
			var id := String(s.gear[slot]["id"])
			out[id] = int(out.get(id, 0)) + 1
	return out


## Use up `uses` on the first worn copy of item_id in the team. Returns broken pieces.
func wear_item(members: Array, item_id: String, uses: int = 1) -> Array[String]:
	var broken: Array[String] = []
	for s: Survivor in members:
		for slot: String in s.gear.keys():
			if String(s.gear[slot]["id"]) != item_id:
				continue
			_wear_slot(s, slot, uses, broken)
			return broken
	return broken


## One expedition's wear on everything a survivor has on.
func wear_trip(s: Survivor, broken: Array[String]) -> void:
	for slot: String in s.gear.keys():
		_wear_slot(s, slot, int(cfg()["wear_per_trip"]), broken)


func _wear_slot(s: Survivor, slot: String, uses: int, broken: Array[String]) -> void:
	var g: Dictionary = s.gear[slot]
	if int(g["max"]) <= 0:
		return  # bags don't wear out
	g["dur"] = int(g["dur"]) - uses
	var name := GameData.display_name(GameData.item(g["id"]))
	if int(g["dur"]) <= 0:
		s.gear.erase(slot)
		if slot == "bag":
			unequip(s, String(cfg()["bag_extra_slot"]))
		broken.append(String(g["id"]))
		gs.warn("WARN_GEAR_BROKE", s, {"item": name})
	elif int(g["dur"]) <= int(cfg()["broken_warn_at"]):
		gs.warn("WARN_GEAR_WORN", s, {"item": name})


## Break (lose) a worn item outright, e.g. a radio event.
func lose(members: Array, item_id: String) -> bool:
	for s: Survivor in members:
		for slot: String in s.gear.keys():
			if String(s.gear[slot]["id"]) == item_id:
				s.gear.erase(slot)
				return true
	return false


# ------------------------------------------------------------------ repairs

func repair_cost(item_id: String) -> Dictionary:
	var rc: Dictionary = cfg()["repair"]
	for rid: String in GameData.recipes:
		var r: Dictionary = GameData.recipes[rid]
		if Dictionary(r.get("output", {})).has(item_id):
			var out: Dictionary = {}
			for id: String in r.get("inputs", {}):
				out[id] = int(ceil(float(r["inputs"][id]) * float(rc["cost_mult"])))
			return out
	return {}


func repair_minutes(item_id: String) -> float:
	for rid: String in GameData.recipes:
		var r: Dictionary = GameData.recipes[rid]
		if Dictionary(r.get("output", {})).has(item_id):
			return float(r.get("minutes", 30)) * float(cfg()["repair"]["time_mult"])
	return 30.0


func repair_blocker(s: Survivor, slot: String) -> String:
	if not s.gear.has(slot):
		return "REASON_NOT_BUILDABLE"
	var g: Dictionary = s.gear[slot]
	if int(g["max"]) <= 0 or int(g["dur"]) >= int(g["max"]):
		return "REASON_NOT_BUILDABLE"
	if int(g["repairs"]) >= int(cfg()["repair"]["max_repairs"]):
		return "REASON_NOT_BUILDABLE"
	for t: Dictionary in gs.tasks:
		if t["kind"] == "repair" and int(t["sid"]) == s.id and String(t["slot"]) == slot:
			return "REASON_BUILT_MAX"
	return gs._missing(repair_cost(String(g["id"])))


func queue_repair(s: Survivor, slot: String) -> bool:
	if repair_blocker(s, slot) != "":
		return false
	var id := String(s.gear[slot]["id"])
	var cost := repair_cost(id)
	for k: String in cost:
		gs.take_item(k, int(cost[k]))
	gs._add_task({"kind": "repair", "id": id, "sid": s.id, "slot": slot, "spent": cost, "fuel": "",
			"total": repair_minutes(id), "done": 0.0, "worker": 0})
	return true


## Called when a repair task finishes. The piece comes back full, its max a bit lower.
func finish_repair(t: Dictionary, worker: Survivor) -> void:
	var s: Survivor = gs._survivor(int(t["sid"]))
	if s == null or not s.gear.has(t["slot"]) or String(s.gear[t["slot"]]["id"]) != String(t["id"]):
		# the piece is gone (broken or taken off): give it back as pooled uses
		return
	var g: Dictionary = s.gear[t["slot"]]
	g["repairs"] = int(g["repairs"]) + 1
	g["max"] = max(1, int(round(float(g["max"]) * (1.0 - float(cfg()["repair"]["max_loss"])))))
	g["dur"] = int(g["max"])
	gs.warn("WARN_REPAIRED", worker, {"item": GameData.display_name(GameData.item(t["id"]))})
