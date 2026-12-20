extends Node2D
## Entry scene for the grey-box prototype (stage 2, crafter rules from stage 3.0).
## Left: base tabs (base view + night watch, build, craft, expedition, work
## queue). Right: survivor cards with their gear and a short warning log.
## Reports for returning teams and night raids pop up in the middle. A start
## panel asks for the crafter's name. Plain boxes and text on purpose.

const FONT_SIZE := 10
const SCREEN := Vector2(960, 540)
const PANEL_W := 392.0
const BAR_COLORS := {
	"health": Color(0.80, 0.30, 0.30),
	"food": Color(0.85, 0.62, 0.30),
	"water": Color(0.35, 0.60, 0.85),
	"stamina": Color(0.55, 0.75, 0.40),
}
const STATS := ["health", "food", "water", "stamina"]
const DEBUG_SPEEDS := {KEY_1: 1.0, KEY_2: 4.0, KEY_3: 16.0, KEY_4: 60.0}
const FACILITY_COLORS := {
	"facility": Color(0.30, 0.36, 0.42),
	"defense": Color(0.45, 0.32, 0.28),
}
const MUTED := Color(0.62, 0.62, 0.62)
const BAD := Color(0.90, 0.55, 0.45)
## Storeroom lines (12/9: food apart from materials).
const STOCK_GROUPS := [
	["STOCK_FOOD", ["food", "food_raw", "water", "water_raw"]],
	["STOCK_MATERIAL", ["material"]],
	["STOCK_MEDICAL", ["medical"]],
	["STOCK_GEAR", ["tool", "weapon", "clothing", "bag"]],
	["STOCK_OTHER", ["consumable", "survival"]],
]
## Markers _cost_text puts round a missing ingredient; _add_row turns them red.
const MISS_ON := "\u0001"
const MISS_OFF := "\u0002"

@onready var title_label: Label = $UI/TitleLabel
@onready var clock_label: Label = $UI/ClockLabel
@onready var phase_label: Label = $UI/PhaseLabel

var _theme: Theme
var _world: WorldView
var _card_panel: PanelContainer
var _area_buttons: Dictionary = {}
var _panel_toggle: Button
var _panel_bg: ColorRect
var _cards: Dictionary = {}   # survivor id -> {head, bars, gear}
var _card_box: VBoxContainer
var _card_ids: Array[int] = []
var _start: PanelContainer
var _alone_pick: Dictionary = {"contact": "", "share": "half", "lend": "", "meet": "midway"}
var _status: Label
var _away: Label
var _alert_wake: Button
var _log: Label
var _log_lines: PackedStringArray = []
var _end_label: Label
var _tabs: TabContainer
var _base_grid: GridContainer
var _base_info: Label
var _stock: Label
var _build_list: VBoxContainer
var _craft_list: VBoxContainer
var _work_list: VBoxContainer
var _work_bars: Array[ProgressBar] = []
var _exp_list: VBoxContainer
var _exp_bars: Dictionary = {}       # expedition id -> [ProgressBar, Label]
var _exp_place: String = "convenience_store"
var _exp_team: Dictionary = {}       # survivor id -> picked
var _night_box: VBoxContainer
var _roof_box: VBoxContainer
var _night_info: Label
var _popup: PanelContainer
var _popup_label: Label
var _reports: Array[Dictionary] = []
var _alert: PanelContainer
var _alert_label: Label
var _radio: PanelContainer
var _radio_title: Label
var _radio_line: Label
var _radio_choices: VBoxContainer
var _radio_timer: ProgressBar
var _result: PanelContainer


func _ready() -> void:
	($UI as CanvasLayer).layer = 2   # above the world's light layer
	_theme = Theme.new()
	_theme.default_font_size = FONT_SIZE
	for c in $UI.get_children():
		if c is Control:
			(c as Control).theme = _theme
	$Roof.visible = false
	title_label.text = "%s · %s" % [tr("GAME_TITLE"), tr("PROTOTYPE_NOTE")]
	_build_ui()
	_show_start()
	GameClock.minute_changed.connect(_on_minute_changed)
	GameClock.phase_changed.connect(_on_phase_changed)
	GameState.survivors_changed.connect(_refresh_survivors)
	GameState.inventory_changed.connect(_refresh_lists)
	GameState.built_changed.connect(_refresh_lists)
	GameState.queue_changed.connect(_refresh_lists)
	GameState.morale_changed.connect(_on_morale_changed)
	GameState.warning.connect(_on_warning)
	GameState.run_ended.connect(_on_run_ended)
	GameState.expedition_returned.connect(_on_report)
	GameState.raid_resolved.connect(_on_report)
	GameState.raid_warning.connect(_on_raid_warning)
	GameState.radio_asked.connect(_on_radio_asked)
	GameState.radio_answered.connect(_on_radio_answered)
	GameState.night_changed.connect(_refresh_night)
	GameState.expeditions.changed.connect(_update_exp_progress)
	GameState.contacts.changed.connect(_refresh_expedition)
	_on_minute_changed(GameClock.day, GameClock.hour, GameClock.minute)
	_on_phase_changed(GameClock.phase)
	_refresh_survivors()
	_refresh_lists()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_TAB:
				_toggle_panel()
			KEY_Q:
				_show_area("inside")
			KEY_E:
				_show_area("roof")
	# Debug-only speed keys for testing; the game itself has no pause.
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo:
		var key: int = (event as InputEventKey).keycode
		if DEBUG_SPEEDS.has(key):
			GameClock.time_scale = DEBUG_SPEEDS[key]
			_refresh_status()


# ------------------------------------------------------------------ layout

func _build_ui() -> void:
	var ui: CanvasLayer = $UI
	# 12/20: the base is drawn as a place (WorldView) under the UI; panels sit on the right
	_world = WorldView.new()
	add_child(_world)
	move_child(_world, 0)
	_world.panel_width = PANEL_W
	var strip := ColorRect.new()
	strip.color = Color(0.05, 0.05, 0.06, 0.72)
	strip.position = Vector2.ZERO
	strip.size = Vector2(SCREEN.x, 38)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(strip)
	_panel_bg = ColorRect.new()
	_panel_bg.color = Color(0.07, 0.075, 0.085, 0.96)
	_panel_bg.position = Vector2(SCREEN.x - PANEL_W - 4, 38)
	_panel_bg.size = Vector2(PANEL_W + 4, SCREEN.y - 38)
	_panel_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_panel_bg)
	for c: Node in ui.get_children():
		if c is Label:
			ui.move_child(c, -1)   # title and clock above the strip
	_top_bar(ui)
	_status = _label(ui, Vector2(8, 22), Vector2(SCREEN.x - PANEL_W - 16, 14))
	_away = _label(ui, Vector2(8, 7), Vector2(SCREEN.x - PANEL_W - 16, 14))
	_away.clip_text = true
	_away.add_theme_color_override("font_color", Color(1.0, 0.62, 0.45))
	_end_label = _label(ui, Vector2(8, 250), Vector2(SCREEN.x - PANEL_W - 16, 40))
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_label.add_theme_font_size_override("font_size", 16)
	_end_label.z_index = 10

	_tabs = TabContainer.new()
	_tabs.theme = _theme
	_tabs.position = Vector2(SCREEN.x - PANEL_W, 40)
	_tabs.size = Vector2(PANEL_W - 6, 314)
	ui.add_child(_tabs)
	_tabs.add_child(_make_base_tab())
	_build_list = _make_list_tab("TAB_BUILD")
	_craft_list = _make_list_tab("TAB_CRAFT")
	_exp_list = _make_list_tab("TAB_EXPEDITION")
	_work_list = _make_list_tab("TAB_WORK")
	_tabs.set_tab_title(0, tr("TAB_BASE"))

	var panel := PanelContainer.new()
	panel.theme = _theme
	panel.position = Vector2(SCREEN.x - PANEL_W, 358)
	panel.size = Vector2(PANEL_W - 6, 176)
	_card_panel = panel
	ui.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(PANEL_W - 12, 170)
	panel.add_child(scroll)
	_card_box = VBoxContainer.new()
	_card_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_card_box)
	_rebuild_cards()

	_log = _label(ui, Vector2(8, SCREEN.y - 70), Vector2(SCREEN.x - PANEL_W - 16, 64))
	_log.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.06))
	_log.add_theme_constant_override("outline_size", 3)
	_log.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_log.add_theme_color_override("font_color", Color(0.95, 0.80, 0.55))
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.clip_text = true

	_popup = PanelContainer.new()
	_popup.theme = _theme
	_popup.position = Vector2(130, 120)
	_popup.custom_minimum_size = Vector2(300, 0)
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.10, 0.11, 0.12, 0.97)
	ps.border_color = Color(0.85, 0.75, 0.40)
	ps.set_border_width_all(1)
	ps.set_content_margin_all(8)
	_popup.add_theme_stylebox_override("panel", ps)
	_popup.z_index = 20
	var pv := VBoxContainer.new()
	_popup.add_child(pv)
	_popup_label = Label.new()
	_popup_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_popup_label.custom_minimum_size = Vector2(284, 0)
	pv.add_child(_popup_label)
	var ok := Button.new()
	ok.text = tr("REPORT_OK")
	ok.pressed.connect(_close_report)
	pv.add_child(ok)
	_popup.visible = false
	ui.add_child(_popup)

	_alert = PanelContainer.new()
	_alert.theme = _theme
	_alert.position = Vector2(130, 110)
	_alert.custom_minimum_size = Vector2(300, 0)
	var a_style := StyleBoxFlat.new()
	a_style.bg_color = Color(0.20, 0.07, 0.06, 0.97)
	a_style.border_color = Color(0.95, 0.40, 0.30)
	a_style.set_border_width_all(2)
	a_style.set_content_margin_all(8)
	_alert.add_theme_stylebox_override("panel", a_style)
	_alert.z_index = 30
	var av := VBoxContainer.new()
	_alert.add_child(av)
	_alert_label = Label.new()
	_alert_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_alert_label.custom_minimum_size = Vector2(284, 0)
	av.add_child(_alert_label)
	var ab := HBoxContainer.new()
	av.add_child(ab)
	var wake := Button.new()
	_alert_wake = wake
	wake.text = tr("ALERT_WAKE")
	wake.pressed.connect(func() -> void:
		GameState.raids.wake_all()
		_alert.visible = false
		_refresh_night())
	ab.add_child(wake)
	var let := Button.new()
	let.text = tr("ALERT_LET")
	let.pressed.connect(func() -> void: _alert.visible = false)
	ab.add_child(let)
	_alert.visible = false
	ui.add_child(_alert)
	_build_radio_card(ui)


