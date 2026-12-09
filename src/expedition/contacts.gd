class_name Contacts
extends RefCounted
## Radio errands when the crafter is alone (04-15 혼자 남은 주인공). Owned by GameState.
## Each morning a few people answer the radio. Once a day (08-16) the crafter
## sends one of them to a place on chosen terms: how much of the haul they keep,
## whether to lend gear, and where to drop it off. The errand calls in once with
## a 5-second choice. Good errands build trust; at 60 they ask to join.

signal changed
signal returned(report: Dictionary)

const ID_BASE := 1000

var gs: Node
var today: Array[String] = []       # contact ids on the radio today
var trust: Dictionary = {}          # contact id -> 0..100
var bonus: Dictionary = {}          # contact id -> event chance bonus earned by sharing generously
var used_today: int = 0
var active: Array[Dictionary] = []
var _next_id := ID_BASE
var _was_alone := false


func _init(state: Node) -> void:
	gs = state


func reset() -> void:
	today.clear()
	trust.clear()
	bonus.clear()
	used_today = 0
	active.clear()
	_next_id = ID_BASE
	_was_alone = false


func cfg() -> Dictionary:
	return GameData.config["alone"]


func contact(cid: String) -> Dictionary:
	for c: Dictionary in cfg()["contacts"]:
		if c["id"] == cid:
			return c
	return {}


func contact_name(cid: String) -> String:
	return GameData.display_name(contact(cid))


func trust_of(cid: String) -> int:
	return int(trust.get(cid, cfg()["trust"]["start"]))


func change_trust(cid: String, what: String) -> void:
	if cid == "":
		return
	var d := int(cfg()["trust"].get(what, 0))
	trust[cid] = clampi(trust_of(cid) + d, 0, 100)


## Every morning: who is on the radio today. Alone: morale drops from loneliness.
func morning() -> void:
	used_today = 0
	if not gs.is_alone():
		today.clear()
		return
	gs.change_morale(float(cfg()["morale_per_day"]))
	_roll_today()


func _roll_today() -> void:
	today.clear()
	var pool: Array[String] = []
	for c: Dictionary in cfg()["contacts"]:
		pool.append(String(c["id"]))
	var n_range: Array = cfg()["contacts_per_day"]
	var n: int = gs._rng.randi_range(int(n_range[0]), int(n_range[1]))
	while today.size() < n and not pool.is_empty():
		today.append(pool.pop_at(gs._rng.randi_range(0, pool.size() - 1)))
	changed.emit()


## Called every minute: notice the moment the crafter is left alone.
func tick() -> void:
	var alone: bool = gs.is_alone()
	if alone and not _was_alone:
		gs.warn("WARN_ALONE", null)
		if today.is_empty():
			_roll_today()
	_was_alone = alone
	var done: Array[Dictionary] = []
	for e in active:
		e["elapsed"] = float(e["elapsed"]) + 1.0
		if float(e["elapsed"]) >= float(e["total"]):
			done.append(e)
	for e in done:
		_finish(e)


# ------------------------------------------------------------------ sending someone

func send_blocker(cid: String, lid: String, lend: String) -> String:
	if not gs.is_alone():
		return "REASON_NOT_BUILDABLE"
	if gs.hero_away():
		return "REASON_HERO_AWAY"
	if cid == "" or not today.has(cid):
		return "REASON_PICK_CONTACT"
	var hrs: Array = cfg()["hours"]
	if GameClock.hour < int(hrs[0]) or GameClock.hour >= int(hrs[1]):
		return "REASON_ALONE_HOURS"
	if used_today >= int(cfg()["per_day"]):
		return "REASON_ALONE_USED"
	if not active.is_empty():
		return "REASON_CONTACT_OUT"
	var c := contact(cid)
	if c.get("trade", false):
		return ""
	if not GameData.locations.has(lid) or GameClock.day < int(GameData.locations[lid].get("from_day", 1)):
		return "REASON_NOT_YET"
	if lend == "" and cfg()["risky_locations"].has(lid):
		return "REASON_RISKY"
	if lend != "" and gs.count(lend) <= 0:
		return "REASON_NEED_ITEM:%s:1" % lend
	if c.has("prepay") and prepay_option(cid).is_empty():
		var first: Dictionary = c["prepay"][0]
		return "REASON_PREPAY:%s" % String(first.keys()[0])
	return ""


