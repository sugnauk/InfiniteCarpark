extends Node2D

const Economy = preload("res://economy.gd")
const Layout = preload("res://layout.gd")
const HoldInput = preload("res://hold_input.gd")
const B = preload("res://balance.gd")
const LANDSCAPE = preload("res://art/roadside.png")
const FORECOURT = preload("res://art/fuel.png")
const COFFEE = preload("res://art/coffee.png")
const GROCERY = preload("res://art/grocery.png")
const SAVE := "user://station.json"
const SPIN_AREA := Rect2(681, 489, 375, 74)
const CHARACTER_AREA := Rect2(170, 320, 145, 118)
const GRID := Vector2(430, 226)
const TILE := 13.0
const SITE := Rect2(GRID, Vector2(32, 16) * TILE)
const CREAM := Color("#fff0d4")
const MINT := Color("#bce4b5")
const INK := Color("#292e2b")
const AMBER := Color("#fec46f")
const PALETTE := [Color("#c87f68"), Color("#e5bf78"), Color("#9bc3bc"), Color("#e9dcc3")]

var economy := Economy.new()
var hold := HoldInput.new()
var layout := Layout.new()
var facing := 0
var settled_at := 0.0
var receipt := ""
var blocked_bays: Array[String] = []
var move_index := -1
var building := false
var settings_open := false
var rebinding := false
var focused := false
var reduced_motion := false
var placement := ""
var foreground := true
var has_focus := true
var last_ticks := 0
var last_save := 0
var offline_since := 0.0
var arrival_phase := 0.78
var road_phase := 0.0
var next_car_color: Color = PALETTE[2]
var clock := 0.0
var lift := 0.0
var cars: Array[Dictionary] = []
var notice := ""
var input_binding := KEY_SPACE
var web_callback: JavaScriptObject
var controls := {}
var touch_buttons := {}
var overlay := Panel.new()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_load_station()
	_sync_layout()
	last_ticks = Time.get_ticks_usec()
	last_save = last_ticks
	has_focus = DisplayServer.window_is_focused() or DisplayServer.get_name() == "headless"
	_make_ui()
	for i in range(4):
		cars.append({"t": float(i) * 1.85, "visit": false, "color": PALETTE[i]})
	if OS.has_feature("web"):
		web_callback = JavaScriptBridge.create_callback(_browser_event)
		JavaScriptBridge.get_interface("window").motorwayLifecycle = web_callback
		JavaScriptBridge.eval("""
			(() => {
				const signal = kind => window.motorwayLifecycle(kind);
				document.addEventListener('visibilitychange', () => signal(document.hidden ? 'hidden' : 'visible'));
				window.addEventListener('pagehide', () => signal('hidden'));
				window.addEventListener('pageshow', () => signal(document.hidden ? 'hidden' : 'visible'));
				window.addEventListener('blur', () => signal('blur'));
				window.addEventListener('focus', () => signal('focus'));
				window.addEventListener('pointercancel', () => signal('cancel'), true);
				window.addEventListener('touchcancel', () => signal('cancel'), true);
				if (document.hidden) signal('hidden');
			})();
		""")
	_refresh_ui()

func _process(delta: float) -> void:
	_advance()
	var target := 1.0 if hold.active else 0.0
	lift = target if reduced_motion else move_toward(lift, target, delta * (11.0 if hold.active else 6.0))
	if foreground:
		clock += delta
		road_phase += delta
		if road_phase >= 2.25:
			road_phase = fmod(road_phase, 2.25)
			cars.append({"t": 0.0, "visit": false, "color": PALETTE.pick_random()})
		for i in range(cars.size() - 1, -1, -1):
			cars[i].t += delta
			if cars[i].t > (12.0 if cars[i].visit else 8.7):
				cars.remove_at(i)
		if last_ticks - last_save >= 2_000_000:
			_save_station()
	_refresh_ui()
	queue_redraw()

func _advance() -> void:
	var now := Time.get_ticks_usec()
	if foreground and last_ticks > 0:
		var elapsed := (now - last_ticks) / 1_000_000.0
		economy.advance(elapsed, hold.active)
		arrival_phase += economy.admissions(hold.active) * elapsed / 60.0
		while arrival_phase >= 1.0:
			arrival_phase -= 1.0
			cars.append({"t": 0.0, "visit": true, "color": next_car_color, "bay": _visit_destination()})
			next_car_color = PALETTE.pick_random()
	last_ticks = now