## 7층 / 옥상 switch and the panel toggle (12/20).
func _top_bar(ui: CanvasLayer) -> void:
	var bar := HBoxContainer.new()
	bar.theme = _theme
	bar.position = Vector2(8, 40)
	ui.add_child(bar)
	for a: String in ["inside", "roof"]:
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = a == "inside"
		b.pressed.connect(func() -> void: _show_area(a))
		bar.add_child(b)
		_area_buttons[a] = b
	_panel_toggle = Button.new()
	_panel_toggle.theme = _theme
	_panel_toggle.text = tr("PANEL_HIDE")
	_panel_toggle.position = Vector2(SCREEN.x - PANEL_W - 70, 40)
	_panel_toggle.pressed.connect(_toggle_panel)
	ui.add_child(_panel_toggle)
	_refresh_area_buttons()


func _show_area(a: String) -> void:
	_world.show_area(a)
	_refresh_area_buttons()


func _refresh_area_buttons() -> void:
	if _world == null:
		return
	for a: String in _area_buttons:
		var b: Button = _area_buttons[a]
		b.button_pressed = _world.area_shown == a
		b.text = "%s (%d)" % [tr("AREA_" + a.to_upper()), _world.people_on(a)]


func _toggle_panel() -> void:
	var show := not _tabs.visible
	_tabs.visible = show
	_card_panel.visible = show
	_panel_bg.visible = show
	_world.panel_width = PANEL_W if show else 0.0
	_panel_toggle.text = tr("PANEL_HIDE") if show else tr("PANEL_SHOW")
	_panel_toggle.position.x = (SCREEN.x - PANEL_W - 70) if show else (SCREEN.x - 78)


func _make_base_tab() -> Control:
	var v := VBoxContainer.new()
	v.name = "Base"
	_base_grid = GridContainer.new()
	_base_grid.columns = 4
	_base_grid.add_theme_constant_override("h_separation", 4)
	_base_grid.add_theme_constant_override("v_separation", 4)
	v.add_child(_base_grid)
	_base_info = Label.new()
	v.add_child(_base_info)
	_stock = Label.new()
	_stock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stock.custom_minimum_size = Vector2(370, 0)
	v.add_child(_stock)
	_roof_box = VBoxContainer.new()
	_roof_box.add_theme_constant_override("separation", 1)
	v.add_child(_roof_box)
	_night_box = VBoxContainer.new()
	_night_box.add_theme_constant_override("separation", 1)
	v.add_child(_night_box)
	return v


func _make_list_tab(title_key: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title_key
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	_tabs.set_tab_title(_tabs.get_tab_count() - 1, tr(title_key))
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)
	return list


func _label(parent: Node, pos: Vector2, sz: Vector2) -> Label:
	var l := Label.new()
	l.theme = _theme
	l.position = pos
	l.size = sz
	parent.add_child(l)
	return l


# ------------------------------------------------------------------ refresh

func _on_minute_changed(day: int, hour: int, minute: int) -> void:
	_refresh_area_buttons()
	clock_label.text = "%s %d  %02d:%02d" % [tr("DAY"), day, hour, minute]
	if minute % 10 == 0:
		_refresh_status()
		_refresh_night_info()
	_refresh_work_bars()


func _on_phase_changed(phase: StringName) -> void:
	phase_label.text = tr("PHASE_" + String(phase).to_upper())


func _refresh_status() -> void:
	var speed := ""
	if GameClock.time_scale != 1.0:
		speed = "   [DEBUG x%d]" % int(GameClock.time_scale)
	var R: Raids = GameState.raids
	var night := tr("STATUS_NIGHT").format({"p": int(round(R.chance_tonight() * 100)), "st": R.strength_tonight(), "d": R.defense()})
	if R.raiders_tonight():
		night += " " + tr("STATUS_RAIDERS").format({"st": R.raider_strength()})
	var weather := tr("WEATHER_" + GameState.weather_today().to_upper())
	if int(GameState.built.get("comms_tower", 0)) > 0:   # 3.0.11: the tower hears tomorrow's weather
		weather += " (%s %s)" % [tr("TOMORROW"), tr("WEATHER_" + String(GameState.weather_by_day.get(GameClock.day + 1, "clear")).to_upper())]
	_status.text = "%s %s  %s %d  %s %d   %s%s" % [
			tr("WEATHER"), weather,
			tr("MORALE"), int(round(GameState.morale)),
			tr("TRACE"), int(GameState.trace), night, speed]
	var danger := R.strength_tonight() > R.defense() or R.raiders_tonight()
	_status.add_theme_color_override("font_color", Color(1.0, 0.7, 0.55) if danger else Color(0.92, 0.92, 0.88))
	_away.text = ""
	($UI/TitleLabel as Label).visible = not GameState.hero_away()
	if GameState.hero_away():
		var h := GameState.hero()
		for e: Dictionary in GameState.expeditions.active:
			if e["members"].has(h.id):
				_away.text = tr("HERO_AWAY_BANNER").format({"name": tr(h.name_key),
						"place": GameData.display_name(GameData.locations[e["location"]]),
						"left": _hm(GameState.expeditions.minutes_left(e))})


func _refresh_survivors() -> void:
	var ids: Array[int] = []
	for s in GameState.survivors:
		ids.append(s.id)
	if ids != _card_ids:
		_rebuild_cards()
	for s in GameState.survivors:
		var card: Dictionary = _cards.get(s.id, {})
		if card.is_empty():
			continue
		var state := tr("ACT_" + Survivor.Activity.keys()[s.activity])
		var task := GameState.task_of(s)
		if not task.is_empty():
			state = GameState.task_name(task)
		if s.expedition_id != 0:
			for e: Dictionary in GameState.expeditions.active:
				if int(e["id"]) == s.expedition_id:
					state = "%s · %s" % [tr("ACT_EXPEDITION"), GameData.display_name(GameData.locations[e["location"]])]
		elif s.guard and (GameClock.hour >= 22 or GameClock.hour < 4) and s.activity == Survivor.Activity.REST:
			state = tr("NIGHT_WATCH")
		if s.life == Survivor.Life.COLLAPSED:
			state = tr("UI_GOLDEN").format({"cause": GameState.care.tr_cause(s.collapse_cause), "h": _hm(GameState.care.minutes_left(s))})
		elif s.life != Survivor.Life.OK:
			state = tr("LIFE_" + Survivor.Life.keys()[s.life])
		if s.injury != "":
			state += " · " + tr("INJ_" + s.injury.to_upper())
		if s.bitten_minutes >= 0:
			state += " · " + tr("UI_BITTEN").format({"h": _hm(float(GameData.config["collapse"]["bite"]["hours"]) * 60.0 - s.bitten_minutes)})
		if s.amputated:
			state += " · " + tr("UI_AMPUTATED")
		var job := tr(GameData.job(s.job).get("name", ""))
		if s.is_hero:
			job = "★ " + job
		var head := card["head"] as Label
		head.text = "%s · %s · %s" % [tr(s.name_key), job, state]
		head.add_theme_color_override("font_color", BAD if s.life == Survivor.Life.COLLAPSED or s.bitten_minutes >= 0 else Color(0.92, 0.92, 0.88))
		for stat: String in STATS:
			var v: float = s.get(stat)
			var pair: Array = card["bars"][stat]
			(pair[0] as ProgressBar).value = v
			(pair[1] as Label).text = str(int(ceil(v)))
		var hp_pair: Array = card["bars"]["health"]
		(hp_pair[0] as ProgressBar).max_value = 100
		if s.max_health < 100.0:
			(hp_pair[1] as Label).text = "%d/%d" % [int(ceil(s.health)), int(s.max_health)]
		_refresh_gear_row(s, card["gear"] as HFlowContainer)
		_refresh_care_row(s, card)