func prepay_option(cid: String) -> Dictionary:
	for opt: Dictionary in contact(cid).get("prepay", []):
		var ok := true
		for id: String in opt:
			if gs.count(id) < int(opt[id]):
				ok = false
		if ok:
			return opt
	return {}


## share: "many" / "half" / "few"; lend: item id or ""; meet: "base" / "midway".
func send(cid: String, lid: String, share: String, lend: String, meet: String) -> bool:
	if send_blocker(cid, lid, lend) != "":
		return false
	var c := contact(cid)
	used_today += 1
	if c.get("trade", false):
		return false  # traders trade, see trade()
	for id: String in prepay_option(cid):
		gs.take_item(id, int(prepay_option(cid)[id]))
	var gear: Dictionary = {}
	if lend != "":
		gs.take_item(lend)
		gear[lend] = 1
	var e := {"id": _next_id, "contact": cid, "location": lid, "members": [], "gear": gear, "lent": lend,
			"share": share, "meet": meet, "total": float(GameData.locations[lid]["hours"]) * 60.0, "elapsed": 0.0,
			"recalled": false, "return_left": 0.0, "log": [],
			"bonus": int(bonus.get(cid, 0)) + (int(cfg()["lend_bonus"]) if lend != "" else 0)}
	_next_id += 1
	gs.radio.schedule(e)
	active.append(e)
	gs.warn("WARN_CONTACT_LEFT", null, {"contact": contact_name(cid), "place": GameData.display_name(GameData.locations[lid])})
	changed.emit()
	return true


## The trader's deal of the day (same all day).
func trade_offer() -> Dictionary:
	var offers: Array = contact("trader").get("offers", [])
	if offers.is_empty():
		return {}
	return offers[(GameClock.day * 7) % offers.size()]


func trade_blocker() -> String:
	var b := send_blocker("trader", "", "")
	if b != "":
		return b
	var o := trade_offer()
	return gs._missing(o.get("give", {}))


func trade() -> bool:
	if trade_blocker() != "":
		return false
	var o := trade_offer()
	used_today += 1
	var give: PackedStringArray = []
	var get_: PackedStringArray = []
	for id: String in o["give"]:
		gs.take_item(id, int(o["give"][id]))
		give.append("%s %d" % [GameData.display_name(GameData.item(id)), int(o["give"][id])])
	for id: String in o["get"]:
		gs.add_item(id, int(o["get"][id]))
		get_.append("%s %d" % [GameData.display_name(GameData.item(id)), int(o["get"][id])])
	change_trust("trader", "success")
	gs.warn("WARN_TRADED", null, {"give": ", ".join(give), "get": ", ".join(get_)})
	changed.emit()
	return true


# ------------------------------------------------------------------ coming back