func _cancel_hold() -> void:
	_advance()
	hold.cancel()
	touch_buttons.clear()

func _browser_event(args: Array) -> void:
	match str(args[0]):
		"hidden": _set_visible(false)
		"visible": _set_visible(true)
		"blur":
			has_focus = false
			_cancel_hold()
			_save_station()
		"focus": has_focus = true
		"cancel": _cancel_hold()

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			has_focus = false
			_cancel_hold()
			_save_station()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			has_focus = true
		NOTIFICATION_APPLICATION_PAUSED:
			_set_visible(false)
		NOTIFICATION_APPLICATION_RESUMED:
			_set_visible(true)
		NOTIFICATION_WM_CLOSE_REQUEST:
			_cancel_hold()
			_save_station()

func _set_visible(visible: bool) -> void:
	if foreground == visible:
		return
	_cancel_hold()
	foreground = visible
	var now := Time.get_unix_time_from_system()
	if visible:
		_settle(now - offline_since)
		offline_since = 0.0
	else:
		offline_since = maxf(now, settled_at)
	_save_station()

func _settle(seconds: float) -> void:
	var earned := economy.settle_offline(seconds)
	_assign_abandoned_bays()
	if seconds >= 60.0:
		receipt = "While away  %s earned · %d to tow · %d free after towing" % [_money(earned), economy.abandoned, economy.bays]

func _load_station() -> void:
	if not FileAccess.file_exists(SAVE):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not data is Dictionary:
		return
	economy.restore(data)
	layout.restore(data.get("layout", {}))
	blocked_bays.assign(data.get("blocked_bays", []))
	_assign_abandoned_bays()
	_sync_layout()
	settled_at = float(data.get("at", Time.get_unix_time_from_system()))
	receipt = str(data.get("receipt", ""))
	hold.toggle = bool(data.get("toggle", false))
	reduced_motion = bool(data.get("reduced_motion", false))
	_bind(int(data.get("key", KEY_SPACE)))
	_settle(Time.get_unix_time_from_system() - settled_at)
	_save_station()

func _save_station() -> void:
	var data := economy.snapshot()
	var timestamp := Time.get_unix_time_from_system() if foreground else offline_since
	settled_at = maxf(timestamp, settled_at)
	data.merge({
		"at": settled_at, "layout": layout.snapshot(), "schema": 1, "receipt": receipt, "blocked_bays": blocked_bays,
		"toggle": hold.toggle, "reduced_motion": reduced_motion, "key": input_binding,
	})
	var file := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if file == null:
		notice = "Save unavailable · current session only"
		return
	file.store_string(JSON.stringify(data))
	file.close()
	if DirAccess.rename_absolute(SAVE + ".tmp", SAVE) == OK:
		last_save = Time.get_ticks_usec()
		if OS.has_feature("web"):
			JavaScriptBridge.force_fs_sync()
	else:
		notice = "Save unavailable · current session only"

func _bind(key: int) -> void:
	input_binding = key
	InputMap.action_erase_events("spin_sign")
	var binding := InputEventKey.new()
	binding.physical_keycode = key
	InputMap.action_add_event("spin_sign", binding)

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		if rebinding and event.pressed and not event.echo and event.physical_keycode != KEY_NONE:
			_bind(event.physical_keycode)
			rebinding = false
			_save_station()
			get_viewport().set_input_as_handled()
		elif building and event.pressed and not event.echo and event.physical_keycode == KEY_R:
			_rotate()
		elif building and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			_cancel_placement()
		elif event.is_action("spin_sign") and not event.is_echo():
			_spin_input("key", event.is_pressed())
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		_pointer(event.position, "touch%d" % event.index, event.pressed, event.canceled)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pointer(event.position, "mouse", event.pressed, event.canceled)
		elif building and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_cancel_placement()