## "Needs: disinfectant (day 2/3)" and a button: treat it, or make what is missing.
func _refresh_care_row(s: Survivor, card: Dictionary) -> void:
	var row := card["care"] as HBoxContainer
	var n: Dictionary = GameState.care.need(s)
	var blocker := GameState.care.treat_blocker(s) if not n.is_empty() else ""
	var sig := str(n) + blocker + str(GameState.inventory.size())
	if card["care_sig"] == sig:
		return
	card["care_sig"] = sig
	for c in row.get_children():
		c.queue_free()
	row.visible = not n.is_empty() or (s.injury == "infected" and s.is_active())
	if not row.visible:
		return
	var l := Label.new()
	l.add_theme_color_override("font_color", BAD)
	l.clip_text = true
	l.custom_minimum_size = Vector2(130, 0)
	row.add_child(l)
	if n.is_empty():
		# infected, already dosed today
		l.text = tr("CARE_DONE_TODAY").format({"n": s.disinfect_doses, "m": int(GameData.injuries["infected"]["cure"]["disinfectant_days"])})
		l.add_theme_color_override("font_color", MUTED)
		return
	var what := String(n["what"])
	var name := _thing_name(what) if GameData.items.has(what) else tr("TREAT_AMPUTATE")
	l.text = tr("CARE_NEEDS").format({"item": name})
	if int(n["steps"]) > 0:
		l.text += " (%d/%d)" % [int(n["step"]), int(n["steps"])]
	if blocker == "REASON_BUILT_MAX":
		var q := Label.new()
		q.text = tr("CARE_QUEUED")
		q.add_theme_color_override("font_color", MUTED)
		row.add_child(q)
		return
	var fix := _fix_button(blocker)
	if fix:
		row.add_child(fix)
		return
	var b := Button.new()
	b.text = tr("CARE_TREAT")
	b.add_theme_font_size_override("font_size", 9)
	b.disabled = blocker != ""
	if blocker != "":
		b.tooltip_text = _reason_text(blocker)
		b.text = _reason_text(blocker)
	var sid := s.id
	b.pressed.connect(func() -> void:
		GameState.care.queue_treat(GameState._survivor(sid))
		_refresh_survivors()
		_refresh_lists())
	row.add_child(b)


## One card per survivor (rebuilt when someone joins).
func _rebuild_cards() -> void:
	for c in _card_box.get_children():
		c.queue_free()
	_cards.clear()
	_card_ids.clear()
	for s in GameState.survivors:
		_card_ids.append(s.id)
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 0)
		_card_box.add_child(card)
		var head := Label.new()
		head.clip_text = true
		head.custom_minimum_size = Vector2(214, 0)
		card.add_child(head)
		var bars: Dictionary = {}
		for stat: String in STATS:
			var row := HBoxContainer.new()
			card.add_child(row)
			var name_label := Label.new()
			name_label.text = tr("STAT_" + stat.to_upper())
			name_label.custom_minimum_size = Vector2(40, 0)
			row.add_child(name_label)
			var bar := ProgressBar.new()
			bar.max_value = 100
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(130, 7)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var fill := StyleBoxFlat.new()
			fill.bg_color = BAR_COLORS[stat]
			bar.add_theme_stylebox_override("fill", fill)
			row.add_child(bar)
			var value := Label.new()
			value.custom_minimum_size = Vector2(36, 0)
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(value)
			bars[stat] = [bar, value]
		var care_row := HBoxContainer.new()
		card.add_child(care_row)
		var gear := HFlowContainer.new()
		gear.add_theme_constant_override("h_separation", 2)
		gear.add_theme_constant_override("v_separation", 1)
		gear.custom_minimum_size = Vector2(214, 0)
		card.add_child(gear)
		_cards[s.id] = {"head": head, "bars": bars, "gear": gear, "sig": "", "care": care_row, "care_sig": ""}


## Gear slots as small menu buttons: put something on, take it off, send it for repair.
func _refresh_gear_row(s: Survivor, row: HFlowContainer) -> void:
	var slots: Array[String] = GameState.gear.slots_of(s)
	var sig := str(slots) + str(s.gear) + str(s.at_base) + str(GameState.inventory.size()) + str(GameState.tasks.size())
	var card: Dictionary = _cards[s.id]
	if card["sig"] == sig:
		return
	card["sig"] = sig
	for c in row.get_children():
		c.queue_free()
	if not s.is_alive():
		return
	for slot: String in slots:
		var mb := MenuButton.new()
		mb.flat = false
		mb.add_theme_font_size_override("font_size", 8)
		var g: Dictionary = s.gear.get(slot, {})
		var label := tr("SLOT_" + slot.to_upper())
		if g.is_empty():
			mb.text = "%s -" % label
			mb.modulate = Color(0.75, 0.75, 0.75)
		else:
			mb.text = "%s %s" % [label, _thing_name(String(g["id"]))]
			if int(g["max"]) > 0:
				mb.text += " %d/%d" % [int(g["dur"]), int(g["max"])]
				if int(g["dur"]) <= int(GameData.config["gear"]["broken_warn_at"]):
					mb.modulate = Color(1.0, 0.7, 0.6)
		mb.disabled = not s.at_base
		var pop := mb.get_popup()
		pop.add_theme_font_size_override("font_size", 9)
		var actions: Array = []
		if not g.is_empty():
			pop.add_item(tr("GEAR_REMOVE"))
			actions.append(["off", ""])
			var rb := GameState.gear.repair_blocker(s, slot)
			if rb != "REASON_NOT_BUILDABLE":
				pop.add_item(tr("GEAR_REPAIR").format({"cost": _cost_text(GameState.gear.repair_cost(String(g["id"])))}))
				pop.set_item_disabled(pop.item_count - 1, rb != "")
				actions.append(["repair", ""])
		for id: String in GameState.gear.options(slot):
			pop.add_item("%s (%d)" % [_thing_name(id), GameState.count(id)])
			actions.append(["on", id])
		var sid := s.id
		pop.id_pressed.connect(func(i: int) -> void:
			var who := GameState._survivor(sid)
			var act: Array = actions[i]
			match String(act[0]):
				"off":
					GameState.gear.unequip(who, slot)
				"repair":
					GameState.gear.queue_repair(who, slot)
				"on":
					GameState.gear.equip(who, slot, String(act[1]))
			_refresh_survivors()
			_refresh_lists())
		row.add_child(mb)


func _refresh_lists() -> void:
	_refresh_base()
	_refresh_build()
	_refresh_craft()
	_refresh_expedition()
	_refresh_work()
	_refresh_night()


func _refresh_base() -> void:
	for c in _base_grid.get_children():
		c.queue_free()
	for fid: String in GameData.facilities:
		var n := int(GameState.built.get(fid, 0))
		if n <= 0:
			continue
		var f: Dictionary = GameData.facility(fid)
		var tile := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = FACILITY_COLORS.get(f.get("kind", "facility"), FACILITY_COLORS["facility"])
		style.set_content_margin_all(3)
		tile.add_theme_stylebox_override("panel", style)
		tile.custom_minimum_size = Vector2(88, 34)
		var l := Label.new()
		l.text = GameData.display_name(f) + ("" if n == 1 else " x%d" % n)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tile.add_child(l)
		_base_grid.add_child(tile)
	_base_info.text = "%s %d/%d   %s %d   %s %.1f · %s %.1f" % [
			tr("STORAGE_SLOTS"), GameState.storage_used(), GameState.storage_capacity(),
			tr("DEFENSE"), GameState.defense_from_facilities(),
			tr("FOOD_DAYS"), GameState.food_days(), tr("WATER_DAYS"), GameState.water_days()]
	var lines: PackedStringArray = []
	for group: Array in STOCK_GROUPS:
		var parts: PackedStringArray = []
		for id: String in GameState.inventory:
			var n := GameState.count(id)
			if n > 0 and String(GameData.item(id).get("category", "")) in group[1]:
				parts.append("%s %d" % [GameData.display_name(GameData.item(id)), n])
		if parts.is_empty() and not (group[0] in ["STOCK_FOOD", "STOCK_MATERIAL"]):
			continue  # empty shelves stay out of the way
		lines.append("%s: %s" % [tr(group[0]), ", ".join(parts) if not parts.is_empty() else "-"])
	_stock.text = tr("STOREROOM") + "\n" + "\n".join(lines)
	_refresh_roof()


## 3.0.11: the day-1 wait, the comms tower and the vegetable beds.
func _refresh_roof() -> void:
	for c in _roof_box.get_children():
		c.queue_free()
	if not GameState.arrivals_done:
		_muted(_roof_box, tr("ARRIVALS_SOON"))
	var tower := int(GameState.built.get("comms_tower", 0)) > 0
	if not tower and GameState.gardens.is_empty():
		return
	_section(_roof_box, tr("ROOF"))
	if tower:
		if not GameState.visitor_at.is_empty():
			var m := int(GameState.visitor_at["minute"])
			_muted(_roof_box, tr("SIGNAL_VISITOR").format({"d": int(GameState.visitor_at["day"]), "time": "%02d:%02d" % [m / 60, m % 60]}))
		var row := HBoxContainer.new()
		_roof_box.add_child(row)
		var b := Button.new()
		b.text = tr("SIGNAL_BUTTON").format({"p": int(round(GameState.signal_chance_now() * 100))})
		var why := GameState.signal_blocker()
		b.disabled = why != ""
		b.pressed.connect(func() -> void:
			GameState.queue_signal()
			_refresh_lists())
		row.add_child(b)
		if why != "":
			var l := Label.new()
			l.text = _reason_text(why)
			l.add_theme_color_override("font_color", MUTED)
			row.add_child(l)
	var crops: Dictionary = GameData.config["garden"]["crops"]
	for i in GameState.gardens.size():
		var plot: Dictionary = GameState.gardens[i]
		var row := HBoxContainer.new()
		_roof_box.add_child(row)
		var l := Label.new()
		var crop := String(plot["crop"])
		var state := tr("GARDEN_EMPTY") if crop == "" else tr("GARDEN_GROWING").format(
				{"crop": tr("CROP_" + crop.to_upper()), "d": int(plot["grown"]), "days": int(crops[crop]["days"])})
		l.text = "%s: %s" % [tr("GARDEN_PLOT").format({"n": i + 1}), state]
		l.custom_minimum_size = Vector2(150, 0)
		row.add_child(l)
		if crop == "":
			for cid: String in crops:
				var b := Button.new()
				b.text = tr("PLANT").format({"crop": tr("CROP_" + cid.to_upper())})
				b.disabled = GameState.plant_blocker(i) != ""
				b.tooltip_text = _reason_text(GameState.plant_blocker(i)) if b.disabled else ""
				var idx := i
				var which := cid
				b.pressed.connect(func() -> void:
					GameState.plant(idx, which)
					_refresh_lists())
				row.add_child(b)