func _finish(e: Dictionary) -> void:
	active.erase(e)
	var cid := String(e["contact"])
	var c := contact(cid)
	var lid := String(e["location"])
	var loc: Dictionary = GameData.locations[lid]
	var rng: RandomNumberGenerator = gs._rng
	var report := {"kind": "contact", "contact": cid, "location": lid, "loot": {}, "injuries": [], "broken": [],
			"radio": e["log"].duplicate(), "recalled": false}
	# what they found (one person, a bit more or less by who they are)
	var mult: float = float(gs.expeditions.team_loot_mult(1)) * gs.expeditions.stock_of(lid) * float(c.get("loot", 1.0))
	mult *= 1.0 + float(e.get("loot_mult_bonus", 0.0))
	var loot: Dictionary = {}
	for id: String in loc["loot"]:
		var r: Array = loc["loot"][id]
		var amount := int(round(float(rng.randi_range(int(r[0]), int(r[1]))) * mult))
		if amount > 0:
			loot[id] = amount
	for _roll in 1 + int(c.get("extra_rare", 0)) + int(e.get("extra_rare", 0)):
		for rare: Dictionary in loc.get("rare", []):
			if rare.has("item") and GameClock.day >= int(rare.get("from_day", 0)) and rng.randf() < float(rare["chance"]):
				var cnt: Variant = rare.get("count", 1)
				var n := rng.randi_range(int(cnt[0]), int(cnt[1])) if cnt is Array else int(cnt)
				loot[rare["item"]] = int(loot.get(rare["item"], 0)) + n
	gs.expeditions.stock[lid] = max(float(gs.expeditions.rules().get("depletion_floor", 0.3)),
			gs.expeditions.stock_of(lid) - float(gs.expeditions.rules().get("depletion_per_visit", 0.2)))
	# the deal
	var share := String(e["share"])
	var keep := float(c.get("share_fixed", cfg()["share"].get(share, 0.5)))
	var vanished := share == "few" and rng.randf() < float(cfg()["few_vanish"])
	var spy := rng.randf() < float(c.get("spy", 0.0))
	var mine: Dictionary = {}
	if not vanished:
		for id: String in loot:
			var n := int(floor(float(loot[id]) * keep))
			if String(e["meet"]) == "midway":
				n = int(floor(float(n) * (1.0 - float(cfg()["midway_loss"]))))
			if n > 0:
				mine[id] = n
				gs.add_item(id, n)
	# lent gear
	var lent := String(e.get("lent", ""))
	if lent != "":
		if vanished or e.get("lent_lost", false) or rng.randf() < float(cfg()["lend_lost"]):
			report["lent_lost"] = lent
		else:
			gs.add_item(lent, 1)
			gs.wear(lent)
	# trust, telling them where we are, scouts
	if vanished:
		change_trust(cid, "broken_promise")
		gs.warn("WARN_CONTACT_VANISHED", null, {"contact": contact_name(cid)})
	else:
		trust[cid] = clampi(trust_of(cid) + int(c.get("trust_gain", cfg()["trust"]["success"])), 0, 100)
		if share == "many":
			change_trust(cid, "share_many")
			bonus[cid] = int(cfg()["many_event_bonus"])
		elif share == "few":
			change_trust(cid, "share_few")
		gs.change_morale(float(cfg()["success_morale"]))
		gs.warn("WARN_CONTACT_BACK", null, {"contact": contact_name(cid),
				"where": tr("WHERE_BASE") if e["meet"] == "base" else tr("WHERE_MIDWAY")})
	if String(e["meet"]) == "base":
		gs.trace += float(cfg()["base_trace"])
		if spy:
			var sc: Dictionary = cfg()["spy"]
			gs.raids.raider_day = max(GameClock.day, gs.raids.raider_day - int(sc["raider_days_earlier"]))
			gs.raids.spy_bonus += int(sc["raider_strength"])
			gs.warn("WARN_CONTACT_SPY", null)
	# joining: the wounded stranger they brought, or the contact themself
	var joined: Array[int] = []
	if e.get("join_wounded", false) and not vanished:
		var w: Survivor = gs.join("", true)
		if w:
			joined.append(w.id)
	var join_at := int(cfg()["join_trust"]) - (int(cfg()["base_join_bonus"]) if String(e["meet"]) == "base" else 0)
	if not vanished and not (spy and String(e["meet"]) == "base") and trust_of(cid) >= join_at and c.has("joins"):
		for k in int(c.get("joins_count", 1)):
			var sv: Survivor = gs.join(String(c["joins"]))
			if sv:
				joined.append(sv.id)
	report["joined"] = joined
	report["loot"] = mine
	report["vanished"] = vanished
	changed.emit()
	gs.inventory_changed.emit()
	returned.emit(report)