func _pointer(point: Vector2, source: String, pressed: bool, cancelled: bool) -> void:
	if cancelled:
		touch_buttons.clear()
		_cancel_hold()
		return
	if source.begins_with("touch"):
		if not pressed and touch_buttons.has(source):
			var button: Button = touch_buttons[source]
			touch_buttons.erase(source)
			if button.is_visible_in_tree() and not button.disabled and button.get_global_rect().has_point(point):
				button.pressed.emit()
			get_viewport().set_input_as_handled()
			return
		if pressed and foreground and has_focus:
			for button: Button in controls.values():
				if button.is_visible_in_tree() and not button.disabled and button.get_global_rect().has_point(point):
					touch_buttons[source] = button
					get_viewport().set_input_as_handled()
					return
	if not pressed:
		if hold.sources.has(source):
			_spin_input(source, false)
			get_viewport().set_input_as_handled()
		return
	if settings_open or not foreground or not has_focus:
		return
	if building:
		if SITE.has_point(point):
			_edit(Vector2i((point - GRID) / TILE))
			get_viewport().set_input_as_handled()
		return
	if CHARACTER_AREA.has_point(point):
		focused = true
		get_viewport().set_input_as_handled()
	elif SPIN_AREA.has_point(point):
		focused = true
		_spin_input(source, true)
		get_viewport().set_input_as_handled()

func _spin_input(source: String, pressed: bool) -> void:
	if pressed and (building or settings_open or not foreground or not has_focus):
		return
	_advance()
	if pressed:
		focused = true
		hold.press(source)
	else:
		hold.release(source)

func _change_mode() -> void:
	_cancel_hold()
	building = not building
	placement = ""
	notice = ""
	_refresh_ui()

func _settings() -> void:
	_cancel_hold()
	settings_open = not settings_open
	rebinding = false
	_refresh_ui()

func _sync_layout() -> void:
	_apply_layout(economy, layout)

func _apply_layout(model: Economy, site: Layout) -> void:
	var reached := site.connections()
	var connected_ids := _bay_ids(reached, site)
	model.disconnected_abandoned = 0
	for id in blocked_bays:
		if id not in connected_ids:
			model.disconnected_abandoned += 1
	model.road_connected = reached.has(Vector2i(15, 1))
	model.bays = 0
	model.connected_capacity = {"fuel": 0.0, "coffee": 0.0, "groceries": 0.0}
	model.levels.coffee = 0
	model.levels.groceries = 0
	for lot in site.lots:
		var kind: String = lot.type
		if kind in ["coffee", "groceries"]:
			model.levels[kind] += 1
		if not site.connected(lot, reached):
			continue
		if kind == "parking":
			model.bays += 4
		else:
			var facility: Dictionary = B.FACILITIES[kind]
			var capacity := float(facility.upgrade_capacity) if kind == "fuel" and model.levels.fuel > 1 else float(facility.capacity)
			model.connected_capacity[kind] += capacity

func _bay_ids(reached: Dictionary, site: Layout) -> Array[String]:
	var ids: Array[String] = []
	for lot in site.lots:
		if lot.type == "parking" and site.connected(lot, reached):
			for index in range(4):
				ids.append(_bay_id(lot.tile, index))
	return ids

func _bay_id(tile: Vector2i, index: int) -> String:
	return "%d,%d:%d" % [tile.x, tile.y, index]

func _assign_abandoned_bays() -> void:
	for id in _bay_ids(layout.connections(), layout):
		if blocked_bays.size() >= economy.abandoned:
			break
		if id not in blocked_bays:
			blocked_bays.append(id)

func _cost(kind: String) -> int:
	match kind:
		"parking": return B.BAY_COST
		"road": return Layout.ROAD_COST
		"field": return Layout.FIELD_COST
	return int(B.FACILITIES[kind].cost)