func _refresh_build() -> void:
	for c in _build_list.get_children():
		c.queue_free()
	for fid: String in GameData.facilities:
		var f: Dictionary = GameData.facility(fid)
		if f.get("built_at_start", false):
			continue
		var hours := float(f.get("build_hours", 2))
		var cost := _cost_text(f.get("cost", {}), true)
		var reqs := ", ".join(Array(f.get("requires", [])).map(func(r: String) -> String: return _need_text(r)))
		var hours_text := str(int(hours)) if is_equal_approx(hours, round(hours)) else str(hours)
		var detail := "%s · %s%s" % [cost, tr("HOURS_FMT").format({"h": hours_text, "real": _real_time(hours * 60.0)}),
				("" if reqs == "" else " · " + tr("NEEDS") + " " + reqs)]
		var have := int(GameState.built.get(fid, 0))
		var title := GameData.display_name(f) + ("" if have == 0 else "  (%s %d)" % [tr("BUILT"), have])
		if f.has("upgrade_of"):
			title += "  ↑" + tr("UPGRADE")
		var fx := _facility_effects(fid)
		if not fx.is_empty():
			detail += "\n" + tr("EFFECT") + ": " + ", ".join(fx)
		var blocker := GameState.build_blocker(fid)
		if blocker == "REASON_BUILT_MAX" and have > 0:
			continue  # already have the one we can have
		_add_row(_build_list, title, detail, blocker, func() -> void: GameState.queue_build(fid))


func _refresh_craft() -> void:
	for c in _craft_list.get_children():
		c.queue_free()
	var stations: Array[String] = []
	for fid: String in GameData.facilities:
		var st := String(GameData.facility(fid).get("effects", {}).get("station", ""))
		if st != "" and not stations.has(st):
			stations.append(st)
	for station: String in stations:
		var owner := ""
		for fid: String in GameData.facilities:
			if GameData.facility(fid).get("effects", {}).get("station", "") == station:
				owner = fid
		if not GameState._has_station(station) and station not in ["workbench", "stove"]:
			continue  # show a station's recipes once it is built
		var head := Label.new()
		head.text = "— %s —" % GameData.display_name(GameData.facility(owner))
		head.add_theme_color_override("font_color", MUTED)
		_craft_list.add_child(head)
		for rid: String in GameData.recipes:
			var r: Dictionary = GameData.recipes[rid]
			if r.get("station", "") != station:
				continue
			var inputs := _cost_text(r.get("inputs", {}), true)
			if int(r.get("fuel", 0)) > 0:
				inputs += " + " + tr("FUEL_OR_WOOD")
			if r.has("uses_durability"):
				inputs += " (" + _need_text(String(r["uses_durability"])) + ")"
			var mins := float(r.get("minutes", 30))
			var detail := "%s · %s" % [inputs, tr("MINUTES_FMT").format({"m": int(mins), "real": _real_time(mins)})]
			var title := GameData.display_name(r)
			if r.get("life", false):
				detail += " · " + tr("CRAFT_LIFE")
			var outs: Array = Dictionary(r.get("output", {})).keys()
			var out_id: String = outs[0] if not outs.is_empty() else ""
			if r.has("salvage"):
				detail = "%s · %s · %d/%d" % [tr("SALVAGE_INFO"), tr("MINUTES_FMT").format({"m": int(mins), "real": _real_time(mins)}),
						GameState.salvage_today, int(r["salvage"]["per_day"])]
			if out_id != "" and GameState.count(out_id) > 0:
				title += "  (%s %d)" % [tr("HAVE"), GameState.count(out_id)]
			if out_id != "":
				var uses := _item_uses(out_id)
				if not uses.is_empty():
					detail += "\n" + tr("USES") + ": " + ", ".join(uses)
			_add_row(_craft_list, title, detail, GameState.craft_blocker(rid), func() -> void: GameState.queue_craft(rid))


func _refresh_work() -> void:
	for c in _work_list.get_children():
		c.queue_free()
	_work_bars.clear()
	var dp: Dictionary = GameState.delegates_present()
	if not dp.is_empty():
		var drow := HFlowContainer.new()
		_work_list.add_child(drow)
		var dl := Label.new()
		dl.text = tr("WORK_DELEGATE") + ":"
		drow.add_child(dl)
		for cat: String in dp:
			var cb := CheckBox.new()
			var names: PackedStringArray = []
			for x: Survivor in dp[cat]:
				names.append(tr(x.name_key))
			cb.text = "%s → %s" % [tr(String(GameData.config["categories"].get(cat, cat))), ", ".join(names)]
			cb.button_pressed = GameState.is_delegated(cat)
			cb.toggled.connect(func(on: bool) -> void: GameState.set_delegated(cat, on))
			drow.add_child(cb)
	if GameState.tasks.is_empty():
		var l := Label.new()
		l.text = tr("WORK_EMPTY")
		l.add_theme_color_override("font_color", MUTED)
		_work_list.add_child(l)
	for i in GameState.tasks.size():
		var t: Dictionary = GameState.tasks[i]
		var row := HBoxContainer.new()
		_work_list.add_child(row)
		var name_l := Label.new()
		name_l.text = GameState.task_name(t)
		name_l.custom_minimum_size = Vector2(96, 0)
		name_l.clip_text = true
		row.add_child(name_l)
		var who := Label.new()
		var w := GameState._survivor(int(t["worker"]))
		who.text = tr(w.name_key) if w else tr("WAITING")
		if not w and t["kind"] == "build" and float(t["done"]) < float(GameData.config["hero"]["build_setup_minutes"]):
			who.tooltip_text = tr("TASK_SETUP")
		who.custom_minimum_size = Vector2(52, 0)
		if not w:
			who.add_theme_color_override("font_color", MUTED)
		row.add_child(who)
		var bar := ProgressBar.new()
		bar.max_value = float(t["total"])
		bar.value = float(t["done"])
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(150, 7)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.85, 0.75, 0.40) if w else Color(0.45, 0.45, 0.45)
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		_work_bars.append(bar)
		var cancel := Button.new()
		cancel.text = tr("CANCEL")
		cancel.pressed.connect(func() -> void: GameState.cancel_task(i))
		row.add_child(cancel)
	_tabs.set_tab_title(4, "%s (%d)" % [tr("TAB_WORK"), GameState.tasks.size()])


func _refresh_work_bars() -> void:
	if _work_bars.size() != GameState.tasks.size():
		return
	for i in _work_bars.size():
		_work_bars[i].value = float(GameState.tasks[i]["done"])


## One clickable line: [title] detail, greyed out with the reason when it can't start.
func _add_row(list: VBoxContainer, title: String, detail: String, blocker: String, on_press: Callable) -> void:
	var row := HBoxContainer.new()
	list.add_child(row)
	var b := Button.new()
	b.text = title
	b.custom_minimum_size = Vector2(134, 0)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.disabled = blocker != ""
	b.pressed.connect(on_press)
	row.add_child(b)
	var info := RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.scroll_active = false
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(226, 0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_color_override("default_color", MUTED)
	var bad := "[color=#%s]" % BAD.to_html(false)
	var text := detail.replace("[", "[lb]").replace(MISS_ON, bad).replace(MISS_OFF, "[/color]")
	if blocker != "" and not ((blocker.begins_with("REASON_NEED_ITEM") or blocker.begins_with("REASON_NEED_TOOL")) and detail.contains(MISS_ON)):
		text += "\n" + bad + _reason_text(blocker).replace("[", "[lb]") + "[/color]"
	info.text = text
	row.add_child(info)
	var fix := _fix_button(blocker)
	if fix:
		info.custom_minimum_size = Vector2(160, 0)
		row.add_child(fix)


## Blocked for want of a tool or an item that can be made: a button that queues making it.
func _fix_button(blocker: String) -> Button:
	if blocker == "":
		return null
	var p := blocker.split(":")
	if not (p[0] in ["REASON_NEED_TOOL", "REASON_NEED_ITEM"]) or p.size() < 2:
		return null
	var rid := _recipe_for(p[1])
	if rid == "" or GameState.craft_blocker(rid) != "":
		return null
	var b := Button.new()
	b.text = tr("MAKE_IT").format({"item": _thing_name(p[1])})
	b.add_theme_font_size_override("font_size", 9)
	b.pressed.connect(func() -> void:
		GameState.queue_craft(rid)
		_refresh_lists())
	return b


func _recipe_for(item_id: String) -> String:
	for rid: String in GameData.recipes:
		if Dictionary(GameData.recipes[rid].get("output", {})).has(item_id):
			return rid
	return ""


## What a facility does, from its effects (12/9: "what is a nail board for?").
func _facility_effects(fid: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var e: Dictionary = GameData.facility(fid).get("effects", {})
	var items := func(d: Dictionary) -> String:
		var parts: PackedStringArray = []
		for id: String in d:
			var v: Variant = d[id]
			parts.append("%s %s" % [_thing_name(id), ("%d~%d" % [int(v[0]), int(v[1])]) if v is Array else ("+%d" % int(v))])
		return ", ".join(parts)
	if e.has("station"):
		var recipes: PackedStringArray = []
		for rid: String in GameData.recipes:
			if String(GameData.recipes[rid].get("station", "")) == String(e["station"]):
				recipes.append(GameData.display_name(GameData.recipes[rid]))
		out.append(tr("FX_STATION").format({"list": _few(recipes)}))
	if e.has("defense"):
		out.append(tr("FX_DEFENSE").format({"n": int(e["defense"])}))
	if e.has("infected_strength"):
		out.append(tr("FX_INF_STRENGTH").format({"n": int(e["infected_strength"])}))
	if e.has("guard_bonus"):
		out.append(tr("FX_GUARD_BONUS").format({"n": int(e["guard_bonus"])}))
	if e.has("guard_mult"):
		out.append(tr("FX_GUARD_MULT").format({"n": e["guard_mult"]}))
	if e.has("alarm"):
		out.append(tr("FX_ALARM"))
	if e.has("warning_minutes"):
		out.append(tr("FX_WARNING").format({"h": int(e["warning_minutes"]) / 60}))
	if e.has("durability"):
		out.append(tr("FX_DURABILITY").format({"n": int(e["durability"])}))
	if e.has("breaks_after_raids"):
		out.append(tr("FX_BREAKS").format({"n": int(e["breaks_after_raids"])}))
	if e.has("daily"):
		out.append(tr("FX_DAILY").format({"items": items.call(e["daily"])}))
	if e.has("daily_rain"):
		out.append(tr("FX_DAILY_RAIN").format({"items": items.call(e["daily_rain"])}))
	if e.has("daily_random"):
		out.append(tr("FX_DAILY").format({"items": items.call(e["daily_random"])}))
	if e.has("sleep_gain"):
		out.append(tr("FX_BED").format({"n": int(e["sleep_gain"])}))
	if e.has("storage_slots"):
		out.append(tr("FX_STORAGE").format({"n": int(e["storage_slots"])}))
	if e.has("light"):
		out.append(tr("FX_LIGHT"))
	if e.has("garden"):
		out.append(tr("FX_GARDEN"))
	if e.has("signal"):
		out.append(tr("FX_SIGNAL"))
	if e.has("forecast_days"):
		out.append(tr("FX_FORECAST"))
	if e.has("fuel_per_night"):
		out.append(tr("FX_FUEL").format({"n": int(e["fuel_per_night"])}))
	if e.has("heal_speed"):
		out.append(tr("FX_HEAL").format({"n": e["heal_speed"]}))
	var trace := int(e.get("daily_trace", 0)) + int(e.get("trace_per_night", 0))
	if trace > 0:
		out.append(tr("FX_TRACE").format({"n": trace}))
	return out


## What an item is good for, from the data (3.0.7: "why make this?").
func _item_uses(id: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var builds: PackedStringArray = []
	for fid: String in GameData.facilities:
		var f: Dictionary = GameData.facility(fid)
		if Array(f.get("requires", [])).has(id) or Dictionary(f.get("cost", {})).has(id):
			builds.append(GameData.display_name(f))
	if not builds.is_empty():
		out.append(tr("USE_BUILD").format({"list": _few(builds)}))
	var crafts: PackedStringArray = []
	for rid: String in GameData.recipes:
		var r: Dictionary = GameData.recipes[rid]
		if String(r.get("uses_durability", "")) == id or Dictionary(r.get("inputs", {})).has(id):
			crafts.append(GameData.display_name(r))
	if not crafts.is_empty():
		out.append(tr("USE_CRAFT").format({"list": _few(crafts)}))
	var radio: PackedStringArray = []
	for eid: String in GameData.events:
		for c: Dictionary in GameData.events[eid]["choices"]:
			var req: Variant = c.get("requires")
			if req is Dictionary and String(req.get("item", "")) == id:
				radio.append(tr(c["text"]))
	if not radio.is_empty():
		out.append(tr("USE_RADIO").format({"list": _few(radio)}))
	var it: Dictionary = GameData.item(id)
	if it.has("slot"):
		out.append(tr("USE_SLOT").format({"slot": tr("SLOT_" + String(it["slot"]).to_upper())}))
	if it.has("guard_bonus"):
		out.append(tr("USE_GUARD").format({"n": int(it["guard_bonus"])}))
	if it.has("expedition") or it.has("loot_bonus") or it.has("injury_mult"):
		out.append(tr("USE_EXP"))
	if it.has("raid_strength"):
		out.append(tr("USE_RAID"))
	if it.has("sleep_gain"):
		out.append(tr("USE_SLEEP"))
	for what: String in GameState.care.TREAT:
		if Dictionary(GameState.care.TREAT[what]["items"]).has(id):
			out.append(tr("USE_TREAT"))
			break
	var groups: Dictionary = GameData.config["collapse"]["groups"]
	for c: Dictionary in GameData.config["collapse"]["causes"].values():
		var hit := false
		for opt: Dictionary in c.get("options", []):
			for k: String in opt.get("items", {}):
				if k == id or (groups.has(k) and Array(groups[k]).has(id)):
					hit = true
		if c.has("free") and String(c["free"].get("tool", "")) == id:
			hit = true
		if hit:
			out.append(tr("USE_RESCUE"))
			break
	return out


func _few(list: PackedStringArray) -> String:
	if list.size() <= 2:
		return ", ".join(list)
	return "%s, %s +%d" % [list[0], list[1], list.size() - 2]


func _cost_text(cost: Dictionary, mark_missing: bool = false) -> String:
	if cost.is_empty():
		return tr("FREE")
	var parts: PackedStringArray = []
	for id: String in cost:
		var need := int(cost[id])
		var have := GameState.count(id)
		if mark_missing and have < need:
			parts.append("%s%s %d/%d%s" % [MISS_ON, _thing_name(id), have, need, MISS_OFF])
		else:
			parts.append("%s %d" % [_thing_name(id), need])
	return ", ".join(parts)


## A tool or facility a build needs, red when the base lacks it.
func _need_text(id: String) -> String:
	var ok := GameState.count(id) > 0 or int(GameState.built.get(id, 0)) > 0
	return _thing_name(id) if ok else MISS_ON + _thing_name(id) + MISS_OFF


func _thing_name(id: String) -> String:
	if GameData.items.has(id):
		return GameData.display_name(GameData.item(id))
	if GameData.facilities.has(id):
		return GameData.display_name(GameData.facility(id))
	return id


func _reason_text(code: String) -> String:
	var p := code.split(":")
	match p[0]:
		"REASON_NEED_ITEM":
			return tr("REASON_NEED_ITEM").format({"item": _thing_name(p[1]), "n": p[2]})
		"REASON_NO_MEDIC":
			return tr("REASON_NO_MEDIC_" + p[1].to_upper())
		"REASON_PREPAY":
			return tr("REASON_PREPAY").format({"item": _thing_name(p[1])})
		"REASON_NEED_TOOL", "REASON_NEED_FACILITY":
			return tr(p[0]).format({"item": _thing_name(p[1])})
		"REASON_NEED_STATION":
			for fid: String in GameData.facilities:
				if GameData.facility(fid).get("effects", {}).get("station", "") == p[1]:
					return tr("REASON_NEED_FACILITY").format({"item": _thing_name(fid)})
	return tr(p[0])


## In-game minutes -> real time text (1 in-game minute = 0.5 s at normal speed).
func _real_time(game_minutes: float) -> String:
	var secs := int(round(game_minutes * GameClock.seconds_per_game_minute))
	if secs < 60:
		return tr("REAL_SECONDS").format({"s": secs})
	var m: float = snapped(secs / 60.0, 0.5)
	return tr("REAL_MINUTES").format({"m": str(int(m)) if is_equal_approx(m, round(m)) else str(m)})


func _on_warning(text: String) -> void:
	_log_lines.append("%02d:%02d %s" % [GameClock.hour, GameClock.minute, text])
	while _log_lines.size() > 5:
		_log_lines.remove_at(0)
	_log.text = "\n".join(_log_lines)


func _on_run_ended(r: StringName, score_value: int) -> void:
	_alert.visible = false
	_radio.visible = false
	_show_result(r, score_value)


# ------------------------------------------------------------------ expedition tab

func _refresh_expedition() -> void:
	for c in _exp_list.get_children():
		c.queue_free()
	_exp_bars.clear()
	var X: Expeditions = GameState.expeditions
	if GameState.is_alone():
		_refresh_alone()
		return
	_section(_exp_list, tr("EXP_OUT"))
	if X.active.is_empty():
		_muted(_exp_list, tr("EXP_NONE_OUT"))
	for e: Dictionary in X.active:
		var row := HBoxContainer.new()
		_exp_list.add_child(row)
		var names: PackedStringArray = []
		for m in X.members_of(e):
			names.append(tr(m.name_key))
		var l := Label.new()
		l.text = "%s · %s" % [GameData.display_name(GameData.locations[e["location"]]), ", ".join(names)]
		l.custom_minimum_size = Vector2(120, 0)
		l.clip_text = true
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.step = 0.001
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(90, 7)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.40, 0.65, 0.80)
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		var eta := Label.new()
		eta.custom_minimum_size = Vector2(70, 0)
		row.add_child(eta)
		var b := Button.new()
		b.text = tr("EXP_RECALL")
		b.disabled = bool(e["recalled"])
		var eid := int(e["id"])
		b.pressed.connect(func() -> void:
			GameState.expeditions.recall(eid)
			_refresh_expedition())
		row.add_child(b)
		_exp_bars[eid] = [bar, eta]
	_update_exp_progress()

	_section(_exp_list, tr("EXP_PLACE"))
	var picked: Array[Survivor] = []
	for s in GameState.survivors:
		if _exp_team.get(s.id, false) and X.member_blocker(s) == "":
			picked.append(s)
	for lid: String in GameData.locations:
		var loc: Dictionary = GameData.locations[lid]
		var row := HBoxContainer.new()
		_exp_list.add_child(row)
		var b := Button.new()
		b.text = ("▶ " if lid == _exp_place else "   ") + GameData.display_name(loc)
		b.custom_minimum_size = Vector2(96, 0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func() -> void:
			_exp_place = lid
			_refresh_expedition())
		row.add_child(b)
		var team: Array = picked if not picked.is_empty() else [_first_companion()]
		var gear_preview := X.pick_gear(team, lid)
		var est: Dictionary = X.estimate_trip(lid, team, int(gear_preview.get("torch", 0)) > 0)
		var mins := float(est["real"])
		var inj := X.injury_chance(lid, team, gear_preview) * 100.0
		var back_min := GameClock.hour * 60 + GameClock.minute + int(mins)
		var locked := GameClock.day < int(loc.get("from_day", 1))
		b.disabled = locked
		var info := Label.new()
		var loot: PackedStringArray = []
		for id: String in loc["loot"]:
			var r: Array = loc["loot"][id]
			loot.append("%s %d~%d" % [_thing_name(id), int(r[0]), int(r[1])])
		info.text = "%s\n%s: %s · %s" % [
				tr("EXP_INFO").format({"hours": _hm(mins), "real": _real_time(mins), "inj": int(round(inj)),
						"back": "%02d:%02d" % [(back_min / 60) % 24, back_min % 60]}),
				tr("EXP_LOOT"), ", ".join(loot), tr("EXP_STOCK").format({"p": int(round(X.stock_of(lid) * 100))})]
		if float(est["night"]) > 0.0:
			info.text += "\n" + tr("EXP_NIGHT").format({"h": _hm(float(est["night"])),
					"torch": tr("EXP_TORCH") if int(gear_preview.get("torch", 0)) > 0 else ""})
		if locked:
			info.text = tr("REASON_NOT_YET") + "\n" + info.text
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.custom_minimum_size = Vector2(260, 0)
		info.add_theme_color_override("font_color", MUTED)
		row.add_child(info)

	_section(_exp_list, tr("EXP_TEAM"))
	var team_row := HFlowContainer.new()
	_exp_list.add_child(team_row)
	for s in GameState.survivors:
		if s.is_hero or not s.is_alive():
			continue
		var cb := CheckBox.new()
		var blocker := X.member_blocker(s)
		cb.text = tr(s.name_key) + ("" if blocker == "" else " (" + tr(blocker) + ")")
		cb.disabled = blocker != ""
		cb.button_pressed = _exp_team.get(s.id, false) and blocker == ""
		var sid := s.id
		cb.toggled.connect(func(on: bool) -> void:
			_exp_team[sid] = on
			_refresh_expedition())
		team_row.add_child(cb)

	var ids: Array = []
	for s in picked:
		ids.append(s.id)
	var gear := X.pick_gear(picked, _exp_place)
	var worn: Dictionary = GameState.gear.worn_counts(picked)
	for id: String in worn:
		gear[id] = int(gear.get(id, 0)) + int(worn[id])
	var gear_text: PackedStringArray = []
	for id: String in gear:
		gear_text.append("%s %d" % [_thing_name(id), int(gear[id])])
	_muted(_exp_list, "%s: %s" % [tr("EXP_GEAR"), ", ".join(gear_text) if not gear_text.is_empty() else "-"])
	var go_row := HBoxContainer.new()
	_exp_list.add_child(go_row)
	var go := Button.new()
	go.text = tr("EXP_GO")
	var blocker := X.dispatch_blocker(_exp_place, ids)
	go.disabled = blocker != ""
	go.pressed.connect(func() -> void:
		if GameState.expeditions.dispatch(_exp_place, ids):
			_exp_team.clear()
			_refresh_lists())
	go_row.add_child(go)
	if blocker != "":
		var why := Label.new()
		why.text = tr(blocker)
		why.add_theme_color_override("font_color", BAD)
		go_row.add_child(why)
	_tabs.set_tab_title(3, "%s%s" % [tr("TAB_EXPEDITION"), "" if X.active.is_empty() else " ●"])


func _update_exp_progress() -> void:
	for e: Dictionary in GameState.expeditions.active:
		var pair: Array = _exp_bars.get(int(e["id"]), [])
		if pair.is_empty():
			continue
		(pair[0] as ProgressBar).value = GameState.expeditions.progress(e)
		var left := GameState.expeditions.minutes_left(e)
		(pair[1] as Label).text = (tr("EXP_RETURNING") + " " if e["recalled"] else "") + tr("EXP_ETA").format({"left": _hm(left)})


# ------------------------------------------------------------------ night watch

func _refresh_night() -> void:
	if _night_box == null:
		return
	for c in _night_box.get_children():
		c.queue_free()
	_section(_night_box, tr("NIGHT"))
	_night_info = Label.new()
	_night_box.add_child(_night_info)
	var alarm := int(GameState.built.get("can_alarm", 0)) > 0
	_muted(_night_box, tr("NIGHT_ALARM") if alarm else tr("NIGHT_NO_ALARM"))
	if GameClock.day >= 7:
		_muted(_night_box, tr("NIGHT_RAIDERS"))
	if true:
		var row := HFlowContainer.new()
		_night_box.add_child(row)
		var l := Label.new()
		l.text = tr("NIGHT_WATCH") + ":"
		row.add_child(l)
		for s in GameState.survivors:
			if not s.is_active():
				continue
			var cb := CheckBox.new()
			cb.text = tr(s.name_key)
			cb.button_pressed = s.guard or s.guard_wanted
			cb.disabled = not s.at_base
			if not s.at_base and s.guard_wanted:
				cb.tooltip_text = tr("GUARD_KEPT")
			var sid := s.id
			cb.toggled.connect(func(on: bool) -> void: GameState.set_guard(GameState._survivor(sid), on))
			row.add_child(cb)
	var nw := CheckBox.new()
	nw.text = tr("NIGHT_WORK")
	nw.button_pressed = GameState.night_work
	var src := GameState.light_source()
	nw.disabled = src == "" and not GameState.night_work
	nw.toggled.connect(func(on: bool) -> void: GameState.set_night_work(on))
	_night_box.add_child(nw)
	_muted(_night_box, tr("NIGHT_WORK_NONE") if src == "" else tr("NIGHT_WORK_INFO").format({"src": _thing_name(src)}))
	_refresh_night_info()


func _refresh_night_info() -> void:
	if _status != null:
		_refresh_status()  # keep the top line's "tonight" in step with this section
	if _night_info == null or not is_instance_valid(_night_info):
		return
	var R: Raids = GameState.raids
	_night_info.text = tr("NIGHT_INFO").format({"p": int(round(R.chance_tonight() * 100)),
			"st": R.strength_tonight(), "d": R.defense()})


# ------------------------------------------------------------------ reports

func _on_report(r: Dictionary) -> void:
	_reports.append(r)
	if not _popup.visible:
		_show_next_report()


func _show_next_report() -> void:
	if _reports.is_empty():
		_popup.visible = false
		return
	var r: Dictionary = _reports.pop_front()
	var lines: PackedStringArray = []
	if r["kind"] == "expedition" or r["kind"] == "contact":
		var place := GameData.display_name(GameData.locations[r["location"]])
		if r["kind"] == "contact":
			lines.append(tr("REPORT_CONTACT_TITLE").format({"contact": GameState.contacts.contact_name(String(r["contact"])), "place": place}))
			if r.get("vanished", false):
				lines.append(tr("WARN_CONTACT_VANISHED").format({"contact": GameState.contacts.contact_name(String(r["contact"]))}))
		else:
			lines.append(tr("REPORT_EXP_TITLE").format({"place": place}) + ("  " + tr("REPORT_RECALLED") if r["recalled"] else ""))
		var loot: PackedStringArray = []
		for id: String in r["loot"]:
			loot.append("%s %d" % [_thing_name(id), int(r["loot"][id])])
		lines.append("%s: %s" % [tr("REPORT_YOUR_SHARE" if r["kind"] == "contact" else "REPORT_LOOT"), ", ".join(loot) if not loot.is_empty() else tr("REPORT_NOTHING")])
		if r["kind"] == "expedition":
			lines.append("%s: %s" % [tr("REPORT_INJURIES"), _injury_text(r["injuries"])])
		if r.has("lent_lost"):
			lines.append(tr("REPORT_LENT_LOST").format({"item": _thing_name(String(r["lent_lost"]))}))
		for bid: String in r.get("broken", []):
			lines.append(tr("RADIO_EFFECT_BROKE").format({"item": _thing_name(bid)}))
		for jid: Variant in r.get("joined", []):
			var js := GameState._survivor(int(jid))
			if js:
				lines.append(tr("REPORT_JOINED").format({"name": tr(js.name_key)}))
		for entry: Dictionary in r.get("radio", []):
			var ev: Dictionary = GameData.events.get(entry["event"], {})
			var ch_text := ""
			for c: Dictionary in ev.get("choices", []):
				if c["id"] == entry["choice"]:
					ch_text = tr(c["text"])
			lines.append("%s: %s → %s%s" % [tr("REPORT_RADIO"), tr(ev.get("title", "")), ch_text,
					" (%s)" % tr("RADIO_RESULT_OK" if entry["ok"] else "RADIO_RESULT_FAIL")])
		if r.has("blueprint"):
			lines.append(tr("REPORT_BLUEPRINT").format({"item": _thing_name(String(r["blueprint"]))}))
		if float(r.get("night", 0.0)) > 0.0:
			lines.append(tr("REPORT_NIGHT").format({"p": int(round(float(r["night"]) * 100))}))
		if int(r.get("trace", 0)) > 0:
			lines.append(tr("REPORT_TRACE"))
	else:
		lines.append("%s (%s) — %s" % [tr("REPORT_RAID_TITLE"), tr("REPORT_" + String(r.get("enemy", "infected")).to_upper()),
				tr("RAID_" + String(r["result"]).to_upper())])
		if r.get("trap", false):
			lines.append(tr("REPORT_TRAP"))
		lines.append(tr("REPORT_RAID_LINE").format({"st": r["strength"], "d": r["defense"], "g": r["guards"]}))
		lines.append("%s: %s" % [tr("REPORT_INJURIES"), _injury_text(r["injuries"])])
		if not r["broken"].is_empty():
			var names: PackedStringArray = []
			for fid: String in r["broken"]:
				names.append(_thing_name(fid))
			lines.append("%s: %s" % [tr("REPORT_BROKEN"), ", ".join(names)])
		if not r["lost"].is_empty():
			var lost: PackedStringArray = []
			for id: String in r["lost"]:
				lost.append("%s %d" % [_thing_name(id), int(r["lost"][id])])
			lines.append("%s: %s" % [tr("REPORT_LOST"), ", ".join(lost)])
	_popup_label.text = "\n".join(lines)
	_popup.visible = true
	_popup.reset_size()


func _close_report() -> void:
	_show_next_report()


func _injury_text(list: Array) -> String:
	if list.is_empty():
		return tr("REPORT_NO_INJURY")
	var parts: PackedStringArray = []
	for i: Dictionary in list:
		var s := GameState._survivor(int(i["id"]))
		var kind := tr("REPORT_PATCHED") if i["kind"] == "patched" else tr("INJ_" + String(i["kind"]).to_upper())
		if i["kind"] == "bitten":
			kind = tr("UI_BITTEN").format({"h": "48h"})
		elif i["kind"] == "crushed":
			kind = tr("COLLAPSE_CRUSH")
		parts.append("%s %s" % [tr(s.name_key) if s else "?", kind])
	return ", ".join(parts)


# ------------------------------------------------------------------ small helpers

func _section(list: Container, text: String) -> void:
	var l := Label.new()
	l.text = "— %s —" % text
	l.add_theme_color_override("font_color", Color(0.85, 0.75, 0.40))
	list.add_child(l)


func _muted(list: Container, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(360, 0)
	l.add_theme_color_override("font_color", MUTED)
	list.add_child(l)


## In-game minutes as "4h 30m" / "4시간 30분".
func _hm(game_minutes: float) -> String:
	var m := int(round(game_minutes))
	var h := m / 60
	var r := m % 60
	if h == 0:
		return tr("HM_M").format({"m": r})
	if r == 0:
		return tr("HM_H").format({"h": h})
	return tr("HM_HM").format({"h": h, "m": r})


func _on_raid_warning(info: Dictionary) -> void:
	var kind := String(info.get("kind", "infected")).to_upper()
	_alert_label.text = "%s\n%s" % [tr("ALERT_TITLE_" + kind).format({"m": _hm(float(info.get("minutes", 60)))}),
			tr("ALERT_INFO").format({"d": GameState.raids.defense()})]
	_alert_wake.visible = not GameState.hero_away()
	if GameState.hero_away():
		_alert_label.text += "\n" + tr("ALERT_NO_HERO")
	_alert.visible = true
	_alert.reset_size()


# ------------------------------------------------------------------ radio card (step 6)

func _process(_delta: float) -> void:
	if _radio and _radio.visible and not GameState.radio.pending.is_empty():
		var pnd: Dictionary = GameState.radio.pending
		_radio_timer.value = float(pnd["left"]) / max(0.01, float(pnd["total"]))
		_radio_timer.visible = not bool(GameData.event_rules.get("pause_on_radio", true))


func _build_radio_card(ui: CanvasLayer) -> void:
	_radio = PanelContainer.new()
	_radio.theme = _theme
	_radio.position = Vector2(120, 90)
	_radio.custom_minimum_size = Vector2(300, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.07, 0.12, 0.10, 0.97)
	st.border_color = Color(0.45, 0.85, 0.55)
	st.set_border_width_all(2)
	st.set_content_margin_all(8)
	_radio.add_theme_stylebox_override("panel", st)
	_radio.z_index = 40
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	_radio.add_child(v)
	_radio_title = Label.new()
	_radio_title.add_theme_color_override("font_color", Color(0.55, 0.95, 0.65))
	v.add_child(_radio_title)
	_radio_line = Label.new()
	_radio_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_line.custom_minimum_size = Vector2(284, 0)
	v.add_child(_radio_line)
	_radio_timer = ProgressBar.new()
	_radio_timer.max_value = 1.0
	_radio_timer.step = 0.001
	_radio_timer.show_percentage = false
	_radio_timer.custom_minimum_size = Vector2(284, 5)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.75, 0.35)
	_radio_timer.add_theme_stylebox_override("fill", fill)
	v.add_child(_radio_timer)
	_radio_choices = VBoxContainer.new()
	v.add_child(_radio_choices)
	_radio.visible = false
	ui.add_child(_radio)


func _on_radio_asked(pnd: Dictionary) -> void:
	_radio_title.text = "%s · %s — %s   %s" % [tr("RADIO"), GameData.display_name(GameData.locations[pnd["location"]]), tr(pnd["title"]), tr("RADIO_PAUSED")]
	_radio_line.text = "\"%s\"" % tr(pnd["line"])
	for c in _radio_choices.get_children():
		c.queue_free()
	for c: Dictionary in pnd["choices"]:
		var b := Button.new()
		var p := float(c["chance"])
		var label := tr("RADIO_CHANCE_HIGH") if p >= 0.7 else (tr("RADIO_CHANCE_MID") if p >= 0.5 else tr("RADIO_CHANCE_LOW"))
		if p >= 1.0:
			label = tr("RADIO_CHANCE_SURE")
		b.text = "%s  [%s]%s" % [tr(c["text"]), label, ("  " + tr("RADIO_SAFE")) if c["default"] and not bool(GameData.event_rules.get("pause_on_radio", true)) else ""]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if c.get("locked", false):
			b.text = "%s  [%s]" % [tr(c["text"]), tr("RADIO_LOCKED").format({"item": c.get("needs", "")})]
			b.disabled = true
		var cid := String(c["id"])
		b.pressed.connect(func() -> void: GameState.radio.answer(cid))
		_radio_choices.add_child(b)
	_radio_timer.value = 1.0
	_radio.visible = true
	_radio.reset_size()


func _on_radio_answered(r: Dictionary) -> void:
	_radio.visible = GameState.radio.pending.size() > 0
	var parts: PackedStringArray = []
	parts.append(tr("RADIO_TIMEOUT") if r.get("timed_out", false) else tr("RADIO_RESULT_OK" if r["ok"] else "RADIO_RESULT_FAIL"))
	if r.get("timed_out", false):
		parts.append(tr("RADIO_RESULT_OK" if r["ok"] else "RADIO_RESULT_FAIL"))
	for fx: String in r.get("effects", []):
		var kv := fx.split(":")
		match kv[0]:
			"hours":
				parts.append(tr("RADIO_EFFECT_HOURS").format({"n": kv[1]}))
			"loot":
				parts.append(tr("RADIO_EFFECT_LOOT"))
			"rare":
				parts.append(tr("RADIO_EFFECT_RARE"))
			"trace":
				parts.append(tr("RADIO_EFFECT_TRACE").format({"n": kv[1]}))
			"wet":
				parts.append(tr("RADIO_EFFECT_WET"))
			"health":
				parts.append(tr("RADIO_EFFECT_HEALTH").format({"n": kv[1]}))
			"broke":
				parts.append(tr("RADIO_EFFECT_BROKE").format({"item": _thing_name(kv[1])}))
			"patched", "light", "serious":
				var sv := GameState._survivor(int(kv[1]))
				parts.append(tr("RADIO_EFFECT_" + kv[0].to_upper()).format({"name": tr(sv.name_key) if sv else "?"}))
	_on_warning("%s: %s" % [tr("RADIO"), " · ".join(parts)])


# ------------------------------------------------------------------ result screen (step 7)

func _show_result(r: StringName, score_value: int) -> void:
	if _result:
		_result.queue_free()
	_result = PanelContainer.new()
	_result.theme = _theme
	_result.position = Vector2(220, 60)
	_result.custom_minimum_size = Vector2(520, 300)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.065, 0.075, 0.98)
	st.border_color = Color(0.85, 0.75, 0.40)
	st.set_border_width_all(2)
	st.set_content_margin_all(12)
	_result.add_theme_stylebox_override("panel", st)
	_result.z_index = 50
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_result.add_child(v)
	var title := Label.new()
	title.text = "%s — %s" % [tr("RESULT_" + String(r).to_upper()), tr("RESULT_DAY").format({"d": GameClock.day})]
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.55, 0.95, 0.65) if r == &"rescued" else Color(0.95, 0.50, 0.45))
	v.add_child(title)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	v.add_child(cols)
	# left: people and the run
	var left := VBoxContainer.new()
	cols.add_child(left)
	_section(left, tr("RESULT_SURVIVORS"))
	for s in GameState.survivors:
		var l := Label.new()
		var state := tr("LIFE_" + Survivor.Life.keys()[s.life])
		if s.life == Survivor.Life.DEAD and s.cause_of_death != "":
			state += " (%s)" % tr(s.cause_of_death)
		l.text = "%s%s · %s · %s" % ["★ " if s.is_hero else "", tr(s.name_key), tr(GameData.job(s.job).get("name", "")), state]
		left.add_child(l)
	var raids: Array[Dictionary] = GameState.raids.history
	var held := 0
	for x: Dictionary in raids:
		if x["result"] in ["perfect", "held"]:
			held += 1
	var standing := 0
	for fid: String in GameState.built:
		if not GameData.facility(fid).get("built_at_start", false):
			standing += int(GameState.built[fid])
	for line: String in [tr("RESULT_RAIDS").format({"n": raids.size(), "h": held}),
			tr("RESULT_EXPEDITIONS").format({"n": GameState.expeditions.trips}),
			tr("RESULT_BUILT").format({"n": standing})]:
		var l := Label.new()
		l.text = line
		l.add_theme_color_override("font_color", MUTED)
		left.add_child(l)
	# right: score
	var right := VBoxContainer.new()
	cols.add_child(right)
	_section(right, tr("SCORE"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	right.add_child(grid)
	for row: Array in GameState.score_breakdown():
		for txt: String in [tr(String(row[0])), str(row[1]), "%+d" % int(row[2])]:
			var l := Label.new()
			l.text = txt
			grid.add_child(l)
	for txt: String in [tr("SCORE_TOTAL"), "", str(score_value)]:
		var l := Label.new()
		l.text = txt
		l.add_theme_color_override("font_color", Color(0.95, 0.85, 0.50))
		grid.add_child(l)
	var g := Label.new()
	g.text = tr("RESULT_GRADE").format({"g": GameState.grade(score_value)})
	g.add_theme_font_size_override("font_size", 20)
	g.add_theme_color_override("font_color", Color(0.95, 0.85, 0.50))
	right.add_child(g)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	v.add_child(buttons)
	var again := Button.new()
	again.text = tr("RESULT_AGAIN")
	again.pressed.connect(_play_again)
	buttons.add_child(again)
	var quit := Button.new()
	quit.text = tr("RESULT_QUIT")
	quit.pressed.connect(func() -> void: get_tree().quit())
	buttons.add_child(quit)
	$UI.add_child(_result)


func _play_again() -> void:
	GameClock.day = 1
	GameClock.hour = 6
	GameClock.minute = 0
	GameClock.time_scale = 1.0
	GameState.new_run()
	get_tree().reload_current_scene()


func _on_morale_changed(_v: float) -> void:
	_refresh_status()


func _first_companion() -> Survivor:
	for s in GameState.survivors:
		if not s.is_hero and s.is_alive():
			return s
	return GameState.survivors[0]


# ------------------------------------------------------------------ start panel (3.0)

## Ask for the crafter's name before the clock starts.
func _show_start() -> void:
	GameClock.set_process(false)
	_start = PanelContainer.new()
	_start.theme = _theme
	_start.position = Vector2(310, 150)
	_start.custom_minimum_size = Vector2(340, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.065, 0.075, 0.98)
	st.border_color = Color(0.85, 0.75, 0.40)
	st.set_border_width_all(2)
	st.set_content_margin_all(12)
	_start.add_theme_stylebox_override("panel", st)
	_start.z_index = 60
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_start.add_child(v)
	var title := Label.new()
	title.text = tr("GAME_TITLE")
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.50))
	v.add_child(title)
	var info := Label.new()
	info.text = tr("UI_START_INFO")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(316, 0)
	v.add_child(info)
	var row := HBoxContainer.new()
	v.add_child(row)
	var l := Label.new()
	l.text = tr("UI_HERO_NAME")
	row.add_child(l)
	var edit := LineEdit.new()
	edit.text = GameState.hero_name
	edit.max_length = 12
	edit.custom_minimum_size = Vector2(140, 0)
	row.add_child(edit)
	var rnd := Button.new()
	rnd.text = tr("UI_RANDOM_NAME")
	rnd.pressed.connect(func() -> void: edit.text = GameState.random_hero_name())
	row.add_child(rnd)
	var go := Button.new()
	go.text = tr("UI_START")
	var start := func() -> void:
		GameState.new_run(0, edit.text)
		_start.queue_free()
		GameClock.set_process(true)
		_rebuild_cards()
		_refresh_survivors()
		_refresh_lists()
	go.pressed.connect(start)
	edit.text_submitted.connect(func(_t: String) -> void: start.call())
	v.add_child(go)
	$UI.add_child(_start)
	edit.grab_focus()