func _edit(tile: Vector2i) -> void:
	var index := layout.lot_index(tile)
	if placement.is_empty():
		if index >= 0:
			var lot := layout.lots[index]
			notice = "%s · %s" % [lot.type.capitalize(), "Road connected" if layout.connected(lot, layout.connections()) else "No connected frontage"]
			if lot.type == "fuel":
				notice += " · %d sales/min capacity" % (4 if economy.levels.fuel == 1 else 5)
		return
	if placement == "remove":
		if layout.roads.has(tile):
			_advance()
			layout.roads.erase(tile)
			_sync_layout()
			_save_station()
			notice = "Road removed"
		return
	if placement == "move":
		_move_lot(tile, index)
		return
	if not layout.can_place(placement, tile, facing):
		notice = "Choose an empty tile on owned land"
		return
	var cost := _cost(placement)
	_advance()
	if economy.cash < cost:
		notice = "Keep trading to afford this build"
		return
	economy.cash -= cost
	if placement == "road":
		layout.roads[tile] = true
	else:
		layout.lots.append({"type": placement, "tile": tile, "rotation": facing})
		placement = ""
	_sync_layout()
	_save_station()
	notice = "Construction complete · %s/min" % _money(economy.earnings(false))

func _move_lot(tile: Vector2i, index: int) -> void:
	if move_index == -1:
		if index < 0:
			return
		var lot := layout.lots[index]
		if lot.type == "parking":
			for bay in range(4):
				if _bay_id(lot.tile, bay) in blocked_bays:
					notice = "Tow abandoned vehicles before moving these bays"
					return
		move_index = index
		facing = lot.rotation
		notice = "Choose a new location"
		return
	var moving := layout.lots[move_index]
	layout.lots.remove_at(move_index)
	if not layout.can_place(moving.type, tile, facing):
		layout.lots.insert(move_index, moving)
		notice = "Choose an empty tile on owned land"
		return
	_advance()
	moving.tile = tile
	moving.rotation = facing
	layout.lots.insert(move_index, moving)
	_cancel_placement()
	_sync_layout()
	_save_station()
	notice = "Building relocated"

func _upgrade() -> void:
	_advance()
	if economy.levels.fuel < 2 and economy.buy("fuel"):
		_sync_layout()
		_save_station()
		notice = "Pumps upgraded · 5 sales/min capacity"
	elif economy.levels.fuel < 2:
		notice = "Keep trading to afford the £90 upgrade"

func _buy_field() -> void:
	_advance()
	if not layout.field_owned and economy.cash >= Layout.FIELD_COST:
		economy.cash -= Layout.FIELD_COST
		layout.field_owned = true
		_save_station()
		notice = "Field purchased · Extend the road to connect it"
	elif not layout.field_owned:
		notice = "Save £240 to buy the neighbouring field"

func _select_build(key: String) -> void:
	placement = key
	move_index = -1
	facing = 0
	notice = "Select a tile to remove" if key == "remove" else "Select a tile to build · Rotate changes frontage"

func _rotate() -> void:
	facing = (facing + 1) % 4

func _cancel_placement() -> void:
	placement = ""
	move_index = -1
	notice = ""

func _road(which: String) -> void:
	_advance()
	if which == "exit":
		economy.exit_open = not economy.exit_open
	else:
		economy.entrance_open = not economy.entrance_open
	_save_station()

func _dismiss_receipt() -> void:
	receipt = ""
	_save_station()

func _tow() -> void:
	_advance()
	if economy.tow():
		blocked_bays.clear()
		economy.disconnected_abandoned = 0
		notice = "All abandoned vehicles cleared"
		receipt = ""
		_save_station()

func _button(key: String, title: String, rect: Rect2, handler: Callable, parent: Node = self) -> void:
	var button := Button.new()
	button.text = title
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 16)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#31524a") if state == "normal" else Color("#426c5d")
		if state == "disabled":
			style.bg_color = Color("#31413c")
		style.set_corner_radius_all(8)
		button.add_theme_stylebox_override(state, style)
	button.pressed.connect(handler)
	parent.add_child(button)
	controls[key] = button