# ------------------------------------------------------------------ alone: radio errands (3.0)

func _refresh_alone() -> void:
	var C: Contacts = GameState.contacts
	_section(_exp_list, tr("ALONE_TITLE"))
	_muted(_exp_list, tr("ALONE_INFO"))
	for e: Dictionary in C.active:
		_muted(_exp_list, tr("ALONE_OUT").format({"contact": C.contact_name(String(e["contact"])),
				"place": GameData.display_name(GameData.locations[e["location"]])}) + "  " + tr("EXP_ETA").format(
				{"left": _hm(float(e["total"]) - float(e["elapsed"]))}))
	# who is on the radio today
	for cid: String in C.today:
		var c: Dictionary = C.contact(cid)
		var row := HBoxContainer.new()
		_exp_list.add_child(row)
		var b := Button.new()
		b.text = ("▶ " if _alone_pick["contact"] == cid else "   ") + GameData.display_name(c)
		b.custom_minimum_size = Vector2(130, 0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func() -> void:
			_alone_pick["contact"] = cid
			_refresh_expedition())
		row.add_child(b)
		var info := Label.new()
		info.text = "%s · %s" % [tr(String(c["info"])), tr("ALONE_TRUST").format({"n": C.trust_of(cid)})]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.custom_minimum_size = Vector2(230, 0)
		info.add_theme_color_override("font_color", MUTED)
		row.add_child(info)
	var cid_now := String(_alone_pick["contact"])
	if cid_now == "" or not C.today.has(cid_now):
		_muted(_exp_list, tr("REASON_PICK_CONTACT"))
		return
	if C.contact(cid_now).get("trade", false):
		var o: Dictionary = C.trade_offer()
		var tb := Button.new()
		tb.text = tr("ALONE_TRADE").format({"give": _cost_text(o.get("give", {})), "get": _cost_text(o.get("get", {}))})
		var why := C.trade_blocker()
		tb.disabled = why != ""
		tb.pressed.connect(func() -> void:
			C.trade()
			_refresh_lists())
		_exp_list.add_child(tb)
		if why != "":
			_muted(_exp_list, _reason_text(why))
		return
	# where
	_section(_exp_list, tr("EXP_PLACE"))
	var places := HFlowContainer.new()
	_exp_list.add_child(places)
	for lid: String in GameData.locations:
		var pb := Button.new()
		pb.text = ("▶ " if lid == _exp_place else "") + GameData.display_name(GameData.locations[lid])
		pb.disabled = GameClock.day < int(GameData.locations[lid].get("from_day", 1))
		pb.pressed.connect(func() -> void:
			_exp_place = lid
			_refresh_expedition())
		places.add_child(pb)
	# terms
	for pair: Array in [["ALONE_SHARE", "share", ["many", "half", "few"], "SHARE_"], ["ALONE_MEET", "meet", ["base", "midway"], "MEET_"]]:
		var row2 := HFlowContainer.new()
		_exp_list.add_child(row2)
		var l := Label.new()
		l.text = tr(String(pair[0])) + ":"
		row2.add_child(l)
		for opt: String in pair[2]:
			var ob := Button.new()
			ob.text = ("▶ " if _alone_pick[pair[1]] == opt else "") + tr(String(pair[3]) + opt.to_upper())
			var key := String(pair[1])
			ob.pressed.connect(func() -> void:
				_alone_pick[key] = opt
				_refresh_expedition())
			row2.add_child(ob)
	var lend_row := HFlowContainer.new()
	_exp_list.add_child(lend_row)
	var ll := Label.new()
	ll.text = tr("ALONE_LEND") + ":"
	lend_row.add_child(ll)
	var lend_opts: Array[String] = [""]
	for id: String in GameState.inventory:
		if GameState.count(id) > 0 and Gear.slot_of_item(id) in ["weapon", "tool", "clothing"]:
			lend_opts.append(id)
	for id: String in lend_opts:
		var lb := Button.new()
		lb.text = ("▶ " if _alone_pick["lend"] == id else "") + (tr("LEND_NONE") if id == "" else _thing_name(id))
		lb.pressed.connect(func() -> void:
			_alone_pick["lend"] = id
			_refresh_expedition())
		lend_row.add_child(lb)
	var go := Button.new()
	go.text = tr("ALONE_SEND")
	var blocker := C.send_blocker(cid_now, _exp_place, String(_alone_pick["lend"]))
	go.disabled = blocker != ""
	go.pressed.connect(func() -> void:
		if C.send(cid_now, _exp_place, String(_alone_pick["share"]), String(_alone_pick["lend"]), String(_alone_pick["meet"])):
			_alone_pick["lend"] = ""
			_refresh_lists())
	_exp_list.add_child(go)
	if blocker != "":
		_muted(_exp_list, _reason_text(blocker))