func _make_ui() -> void:
	_button("build", "Construction", Rect2(776, 24, 155, 42), _change_mode)
	_button("settings", "Settings", Rect2(944, 24, 112, 42), _settings)
	_button("fuel", "Pump upgrade   £90", Rect2(44, 493, 190, 42), _upgrade)
	_button("coffee", "", Rect2(244, 493, 190, 42), _select_build.bind("coffee"))
	_button("groceries", "", Rect2(444, 493, 170, 42), _select_build.bind("groceries"))
	_button("bay", "Four bays   £45", Rect2(624, 493, 160, 42), _select_build.bind("parking"))
	_button("field", "Buy field   £240", Rect2(794, 493, 190, 42), _buy_field)
	_button("road", "Road   £2", Rect2(44, 607, 107, 40), _select_build.bind("road"))
	_button("remove", "Remove road", Rect2(160, 607, 132, 40), _select_build.bind("remove"))
	_button("rotate", "Rotate", Rect2(301, 607, 98, 40), _rotate)
	_button("cancel", "Cancel", Rect2(408, 607, 98, 40), _cancel_placement)
	_button("move", "Relocate", Rect2(515, 607, 110, 40), _select_build.bind("move"))
	_button("roadside_tow", "", Rect2(682, 578, 375, 44), _tow)
	_button("dismiss", "Dismiss receipt", Rect2(682, 630, 168, 36), _dismiss_receipt)
	_button("exit", "", Rect2(44, 555, 161, 44), _road.bind("exit"))
	_button("entrance", "", Rect2(217, 555, 172, 44), _road.bind("entrance"))
	_button("tow", "", Rect2(401, 555, 173, 44), _tow)
	var dim := StyleBoxFlat.new()
	dim.bg_color = Color("#142822")
	dim.set_corner_radius_all(18)
	overlay.position = Vector2(310, 186)
	overlay.size = Vector2(480, 278)
	overlay.add_theme_stylebox_override("panel", dim)
	overlay.z_index = 5
	add_child(overlay)
	_button("toggle", "", Rect2(28, 72, 424, 44), func():
		_cancel_hold()
		hold.toggle = not hold.toggle
		_save_station(), overlay)
	_button("motion", "", Rect2(28, 125, 424, 44), func():
		reduced_motion = not reduced_motion
		_save_station(), overlay)
	_button("binding", "", Rect2(28, 178, 424, 44), func():
		rebinding = true, overlay)
	var title := Label.new()
	title.text = "Roadside settings"
	title.position = Vector2(28, 22)
	title.add_theme_font_size_override("font_size", 24)
	overlay.add_child(title)
	_button("close", "Done", Rect2(340, 230, 112, 38), _settings, overlay)

func _refresh_ui() -> void:
	controls.build.text = "Back to roadside" if building else "Construction"
	controls.build.disabled = settings_open
	overlay.visible = settings_open
	for key in ["fuel", "coffee", "groceries", "bay", "field", "exit", "entrance", "tow", "road", "remove", "rotate", "cancel", "move"]:
		controls[key].visible = building and not settings_open
	for key in ["coffee", "groceries"]:
		var item: Dictionary = B.FACILITIES[key]
		controls[key].text = "%s   %s" % [item.label, _money(item.cost, false)]
	controls.fuel.disabled = economy.levels.fuel > 1
	controls.field.disabled = layout.field_owned
	controls.roadside_tow.visible = not building and not settings_open and economy.abandoned > 0
	controls.dismiss.visible = not building and not settings_open and not receipt.is_empty()
	controls.roadside_tow.text = "Tow all (%d) · Free" % economy.abandoned
	controls.exit.text = "Block exit" if economy.exit_open else "Open exit"
	controls.entrance.text = "Block entrance" if economy.entrance_open else "Open entrance"
	controls.tow.text = "Tow all (%d) · Free" % economy.abandoned
	controls.tow.disabled = economy.abandoned == 0
	controls.toggle.text = "Input: press to toggle" if hold.toggle else "Input: hold to spin"
	controls.motion.text = "Reduced motion: on" if reduced_motion else "Reduced motion: off"
	controls.binding.text = "Press a new key" if rebinding else "Spin key: " + OS.get_keycode_string(input_binding)

func _money(cents: float, decimals := true) -> String:
	return ("£%.2f" if decimals else "£%.0f") % (roundf(cents + 0.000001) / 100.0)

func _text(value: String, x: float, y: float, size: int, color := CREAM) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _strip(points: PackedVector2Array, width: float, shade: Color) -> void:
	draw_polyline(points, shade, width, true)
	for point in points:
		draw_circle(point, width / 2.0, shade, true, -1, true)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1100, 680), INK)
	_text("Motorway Tycoon", 44, 55, 33)
	_text(_money(economy.cash), 611, 54, 27, MINT)
	draw_texture_rect(LANDSCAPE, Rect2(44, 88, 1012, 360), false)
	var asphalt := Color("#60635f")
	_strip(PackedVector2Array([Vector2(400, 184), Vector2(436, 245), Vector2(631, 245), Vector2(733, 184)]), 25, asphalt)
	_draw_station_lots()
	if not economy.entrance_open:
		_barrier(Vector2(455, 214))
	if not economy.exit_open:
		_barrier(Vector2(818, 212))
	if building:
		_draw_grid()
	for car in cars:
		_draw_car(car)
	if economy.admissions(hold.active) > 0:
		_car_body(Vector2(lerpf(57, 346, arrival_phase), 183), 0, next_car_color, -1)
	_draw_character()
	if building:
		_text("Construction  /  %d usable bays  /  %s per min" % [economy.connected_bays(), _money(economy.earnings(false))], 44, 478, 20)
		_text(notice, 598, 582, 15, AMBER)
	else:
		var rate := economy.earnings(hold.active)
		var extra := economy.earnings(true) - economy.earnings(false)
		_text("ROADSIDE", 44, 488, 16, MINT)
		_text("%s/min  ·  +%s/min from spinning" % [_money(rate), _money(extra)], 44, 529, 26)
		var condition := economy.constraint()
		_text(condition if not condition.is_empty() else "%d usable bays" % economy.connected_bays(), 44, 559, 17, AMBER if not condition.is_empty() else MINT)
		var active_tint := AMBER if hold.active else MINT
		draw_rect(SPIN_AREA, Color("#345b4e"))
		draw_rect(SPIN_AREA, active_tint if focused else Color("#6e9c84"), false, 3 if focused else 1)
		var title := "Spinning sign" if hold.active else ("Press to spin" if hold.toggle else "Hold to spin")
		_text(title, 707, 535, 26, active_tint)
		var key := OS.get_keycode_string(input_binding)
		_text(key, 975, 533, 16)
		_text(receipt if not receipt.is_empty() else notice, 44, 625, 18, AMBER)
	if settings_open:
		draw_rect(Rect2(0, 78, 1100, 602), Color(0.04, 0.09, 0.08, 0.63))

func _store(point: Vector2, title: String, sprite: Texture2D) -> void:
	draw_texture_rect(sprite, Rect2(point, Vector2(108, 91)), false)
	_text(title, point.x + 12, point.y + 37, 11, CREAM)

func _barrier(point: Vector2) -> void:
	draw_line(point + Vector2(-14, 9), point + Vector2(14, -9), CREAM, 8)
	draw_line(point + Vector2(-6, 4), point + Vector2(5, -3), Color("#c85f4e"), 8)

func _draw_character() -> void:
	var base := Vector2(240, 398)
	draw_circle(base + Vector2(0, 15), 25, Color("#718658"))
	draw_line(base + Vector2(-8, 0), base + Vector2(-12, 18), INK, 7)
	draw_line(base + Vector2(8, 0), base + Vector2(12, 18), INK, 7)
	draw_rect(Rect2(base + Vector2(-13, -25), Vector2(26, 29)), Color("#c77454"))
	draw_rect(Rect2(base + Vector2(-8, -43), Vector2(17, 17)), Color("#dca27e"))
	draw_rect(Rect2(base + Vector2(-12, -47), Vector2(24, 8)), Color("#543f3c"))
	draw_rect(Rect2(base + Vector2(-8, -50), Vector2(15, 4)), Color("#755047"))
	draw_rect(Rect2(base + Vector2(4, -36), Vector2(2, 2)), INK)
	draw_rect(Rect2(base + Vector2(-11, -19), Vector2(7, 22)), Color("#996047"))
	draw_rect(Rect2(base + Vector2(3, -21), Vector2(7, 20)), Color("#e3af69"))
	var center := base + Vector2(35, -12 - 56 * lift)
	draw_line(base + Vector2(11, -19), center + Vector2(0, 13), Color("#edba92"), 6)
	var angle := sin(clock * 12.0) * 0.76 * lift if not reduced_motion else 0.0
	draw_set_transform(center, angle)
	draw_rect(Rect2(-55, -16, 110, 32), Color("#684635"))
	draw_rect(Rect2(-52, -13, 104, 26), AMBER)
	_text(B.SIGNS[economy.sign_message].label, -43, 6, 18, INK)
	draw_polyline(PackedVector2Array([Vector2(20, -5), Vector2(28, 0), Vector2(20, 5)]), INK, 2, true)
	draw_line(Vector2(11, 0), Vector2(28, 0), INK, 2, true)
	draw_set_transform(Vector2.ZERO)
	if hold.active and reduced_motion:
		draw_circle(center + Vector2(62, 0), 5, MINT)
	if focused:
		draw_arc(base + Vector2(0, 15), 30, 0.0, TAU, 32, MINT, 2.0, true)

func _car_position(t: float, visit: bool, bay: Vector2) -> Vector2:
	if not visit:
		return Vector2(1044 - t * 116.0, 147)
	if t < 0.6:
		return Vector2(346 + 92 * t, 183)
	if t < 1.85:
		return Vector2(401, 183).lerp(Vector2(436, 245), (t - 0.6) / 1.25)
	if t < 4.0:
		return Vector2(436, 245).lerp(bay, (t - 1.85) / 2.15)
	if t < 6.0:
		return bay
	if t < 8.0:
		return bay.lerp(Vector2(631, 245), (t - 6.0) / 2.0)
	if t < 9.5:
		return Vector2(631, 245).lerp(Vector2(733, 183), (t - 8.0) / 1.5)
	return Vector2(733 + (t - 9.5) * 75, 183)

func _draw_car(car: Dictionary) -> void:
	var t := float(car.t)
	var visit := bool(car.visit)
	var bay: Vector2 = car.get("bay", Vector2(619, 347))
	var position := _car_position(t, visit, bay)
	var heading := _car_position(t + 0.02, visit, bay) - position
	if position.x < 55 or position.x > 1045:
		return
	_car_body(position, heading.angle(), car.color, t if visit else -1.0)

func _car_body(position: Vector2, angle: float, tint: Color, turn_time: float) -> void:
	draw_set_transform(position, angle)
	draw_rect(Rect2(-15, -9, 6, 18), INK)
	draw_rect(Rect2(8, -9, 6, 18), INK)
	draw_rect(Rect2(-17, -8, 34, 16), tint)
	draw_rect(Rect2(-5, -6, 12, 12), Color("#465650"))
	if turn_time >= 0 and turn_time < 1.85:
		draw_rect(Rect2(-17, -7, 3, 5), Color("#ef6151"))
		if fmod(turn_time, 0.38) < 0.24:
			draw_rect(Rect2(13, 4, 6, 5), AMBER)
	draw_set_transform(Vector2.ZERO)

func _tile_rect(area: Rect2i) -> Rect2:
	return Rect2(GRID + Vector2(area.position) * TILE, Vector2(area.size) * TILE)

func _draw_grid() -> void:
	draw_rect(SITE, Color("#434b3e"))
	var reached := layout.connections()
	for x in range(32):
		for y in range(16):
			var point := Vector2i(x, y)
			var rect := _tile_rect(Rect2i(point, Vector2i.ONE))
			if roads_tile(point):
				draw_rect(rect, Color("#aca18b") if reached.has(point) else Color("#7b7167"))
			elif layout.zone().has_point(point):
				draw_rect(rect, Color("#707e55"))
			draw_rect(rect, Color("#444b3e"), false, 1.0)
	for lot in layout.lots:
		var rect := _tile_rect(layout.footprint(lot.type, lot.tile, lot.rotation))
		draw_rect(rect.grow(-1.0), Color("#d3a56f") if layout.connected(lot, reached) else Color("#a96d58"))
		var symbol := {"fuel": "F", "parking": "P", "coffee": "C", "groceries": "G"}
		_text(symbol[lot.type], rect.position.x + 6, rect.position.y + 17, 14, INK)
	var mouse := get_local_mouse_position()
	if placement.is_empty() or not SITE.has_point(mouse):
		return
	var tile := Vector2i((mouse - GRID) / TILE)
	var kind: String = layout.lots[move_index].type if placement == "move" and move_index >= 0 else placement
	var area := layout.footprint(kind, tile, facing)
	var rect := _tile_rect(area)
	var free_edit := placement in ["move", "remove"]
	var legal := layout.zone().has_point(tile) if free_edit else layout.can_place(kind, tile, facing) and economy.cash >= _cost(kind)
	draw_rect(rect, MINT if legal else Color("#df8d72"), false, 2.0)
	if Layout.FOOTPRINTS.has(kind):
		var direction: Vector2i = Layout.DIRECTIONS[facing]
		draw_circle(rect.get_center() + Vector2(direction) * rect.size / 2.0, 4.0, AMBER)
	if legal and placement != "move":
		_draw_quote(tile, kind)

func _draw_quote(tile: Vector2i, kind: String) -> void:
	var forecast := Economy.new()
	forecast.restore(economy.snapshot())
	var projected := Layout.new()
	projected.restore(layout.snapshot())
	if kind == "remove":
		projected.roads.erase(tile)
	elif kind == "road":
		projected.roads[tile] = true
	else:
		projected.lots.append({"type": kind, "tile": tile, "rotation": facing})
	_apply_layout(forecast, projected)
	var hours := maxf(0.0, forecast.connected_bays() - forecast.abandonment_progress) / B.ABANDONMENTS_PER_HOUR
	var title := "%s to %s/min · %.1fh until parking fills" % [_money(economy.earnings(false)), _money(forecast.earnings(false)), hours]
	draw_rect(Rect2(45, 242, 350, 72), Color("#353e31"))
	_text(title, 58, 271, 16)
	var explanation := forecast.constraint()
	if Layout.FOOTPRINTS.has(kind) and not projected.connected(projected.lots.back(), projected.connections()):
		explanation = "No connected frontage"
	if not explanation.is_empty():
		_text(explanation, 58, 296, 14, AMBER)

func roads_tile(point: Vector2i) -> bool:
	return layout.roads.has(point)

func _draw_station_lots() -> void:
	var reached := layout.connections()
	for point: Vector2i in layout.roads:
		var paving := _tile_rect(Rect2i(point, Vector2i.ONE))
		draw_rect(paving, Color("#626761") if reached.has(point) else Color("#77736a"))
		draw_rect(Rect2(paving.position, Vector2(paving.size.x, 1)), Color("#85887c"))
	for lot in layout.lots:
		var area := _tile_rect(layout.footprint(lot.type, lot.tile, lot.rotation))
		var connected := layout.connected(lot, reached)
		if lot.type == "parking":
			draw_rect(area, Color("#515c58"))
			for index in range(4):
				var point := area.position + Vector2((index % 2) * 13 + 1, floori(index / 2.0) * 13 + 1)
				draw_rect(Rect2(point, Vector2(11, 11)), Color("#bfb4a0"), false)
				if _bay_id(lot.tile, index) in blocked_bays:
					draw_rect(Rect2(point + Vector2(3, 1), Vector2(6, 9)), Color("#b8785b"))
		else:
			var sprite: Texture2D = {"fuel": FORECOURT, "coffee": COFFEE, "groceries": GROCERY}[lot.type]
			var size := Vector2(104, 87) if lot.type == "fuel" else Vector2(59, 50)
			var position := area.get_center() - size * Vector2(0.5, 0.74)
			draw_texture_rect(sprite, Rect2(position, size), false, Color.WHITE if connected else Color("#817a6b"))
			if lot.type == "fuel":
				_text("PETROL", position.x + 22, position.y + 39, 14)
				for i in range(1 + economy.levels.fuel):
					var point := Vector2(area.position.x + i * 17, area.end.y + 2)
					draw_rect(Rect2(point, Vector2(9, 14)), Color("#ac5648"))
					draw_rect(Rect2(point + Vector2(2, 1), Vector2(5, 5)), Color("#f5ce9a"))
			if not connected:
				_text("!", area.get_center().x, area.position.y + 12, 17, AMBER)

func _visit_destination() -> Vector2:
	var reached := layout.connections()
	for lot in layout.lots:
		if lot.type == "parking" and layout.connected(lot, reached):
			return _tile_rect(layout.footprint(lot.type, lot.tile, lot.rotation)).get_center()
	return Vector2(619, 347)
