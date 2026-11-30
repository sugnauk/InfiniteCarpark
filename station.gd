extends Node2D

const D = preload("res://development.gd")
const StationAudio = preload("res://station_audio.gd")
const StationCamera = preload("res://station_camera.gd")
const Forecourt = preload("res://forecourt_art.gd")
const BuildShop = preload("res://build_shop.gd")
const Spinner = preload("res://spinner_performance.gd")
const SpinnerGesture = preload("res://spinner_gesture.gd")
const Phone = preload("res://phone_layout.gd")
const Economy = preload("res://economy.gd")
const Layout = preload("res://layout.gd")
const HoldInput = preload("res://hold_input.gd")
const B = preload("res://balance.gd")
const GRASS = preload("res://art/grass.png")
const LANDSCAPE = preload("res://art/roadside.png")
const LOT_SPRITES := {
	"fuel": preload("res://art/fuel.png"),
	"coffee": preload("res://art/coffee.png"),
	"groceries": preload("res://art/grocery.png"),
	"fast_food": preload("res://art/fast_food.png"),
	"luxury": preload("res://art/luxury.png"),
	"parking": preload("res://art/parking.png"),
	"ev": preload("res://art/ev.png"),
	"premium": preload("res://art/premium.png"),
}
const PUMP = preload("res://art/pump.png")
const UPGRADED_PUMP = preload("res://art/pump_upgrade.png")
const ABANDONED_CAR = preload("res://art/abandoned_car.png")
const BODY_FONT = preload("res://art/ui/DejaVuSans.ttf")
const HEADING_FONT = preload("res://art/ui/DejaVuSerifCondensed-Bold.ttf")
const UI_ICONS := {
	"route": preload("res://art/ui/route.png"),
	"coin": preload("res://art/ui/coin.png"),
	"hammer": preload("res://art/ui/hammer.png"),
	"settings": preload("res://art/ui/settings.png"),
	"spin": preload("res://art/ui/spin.png"),
	"road": preload("res://art/ui/road.png"),
}
const PAPER := Color("#f2dcb4")
const PAPER_LIGHT := Color("#fae9c9")
const PAPER_DARK := Color("#d0af7e")
const BROWN := Color("#4c352b")
const FOREST := Color("#273d33")
const MUTED_INK := Color("#66523d")
const GREEN_TEXT := Color("#34563e")
const SAVE := "user://station.json"
const SPIN_AREA := Rect2(681, 489, 375, 74)
const CHARACTER_AREA := Spinner.HITBOX
const GRID := Vector2(430, 226)
const TILE := 13.0
const SITE := Rect2(GRID, Vector2(32, 16) * TILE)
const CREAM := Color("#fff0d4")
const MINT := Color("#bce4b5")
const INK := Color("#292e2b")
const AMBER := Color("#fec46f")
const PALETTE := [Color("#c87f68"), Color("#e5bf78"), Color("#9bc3bc"), Color("#e9dcc3")]
const BAY_COLOURS := {"parking": Color("#edd7a4"), "family_bays": Color("#a9c77d"), "premium": Color("#d5a5bf"), "hgv_bays": Color("#d29b68"), "coach": Color("#9abcc9")}

var economy := Economy.new()
var hold := HoldInput.new()
var layout := Layout.new()
var facing := 0
var settled_at := 0.0
var receipt := ""
var receipt_metrics := {}
var pending_investment := ""
var showing_ledger := false
const INVESTMENTS := ["sign", "billboard", "campaign", "recovery"]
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
var road_phase := 0.0
var next_car_color: Color = PALETTE[2]
var clock := 0.0
var lift := 0.0
var routine_time := 0.0
var sign_gesture := SpinnerGesture.new()
var cars: Array[Dictionary] = []
var next_bay := 0
var notice := ""
var input_binding := KEY_SPACE
var web_callback: JavaScriptObject
var controls := {}
var touch_buttons := {}
var overlay := Panel.new()
var version_label: Label
var portrait := false
var managing := false
var phone_plot := 0
var phone_zoom := false
var zoom_origin := Vector2i.ZERO
var phone_purchase := ""
var selected_tile := Vector2i(-1, -1)
var desktop_controls := {}
var world_transform := Transform2D.IDENTITY
var visible_art := {}
var lot_chunks := {}
var road_chunks := {}
var built_counts := {}
var first_shop_sites := {}
var connected_bay_cache: Array[String] = []
var designated_bays := {}
var catalogue_mode := ""
var catalogue_page := 0
var catalogue_confirm := ""
var catalogue_entries: Array[Dictionary] = []
var project_index := -1
var audio := StationAudio.new()
var camera := StationCamera.new()
var focus_car := -1
var follow_enabled := false
var spotlight := ""
var highlighted_parking := Vector2i(-1, -1)
var parking_status_stamp := []
var towed_sprites: Array[Vector2] = []
var tow_started := -5.0
var pinned_build := ""
var guide_step := 0
var guide_hidden := false
var last_edit := {}
var discovery_message := ""
var discovery_until := 0.0
var recent_sales: Array[Dictionary] = []
var payout_time := -5.0
var payout_cents := 0
var layout_stamp := 0
var quote_stamp := []
var cached_quote: Array[String] = []
var shop := BuildShop.new()
var catalogue_panel := Panel.new()
var catalogue_heading := Label.new()
var catalogue_note := Label.new()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	economy.vehicle_abandoned.connect(_assign_abandoned_bays)
	economy.vehicles_recovered.connect(_remove_recovered_bays)
	_load_station()
	_sync_layout()
	economy.customer_arrived.connect(_spawn_visit)
	economy.sale_completed.connect(_on_sale)
	economy.payout_paid.connect(_on_payout)
	for visit in economy.visits:
		_spawn_visit(visit, true)
	last_ticks = Time.get_ticks_usec()
	last_save = last_ticks
	has_focus = DisplayServer.window_is_focused() or DisplayServer.get_name() == "headless"
	_make_ui()
	add_child(audio)
	_update_sound()
	get_viewport().size_changed.connect(_resize_ui, CONNECT_DEFERRED)
	_resize_ui()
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
				window.screen.orientation?.addEventListener('change', () => signal('cancel'));
				window.addEventListener('focus', () => signal('focus'));
				window.addEventListener('pointercancel', () => signal('cancel'), true);
				window.addEventListener('touchcancel', () => signal('cancel'), true);
				window.addEventListener('keydown', event => {
					if (event.key === 'Escape') window.motorwayLifecycle('shop_escape', event);
				}, true);
				if (document.hidden) signal('hidden');
			})();
		""")
	_refresh_ui()

func _process(delta: float) -> void:
	_advance()
	var target := 1.0 if hold.active else 0.0
	lift = target if reduced_motion else move_toward(lift, target, delta * (8.0 if hold.active else 5.0))
	sign_gesture.advance(delta)
	if foreground and hold.active and not reduced_motion:
		var prior_routine := routine_time
		routine_time += delta * (1.0 + 0.09 * B.SIGN_ORDER.find(economy.sign_message))
		if sign_gesture.blend < 0.25 and fposmod(prior_routine, Spinner.CYCLE) < 6.76 and fposmod(routine_time, Spinner.CYCLE) >= 6.76:
			audio.play_cue("catch")
	elif lift <= 0.0:
		routine_time = 0.0
	if foreground:
		clock += delta
		while not recent_sales.is_empty() and clock - float(recent_sales[0].time) >= 3.0:
			recent_sales.pop_front()
		road_phase += delta
		if road_phase >= 2.25:
			road_phase = fmod(road_phase, 2.25)
			cars.append({"t": 0.0, "visit": false, "color": PALETTE.pick_random()})
		for i in range(cars.size() - 1, -1, -1):
			var prior := float(cars[i].t)
			cars[i].t = float(cars[i].trade.age) if cars[i].visit else prior + delta
			if cars[i].get("id", -1) == focus_car and focus_car >= 0:
				_visit_cues(cars[i], prior)
			if cars[i].t >= (B.VISIT_ENDS_AT if cars[i].visit else 8.7):
				cars.remove_at(i)
		if last_ticks - last_save >= 2_000_000:
			_save_station()
	_refresh_ui()
	queue_redraw()

func _advance() -> void:
	var now := Time.get_ticks_usec()
	if foreground and last_ticks > 0:
		var elapsed := (now - last_ticks) / 1_000_000.0
		_expire_unsafe_undo()
		economy.advance(elapsed, hold.active)
	last_ticks = now

func _cancel_hold() -> void:
	_advance()
	hold.cancel()
	sign_gesture.reset()
	touch_buttons.clear()
	shop.cancel_touch()
	camera.cancel_gesture()

func _browser_event(args: Array) -> void:
	match str(args[0]):
		"hidden": _set_visible(false)
		"visible": _set_visible(true)
		"blur":
			has_focus = false
			_update_sound()
			_cancel_hold()
			_save_station()
		"focus":
			has_focus = true
			_update_sound()
		"cancel": _cancel_hold()
		"shop_escape":
			if shop.visible:
				args[1].preventDefault()
				args[1].stopPropagation()
				_close_shop()

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			has_focus = false
			_update_sound()
			_cancel_hold()
			_save_station()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			has_focus = true
			_update_sound()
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
	_update_sound()
	var now := Time.get_unix_time_from_system()
	if visible:
		_settle(now - offline_since)
		offline_since = 0.0
	else:
		offline_since = maxf(now, settled_at)
	_save_station()

func _settle(seconds: float) -> void:
	last_edit.clear()
	var summary := economy.offline_report(seconds)
	_assign_abandoned_bays()
	if seconds >= 60.0:
		receipt_metrics = summary
		receipt = "While away  %s earned · %d to tow · %d free after towing" % [_money(summary.earnings), economy.abandoned, economy.bays]

func _remove_recovered_bays(connected: int, disconnected: int) -> void:
	var connected_ids := _bay_ids(layout.connections(), layout)
	var remaining := blocked_bays.duplicate()
	for bay: String in blocked_bays:
		if bay in connected_ids and connected > 0:
			remaining.erase(bay)
			connected -= 1
		elif bay not in connected_ids and disconnected > 0:
			remaining.erase(bay)
			disconnected -= 1
	blocked_bays = remaining
	_refresh_special_parking(economy, designated_bays)

func _absence_summary() -> String:
	if receipt_metrics.is_empty():
		return ""
	var text := "%s away  ·  %d customers  ·  %d recovered" % [_duration(receipt_metrics.seconds), floori(receipt_metrics.customers + 0.00001), receipt_metrics.recovered]
	if receipt_metrics.congestion_at >= 0.0:
		text += "  ·  Congestion after %s" % _duration(receipt_metrics.congestion_at)
	return text

func _congestion_summary() -> String:
	if receipt_metrics.is_empty():
		return ""
	var discoveries: Array = receipt_metrics.get("discoveries", [])
	if not discoveries.is_empty():
		return "Discovered while away: %s" % D.VEHICLES[discoveries.back()].label
	var start := float(receipt_metrics.congestion_at)
	var congestion := "limited arrivals after %s" % _duration(start) if start >= 0.0 else "did not limit arrivals"
	return "%d newly abandoned · Congestion %s" % [receipt_metrics.abandoned, congestion]

func _duration(seconds: float) -> String:
	var minutes := floori(seconds / 60.0)
	if minutes < 60:
		return "%dm" % minutes
	return "%dh %02dm" % [floori(minutes / 60.0), minutes % 60]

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
	receipt_metrics = data.get("receipt_metrics", {})
	pinned_build = str(data.get("pinned_build", ""))
	guide_step = clampi(int(data.get("guide_step", 3 if economy.lifetime_customers > 10.0 else 0)), 0, 3)
	guide_hidden = bool(data.get("guide_hidden", false))
	audio.ambience = clampf(float(data.get("ambience", 0.5)), 0.0, 1.0)
	audio.effects = clampf(float(data.get("effects", 0.5)), 0.0, 1.0)
	shop.category = clampi(int(data.get("shop_category", 0)), 0, BuildShop.GROUPS.size() - 1)
	shop.affordable_only = bool(data.get("shop_affordable", false))
	hold.toggle = bool(data.get("toggle", false))
	reduced_motion = bool(data.get("reduced_motion", false))
	_bind(int(data.get("key", KEY_SPACE)))
	_settle(Time.get_unix_time_from_system() - settled_at)
	_save_station()

func _save_station() -> void:
	economy.record_achievements()
	var data := economy.snapshot()
	var timestamp := Time.get_unix_time_from_system() if foreground else offline_since
	settled_at = maxf(timestamp, settled_at)
	data.merge({
		"at": "%.6f" % settled_at, "layout": layout.snapshot(), "schema": 5, "receipt": receipt, "receipt_metrics": receipt_metrics, "blocked_bays": blocked_bays,
		"toggle": hold.toggle, "reduced_motion": reduced_motion, "key": input_binding,
		"shop_category": shop.category, "shop_affordable": shop.affordable_only,
		"pinned_build": pinned_build, "guide_step": guide_step, "guide_hidden": guide_hidden,
		"ambience": audio.ambience, "effects": audio.effects,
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
	if shop.visible:
		if event is InputEventKey and event.pressed and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE):
			_close_shop()
			get_viewport().set_input_as_handled()
		elif shop.handle_touch(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		if rebinding and event.pressed and not event.echo and event.physical_keycode != KEY_NONE:
			_bind(event.physical_keycode)
			rebinding = false
			_save_station()
			get_viewport().set_input_as_handled()
		elif building and not settings_open and catalogue_mode.is_empty() and event.pressed and not event.echo and event.physical_keycode == KEY_B:
			_open_shop()
			get_viewport().set_input_as_handled()
		elif building and not settings_open and catalogue_mode.is_empty() and event.pressed and not event.echo and event.physical_keycode == KEY_R:
			_rotate()
		elif event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			if not catalogue_mode.is_empty():
				_close_catalogue()
			elif settings_open:
				_settings()
			elif building:
				_cancel_placement()
			get_viewport().set_input_as_handled()
		elif building and not settings_open and catalogue_mode.is_empty() and event.pressed and not event.echo and event.physical_keycode == KEY_ENTER and _can_confirm():
			_confirm_tile()
			get_viewport().set_input_as_handled()
		elif event.is_action("spin_sign") and not event.is_echo():
			_spin_input("key", event.is_pressed())
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenDrag and _drag_sign(to_local(event.position), "touch%d" % event.index):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and sign_gesture.source == "mouse":
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_drag_sign(to_local(event.position), "mouse")
		else:
			_pointer(to_local(event.position), "mouse", false, false)
		get_viewport().set_input_as_handled()
		return
	if _camera_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		_pointer(to_local(event.position), "touch%d" % event.index, event.pressed, event.canceled)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pointer(to_local(event.position), "mouse", event.pressed, event.canceled)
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
			if button.is_visible_in_tree() and not button.disabled and button.get_global_rect().has_point(to_global(point)):
				button.pressed.emit()
			get_viewport().set_input_as_handled()
			return
		if pressed and foreground and has_focus:
			for button: Button in controls.values():
				if button.is_visible_in_tree() and not button.disabled and button.get_global_rect().has_point(to_global(point)):
					touch_buttons[source] = button
					get_viewport().set_input_as_handled()
					return
	if not pressed:
		if sign_gesture.source == source:
			_drag_sign(point, source)
			var stop := sign_gesture.stop_on_tap and not sign_gesture.moved
			sign_gesture.end()
			if stop:
				_spin_input(source, true)
			if hold.sources.has(source):
				_spin_input(source, false)
			get_viewport().set_input_as_handled()
			return
		if hold.sources.has(source):
			_spin_input(source, false)
			get_viewport().set_input_as_handled()
		return
	if settings_open or not catalogue_mode.is_empty() or not foreground or not has_focus:
		return
	if building:
		if portrait:
			_phone_map_input(point)
			return
		if SITE.has_point(point):
			_pick_map_tile(Vector2i((point - GRID) / TILE) + Vector2i(_desktop_plot_origin(), 0))
			get_viewport().set_input_as_handled()
		return
	if managing:
		return
	var scene_point := _station_world().affine_inverse() * point
	if (_camera_area().has_point(point) and not _over_button(point) and CHARACTER_AREA.has_point(scene_point)) or (Phone.SPIN if portrait else SPIN_AREA).has_point(point):
		focused = true
		var stop_on_tap := hold.toggle and hold.active and hold.sources.is_empty()
		if not stop_on_tap:
			_spin_input(source, true)
		if hold.active and sign_gesture.source.is_empty():
			camera.cancel_gesture()
			sign_gesture.begin(source, point, Time.get_ticks_usec() / 1_000_000.0, Spinner.board_roll(routine_time), stop_on_tap)
		get_viewport().set_input_as_handled()

func _drag_sign(point: Vector2, source: String) -> bool:
	if not hold.active or sign_gesture.source != source:
		return false
	sign_gesture.drag(point, Time.get_ticks_usec() / 1_000_000.0)
	return true

func _spin_input(source: String, pressed: bool) -> void:
	if pressed and (building or managing or shop.visible or settings_open or not catalogue_mode.is_empty() or not foreground or not has_focus):
		return
	_advance()
	if pressed:
		focused = true
		hold.press(source)
	else:
		hold.release(source)
	if not hold.active:
		sign_gesture.end()

func _change_mode() -> void:
	_set_page(false, not building)

func _set_page(manage: bool, build: bool) -> void:
	_cancel_hold()
	shop.hide()
	if not build:
		phone_plot = 0
		phone_zoom = false
	pending_investment = ""
	showing_ledger = false
	managing = manage
	building = build
	_cancel_placement()
	_refresh_ui()

func _settings() -> void:
	_cancel_hold()
	settings_open = not settings_open
	rebinding = false
	_refresh_ui()

func _sync_layout() -> void:
	last_edit.clear()
	layout_stamp += 1
	layout.invalidate()
	_index_visible_world()
	connected_bay_cache = _bay_ids(layout.connections(), layout)
	designated_bays = _designated_bays(layout, layout.connections())
	_apply_layout(economy, layout)

func _designated_bays(site: Layout, reach: Dictionary) -> Dictionary:
	var result := {}
	for lot in site.lots:
		if lot.type not in ["hgv_bays", "coach", "family_bays"] or not site.connected(lot, reach):
			continue
		for index in range(_parking_count(lot.type)):
			result[_bay_id(lot.tile, index)] = lot.type
	return result

func _refresh_special_parking(model: Economy, designations: Dictionary) -> void:
	model.freight_bays_free = 0
	model.coach_bays_free = 0
	model.family_bays_free = 0
	for bay: String in designations:
		if bay in blocked_bays:
			continue
		match designations[bay]:
			"hgv_bays": model.freight_bays_free += 1
			"coach": model.coach_bays_free += 1
			"family_bays": model.family_bays_free += 1

func _index_visible_world() -> void:
	lot_chunks.clear()
	road_chunks.clear()
	built_counts.clear()
	first_shop_sites.clear()
	for point: Vector2i in layout.roads:
		var chunk := floori(point.x / 16.0)
		if not road_chunks.has(chunk):
			road_chunks[chunk] = []
		road_chunks[chunk].append(point)
	for lot in layout.lots:
		built_counts[lot.type] = int(built_counts.get(lot.type, 0)) + 1
		if B.STARTER_FITOUT_PRICES.has(lot.type) and not first_shop_sites.has(lot.type):
			first_shop_sites[lot.type] = lot.tile
		var footprint := layout.footprint(lot.type, lot.tile, lot.rotation)
		for chunk in range(floori(footprint.position.x / 16.0), floori((footprint.end.x - 1) / 16.0) + 1):
			if not lot_chunks.has(chunk):
				lot_chunks[chunk] = []
			lot_chunks[chunk].append(lot)

func _visible_lots(start_chunk: int, count: int) -> Array[Dictionary]:
	var seen := {}
	var result: Array[Dictionary] = []
	for chunk in range(start_chunk, start_chunk + count):
		for lot: Dictionary in lot_chunks.get(chunk, []):
			if not seen.has(lot.tile):
				seen[lot.tile] = true
				result.append(lot)
	return result

func _visible_roads(start_chunk: int, count: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for chunk in range(start_chunk, start_chunk + count):
		result.append_array(road_chunks.get(chunk, []))
	return result

func _desktop_plot_origin() -> int:
	return phone_plot * 16 if phone_plot > 1 else 0

func _business_info(kind: String) -> Dictionary:
	return B.FACILITIES.get(kind, D.CATALOGUE.get(kind, {}))

func _sprite(kind: String) -> Texture2D:
	if LOT_SPRITES.has(kind):
		return LOT_SPRITES[kind]
	if not visible_art.has(kind):
		visible_art[kind] = load("res://art/expansion/%s.png" % kind)
	return visible_art[kind]

func _map_sprite(lot: Dictionary) -> Texture2D:
	return _sprite(lot.type) if D.opening_share(lot) > 0.0 else _sprite("phase_%d" % int(lot.get("phase", 0)))

func _parking_count(kind: String) -> int:
	return 4 if kind in Layout.PARKING_TYPES else int(D.CATALOGUE.get(kind, {}).get("bays", 0))

func _lot_parking(lot: Dictionary) -> int:
	return floori(_parking_count(lot.type) * D.opening_share(lot))

func _lot_title(kind: String) -> String:
	if kind == "fuel":
		return "Petrol forecourt"
	if kind in Layout.PARKING_TYPES:
		return _phone_tool_name(kind)
	return str(_business_info(kind).get("label", kind.capitalize()))

func _apply_layout(model: Economy, site: Layout) -> void:
	var reached := site.connections()
	var connected_ids := _bay_ids(reached, site)
	model.disconnected_abandoned = 0
	for id in blocked_bays:
		if id not in connected_ids:
			model.disconnected_abandoned += 1
	model.road_connected = reached.has(Vector2i(15, 1))
	model.bays = 0
	model.charging_bays = 0
	model.automated_bays = 0
	model.cafe_charging_capacity = 0.0
	model.luxury_premium_capacity = 0.0
	model.general_road_capacity = D.STARTER_ROAD_CAPACITY
	model.motorway_pull = 0.0
	model.destination_pull = 0.0
	model.completed_projects = 0
	model.completed_landmark_types.clear()
	model.local_bonuses.clear()
	model.reputation.clear()
	model.district_scores.clear()
	model.connected_types.clear()
	model.connected_capacity.clear()
	for kind in model.businesses:
		model.connected_capacity[kind] = 0.0
		if kind != "fuel":
			model.levels[kind] = 0
	var connected_lots: Array[Dictionary] = []
	var local_partners := {}
	var first_fitouts := {}
	for lot in site.lots:
		var kind: String = lot.type
		var first_fitout := B.STARTER_FITOUT_PRICES.has(kind) and not first_fitouts.has(kind)
		if first_fitout:
			first_fitouts[kind] = true
		var share := D.opening_share(lot)
		if share <= 0.0:
			continue
		if D.is_project(kind) and D.phase_ready(lot):
			model.completed_projects += 1
			model.completed_landmark_types[kind] = true
		if kind != "fuel" and model.businesses.has(kind):
			model.levels[kind] += 1
		if not site.connected(lot, reached):
			continue
		connected_lots.append(lot)
		var chunk := floori(lot.tile.x / 16.0)
		if not local_partners.has(chunk):
			local_partners[chunk] = []
		local_partners[chunk].append(lot)
		if D.phase_ready(lot):
			model.connected_types[kind] = int(model.connected_types.get(kind, 0)) + 1
		var asset := _business_info(kind)
		var role := str(asset.get("role", {"fuel": "automotive", "coffee": "convenience", "luxury": "luxury", "ev": "sustainability", "premium": "luxury", "fast_food": "food", "groceries": "convenience"}.get(kind, "")))
		if D.phase_ready(lot) and D.DISTRICT_LABELS.has(role):
			var points := (3 if D.is_project(kind) else 1) + int(lot.get("tier", 1)) - 1
			model.reputation[role] = int(model.reputation.get(role, 0)) + points
			if not model.district_scores.has(chunk):
				model.district_scores[chunk] = {}
			var scores: Dictionary = model.district_scores[chunk]
			scores[role] = int(scores.get(role, 0)) + points
		model.destination_pull += float(asset.get("pull", 0.0)) * share
		if first_fitout and int(lot.get("tier", 1)) > 1:
			model.destination_pull += B.STARTER_FITOUT_DEMAND
		var new_road := float(asset.get("road", 0.0))
		model.general_road_capacity += new_road
		model.motorway_pull += new_road * 0.65
		if kind == "interchange":
			model.road_connected = true
		model.bays += _lot_parking(lot)
		if kind == "automated_bays":
			model.automated_bays += _parking_count(kind)
		if model.businesses.has(kind):
			var capacity := float(asset.upgrade_capacity) if kind == "fuel" and model.levels.fuel > 1 else float(asset.capacity)
			var tier := clampi(int(lot.get("tier", 1)), 1, D.UPGRADES.size())
			model.connected_capacity[kind] += capacity * float(D.UPGRADES[tier - 1]) * share
			if kind == "ev":
				model.charging_bays += B.EV_BAYS_PER_HUB
	_refresh_special_parking(model, designated_bays if site == layout else _designated_bays(site, reached))
	model.destination_pull = minf(model.destination_pull, D.PROJECT_DRAW_LIMIT)
	for lot in connected_lots:
		var kind: String = lot.type
		var chunk := floori(lot.tile.x / 16.0)
		var nearby: Array = []
		for neighbour in range(chunk - 1, chunk + 2):
			nearby.append_array(local_partners.get(neighbour, []))
		match kind:
			"coffee":
				if _has_nearby(site, lot, nearby, ["ev"]):
					model.cafe_charging_capacity += float(B.FACILITIES.coffee.capacity)
			"luxury":
				if _has_nearby(site, lot, nearby, ["premium"]):
					model.luxury_premium_capacity += float(B.FACILITIES.luxury.capacity)
		if model.businesses.has(kind) and kind not in ["fuel", "ev"]:
			var partners := ["distribution", "supermarket"]
			if kind in ["fast_food", "dining", "bakery", "coffee"]:
				partners.append_array(["hotel", "grand_hotel", "cinema", "cinema_complex"])
			if kind in ["warehouse", "fleet"]:
				partners.append("hgv_bays")
			if _has_nearby(site, lot, nearby, partners):
				model.local_bonuses[kind] = 0.025

func _has_nearby(site: Layout, lot: Dictionary, candidates: Array, kinds: Array) -> bool:
	for candidate: Dictionary in candidates:
		if lot != candidate and candidate.type in kinds and site.gap_between(lot, candidate) <= B.SYNERGY_RANGE:
			return true
	return false

func _lot_synergy(lot: Dictionary, partner: String) -> bool:
	var reached := layout.connections()
	if not layout.connected(lot, reached):
		return false
	for candidate in layout.lots:
		if candidate.type == partner and layout.connected(candidate, reached) and layout.gap_between(lot, candidate) <= B.SYNERGY_RANGE:
			return true
	return false

func _bay_ids(reached: Dictionary, site: Layout) -> Array[String]:
	var ids: Array[String] = []
	for lot in site.lots:
		if site.connected(lot, reached):
			for index in range(_lot_parking(lot)):
				ids.append(_bay_id(lot.tile, index))
	return ids

func _bay_id(tile: Vector2i, index: int) -> String:
	return "%d,%d:%d" % [tile.x, tile.y, index]

func _assign_abandoned_bays() -> void:
	var available := connected_bay_cache if not connected_bay_cache.is_empty() else _bay_ids(layout.connections(), layout)
	for id in available:
		if blocked_bays.size() >= economy.abandoned:
			break
		if id not in blocked_bays:
			blocked_bays.append(id)
	_refresh_special_parking(economy, designated_bays)

func _cost(kind: String) -> int:
	if _starter_offer(kind):
		return int(B.STARTER_PRICES[kind])
	match kind:
		"parking": return B.BAY_COST
		"premium": return B.PREMIUM_BAY_COST
		"road": return Layout.ROAD_COST
		"field": return layout.land_cost()
	if D.is_project(kind):
		return D.phase_price(kind, 0)
	return int(_business_info(kind).get("cost", 0))

func _starter_offer(kind: String) -> bool:
	if not B.STARTER_PRICES.has(kind):
		return false
	if kind == "fuel":
		return economy.levels.fuel == 1
	var installed := int(built_counts.get(kind, 0))
	return installed <= (3 if kind == "parking" else 0)

func _edit(tile: Vector2i) -> void:
	var index := layout.lot_index(tile)
	if placement.is_empty():
		if index >= 0:
			var lot := layout.lots[index]
			var title := _lot_title(lot.type)
			if not D.phase_ready(lot):
				_open_project(index)
				return
			notice = "%s · %s" % [title, "Road connected" if layout.connected(lot, layout.connections()) else "No connected frontage"]
			if lot.type == "coffee" and _lot_synergy(lot, "ev"):
				notice += " · EV café link"
			if lot.type == "luxury" and _lot_synergy(lot, "premium"):
				notice += " · Premium parking link"
			if lot.type == "fuel":
				notice += " · %d sales/min capacity" % (4 if economy.levels.fuel == 1 else 5)
			elif economy.businesses.has(lot.type):
				project_index = index
				_open_catalogue("inspector")
		return
	if placement == "remove":
		if layout.roads.has(tile):
			_advance()
			layout.roads.erase(tile)
			_sync_layout()
			last_edit = {"kind": "remove", "tile": tile, "price": 0, "expires": clock + 20.0}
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
	var kind := placement
	var old_bays := economy.connected_bays()
	economy.cash -= cost
	if placement == "road":
		layout.roads[tile] = true
	else:
		layout.lots.append({"type": placement, "tile": tile, "rotation": facing, "phase": 0})
		placement = ""
	_sync_layout()
	var fulfilled_pin := pinned_build if kind == pinned_build else ""
	last_edit = {"kind": kind, "tile": tile, "price": cost, "expires": clock + 20.0, "old_bays": old_bays, "fulfilled_pin": fulfilled_pin}
	if not fulfilled_pin.is_empty():
		pinned_build = ""
	if kind != "road" and guide_step < 3:
		guide_step = 3
	audio.play_cue("build")
	_save_station()
	notice = "Construction complete · %s/min" % _money(economy.earnings(false))

func _move_lot(tile: Vector2i, index: int) -> void:
	if move_index == -1:
		if index < 0:
			return
		var lot := layout.lots[index]
		if _parking_count(lot.type) > 0:
			for bay in range(_parking_count(lot.type)):
				if _bay_id(lot.tile, bay) in blocked_bays:
					notice = "Tow abandoned vehicles before moving these bays"
					return
		move_index = index
		facing = lot.rotation
		notice = "Choose a new location"
		return
	var moving := layout.lots[move_index]
	layout.lots.remove_at(move_index)
	layout.invalidate()
	if not layout.can_place(moving.type, tile, facing):
		layout.lots.insert(move_index, moving)
		layout.invalidate()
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
	var cost := layout.land_cost()
	if economy.cash < cost:
		notice = "%s more needed for the next plot" % _money(cost - economy.cash)
		return
	economy.cash -= cost
	layout.plot_count += 1
	phone_plot = layout.plot_count - 1
	phone_zoom = false
	_sync_layout()
	_save_station()
	notice = "Plot %d purchased" % layout.plot_count

func _select_build(key: String) -> void:
	phone_purchase = ""
	selected_tile = Vector2i(-1, -1)
	placement = key
	move_index = -1
	facing = 0
	notice = "Select a tile to remove" if key == "remove" else "Select a tile to build · Rotate changes frontage"

func _rotate() -> void:
	facing = (facing + 1) % 4

func _cancel_placement() -> void:
	phone_purchase = ""
	selected_tile = Vector2i(-1, -1)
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
	receipt_metrics.clear()
	_save_station()

func _tow() -> void:
	_advance()
	_capture_towed_bays()
	if economy.tow():
		last_edit.clear()
		spotlight = ""
		tow_started = clock
		audio.play_cue("tow")
		blocked_bays.clear()
		economy.disconnected_abandoned = 0
		notice = "All abandoned vehicles cleared"
		receipt = ""
		receipt_metrics.clear()
		_save_station()

func _toggle_fullscreen() -> void:
	_cancel_hold()
	var full := get_window().mode == Window.MODE_FULLSCREEN
	get_window().mode = Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN

func _toggle_ledger() -> void:
	showing_ledger = not showing_ledger
	pending_investment = ""

func _select_investment(kind: String) -> void:
	if pending_investment == kind:
		_invest(kind)
		pending_investment = ""
		return
	pending_investment = kind
	notice = ""

func _investment_preview() -> String:
	if pending_investment.is_empty():
		return ""
	var kind := pending_investment
	if kind == "recovery":
		var programme: Dictionary = B.RECOVERY[economy.recovery_level + 1]
		return "Up to %d vehicles every %.0f hours, while away or trading." % [programme.tow, programme.hours]
	var projected := Economy.new()
	projected.restore(economy.snapshot())
	projected.cash = maxf(projected.cash, projected.investment_cost(kind))
	_apply_layout(projected, layout)
	projected.invest(kind)
	var spinning := kind == "sign"
	var extra := maxf(0.0, projected.earnings(spinning) - economy.earnings(spinning))
	if is_zero_approx(extra):
		return "No extra sales at the current layout and demand."
	if kind == "campaign":
		return "%s projected extra sales over 12 active minutes." % _money(extra * float(B.CAMPAIGN.duration) / 60.0)
	var payback := float(economy.investment_cost(kind)) / extra
	return "+%s/min · %s payback%s" % [_money(extra), _duration(payback * 60.0), " while spinning" if spinning else ""]

func _invest(kind: String) -> void:
	_advance()
	var cost := economy.investment_cost(kind)
	if economy.invest(kind):
		notice = "Investment complete"
		_save_station()
	elif cost >= 0:
		notice = "%s more needed" % _money(cost - economy.cash)

func _investment_label(kind: String) -> String:
	var cost := economy.investment_cost(kind)
	if cost < 0:
		match kind:
			"campaign": return "Campaign active · %s left" % _duration(ceilf(economy.campaign_remaining / 60.0) * 60.0)
			"sign": return "Illuminated sign installed"
			"billboard": return "Motorway billboard installed"
			"recovery": return "Recovery depot operating"
	if pending_investment == kind:
		return "Confirm · %s" % _money(cost, false)
	var label := ""
	match kind:
		"sign": label = "Upgrade sign"
		"billboard": label = "Motorway billboard"
		"campaign": label = "Run local campaign"
		"recovery": label = str(B.RECOVERY[economy.recovery_level + 1].label)
	return "%s · %s" % [label, _money(cost, false)]

func _button(key: String, title: String, rect: Rect2, handler: Callable, parent: Node = self) -> void:
	var button := Button.new()
	button.text = title
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_ALL
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.add_theme_font_override("font", BODY_FONT)
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_constant_override("icon_max_width", 27)
	button.add_theme_constant_override("h_separation", 7)
	var faces := {"normal": PAPER, "hover": PAPER_LIGHT, "pressed": PAPER_DARK, "disabled": Color("#c2ae90")}
	for state in faces:
		var style := StyleBoxFlat.new()
		style.bg_color = faces[state]
		style.border_color = BROWN
		style.set_border_width_all(2)
		style.border_width_bottom = 4 if state != "pressed" else 2
		style.content_margin_left = 9
		style.content_margin_right = 9
		style.set_corner_radius_all(4)
		style.anti_aliasing = false
		button.add_theme_stylebox_override(state, style)
	var focus_style := StyleBoxFlat.new()
	focus_style.draw_center = false
	focus_style.border_color = Color("#8c4b29")
	focus_style.set_border_width_all(3)
	focus_style.set_corner_radius_all(4)
	button.add_theme_stylebox_override("focus", focus_style)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, BROWN)
	button.add_theme_color_override("font_disabled_color", Color("#594e42"))
	button.pressed.connect(handler)
	parent.add_child(button)
	controls[key] = button

func _make_ui() -> void:
	_button("desk_manage", "Manage", Rect2(617, 18, 112, 44), _set_page.bind(true, false))
	_button("build", "Build", Rect2(503, 18, 105, 44), _set_page.bind(false, true))
	_button("settings", "Settings", Rect2(941, 22, 115, 44), _settings)
	_button("field", "", Rect2(294, 604, 159, 40), _request_purchase.bind("field"))
	_button("road", "Road £2", Rect2(304, 523, 109, 49), _select_build.bind("road"))
	_button("remove", "Remove road", Rect2(423, 523, 138, 49), _select_build.bind("remove"))
	_button("rotate", "Rotate", Rect2(717, 523, 127, 49), _rotate)
	_button("move", "Relocate", Rect2(571, 523, 136, 49), _select_build.bind("move"))
	_button("cancel", "Cancel", Rect2(854, 523, 118, 49), _cancel_placement)
	_button("exit", "", Rect2(56, 619, 142, 36), _road.bind("exit"))
	_button("entrance", "", Rect2(206, 619, 152, 36), _road.bind("entrance"))
	_button("tow", "", Rect2(366, 619, 177, 36), _tow)
	_button("roadside_tow", "", Rect2(805, 617, 235, 37), _tow)
	_button("dismiss", "Dismiss", Rect2(683, 617, 112, 37), _dismiss_receipt)
	controls.build.icon = UI_ICONS.hammer
	controls.settings.icon = UI_ICONS.settings
	controls.road.icon = UI_ICONS.road

	var panel := StyleBoxFlat.new()
	panel.bg_color = PAPER
	panel.border_color = BROWN
	panel.set_border_width_all(5)
	panel.set_corner_radius_all(6)
	panel.shadow_size = 9
	panel.shadow_offset = Vector2(0, 4)
	overlay.position = Vector2(300, 158)
	overlay.size = Vector2(500, 347)
	overlay.add_theme_stylebox_override("panel", panel)
	overlay.z_index = 5
	add_child(overlay)
	_modal_label("Roadside settings", Vector2(31, 26), true)
	_modal_label("Sign control", Vector2(31, 83))
	_modal_label("Motion", Vector2(31, 143))
	_modal_label("Keyboard shortcut", Vector2(31, 203))
	_button("toggle", "", Rect2(270, 76, 199, 42), func():
		_cancel_hold()
		hold.toggle = not hold.toggle
		_save_station(), overlay)
	_button("motion", "", Rect2(270, 136, 199, 42), func():
		reduced_motion = not reduced_motion
		_save_station(), overlay)
	_button("binding", "", Rect2(270, 196, 199, 42), func():
		rebinding = true, overlay)
	_button("ambient", "", Rect2(30, 241, 210, 50), _cycle_audio.bind("ambience"), overlay)
	_button("effects", "", Rect2(255, 241, 214, 50), _cycle_audio.bind("effects"), overlay)
	_button("fullscreen", "Full screen", Rect2(30, 307, 205, 44), _toggle_fullscreen, overlay)
	_button("close", "Done", Rect2(345, 307, 124, 44), _settings, overlay)
	version_label = _modal_label("v%s" % ProjectSettings.get_setting("application/config/version"), Vector2(31, 358))
	version_label.add_theme_font_size_override("font_size", 14)
	_button("phone_home", "Station", Rect2(379, 18, 115, 44), _set_page.bind(false, false))
	_button("phone_manage", "Manage", Rect2(332, Phone.NAV_Y, 144, 62), _set_page.bind(true, false))
	controls.phone_home.icon = UI_ICONS.route
	controls.phone_manage.icon = UI_ICONS.coin
	controls.desk_manage.icon = UI_ICONS.coin
	var active_tab := StyleBoxFlat.new()
	active_tab.bg_color = Color("#3d5a49")
	active_tab.border_color = AMBER
	active_tab.set_border_width_all(2)
	active_tab.set_corner_radius_all(5)
	for key in ["phone_home", "build", "desk_manage", "phone_manage"]:
		controls[key].add_theme_stylebox_override("disabled", active_tab)
		controls[key].add_theme_color_override("font_disabled_color", CREAM)
	_button("phone_ledger", "Trading", Rect2(225, 68, 116, 58), _toggle_ledger)
	_button("phone_prev", "‹ Plot", Rect2(789, 474, 111, 38), _switch_plot.bind(-1))
	_button("phone_plot", "", Rect2(906, 474, 137, 38), _switch_plot)
	_button("catalogue", "Open build shop", Rect2(58, 521, 230, 125), _open_shop)
	controls.catalogue.icon = UI_ICONS.hammer
	controls.catalogue.add_theme_color_override("font_color", FOREST)
	var shop_primary := StyleBoxFlat.new()
	shop_primary.bg_color = AMBER
	shop_primary.border_color = BROWN
	shop_primary.set_border_width_all(2)
	shop_primary.set_corner_radius_all(8)
	controls.catalogue.add_theme_stylebox_override("normal", shop_primary)
	_button("portfolio", "Portfolio", Rect2(606, 536, 191, 48), _open_catalogue.bind("portfolio"))
	_button("vehicles", "Vehicle collection", Rect2(805, 536, 205, 48), _open_catalogue.bind("vehicles"))
	_button("phone_zoom", "", Rect2(233, 89, 106, 61), _zoom_plot)
	_button("phone_confirm", "Confirm", Rect2(862, 603, 168, 45), _confirm_tile)
	_button("goal_shop", "See upgrades", Rect2(803, 614, 232, 39), _shop_from_station)
	_button("all_trading", "All businesses", Rect2(73, 493, 171, 40), _open_catalogue.bind("ledger"))
	_button("focus_map", "Focus station", Rect2(905, 87, 151, 39), _focus_station)
	_button("carpark", "Parking", Rect2(733, 87, 162, 39), _open_catalogue.bind("parking"))
	_button("setup", "Setup", Rect2(624, 87, 98, 39), _open_catalogue.bind("setup"))
	_button("follow_car", "Follow visitor", Rect2(43, 416, 159, 39), _toggle_follow)
	_button("bottleneck", "", Rect2(341, 543, 300, 32), _show_bottleneck)
	_button("receipt_detail", "Details", Rect2(567, 615, 104, 39), _open_catalogue.bind("receipt"))
	_button("view_sighting", "View sighting", Rect2(873, 414, 160, 39), _view_sighting)
	_button("skip_guide", "Hide tips", Rect2(660, 610, 115, 36), _hide_guide)
	_button("undo", "Undo", Rect2(978, 523, 65, 49), _undo_build)
	var investment_rect := Rect2(608, 213, 405, 45)
	for kind: String in INVESTMENTS:
		_button("invest_" + kind, "", investment_rect, _select_investment.bind(kind))
		investment_rect.position.y += 55
	_make_catalogue()
	add_child(shop)
	shop.dismissed.connect(_close_shop)
	shop.chosen.connect(_choose_shop_item)
	shop.goal_pinned.connect(_pin_build)
	for key: String in controls:
		var button: Button = controls[key]
		desktop_controls[key] = Rect2(button.position, button.size)

func _modal_label(title: String, position: Vector2, heading := false) -> Label:
	var label := Label.new()
	label.text = title
	label.position = position
	label.add_theme_color_override("font_color", BROWN)
	label.add_theme_font_size_override("font_size", 29 if heading else 16)
	label.add_theme_font_override("font", HEADING_FONT if heading else BODY_FONT)
	overlay.add_child(label)
	return label

func _refresh_ui() -> void:
	var available := not settings_open and not shop.visible and catalogue_mode.is_empty()
	for key in ["settings", "build", "phone_home"]:
		controls[key].visible = not shop.visible
	controls.build.text = "Build"
	controls.build.disabled = not available or building
	controls.phone_home.disabled = not available or (not building and not managing)
	controls.phone_manage.disabled = not available or managing
	controls.desk_manage.disabled = not available or managing
	controls.desk_manage.visible = not portrait and not shop.visible
	controls.phone_manage.visible = portrait and not shop.visible
	controls.fullscreen.text = "Exit full screen" if get_window().mode == Window.MODE_FULLSCREEN else "Full screen"
	overlay.visible = settings_open
	for key in ["toggle", "motion", "binding", "fullscreen", "close", "ambient", "effects"]:
		controls[key].visible = settings_open
	controls.ambient.text = "Road ambience  %d%%" % roundi(audio.ambience * 100.0)
	controls.effects.text = "Effects  %d%%" % roundi(audio.effects * 100.0)
	var station_visible := available and not building and not managing
	controls.focus_map.visible = station_visible
	controls.carpark.visible = station_visible
	controls.carpark.text = "Parking %d/%d" % [_free_parking(), economy.bays]
	controls.setup.visible = station_visible
	if catalogue_mode == "parking":
		var parking_stamp := [layout_stamp, blocked_bays.hash(), _reserved_parking().hash()]
		if parking_status_stamp != parking_stamp:
			parking_status_stamp = parking_stamp
			_catalogue_update()
	controls.follow_car.visible = station_visible and focus_car >= 0
	controls.follow_car.text = "Stop following" if follow_enabled else "Follow visitor"
	var cause := _bottleneck() if station_visible else ""
	controls.bottleneck.visible = not cause.is_empty()
	controls.bottleneck.text = _bottleneck_label(cause)
	controls.receipt_detail.visible = station_visible and not receipt.is_empty()
	controls.view_sighting.visible = station_visible and clock < discovery_until
	controls.skip_guide.visible = station_visible and receipt.is_empty() and not guide_hidden and guide_step < 3
	controls.undo.visible = available and building and not last_edit.is_empty()
	for key in ["catalogue", "phone_plot", "phone_prev", "field", "road", "remove", "rotate", "cancel", "move"]:
		controls[key].visible = building and available
	controls.catalogue.tooltip_text = "Open the build shop (B)"
	controls.phone_plot.text = "Plot %d ›" % (phone_plot + 1)
	controls.field.text = "Buy land  %s" % _money(layout.land_cost(), false)
	controls.rotate.disabled = not Layout.FOOTPRINTS.has(_placement_kind()) and not D.CATALOGUE.has(_placement_kind())
	controls.cancel.disabled = placement.is_empty() and phone_purchase.is_empty()
	controls.phone_zoom.visible = portrait and building and available
	controls.phone_zoom.text = "Zoom out" if phone_zoom else "Zoom in"
	controls.phone_confirm.visible = building and available
	controls.phone_confirm.disabled = not _can_confirm()
	controls.phone_confirm.text = "Buy land" if not phone_purchase.is_empty() else ("Place" if placement not in ["", "remove", "move"] else "Confirm")
	var goal := _station_goal() if available and not building and not managing else {}
	controls.goal_shop.visible = not goal.is_empty() and receipt.is_empty() and economy.abandoned == 0
	controls.goal_shop.text = "Compare investments" if pinned_build.is_empty() and not guide_hidden and guide_step < 3 else str(goal.get("action", "Browse builds"))
	controls.all_trading.visible = managing and available and (not portrait or showing_ledger)
	controls.phone_ledger.visible = portrait and managing and available
	controls.phone_ledger.text = "Operations" if showing_ledger else "Trading"
	controls.settings.position = Vector2(346, 89) if portrait and building else Vector2(346, 68) if portrait else Vector2(941, 18)

	controls.portfolio.visible = managing and available
	controls.vehicles.visible = managing and available
	for kind: String in INVESTMENTS:
		var button: Button = controls["invest_" + kind]
		button.visible = managing and not showing_ledger and available
		button.text = _investment_label(kind)
		button.disabled = economy.investment_cost(kind) < 0
	for key in ["exit", "entrance", "tow"]:
		controls[key].visible = managing and not showing_ledger and available
	controls.tow.disabled = economy.abandoned == 0
	controls.exit.text = "Block exit" if economy.exit_open else "Open exit"
	controls.entrance.text = "Block entrance" if economy.entrance_open else "Open entrance"
	controls.tow.text = "Tow all (%d) · Free" % economy.abandoned
	controls.roadside_tow.text = controls.tow.text
	controls.roadside_tow.visible = available and not building and not managing and economy.abandoned > 0
	controls.dismiss.visible = available and not building and not managing and not receipt.is_empty()
	controls.toggle.text = "Press to toggle" if hold.toggle else "Hold to spin"
	controls.motion.text = "Reduced motion" if reduced_motion else "Full animation"
	controls.binding.text = "Press a new key" if rebinding else "Spin key: " + OS.get_keycode_string(input_binding)

	if not catalogue_mode.is_empty():
		for key in controls:
			if not str(key).begins_with("cat_"):
				controls[key].hide()
	catalogue_panel.visible = not catalogue_mode.is_empty()
	if shop.visible:
		shop.refresh_wallet(economy.cash)

func _resize_ui() -> void:
	var available := get_viewport_rect().size
	var logical := Phone.portrait_size(get_window().size)
	var is_portrait := logical == Phone.SIZE
	if portrait != is_portrait:
		_cancel_hold()
		_cancel_placement()
		if not is_portrait:
			managing = false
	portrait = is_portrait
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if portrait else CanvasItem.TEXTURE_FILTER_NEAREST
	var fit := minf(available.x / logical.x, available.y / logical.y)
	scale = Vector2.ONE * fit
	position = (available - Vector2(logical) * fit) / 2.0
	_refresh_ui()
	for key: String in controls:
		var button: Button = controls[key]
		var rect: Rect2 = Phone.CONTROLS.get(key, desktop_controls[key]) if portrait else desktop_controls[key]
		button.position = rect.position
		button.add_theme_font_size_override("font_size", 17 if portrait else 15)
		button.size = rect.size
	if portrait and building:
		controls.settings.position = Vector2(346, 89)
	overlay.position = Vector2(16, 270) if portrait else Vector2(300, 135)
	overlay.size = Vector2(468, 500) if portrait else Vector2(500, 389)
	version_label.position.y = 463 if portrait else 358
	_resize_catalogue()
	shop.arrange(portrait)
	queue_redraw()

func _switch_plot(direction: int = 1) -> void:
	phone_plot = posmod(phone_plot + direction, layout.plot_count + 1)
	phone_zoom = false
	selected_tile = Vector2i(-1, -1)

func _zoom_plot() -> void:
	phone_zoom = not phone_zoom
	var local_tile := selected_tile - Vector2i(phone_plot * 16, 0)
	zoom_origin = Vector2i(4, 4) if selected_tile.x < 0 else (local_tile - Vector2i(4, 4)).clamp(Vector2i.ZERO, Vector2i(8, 8))

func _phone_grid_zone() -> Rect2i:
	var limit := 8 if phone_zoom else 16
	var start := Vector2i(phone_plot * 16, 0)
	return Rect2i(start + (zoom_origin if phone_zoom else Vector2i.ZERO), Vector2i(limit, limit))

func _phone_map_input(point: Vector2) -> void:
	if not Phone.GRID.has_point(point):
		return
	var zone := _phone_grid_zone()
	_pick_map_tile(zone.position + Vector2i((point - Phone.GRID.position) / (Phone.GRID.size.x / zone.size.x)))
	get_viewport().set_input_as_handled()

func _pick_map_tile(tile: Vector2i) -> void:
	if not phone_purchase.is_empty():
		return
	if placement.is_empty():
		_edit(tile)
	else:
		selected_tile = tile

func _placement_kind() -> String:
	return str(layout.lots[move_index].type) if placement == "move" and move_index >= 0 else placement

func _request_purchase(kind: String) -> void:
	_cancel_placement()
	phone_purchase = kind

func _commit_purchase(kind: String) -> void:
	if kind == "fuel":
		_upgrade()
	else:
		_buy_field()

func _can_confirm() -> bool:
	if not phone_purchase.is_empty():
		return economy.cash >= _cost(phone_purchase)
	if selected_tile.x < 0 or placement.is_empty():
		return false
	if placement == "remove":
		return layout.roads.has(selected_tile)
	if placement == "move":
		return true
	return layout.can_place(placement, selected_tile, facing) and economy.cash >= _cost(placement)

func _confirm_tile() -> void:
	if not building or not _can_confirm():
		return
	if not phone_purchase.is_empty():
		var kind := phone_purchase
		phone_purchase = ""
		_commit_purchase(kind)
		return
	_edit(selected_tile)
	selected_tile = Vector2i(-1, -1)

func _money(cents: float, decimals := true) -> String:
	return ("£%.2f" if decimals else "£%.0f") % (roundf(cents + 0.000001) / 100.0)

func _text(value: String, x: float, y: float, size: int, color := CREAM) -> void:
	draw_string(BODY_FONT, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _heading(value: String, x: float, y: float, size: int, color: Color) -> void:
	draw_string(HEADING_FONT, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _hud_panel(rect: Rect2, face: Color, trim: Color) -> void:
	draw_rect(Rect2(rect.position + Vector2(0, 4), rect.size), Color("#1b2a23"))
	draw_rect(rect.grow(-1), BROWN)
	draw_rect(rect.grow(-3), trim)
	draw_rect(rect.grow(-5), face)
	draw_line(rect.position + Vector2(7, 6), Vector2(rect.end.x - 7, rect.position.y + 6), trim.lightened(0.22), 2)

func _hud_text(value: String, x: float, y: float, size: int, width: float, color: Color) -> void:
	draw_string(BODY_FONT, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, width, size, color, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL)

func _strip(points: PackedVector2Array, width: float, shade: Color) -> void:
	draw_polyline(points, shade, width, true)
	for point in points:
		draw_circle(point, width / 2.0, shade, true, -1, true)

func _draw() -> void:
	var safe_scale := maxf(scale.x, 0.001)
	var view := Rect2(-position / safe_scale, get_viewport_rect().size / safe_scale)
	draw_texture_rect(GRASS, view, true)
	if portrait:
		_draw_phone()
		return
	if not building and not managing:
		world_transform = _station_world()
	_draw_world()
	world_transform = Transform2D.IDENTITY
	if not building and not managing:
		_draw_twilight(Rect2(0, 0, 1100, 680))
	draw_rect(Rect2(0, 0, 1100, 75), FOREST)
	draw_rect(Rect2(0, 70, 1100, 4), Color("#b59160"))
	draw_texture_rect(UI_ICONS.route, Rect2(44, 18, 52, 52), false)
	_heading("Motorway Tycoon", 99, 49, 29, CREAM)
	_hud_panel(Rect2(741, 13, 181, 52), _wallet_paper(Color("#ead09d")), PAPER_DARK)
	draw_texture(UI_ICONS.coin, Vector2(753, 26))
	_hud_text(_money(economy.cash), 785, 49, 22, 124, BROWN)
	if building:
		_draw_construction_hud()
	elif managing:
		_draw_management_desk()
	else:
		_draw_roadside_hud()
	if settings_open or not catalogue_mode.is_empty():
		draw_rect(Rect2(0, 0, 1100, 680), Color(0.07, 0.10, 0.08, 0.68))


func _draw_world() -> void:
	draw_set_transform_matrix(world_transform)
	draw_texture_rect(LANDSCAPE, Rect2(44, 88, 1012, 360), false)
	draw_texture_rect_region(LANDSCAPE, Rect2(0, 88, 44, 360), Rect2(0, 0, 22, 180))
	draw_texture_rect_region(LANDSCAPE, Rect2(1056, 88, 44, 360), Rect2(484, 0, 22, 180))
	var apron := Rect2(438, 222, 403, 197)
	draw_set_transform_matrix(world_transform.scaled_local(Vector2(2, 2)))
	draw_texture_rect(GRASS, Rect2(apron.position / 2, apron.size / 2), true, Color(0.992, 0.993, 0.975))
	draw_set_transform_matrix(world_transform)
	if phone_plot > 1:
		draw_rect(Rect2(402, 214, 455, 233), layout.terrain_colour(phone_plot))
	var slip := PackedVector2Array([Vector2(400, 184), Vector2(436, 245), Vector2(631, 245), Vector2(733, 184)])
	_strip(slip, 30, Forecourt.KERB)
	_strip(slip, 24, Forecourt.ASPHALT)
	_strip(PackedVector2Array([Vector2(410, 203), Vector2(417, 214), Vector2(425, 227)]), 2, Forecourt.PAINT)
	_draw_station_lots()
	if not building and phone_plot < 2:
		Forecourt.planter(self, Vector2(411, 284))
		Forecourt.planter(self, Vector2(576, 351))
		Forecourt.parking_sign(self, Vector2(487, 323))
	if economy.billboard:
		draw_rect(Rect2(299, 214, 5, 25), BROWN)
		draw_rect(Rect2(381, 214, 5, 25), BROWN)
		draw_rect(Rect2(282, 212, 121, 27), FOREST)
		draw_rect(Rect2(284, 214, 117, 23), CREAM, false)
		_text("MOTORWAY SERVICES", 290, 230, 10)
	if not economy.entrance_open:
		_barrier(Vector2(455, 214))
	if not economy.exit_open:
		_barrier(Vector2(818, 212))
	if building and not portrait:
		_draw_grid()
	for car in cars:
		if phone_plot > 1:
			continue
		_draw_car(car)
		if not reduced_motion and not building and car.visit:
			_draw_visitor(car)
	if economy.admissions(hold.active) > 0:
		_car_body(Vector2(lerpf(57, 346, float(economy.arrival_progress.get("motorist", 0.0))), 183), 0, next_car_color, -1)
	if not building and not managing:
		_draw_sale_popups()
	_draw_character()
	if economy.volunteer_staff:
		draw_texture(_sprite("crew"), Vector2(350, 221))
	if economy.recovery_level > 0:
		draw_texture(_sprite("recovery_%d" % economy.recovery_level), Vector2(665, 391))
	_draw_recovery_anim()
	_draw_station_spotlight()
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_twilight(rect: Rect2) -> void:
	var progress := fmod(clock, 240.0) / 240.0
	var twilight := clampf((progress - 0.55) * 7.0, 0.0, 1.0) * clampf((1.0 - progress) * 9.0, 0.0, 1.0)
	if twilight > 0.0:
		draw_rect(rect, Color(0.19, 0.22, 0.42, twilight * 0.35))

func _world_sprite_transform(origin: Vector2, angle := 0.0) -> void:
	draw_set_transform_matrix(world_transform * Transform2D(angle, origin))

func _draw_management_desk() -> void:
	_hud_panel(Rect2(43, 96, 1014, 514), PAPER, PAPER_DARK)
	_heading("Station management", 69, 149, 29, BROWN)
	_heading("Trading & capacity", 71, 201, 21, BROWN)
	_text("%.1f cars/min · %d usable bays" % [economy.admissions(false), economy.connected_bays()], 71, 236, 19, GREEN_TEXT)
	var forecast := economy.forecast(false)
	var y := 278
	for kind: String in forecast.sales:
		var sale: Dictionary = forecast.sales[kind]
		var label := "Petrol" if kind == "fuel" else str(_business_info(kind).get("label", kind.capitalize()))
		_hud_text("%s · %s/min · %.1f / %.1f sales/min" % [label, _money(sale.earnings), sale.sold, sale.capacity], 71, y, 17, 505, BROWN)
		y += 32
		if y > 467:
			break
	_heading("Advertising & recovery", 609, 201, 21, BROWN)
	_hud_text(_recovery_status(), 613, 449, 16, 398, MUTED_INK)
	_hud_text("Billboards add passive demand. Campaigns run for 12 active minutes.", 613, 480, 14, 398, MUTED_INK)
	_hud_text(_investment_preview() if not pending_investment.is_empty() else notice, 613, 520, 15, 398, GREEN_TEXT)
	_hud_text(_congestion_summary(), 71, 557, 15, 520, MUTED_INK)

func _recovery_status() -> String:
	var programme: Dictionary = B.RECOVERY[economy.recovery_level]
	return "Manual towing available" if economy.recovery_level == 0 else ("%s · up to %d every %.0f hours" % [programme.label, programme.tow, programme.hours])

func _draw_construction_hud() -> void:
	_hud_panel(Rect2(43, 465, 1014, 200), PAPER, PAPER_DARK)
	_heading("Build the station", 58, 499, 24, BROWN)
	_text("%.1f cars/min  ·  %d usable bays" % [economy.admissions(false), economy.connected_bays()], 320, 499, 16, GREEN_TEXT)
	draw_line(Vector2(301, 588), Vector2(1027, 588), PAPER_DARK, 2)
	var status := notice if not notice.is_empty() else "Pick a building, then select a site on the map."
	if not phone_purchase.is_empty():
		status = "Next plot · %s" % _money(layout.land_cost(), false)
	elif selected_tile.x >= 0:
		status = "Site selected · press Place" if _can_confirm() else "Needs owned, empty ground and enough cash"
	_hud_text(status, 469, 628, 15, 371, BROWN)

func _draw_roadside_hud() -> void:
	_hud_panel(Rect2(43, 469, 618, 117), PAPER, PAPER_DARK)
	_heading("Cars attracted", 62, 501, 22, BROWN)
	_text("%.1f cars/min" % economy.admissions(hold.active), 62, 550, 30, GREEN_TEXT)
	_hud_text(_payout_status(), 62, 573, 14, 253, GREEN_TEXT)
	var extra := economy.admissions(true) - economy.admissions(false)
	var condition := economy.constraint()
	draw_line(Vector2(325, 488), Vector2(325, 568), PAPER_DARK, 2)
	_text("Sign bonus", 346, 505, 15, MUTED_INK)
	_hud_text(_last_minute_traffic(), 478, 505, 14, 160, MUTED_INK)
	_text("+%.1f cars/min" % extra, 346, 536, 24, GREEN_TEXT)
	if not controls.bottleneck.visible:
		_hud_text(condition if not condition.is_empty() else "%d usable bays" % economy.connected_bays(), 346, 562, 15, 302, MUTED_INK)
	_hud_panel(Rect2(671, 469, 386, 117), FOREST, Color("#9d855e"))
	_hud_panel(SPIN_AREA, Color("#f8dc95") if hold.active else Color("#e6b773"), Color("#e0e6a8") if focused else Color("#aa744b"))
	draw_texture_rect(UI_ICONS.spin, Rect2(698, 508, 35, 35), false)
	var title := _spin_label(false)
	var hint := _spin_hint()
	_heading(title, 744, 534 if hint.is_empty() else 525, 23, BROWN)
	_hud_text(hint, 745, 548, 13, 227, BROWN)
	_draw_discovery(Rect2(565, 414, 296, 39))
	_draw_visit_panel(Rect2(43, 416, 503, 39), false)
	var key := OS.get_keycode_string(input_binding)
	var key_width := clampf(BODY_FONT.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 20, 58, 104)
	var key_rect := Rect2(1042 - key_width, 510, key_width, 32)
	draw_rect(key_rect, BROWN)
	draw_rect(key_rect.grow(-2), PAPER_LIGHT)
	_hud_text(key, key_rect.position.x + 9, 531, 14, key_width - 16, BROWN)
	if not receipt.is_empty() or economy.abandoned > 0:
		_hud_panel(Rect2(43, 598, 1014, 67), PAPER, PAPER_DARK)
		var lines := receipt.split(" · ")
		_heading(lines[0] if not receipt.is_empty() else "Parking needs attention", 60, 627, 19, BROWN)
		var absence := _absence_summary()
		_hud_text(absence if not absence.is_empty() else (" · ".join(lines.slice(1)) if lines.size() > 1 else "%d abandoned vehicles" % economy.abandoned), 61, 649, 14, 494, MUTED_INK)
	else:
		_draw_station_goal(Rect2(43, 598, 1014, 67), false)


func _barrier(point: Vector2) -> void:
	draw_line(point + Vector2(-14, 9), point + Vector2(14, -9), CREAM, 8)
	draw_line(point + Vector2(-6, 4), point + Vector2(5, -3), Color("#c85f4e"), 8)

func _draw_character() -> void:
	var tier := B.SIGN_ORDER.find(economy.sign_message)
	Spinner.render(self, world_transform, routine_time, lift, economy.outfit, tier, B.SIGNS[economy.sign_message].label, reduced_motion, focused, sign_gesture)

func _car_position(t: float, visit: bool, bay: Vector2) -> Vector2:
	if not visit:
		return Vector2(1044 - t * 116.0, 147)
	if t < 0.72:
		return Vector2(344, 183).lerp(Vector2(401, 183), ease(t / 0.72, 0.55))
	if t < 1.85:
		return Vector2(401, 183).lerp(Vector2(436, 245), smoothstep(0.72, 1.85, t))
	if t < B.VISIT_PARKED_AT:
		return Vector2(436, 245).lerp(bay, (t - 1.85) / (B.VISIT_PARKED_AT - 1.85))
	if t < B.VISIT_LEAVES_AT:
		return bay
	if t < 8.0:
		return bay.lerp(Vector2(631, 245), (t - B.VISIT_LEAVES_AT) / (8.0 - B.VISIT_LEAVES_AT))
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
	var on_site := visit and t >= 1.85 and t < 8.0
	var parked := visit and t >= B.VISIT_PARKED_AT and t < B.VISIT_LEAVES_AT
	var angle := PI / 2.0 + float(car.get("facing", 0)) * PI / 2.0 if parked else heading.angle()
	_car_body(position, angle, car.color, t if visit else -1.0, str(car.get("vehicle", "")), 0.47 if on_site else 1.0)
	if focus_car >= 0 and car.get("id", -1) == focus_car:
		draw_arc(position, 22.0, 0.0, TAU, 26, Color("#fae5a7"), 2.0, true)

func _car_body(position: Vector2, angle: float, tint: Color, turn_time: float, vehicle := "", sprite_scale := 1.0) -> void:
	draw_set_transform_matrix(world_transform * Transform2D(angle, Vector2.ONE * sprite_scale, 0.0, position))
	if vehicle.is_empty():
		draw_rect(Rect2(-17, -6, 35, 17), Color("#29332d"))
		draw_rect(Rect2(-13, -9, 6, 18), INK)
		draw_rect(Rect2(8, -9, 6, 18), INK)
		draw_rect(Rect2(-17, -8, 34, 16), tint)
		draw_rect(Rect2(-15, -7, 29, 2), tint.lightened(0.23))
		draw_rect(Rect2(-7, -6, 14, 12), Color("#465650"))
		draw_rect(Rect2(4, -5, 3, 10), Color("#a5c0b0"))
		draw_rect(Rect2(14, -6, 3, 3), Forecourt.PAINT)
		draw_rect(Rect2(14, 3, 3, 3), Forecourt.PAINT)
	else:
		var body := _sprite("vehicle_" + vehicle)
		draw_texture(body, -body.get_size() / 2.0)
	if turn_time >= 0 and turn_time < 1.85:
		if turn_time >= 0.32 and turn_time <= 1.2:
			draw_rect(Rect2(-18, -7, 4, 5), Color("#ff715d"))
			draw_rect(Rect2(-18, 3, 4, 5), Color("#ff715d"))
		if fmod(turn_time, 0.38) < 0.24:
			draw_rect(Rect2(13, 4, 6, 5), AMBER)
	_world_sprite_transform(Vector2.ZERO)

func _tile_rect(area: Rect2i) -> Rect2:
	return Rect2(GRID + Vector2(area.position - Vector2i(_desktop_plot_origin(), 0)) * TILE, Vector2(area.size) * TILE)

func _draw_grid() -> void:
	draw_rect(SITE, Color("#434b3e"))
	var reached := layout.connections()
	for x in range(_desktop_plot_origin(), _desktop_plot_origin() + 32):
		for y in range(16):
			var point := Vector2i(x, y)
			var rect := _tile_rect(Rect2i(point, Vector2i.ONE))
			if roads_tile(point):
				draw_rect(rect, Color("#aca18b") if reached.has(point) else Color("#7b7167"))
			elif layout.zone().has_point(point):
				draw_rect(rect, layout.terrain_colour(floori(x / 16.0)))
			draw_rect(rect, Color("#444b3e"), false, 1.0)
	if layout.plot_count == 1 and phone_plot <= 1:
		var field := _tile_rect(Rect2i(16, 0, 16, 16))
		draw_rect(field.grow(-2), Color("#49533f"))
		for y in range(int(field.position.y) + 10, int(field.end.y) - 6, 12):
			draw_line(Vector2(field.position.x + 8, y), Vector2(field.end.x - 8, y), Color("#535e48"))
		_hud_panel(Rect2(field.position + Vector2(16, 71), Vector2(176, 61)), PAPER, PAPER_DARK)
		_heading("Neighbouring field", field.position.x + 29, field.position.y + 98, 16, BROWN)
		_text(_money(Layout.FIELD_COST, false), field.position.x + 29, field.position.y + 118, 15, MUTED_INK)
	for lot in _visible_lots(floori(_desktop_plot_origin() / 16.0), 2):
		var rect := _tile_rect(layout.footprint(lot.type, lot.tile, lot.rotation))
		draw_rect(rect.grow(-1.0), Color("#d3a56f") if layout.connected(lot, reached) else Color("#a96d58"))
		var icon := _map_sprite(lot)
		var icon_size := rect.size - Vector2(3, 3)
		draw_texture_rect(icon, Rect2(rect.position + Vector2(1, 1), icon_size), false)
	var mouse := get_local_mouse_position()
	if placement.is_empty() or (selected_tile.x < 0 and not SITE.has_point(mouse)):
		return
	var tile := selected_tile if selected_tile.x >= 0 else Vector2i((mouse - GRID) / TILE) + Vector2i(_desktop_plot_origin(), 0)
	var kind: String = layout.lots[move_index].type if placement == "move" and move_index >= 0 else placement
	var area := layout.footprint(kind, tile, facing)
	var rect := _tile_rect(area)
	var free_edit := placement in ["move", "remove"]
	var legal := layout.zone().has_point(tile) if free_edit else layout.can_place(kind, tile, facing) and economy.cash >= _cost(kind)
	draw_rect(rect, MINT if legal else Color("#df8d72"), false, 2.0)
	if Layout.FOOTPRINTS.has(kind) or D.CATALOGUE.has(kind):
		var sprite := _sprite(kind)
		draw_texture_rect(sprite, Rect2(rect.position + Vector2(2, 2), rect.size - Vector2(4, 4)), false, Color(1, 1, 1, 0.65))
		var direction: Vector2i = Layout.DIRECTIONS[facing]
		draw_circle(rect.get_center() + Vector2(direction) * rect.size / 2.0, 4.0, AMBER)
	if legal and placement != "move":
		if kind not in ["road", "remove", "garden_decor"]:
			_draw_frontage(tile, kind, Transform2D(0.0, GRID - Vector2(_desktop_plot_origin(), 0) * TILE).scaled_local(Vector2.ONE * TILE), layout.zone())
		_draw_quote(tile, kind)

func _draw_quote(tile: Vector2i, kind: String) -> void:
	var quote := _placement_quote(tile, kind)
	_hud_panel(Rect2(53, 233, 350, 85), PAPER, PAPER_DARK)
	var size := layout.footprint(kind, tile, facing).size
	var summary := "Remove road" if kind == "remove" else "%s · %s · %d×%d" % [_shop_title(kind) if kind != "road" else "Road", _money(_cost(kind), false), size.x, size.y]
	_hud_text(summary, 69, 260, 17, 319, BROWN)
	_hud_text(quote[0], 69, 284, 14, 319, GREEN_TEXT)
	_hud_text(quote[1], 69, 306, 14, 317, MUTED_INK)

func _placement_quote(tile: Vector2i, kind: String) -> Array[String]:
	var stamp := [layout_stamp, tile, kind, facing, economy.abandoned, economy.billboard, economy.campaign_remaining > 0.0, economy.event_active(), economy.volunteer_staff, economy.research, economy.ownership.hash()]
	if stamp == quote_stamp:
		return cached_quote
	var forecast := Economy.new()
	forecast.restore(economy.snapshot())
	var projected := Layout.new()
	projected.restore(layout.snapshot())
	if kind == "remove":
		projected.roads.erase(tile)
		projected.invalidate()
	elif kind == "road":
		projected.roads[tile] = true
		projected.invalidate()
	else:
		projected.lots.append({"type": kind, "tile": tile, "rotation": facing})
	_apply_layout(forecast, projected)
	var hours := maxf(0.0, forecast.connected_bays() - forecast.abandonment_progress) / B.ABANDONMENTS_PER_HOUR
	var title := "%s to %s/min · %.1fh until parking fills" % [_money(economy.earnings(false)), _money(forecast.earnings(false)), hours]
	var explanation := forecast.constraint()
	if kind != "garden_decor" and (Layout.FOOTPRINTS.has(kind) or D.CATALOGUE.has(kind)) and not projected.connected(projected.lots.back(), projected.connections()):
		explanation = "No connected frontage"
	quote_stamp = stamp
	cached_quote = [title, explanation]
	return cached_quote

func roads_tile(point: Vector2i) -> bool:
	return layout.roads.has(point)

func _draw_station_lots() -> void:
	var reached := layout.connections()
	for point: Vector2i in _visible_roads(floori(_desktop_plot_origin() / 16.0), 2):
		var links: Array[bool] = []
		for direction: Vector2i in Layout.DIRECTIONS:
			links.append(layout.roads.has(point + direction))
		Forecourt.road(self, _tile_rect(Rect2i(point, Vector2i.ONE)), links, reached.has(point), point.x + point.y)
	if reached.has(Vector2i(5, 5)) and phone_plot < 2:
		Forecourt.crossing(self, GRID + Vector2(5, 5) * TILE + Vector2(1, 1))
	var ordered := _visible_lots(floori(_desktop_plot_origin() / 16.0), 2)
	# Draw markings first, then layer upper façades behind buildings further down the map.
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a.type in Layout.PARKING_TYPES) != (b.type in Layout.PARKING_TYPES):
			return a.type in Layout.PARKING_TYPES
		return layout.footprint(a.type, a.tile, a.rotation).end.y < layout.footprint(b.type, b.tile, b.rotation).end.y)
	for lot in ordered:
		var area := _tile_rect(layout.footprint(lot.type, lot.tile, lot.rotation))
		var connected := layout.connected(lot, reached)
		var tint := Color.WHITE if connected else Color("#888275")
		var sprite := _map_sprite(lot)
		if D.opening_share(lot) <= 0.0:
			draw_texture_rect(sprite, area.grow(2), false)
			continue
		if BAY_COLOURS.has(lot.type):
			var blocked: Array[bool] = []
			var count := _lot_parking(lot)
			for index in range(count):
				blocked.append(_bay_id(lot.tile, index) in blocked_bays)
			Forecourt.parking(self, area, count, int(lot.rotation), connected, BAY_COLOURS[lot.type], blocked)
			continue
		if _lot_parking(lot) > 0:
			var count := _lot_parking(lot)
			var columns := ceili(sqrt(float(count)))
			var rows := ceili(float(count) / columns)
			var cell := area.size / Vector2(columns, rows)
			for index in range(count):
				if _bay_id(lot.tile, index) in blocked_bays:
					var marker := area.position + Vector2(index % columns, floori(float(index) / columns)) * cell
					draw_rect(Rect2(marker + Vector2.ONE, Vector2(maxf(1, cell.x - 2), maxf(1, cell.y - 2))), Color("#ce8a60"))
		var size := sprite.get_size()
		var position := (area.get_center() - size / 2.0).floor()
		position.y = area.end.y - size.y
		if lot.type == "fuel":
			position.y -= 8
			var pump: Texture2D = UPGRADED_PUMP if economy.levels.fuel > 1 else PUMP
			var count: int = 1 + economy.levels.fuel
			for i in range(count):
				var point := Vector2(area.get_center().x + (i - (count - 1) / 2.0) * 15 - 7, area.end.y - 15)
				draw_texture(pump, point.floor(), tint)
		draw_texture(sprite, position, tint)
		if not D.phase_ready(lot):
			draw_texture_rect(_sprite("phase_%d" % int(lot.phase)), Rect2(area.position + area.size * 0.56, area.size * 0.44), false)
		_draw_lot_activity(lot, area, connected)
		if int(lot.get("tier", 1)) > 1:
			for wing in range(int(lot.tier) - 1):
				draw_texture(_sprite("tier_wing"), position + Vector2(size.x - 10 - wing * 9, size.y - 18))
		if lot.type == "fuel":
			_text("PETROL", position.x + 12, position.y + 15, 9, CREAM)
		if not connected:
			_text("!", area.get_center().x, area.position.y + 12, 17, AMBER)

func _reserved_parking() -> Dictionary:
	var reservations := {}
	for car in cars:
		if car.has("parking_id") and not str(car.parking_id).is_empty() and car.trade.age < B.VISIT_LEAVES_AT:
			reservations[car.parking_id] = true
	return reservations

func _free_parking() -> int:
	var occupied := 0
	for id: String in _reserved_parking():
		if id in connected_bay_cache and id not in blocked_bays:
			occupied += 1
	return maxi(0, economy.connected_bays() - occupied)

func _visit_destination(visitor: String) -> Dictionary:
	var reached := layout.connections()
	var reserved := _reserved_parking()
	var free: Array[Dictionary] = []
	if visitor == "ev":
		for lot in _visible_lots(floori(_desktop_plot_origin() / 16.0), 2):
			if lot.type == "ev" and layout.connected(lot, reached):
				var station_area := _tile_rect(layout.footprint(lot.type, lot.tile, lot.rotation))
				for index in range(B.EV_BAYS_PER_HUB):
					var id := _bay_id(lot.tile, index)
					if not reserved.has(id):
						free.append({"point": station_area.get_center() + Vector2(-7 if index == 0 else 7, 5), "id": id, "facing": lot.rotation})
		if not free.is_empty():
			next_bay += 1
			return free[next_bay % free.size()]
	for lot in _visible_lots(floori(_desktop_plot_origin() / 16.0), 2):
		if (visitor == "commercial") != (lot.type in ["hgv_bays", "coach"]):
			continue
		if _lot_parking(lot) == 0 or not layout.connected(lot, reached):
			continue
		var area := _tile_rect(layout.footprint(lot.type, lot.tile, lot.rotation))
		var count := _lot_parking(lot)
		for index in range(count):
			var id := _bay_id(lot.tile, index)
			if id not in blocked_bays and not reserved.has(id):
				free.append({"point": Forecourt.bay_box(area, count, index, int(lot.rotation)).get_center(), "id": id, "facing": lot.rotation})
	if free.is_empty():
		return {"point": Vector2(619, 347), "id": "", "facing": 0}
	var destination := free[next_bay % free.size()]
	next_bay = (next_bay + 1) % free.size()
	return destination

func _visitor_stops(bay: Vector2, basket: Array) -> Array[Vector2]:
	var reached := layout.connections()
	var shops := {}
	for lot in _visible_lots(floori(_desktop_plot_origin() / 16.0), 2):
		if not economy.businesses.has(lot.type) or D.opening_share(lot) <= 0.0 or not layout.connected(lot, reached):
			continue
		var area := _tile_rect(layout.footprint(lot.type, lot.tile, lot.rotation))
		var point := Vector2(area.get_center().x, area.end.y + 2)
		if not shops.has(lot.type) or bay.distance_squared_to(point) < bay.distance_squared_to(shops[lot.type]):
			shops[lot.type] = point
	var stops: Array[Vector2] = [bay]
	for purchase: Dictionary in basket:
		stops.append(bay if purchase.kind == "ev" else shops.get(purchase.kind, bay))
	stops.append(bay)
	return stops

func _draw_visitor(car: Dictionary) -> void:
	var time := float(car.t)
	if time < B.VISIT_PARKED_AT or time >= B.VISIT_LEAVES_AT:
		return
	var stops: Array[Vector2] = car.stops
	if stops.size() < 3:
		return
	var position_in_route := inverse_lerp(B.VISIT_PARKED_AT, B.VISIT_LEAVES_AT, time) * (stops.size() - 1)
	var leg := mini(floori(position_in_route), stops.size() - 2)
	var point := stops[leg].lerp(stops[leg + 1], fmod(position_in_route, 1.0)).floor()
	draw_rect(Rect2(point + Vector2(-2, -2), Vector2(4, 6)), car.color)
	draw_rect(Rect2(point + Vector2(-1, -5), Vector2(3, 3)), Color("#e5b88b"))
	draw_rect(Rect2(point + Vector2(-1, 4), Vector2(2, 2)), INK)
	if car.vehicle == "coach":
		for passenger in range(1, 5):
			var companion := point + Vector2(4 * passenger, 5 + (passenger % 2) * 4)
			draw_rect(Rect2(companion - Vector2(1, 1), Vector2(3, 5)), PALETTE[passenger - 1])
			draw_rect(Rect2(companion - Vector2(1, 3), Vector2(2, 2)), Color("#e7b791"))

func _phone_world() -> Transform2D:
	var scale_factor := Phone.MAP.size.y / 360.0
	return Transform2D(0.0, Vector2.ONE * scale_factor, 0.0, Phone.MAP.position - Vector2(191, 88) * scale_factor)

func _draw_phone() -> void:
	var full := Rect2(Vector2.ZERO, Vector2(Phone.SIZE))
	if not building and not managing:
		world_transform = _station_world()
		_draw_world()
		world_transform = Transform2D.IDENTITY
		_draw_twilight(full)
	else:
		draw_rect(full, Color("#23372c80"))
	draw_rect(Rect2(0, 0, 500, 136), FOREST)
	draw_texture_rect(UI_ICONS.route, Rect2(18, 18, 43, 43), false)
	_heading("Motorway Tycoon", 72, 50, 27, CREAM)
	_hud_panel(Rect2(324, 13, 157, 48), _wallet_paper(PAPER), PAPER_DARK)
	draw_texture(UI_ICONS.coin, Vector2(333, 26))
	_hud_text(_money(economy.cash), 361, 47, 19, 110, BROWN)
	if building:
		_draw_phone_build()
	elif managing:
		if showing_ledger:
			_draw_phone_ledger()
		else:
			_draw_phone_management()
	else:
		_draw_phone_station()
	draw_rect(Rect2(0, 991, full.size.x, 89), FOREST)
	draw_rect(Rect2(0, 991, full.size.x, 3), PAPER_DARK)
	if settings_open or not catalogue_mode.is_empty():
		draw_rect(full, Color(0.07, 0.10, 0.08, 0.68))

func _draw_phone_station() -> void:
	_heading("Station", 20, 105, 25, CREAM)
	_hud_panel(Rect2(18, 139, 464, 109), PAPER, PAPER_DARK)
	_heading("Cars attracted", 37, 168, 19, BROWN)
	_text("%.1f cars/min" % economy.admissions(hold.active), 35, 205, 26, GREEN_TEXT)
	draw_line(Vector2(252, 155), Vector2(252, 210), PAPER_DARK, 2)
	_text("Sign bonus", 269, 168, 16, MUTED_INK)
	_text("+%.1f cars/min" % (economy.admissions(true) - economy.admissions(false)), 269, 205, 24, GREEN_TEXT)
	_hud_text(_payout_status(), 38, 230, 15, 251, GREEN_TEXT)
	_hud_text(_last_minute_traffic(), 293, 230, 14, 174, MUTED_INK)
	_draw_discovery(Rect2(18, 482, 299, 45))
	_draw_visit_panel(Rect2(18, 544, 464, 63), true)
	if not receipt.is_empty() or economy.abandoned > 0:
		_hud_panel(Rect2(18, 616, 464, 186), PAPER, PAPER_DARK)
		var lines := receipt.split(" · ")
		_heading("While you were away" if not receipt.is_empty() else "Parking needs attention", 36, 650, 22, BROWN)
		if not receipt.is_empty():
			_hud_text(lines[0].trim_prefix("While away  "), 36, 686, 25, 432, GREEN_TEXT)
		_hud_text(_absence_summary().get_slice("  ·  Congestion", 0), 36, 705, 14, 430, MUTED_INK)
		_text("%d abandoned  ·  %d free after towing" % [economy.abandoned, economy.connected_bays() + economy.abandoned - economy.disconnected_abandoned], 36, 725, 16, MUTED_INK)
	else:
		_draw_station_goal(Rect2(18, 615, 464, 176), true)
	_hud_panel(Phone.SPIN, Color("#f8dc95") if hold.active else Color("#e6b773"), Color("#e0e6a8") if focused else Color("#aa744b"))
	draw_texture_rect(UI_ICONS.spin, Rect2(51, 852, 38, 38), false)
	var action := _spin_label(true)
	var hint := _spin_hint()
	_heading(action, 113, 883 if hint.is_empty() else 870, 33, BROWN)
	_hud_text(hint, 114, 898, 17, 342, BROWN)

func _draw_phone_build() -> void:
	var zone := _phone_grid_zone()
	var cell := Phone.GRID.size.x / zone.size.x
	var reached := layout.connections()
	_hud_panel(Phone.GRID.grow(6), FOREST, PAPER_DARK)
	for y in range(zone.position.y, zone.end.y):
		for x in range(zone.position.x, zone.end.x):
			var tile := Vector2i(x, y)
			var box := Rect2(Phone.GRID.position + Vector2(tile - zone.position) * cell, Vector2.ONE * cell)
			var shade := layout.terrain_colour(phone_plot) if layout.zone().has_point(tile) else Color("#4c5642")
			if layout.roads.has(tile):
				shade = Color("#aca18b") if reached.has(tile) else Color("#7b7167")
			draw_rect(box, shade)
			draw_rect(box, Color("#434b3e"), false)
	for lot in _visible_lots(phone_plot, 1):
		var area := layout.footprint(lot.type, lot.tile, lot.rotation).intersection(zone)
		if not area.has_area():
			continue
		var box := Rect2(Phone.GRID.position + Vector2(area.position - zone.position) * cell, Vector2(area.size) * cell)
		draw_texture_rect(_map_sprite(lot), box.grow(-1), false, Color.WHITE if layout.connected(lot, reached) else Color("#b59375"))
	if phone_plot >= layout.plot_count:
		_hud_panel(Rect2(108, 319, 284, 78), PAPER, PAPER_DARK)
		_heading("Unowned plot", 129, 353, 23, BROWN)
		_text("Site works · %s" % _money(layout.land_cost(), false), 130, 378, 17, MUTED_INK)
	_draw_phone_preview(zone, cell)

func _draw_phone_preview(zone: Rect2i, cell: float) -> void:
	_hud_panel(Rect2(18, 570, 464, 76), PAPER, PAPER_DARK)
	var kind := _placement_kind()
	var description := notice if not notice.is_empty() else "Choose a tool or tap a building to inspect."
	var district := _district_name(phone_plot)
	var detail := "%s/min  ·  %d usable bays" % [_money(economy.earnings(false)), economy.connected_bays()]
	if not phone_purchase.is_empty():
		var cost := _cost(phone_purchase)
		var title := "Pump upgrade" if phone_purchase == "fuel" else "Next motorway plot"
		description = "%s · %s" % [title, _money(cost, false)]
		if economy.cash < cost:
			detail = "%s more needed" % _money(cost - economy.cash)
		elif phone_purchase == "fuel":
			var forecast := Economy.new()
			forecast.restore(economy.snapshot())
			forecast.levels.fuel = 2
			_apply_layout(forecast, layout)
			detail = "%s → %s/min · 5 sales/min capacity" % [_money(economy.earnings(false)), _money(forecast.earnings(false))]
		else:
			detail = "Opens 16 × 16 tiles for roads, shops and parking."
	elif selected_tile.x >= 0:
		var rect := layout.footprint(kind, selected_tile, facing).intersection(zone)
		var box := Rect2(Phone.GRID.position + Vector2(rect.position - zone.position) * cell, Vector2(rect.size) * cell)
		var legal := true
		if kind == "remove":
			legal = layout.roads.has(selected_tile)
			description = "Remove this road" if legal else "No road on this tile"
		elif placement == "move":
			description = "Confirm building" if move_index < 0 else "Confirm new location"
		else:
			legal = layout.can_place(kind, selected_tile, facing) and economy.cash >= _cost(kind)
			var size := layout.footprint(kind, selected_tile, facing).size
			description = "%s · %s · %d×%d" % [_phone_tool_name(kind), _money(_cost(kind), false), size.x, size.y] if legal else "Needs owned, empty ground and enough cash"
		if rect.has_area():
			if (LOT_SPRITES.has(kind) or D.CATALOGUE.has(kind)) and placement != "move":
				draw_texture_rect(_sprite(kind), box.grow(-2), false, Color(1, 1, 1, 0.65))
			draw_rect(box, MINT if legal else Color("#e89472"), false, 3)
			if Layout.FOOTPRINTS.has(kind) or D.CATALOGUE.has(kind):
				var direction: Vector2i = Layout.DIRECTIONS[facing]
				draw_circle(box.get_center() + Vector2(direction) * (box.size / 2.0 - Vector2(5, 5)), 4, AMBER)
		if legal and placement != "move":
			if kind not in ["road", "remove", "garden_decor"]:
				var origin := Phone.GRID.position - Vector2(zone.position) * cell
				_draw_frontage(selected_tile, kind, Transform2D(0.0, origin).scaled_local(Vector2.ONE * cell), zone)
			var quote := _placement_quote(selected_tile, kind)
			detail = quote[0] if quote[1].is_empty() else "%s · %s" % [quote[0].get_slice(" · ", 0), quote[1]]
	_hud_text(description, 34, 602, 17, 430, BROWN)
	_hud_text(detail if not notice.is_empty() or selected_tile.x >= 0 or not phone_purchase.is_empty() else district + " · " + detail, 34, 628, 15, 430, GREEN_TEXT)

func _district_name(chunk: int) -> String:
	var scores: Dictionary = economy.district_scores.get(chunk, {})
	var role := ""
	for key: String in scores:
		if role.is_empty() or scores[key] > scores[role]:
			role = key
	return "Roadside plot" if role.is_empty() else "%s district" % D.DISTRICT_LABELS[role]

func _phone_tool_name(kind: String) -> String:
	match kind:
		"road": return "Road"
		"parking": return "Four bays"
		"premium": return "Premium bays"
	return str(_business_info(kind).get("label", kind.capitalize()))

func _draw_phone_management() -> void:
	_heading("Manage station", 20, 104, 24, CREAM)
	_hud_panel(Rect2(18, 156, 464, 374), PAPER, PAPER_DARK)
	_heading("Access and parking", 37, 201, 23, BROWN)
	_text("%d usable bays" % economy.connected_bays(), 36, 251, 31, GREEN_TEXT)
	_text("%d abandoned vehicles" % economy.abandoned, 37, 285, 18, MUTED_INK)
	var condition := economy.constraint()
	_hud_text(condition if not condition.is_empty() else "Entrance and exit clear.", 37, 321, 17, 416, MUTED_INK)
	_heading("Advertising & recovery", 27, 562, 23, CREAM)
	_hud_text(_recovery_status(), 31, 887, 17, 435, CREAM)
	var message := _investment_preview() if not pending_investment.is_empty() else notice
	_hud_text(message, 31, 905, 13, 435, CREAM)
	_hud_text(_congestion_summary(), 31, 986, 12, 435, CREAM)


func _draw_phone_ledger() -> void:
	_heading("Trading", 20, 104, 24, CREAM)
	_hud_panel(Rect2(18, 151, 464, 464), PAPER, PAPER_DARK)
	var forecast := economy.forecast(false)
	_heading("Income by business", 37, 193, 24, BROWN)
	_text("%.1f / %.1f arrivals/min" % [forecast.arrivals, forecast.demand], 38, 230, 20, GREEN_TEXT)
	_hud_text("%.1f commuters · %.1f family · %.1f charging / min" % [forecast.commuters, forecast.families, forecast.charging], 38, 252, 15, 424, MUTED_INK)
	_hud_text("%.1f destination demand · %.1f road capacity / min" % [forecast.destination, forecast.road_capacity], 38, 273, 14, 424, MUTED_INK)
	var y := 305
	for kind: String in forecast.sales:
		var sale: Dictionary = forecast.sales[kind]
		var label := "Petrol" if kind == "fuel" else str(_business_info(kind).get("label", kind.capitalize()))
		_hud_text("%s · %s/min" % [label, _money(sale.earnings)], 38, y, 18, 424, BROWN)
		_text("%.1f sales/min · %.1f capacity" % [sale.sold, sale.capacity], 39, y + 22, 15, MUTED_INK)
		y += 55
		if y > 585:
			break
	_hud_panel(Rect2(18, 636, 464, 137), PAPER, PAPER_DARK)
	_heading("Since records began", 37, 678, 24, BROWN)
	_text("%s revenue" % _money(economy.lifetime_revenue), 38, 714, 20, GREEN_TEXT)
	_text("%d customers · %d recovered" % [floori(economy.lifetime_customers), economy.lifetime_recovered], 38, 745, 17, MUTED_INK)
	_text("%d visits in the last 24h" % floori(economy.daily_customers()), 38, 811, 18, CREAM)

func _make_catalogue() -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = PAPER
	panel.border_color = BROWN
	panel.set_border_width_all(5)
	panel.set_corner_radius_all(5)
	panel.shadow_size = 8
	catalogue_panel.add_theme_stylebox_override("panel", panel)
	catalogue_panel.z_index = 6
	add_child(catalogue_panel)
	catalogue_heading.position = Vector2(25, 18)
	catalogue_heading.add_theme_font_override("font", HEADING_FONT)
	catalogue_heading.add_theme_font_size_override("font_size", 26)
	catalogue_heading.add_theme_color_override("font_color", BROWN)
	catalogue_panel.add_child(catalogue_heading)
	catalogue_note.position = Vector2(26, 57)
	catalogue_note.add_theme_font_override("font", BODY_FONT)
	catalogue_note.add_theme_font_size_override("font_size", 15)
	catalogue_note.add_theme_color_override("font_color", MUTED_INK)
	catalogue_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	catalogue_panel.add_child(catalogue_note)
	for i in range(5):
		_button("cat_%d" % i, "", Rect2(25, 116 + i * 65, 450, 58), _pick_catalogue.bind(i), catalogue_panel)
	_button("cat_back", "Previous", Rect2(25, 453, 125, 60), _catalogue_turn.bind(-1), catalogue_panel)
	_button("cat_next", "Next", Rect2(160, 453, 125, 60), _catalogue_turn.bind(1), catalogue_panel)
	_button("cat_close", "Done", Rect2(350, 453, 125, 60), _close_catalogue, catalogue_panel)

func _resize_catalogue() -> void:
	catalogue_panel.position = Vector2(13, 247) if portrait else Vector2(300, 77)
	catalogue_panel.size = Vector2(474, 535) if portrait else Vector2(500, 535)
	catalogue_note.size.x = catalogue_panel.size.x - 52
	for i in range(5):
		controls["cat_%d" % i].size.x = catalogue_panel.size.x - 50
	controls.cat_close.position.x = catalogue_panel.size.x - 150

func _open_catalogue(mode: String) -> void:
	_cancel_hold()
	catalogue_mode = mode
	catalogue_page = 0
	catalogue_confirm = ""
	_catalogue_update()
	_refresh_ui()

func _close_catalogue() -> void:
	catalogue_mode = ""
	catalogue_confirm = ""
	catalogue_panel.hide()
	_refresh_ui()

func _open_project(index: int) -> void:
	project_index = index
	_open_catalogue("project")

func _catalogue_turn(offset: int) -> void:
	catalogue_page += offset
	catalogue_confirm = ""
	_catalogue_update()

func _catalogue_update() -> void:
	catalogue_entries.clear()
	catalogue_note.text = ""
	match catalogue_mode:
		"setup":
			catalogue_heading.text = "Set up your services"
			catalogue_note.text = "Start with a working petrol stop and £60. Five one-time offers cost £63 together."
			catalogue_entries.assign([
				{"key": "parking", "text": "Check the bays in the parking office", "art": "parking"},
				{"key": "sign", "text": "Hold the sign and drag to steer", "art": "crew"},
				{"key": "trading", "text": "See how sales turn into payouts", "art": "fuel"},
				{"key": "shop", "text": "Browse five starter offers", "art": "convenience"},
				{"key": "controls", "text": "Set up controls and motion", "art": "gantry"},
			])
		"parking":
			_fill_parking_catalogue()
		"choices":
			catalogue_heading.text = "Pick your first investment"
			catalogue_note.text = "Review the trade-off, then look in the shop. You can pin any build from its details."
			for option: Dictionary in _opening_options():
				catalogue_entries.append(option)
		"receipt":
			catalogue_heading.text = "Return receipt"
			catalogue_note.text = "%s earned · %s. Tow %d cars to free %d connected bays." % [_money(float(receipt_metrics.get("earnings", 0))), _absence_summary(), economy.abandoned, economy.bays]
			var totals: Dictionary = receipt_metrics.get("income", {})
			var sales: Dictionary = receipt_metrics.get("sales", {})
			var sorted := totals.keys()
			sorted.sort_custom(func(a: String, b: String) -> bool: return float(totals[a]) > float(totals[b]))
			for kind: String in sorted:
				var label := _sales_label(kind)
				if sales.has(kind):
					label += " · %d %s" % [sales[kind], "sale" if sales[kind] == 1 else "sales"]
				catalogue_entries.append({"key": kind, "text": "%s · %s" % [label, _money(float(totals[kind]))], "art": "warehouse" if kind == "enterprise" else kind})
		"project":
			var lot := layout.lots[project_index]
			var phase := int(lot.get("phase", 0))
			catalogue_heading.text = _lot_title(lot.type)
			var opening := D.opening_share(lot)
			var stage_note := "First wing open at 35% capacity." if opening > 0.0 else "The first wing can open after Structure." if D.opening_share({"type": lot.type, "phase": 3}) > 0.0 else "Operations begin at the grand opening."
			catalogue_note.text = "Stage %d of %d. %s" % [phase + 1, D.PROJECT_PHASES.size(), stage_note]
			catalogue_entries.append({"key": "phase", "text": "%s · %s" % [D.PROJECT_PHASES[phase], _money(D.phase_price(lot.type, phase + 1), false)], "art": "phase_%d" % phase})
		"inspector":
			var lot := layout.lots[project_index]
			var tier := int(lot.get("tier", 1))
			var connected := layout.connected(lot, layout.connections())
			var totals: Dictionary = economy.forecast(false).sales.get(lot.type, {})
			catalogue_heading.text = _lot_title(lot.type)
			var synergy := " · Charging café link" if lot.type == "coffee" and _lot_synergy(lot, "ev") else ""
			if lot.type == "luxury" and _lot_synergy(lot, "premium"):
				synergy = " · Premium parking link"
			catalogue_note.text = "Tier %d · %s%s. Brand sales %s/min, %.1f capacity." % [tier, "Connected" if connected else "No road frontage", synergy, _money(totals.get("earnings", 0.0)), totals.get("capacity", 0.0)]
			if tier < D.UPGRADES.size():
				catalogue_entries.append({"key": "upgrade", "text": "Upgrade to tier %d · %s" % [tier + 1, _money(_tier_cost(lot), false)], "art": lot.type})
		"vehicles":
			catalogue_heading.text = "Vehicle collection"
			catalogue_note.text = "%d of %d discovered. Busy stations see rarer visitors. Luxury reputation improves supercar discoveries." % [economy.discoveries.size(), D.VEHICLES.size()]
			for key: String in D.VEHICLES:
				var vehicle: Dictionary = D.VEHICLES[key]
				var label := str(vehicle.label) if economy.discoveries.has(key) else "Undiscovered"
				catalogue_entries.append({"key": key, "text": "%s · %s" % [label, vehicle.rarity], "art": "vehicle_" + key, "disabled": not economy.discoveries.has(key)})
		"ledger":
			catalogue_heading.text = "Business ledger"
			catalogue_note.text = "Income per minute and service capacity for connected and planned businesses."
			var forecast := economy.forecast(false)
			for key: String in forecast.sales:
				var sale: Dictionary = forecast.sales[key]
				catalogue_entries.append({"key": key, "text": "%s  ·  %s/min" % [_lot_title(key), _money(sale.earnings)], "art": key})
		"portfolio":
			var rank := economy.prestige_level()
			catalogue_heading.text = ["Portfolio", "Regional operator", "Commercial group", "Motorway empire"][rank]
			catalogue_note.text = "%s valuation · %d open landmarks · %d satellite sites. Investments preserve your original station." % [_money(economy.valuation(), false), economy.completed_projects, economy.network_sites]
			_add_portfolio("freight", "Freight contract", "warehouse", "")
			_add_portfolio("network", "Buy satellite site", "headquarters", "")
			_add_portfolio("research", "Group operations research", "headquarters", "")
			_add_portfolio("staff", "Hire roadside advertiser", "crew", "")
			_add_portfolio("outfit", "Change roadside outfit", "crew", "")
			for brand: String in economy.businesses:
				if int(economy.connected_types.get(brand, 0)) > 0:
					var model := ["Tenant", "Franchise", "Acquire", "Acquired"][int(economy.ownership.get(brand, 0))] as String
					_add_portfolio("ownership", "%s: %s" % [model, _lot_title(brand)], brand, brand)
			for index in range(economy.network_sites):
				var outpost: Dictionary = D.NETWORK_SITES[index]
				catalogue_entries.append({"key": "readout", "text": "%s · %s/min" % [outpost.name, _money(outpost.income)], "art": "headquarters"})
			_add_portfolio_readouts()
	_show_catalogue_page()

func _add_portfolio(action: String, label: String, art: String, brand: String) -> void:
	var cost := economy.portfolio_cost(action, brand)
	catalogue_entries.append({"key": action, "text": "%s · %s" % [label, _money(cost, false) if cost >= 0 else "Unavailable"], "art": art, "brand": brand})

func _add_portfolio_readouts() -> void:
	for role: String in D.DISTRICT_LABELS:
		var score := int(economy.reputation.get(role, 0))
		if score > 0:
			catalogue_entries.append({"key": "readout", "text": "%s reputation · %d" % [D.DISTRICT_LABELS[role], score], "art": "headquarters"})
	var goals := economy.prestige_goals()
	for goal: String in goals:
		var complete := bool(goals[goal]) or economy.achievement_records.has(goal)
		catalogue_entries.append({"key": "readout", "text": "%s · %s" % [goal, "Complete" if complete else "Open"], "art": "headquarters"})

func _show_catalogue_page() -> void:
	var pages := maxi(1, ceili(catalogue_entries.size() / 5.0))
	catalogue_page = clampi(catalogue_page, 0, pages - 1)
	for i in range(5):
		var button: Button = controls["cat_%d" % i]
		var index := catalogue_page * 5 + i
		button.visible = index < catalogue_entries.size()
		if not button.visible:
			continue
		var item := catalogue_entries[index]
		button.text = str(item.text)
		button.icon = _sprite(item.art)
		button.disabled = bool(item.get("disabled", false))
	controls.cat_back.disabled = catalogue_page == 0
	controls.cat_next.disabled = catalogue_page + 1 == pages
	controls.cat_next.text = "Next %d/%d" % [catalogue_page + 1, pages]

func _pick_catalogue(row: int) -> void:
	var index := catalogue_page * 5 + row
	if index >= catalogue_entries.size():
		return
	var item := catalogue_entries[index]
	var key := str(item.key)
	match catalogue_mode:
		"setup":
			match key:
				"parking":
					_open_catalogue("parking")
				"sign":
					_close_catalogue()
					_focus_station()
					focused = true
				"trading":
					catalogue_note.text = "Each car can buy at several shops. Completed purchases pay together every 30 seconds."
				"shop":
					_open_starter_shop()
				"controls":
					_close_catalogue()
					_settings()
		"parking":
			match key:
				"add":
					_open_starter_shop("parking")
				"tow":
					_tow()
					_catalogue_update()
				_:
					_close_catalogue()
					_focus_station()
					highlighted_parking = item.tile
					spotlight = "parking"
		"choices":
			_close_catalogue()
			_set_page(false, true)
			_open_shop()
			shop.select_kind(key)
		"receipt":
			catalogue_note.text = "Business income for this absence. Congestion %s." % ("began after " + _duration(receipt_metrics.congestion_at) if receipt_metrics.get("congestion_at", -1) >= 0 else "did not limit arrivals")
		"project":
			_fund_project()
		"inspector":
			_upgrade_lot()
		"portfolio":
			if key != "readout":
				_portfolio_invest(key, str(item.brand), str(item.text))
		"vehicles":
			catalogue_note.text = "Recorded visitor · %s" % D.VEHICLES[key].label
		"ledger":
			var sale: Dictionary = economy.forecast(false).sales[key]
			catalogue_note.text = "%s sells %.1f of %.1f services/min. Demand is %.1f/min." % [_lot_title(key), sale.sold, sale.capacity, sale.requested]

func _fill_parking_catalogue() -> void:
	catalogue_heading.text = "Parking office"
	var reserved := _reserved_parking()
	var reached := layout.connections()
	var free := _free_parking()
	var busy := economy.connected_bays() - free
	catalogue_note.text = "%d free · %d in use · %d abandoned · %d connected bays" % [free, busy, economy.abandoned, economy.bays]
	catalogue_entries.append({"key": "add", "text": "Add four bays · %s" % _money(_cost("parking"), false), "art": "parking"})
	if economy.abandoned > 0:
		catalogue_entries.append({"key": "tow", "text": "Tow %d abandoned cars · Free" % economy.abandoned, "art": "recovery_1"})
	var section := 0
	for lot in layout.lots:
		var count := _lot_parking(lot)
		if count <= 0:
			continue
		section += 1
		var used := 0
		var abandoned := 0
		for index in range(count):
			var id := _bay_id(lot.tile, index)
			if id in blocked_bays:
				abandoned += 1
			elif reserved.has(id):
				used += 1
		var details := "%d free / %d" % [count - used - abandoned, count] if layout.connected(lot, reached) else "No road access"
		if abandoned > 0:
			details += " · %d to tow" % abandoned
		var label := "Row %d" % section if lot.type == "parking" else _lot_title(lot.type)
		catalogue_entries.append({"key": "lot", "text": "%s · %s" % [label, details], "art": lot.type, "tile": lot.tile})

func _open_starter_shop(kind := "") -> void:
	_close_catalogue()
	_set_page(false, true)
	_open_shop()
	if kind.is_empty():
		shop.show_starter_offers()
	else:
		shop.select_kind(kind)

func _tier_cost(lot: Dictionary) -> int:
	if _starter_fitout(lot):
		return int(B.STARTER_FITOUT_PRICES[lot.type])
	return roundi(float(_business_info(lot.type).cost) * 0.65 * int(lot.get("tier", 1)))

func _starter_fitout(lot: Dictionary) -> bool:
	return int(lot.get("tier", 1)) == 1 and first_shop_sites.get(lot.type, Vector2i(-1, -1)) == lot.tile

func _upgrade_lot() -> void:
	var lot := layout.lots[project_index]
	var tier := int(lot.get("tier", 1))
	if tier >= D.UPGRADES.size():
		return
	var cost := _tier_cost(lot)
	if catalogue_confirm != "tier":
		catalogue_confirm = "tier"
		var uplift := (float(D.UPGRADES[tier]) - float(D.UPGRADES[tier - 1])) * float(_business_info(lot.type).capacity)
		var perk := " and +%.1f cars/min demand" % B.STARTER_FITOUT_DEMAND if _starter_fitout(lot) else ""
		catalogue_note.text = "Adds %.1f sales/min capacity%s. Press again to confirm %s." % [uplift, perk, _money(cost, false)]
		return
	_advance()
	if economy.cash < cost:
		catalogue_note.text = "%s more needed to complete this upgrade." % _money(cost - economy.cash)
		return
	economy.cash -= cost
	lot.tier = tier + 1
	catalogue_confirm = ""
	_sync_layout()
	_save_station()
	_catalogue_update()

func _fund_project() -> void:
	var lot := layout.lots[project_index]
	var phase := int(lot.get("phase", 0))
	var cost := D.phase_price(lot.type, phase + 1)
	_advance()
	if economy.cash < cost:
		catalogue_note.text = "%s still needed for %s." % [_money(cost - economy.cash), D.PROJECT_PHASES[phase]]
		return
	economy.cash -= cost
	lot.phase = phase + 1
	_sync_layout()
	audio.play_cue("build")
	_save_station()
	if D.phase_ready(lot):
		notice = "%s is open" % _lot_title(lot.type)
		_close_catalogue()
	else:
		_catalogue_update()

func _portfolio_invest(action: String, brand: String, label: String) -> void:
	var cost := economy.portfolio_cost(action, brand)
	if cost < 0:
		match action:
			"freight": catalogue_note.text = "Connect HGV parking, a freight warehouse and fleet service to qualify."
			"research": catalogue_note.text = "Open a landmark and headquarters and reach Commercial Group prestige."
			"network": catalogue_note.text = "Open a connected Motorway House headquarters."
			"ownership": catalogue_note.text = "An acquisition needs a connected headquarters. Acquired brands stay under your control."
			"staff": catalogue_note.text = "Your roadside advertiser is already working."
		return
	var identity := action + ":" + brand
	if catalogue_confirm != identity:
		catalogue_confirm = identity
		catalogue_note.text = "Press again to confirm " + label
		if action == "staff":
			catalogue_note.text += " · +%.1f demand/min, including offline." % D.STAFF_DEMAND
		if action == "network":
			catalogue_note.text = "Press again to acquire %s · %s · %s/min." % [D.NETWORK_SITES[economy.network_sites].name, D.NETWORK_SITES[economy.network_sites].market, _money(D.NETWORK_SITES[economy.network_sites].income)]
		return
	_advance()
	if economy.portfolio_buy(action, brand):
		catalogue_confirm = ""
		_save_station()
		_catalogue_update()
		catalogue_note.text = "Portfolio updated. Your world and existing progress have been kept."
	else:
		catalogue_note.text = "%s more needed." % _money(maxf(0.0, cost - economy.cash))

func _spin_label(touch: bool) -> String:
	if hold.active:
		if reduced_motion:
			return "Spinning sign"
		var steered := sign_gesture.label()
		return Spinner.TRICKS[Spinner.trick_index(routine_time)] if steered.is_empty() else steered
	if hold.toggle:
		return "Tap to spin" if touch else "Press to spin"
	return "Hold to spin"

func _spin_hint() -> String:
	if not hold.active or reduced_motion:
		return ""
	return "Drag in circles to steer" if sign_gesture.label().is_empty() else sign_gesture.direction_label()

func _open_shop() -> void:
	_cancel_hold()
	shop.arrange(portrait)
	shop.pinned_kind = pinned_build
	shop.present(_shop_inventory(), economy.cash)
	_refresh_ui()

func _close_shop() -> void:
	shop.search.release_focus()
	shop.hide()
	_save_station()
	_refresh_ui()

func _choose_shop_item(kind: String) -> void:
	_close_shop()
	if kind == "fuel":
		_commit_purchase(kind)
		if pinned_build == kind and economy.levels.fuel > 1:
			_pin_build("")
	else:
		_select_build(kind)
		if guide_step < 2:
			guide_step = 2
		notice = "%s selected · choose an open site" % _shop_title(kind)
	_refresh_ui()

func _shop_inventory() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for kind: String in ["fuel", "coffee", "groceries", "fast_food", "luxury", "ev", "parking", "premium"] + D.CATALOGUE.keys():
		var data := _business_info(kind)
		var group := _shop_group(kind, data)
		var footprint := layout.footprint(kind, Vector2i.ZERO, 0).size
		var capacity := _shop_capacity(kind, data)
		var rules := "%d × %d tiles. Requires road frontage to trade." % [footprint.x, footprint.y]
		if kind == "fuel":
			rules = "Improves the existing forecourt immediately."
		elif kind == "garden_decor":
			rules = "Landscaping can be placed without a road connection."
		elif D.is_project(kind):
			rules = "First instalment. %s total across the site and five stages." % _money(float(data.cost), false)
		var preview := PUMP if kind == "fuel" else _sprite(kind)
		items.append({
			"key": kind, "name": _shop_title(kind), "cost": _cost(kind), "group": group, "art": preview,
			"short": capacity.get_slice(" · ", 0), "stats": capacity + _shop_benefit(kind, data), "rules": rules,
			"installed": kind == "fuel" and economy.levels.fuel > 1,
			"starter": _starter_offer(kind), "owned": int(built_counts.get(kind, 0)),
		})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cost < b.cost)
	return items

func _shop_title(kind: String) -> String:
	return "Pump upgrade" if kind == "fuel" else _lot_title(kind)

func _shop_group(kind: String, data: Dictionary) -> String:
	if D.is_project(kind):
		return "Landmarks"
	if kind in ["coffee", "fast_food", "bakery", "dining"]:
		return "Food"
	if kind in ["groceries", "luxury"] or data.get("role") in ["retail", "convenience"]:
		return "Retail"
	if _parking_count(kind) > 0 or kind in ["gantry", "garden_decor"]:
		return "Site"
	return "Services"

func _shop_capacity(kind: String, data: Dictionary) -> String:
	if kind == "fuel":
		return "4 → 5 fuel sales/min"
	var bays := _parking_count(kind)
	if bays > 0:
		return "%d parking bays" % bays
	if data.has("capacity"):
		return "%.1f sales/min · %s net per sale" % [float(data.capacity), _money(float(data.net))]
	if data.has("road"):
		return "+%.0f road capacity/min" % float(data.road)
	return "Decoration" if kind == "garden_decor" else "Unlocks the corporate portfolio"

func _shop_benefit(kind: String, data: Dictionary) -> String:
	match kind:
		"coffee": return ". Nearby EV charging can add coffee sales."
		"convenience": return ". Gives petrol customers a second stop on the same visit."
		"bakery": return ". Higher net per sale than Miles Better."
		"ev": return ". Adds two dedicated charging bays."
		"premium": return ". Can improve sales for nearby boutiques."
		"parking": return ". Adds headroom when the site is busy or unattended."
		"fuel": return ". Earns more when existing pumps reach capacity."
	if data.has("pull"):
		return ". Attracts visitors who choose this destination."
	return ""

func _station_goal() -> Dictionary:
	if not pinned_build.is_empty() and _cost(pinned_build) > 0:
		return _goal("Pinned investment", _shop_title(pinned_build), _cost(pinned_build), _shop_group(pinned_build, _business_info(pinned_build)))
	for kind: String in ["convenience", "fuel", "coffee", "bakery", "parking"]:
		if _starter_offer(kind):
			return _goal("Starter investment", _shop_title(kind), _cost(kind), _shop_group(kind, _business_info(kind)))
	for kind: String in first_shop_sites:
		var index := layout.lot_index(first_shop_sites[kind])
		if index < 0 or not _starter_fitout(layout.lots[index]) or not layout.connected(layout.lots[index], layout.connections()):
			continue
		var goal := _goal("Fit out a starter shop", _shop_title(kind), _tier_cost(layout.lots[index]), "fitout")
		goal.tile = first_shop_sites[kind]
		goal.action = "Review shop upgrade"
		return goal
	var shops := ["convenience", "coffee", "groceries", "fast_food", "bakery", "supermarket", "luxury", "clothes", "electronics", "dining"]
	var has_shop := false
	for kind: String in shops:
		if economy.levels[kind] > 0:
			has_shop = true
			break
	if not has_shop:
		return _goal("Open your first shop", "Miles Better", _cost("convenience"), "Retail")
	if economy.levels.fuel == 1:
		return _goal("Upgrade the forecourt", "Pump upgrade", _cost("fuel"), "Services")
	if not layout.field_owned:
		return _goal("Expand to the next plot", "Land", layout.land_cost(), "")
	if economy.levels.ev == 0:
		return _goal("Welcome EV drivers", "Watt Now?", _cost("ev"), "Services")
	if economy.completed_projects == 0:
		return _goal("Plan your first landmark", "Skypark reservation", _cost("multistorey"), "Landmarks")
	return {}

func _goal(title: String, label: String, price: int, group: String) -> Dictionary:
	var remaining := float(price) - economy.cash
	var line := "%s · %s to go" % [label, _money(remaining)] if remaining > 0.0 else "%s · %s ready to spend" % [label, _money(price, false)]
	var rate := economy.earnings(hold.active)
	if remaining > 0.0:
		var payout_wait := economy.seconds_to_payout()
		if remaining <= economy.minute_income:
			line += " · next payout"
		elif rate > 0.0:
			var after_payout := remaining - economy.minute_income - rate * payout_wait / B.TRADING_MINUTE
			var periods := maxi(0, ceili(after_payout / (rate * B.PAYOUT_SECONDS / B.TRADING_MINUTE)))
			var wait := ceili(payout_wait + periods * B.PAYOUT_SECONDS)
			line += " · ≈ %s" % ("%ds" % wait if wait < 60 else "%dm" % ceili(wait / 60.0))
	return {"title": title, "line": line, "price": price, "group": group, "action": "Review next plot" if group.is_empty() else "Browse " + group.to_lower()}

func _draw_station_goal(rect: Rect2, compact: bool) -> void:
	var goal := _station_goal()
	if goal.is_empty() and notice.is_empty():
		return
	_hud_panel(rect, FOREST, PAPER_DARK)
	var base := rect.position
	if goal.is_empty():
		_hud_text(notice, base.x + 18, base.y + 37, 15, rect.size.x - 36, CREAM)
		return
	var hint: String = goal.title
	if not guide_hidden and pinned_build.is_empty():
		match guide_step:
			0: hint = "Hold the sign to flag down a car"
			1: hint = "Choose a first investment"
	_heading(hint, base.x + 18, base.y + (42 if compact else 28), 17 if guide_step == 0 and not guide_hidden else 21, CREAM)
	_hud_text(goal.line, base.x + 18, base.y + (76 if compact else 51), 15, rect.size.x - 36, MINT)
	var track := Rect2(base + (Vector2(19, 88) if compact else Vector2(440, 32)), Vector2(425 if compact else 295, 5))
	draw_rect(track, Color("#587266"))
	if goal.price > 0:
		draw_rect(Rect2(track.position, Vector2(track.size.x * clampf(economy.cash / goal.price, 0.0, 1.0), track.size.y)), AMBER)

func _draw_discovery(rect: Rect2) -> void:
	if clock >= discovery_until:
		return
	_hud_panel(rect, FOREST, PAPER_DARK)
	_hud_text(discovery_message, rect.position.x + 13, rect.position.y + 25, 15, rect.size.x - 20, CREAM)

func _shop_from_station() -> void:
	var goal := _station_goal()
	if goal.is_empty():
		return
	if pinned_build.is_empty() and not guide_hidden and guide_step < 3:
		_open_catalogue("choices")
		return
	if goal.group == "fitout":
		project_index = layout.lot_index(goal.tile)
		_open_catalogue("inspector")
		return
	_set_page(false, true)
	var group := str(goal.group)
	if group.is_empty():
		_request_purchase("field")
		return
	shop.category = maxi(0, BuildShop.GROUPS.find(group))
	shop.affordable_only = false
	shop.search.clear()
	_open_shop()
	if not pinned_build.is_empty():
		shop.select_kind(pinned_build)

func _update_sound() -> void:
	audio.audible = foreground and has_focus
	if audio.is_inside_tree():
		audio.refresh()

func _cycle_audio(channel: String) -> void:
	var level := audio.ambience if channel == "ambience" else audio.effects
	level = fposmod(level + 0.25, 1.25)
	if channel == "ambience":
		audio.ambience = level
	else:
		audio.effects = level
	audio.refresh()
	if channel == "effects":
		audio.play_cue("till")
	_save_station()

func _spawn_visit(visit: Dictionary, restored := false) -> void:
	var visitor := str(visit.kind)
	var parking := _visit_destination(visitor)
	var bay: Vector2 = parking.point
	var tint := Color("#82c7b0") if visitor == "ev" else next_car_color
	next_car_color = PALETTE.pick_random()
	var vehicle := str(visit.vehicle)
	if vehicle.is_empty() and visitor == "commercial":
		vehicle = "hgv"
	cars.append({
		"id": visit.id, "t": visit.age, "visit": true, "color": tint, "bay": bay,
		"stops": _visitor_stops(bay, visit.basket), "vehicle": vehicle, "trade": visit,
		"parking_id": parking.id, "facing": parking.facing,
	})
	if restored:
		return
	# Track the first sign-led visit, then keep the same car until it leaves.
	if (visit.responded and guide_step == 0) or (focus_car < 0 and (visit.responded or not visit.vehicle.is_empty())):
		focus_car = visit.id
	if visit.responded and guide_step == 0:
		guide_step = 1
	if not visit.vehicle.is_empty():
		discovery_message = "Spotted: " + str(D.VEHICLES[visit.vehicle].label)
		discovery_until = clock + 5.0
		audio.play_cue("coach" if visit.vehicle == "coach" else "classic" if visit.vehicle in ["classic", "supercar"] else "indicator")

func _on_sale(visit_id: int, _business: String, cents: int) -> void:
	var sale := {"time": clock, "cents": cents}
	for car in cars:
		if car.get("id", -2) == visit_id:
			sale.point = car.stops[int(car.trade.next_purchase)]
			break
	recent_sales.append(sale)
	if recent_sales.size() > 8:
		recent_sales.pop_front()
	audio.play_cue("till")

func _wallet_paper(base: Color) -> Color:
	if payout_cents <= 0:
		return base
	var pulse := clampf(1.0 - (clock - payout_time) / 0.65, 0.0, 1.0)
	return base.lerp(MINT, 0.82 if reduced_motion and pulse > 0.0 else pulse * 0.82)

func _on_payout(cents: int) -> void:
	payout_time = clock
	payout_cents = cents

func _payout_status() -> String:
	if clock - payout_time < 3.0:
		return "Paid %s" % _money(payout_cents)
	var remaining := ceili(economy.seconds_to_payout())
	return "%d arrived · %s in 0:%02d" % [economy.minute_cars, _money(economy.minute_income), remaining]

func _last_minute_traffic() -> String:
	return "" if economy.last_minute_cars < 0 else "%d cars last min" % economy.last_minute_cars

func _sales_label(kind: String) -> String:
	if kind == "enterprise":
		return "Partner sites"
	return "Petrol" if kind == "fuel" else _lot_title(kind)

func _draw_sale_popups() -> void:
	var lanes := {}
	for sale in recent_sales:
		if not sale.has("point"):
			continue
		var point: Vector2 = sale.point
		var lane := int(lanes.get(point, 0))
		lanes[point] = lane + 1
		var rise := minf(17.0, (clock - float(sale.time)) * 11.0) if not reduced_motion else 0.0
		var label := "%s sale" % _money(sale.cents)
		var width := BODY_FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 16.0
		var top := point + Vector2(-width / 2.0, -24.0 - rise - 25.0 * lane)
		draw_rect(Rect2(top, Vector2(width, 23)), FOREST)
		draw_rect(Rect2(top, Vector2(width, 23)), PAPER_DARK, false, 1.0)
		_text(label, top.x + 8, top.y + 17, 16, MINT)

func _visit_cues(car: Dictionary, previous: float) -> void:
	var now := float(car.t)
	if previous < 0.38 and now >= 0.38:
		audio.play_cue("indicator")
	if previous < B.VISIT_PARKED_AT and now >= B.VISIT_PARKED_AT and car.trade.basket.any(func(item: Dictionary) -> bool: return item.kind == "fuel"):
		audio.play_cue("pump")
	if now >= 11.9:
		focus_car = -1
		follow_enabled = false
	elif follow_enabled and not building and not managing and not settings_open and not shop.visible and catalogue_mode.is_empty():
		var root_point := _car_position(now, true, car.bay)
		var projected := _station_world() * root_point
		camera.pan((_camera_center() - projected) * clampf((now - previous) * 2.5, 0.0, 1.0))

func _tracked_visit() -> Dictionary:
	for car in cars:
		if car.get("id", -1) == focus_car and focus_car >= 0:
			return car
	return {}

func _visit_status(car: Dictionary) -> String:
	var time := float(car.t)
	if time < 1.9:
		return "Responded to your sign · turning in" if car.trade.responded else "Visitor turning in"
	if time < B.VISIT_PARKED_AT:
		return "Looking for a bay"
	var total := int(car.trade.spent)
	if time < B.VISIT_LEAVES_AT:
		return "Parked · %s in sales" % _money(total) if total > 0 else "Parked · visiting the shops"
	return "%s in sales · heading out" % _money(total) if total > 0 else "No purchase · heading out"

func _toggle_follow() -> void:
	follow_enabled = not follow_enabled

func _focus_station() -> void:
	follow_enabled = false
	camera.focus()

func _camera_center() -> Vector2:
	return Vector2(250, 407) if portrait else Vector2(550, 270)

func _station_world() -> Transform2D:
	return camera.transform(_phone_world() if portrait else Transform2D.IDENTITY, _camera_center())

func _camera_area() -> Rect2:
	return Rect2(0, 243, 500, 372) if portrait else Rect2(0, 80, 1100, 388)

func _over_button(point: Vector2) -> bool:
	for button: Button in controls.values():
		if button.is_visible_in_tree() and button.get_global_rect().has_point(to_global(point)):
			return true
	return false

func _camera_input(event: InputEvent) -> bool:
	if building or managing or settings_open or not foreground or not has_focus or not catalogue_mode.is_empty() or not sign_gesture.source.is_empty():
		return false
	if event is InputEventScreenDrag and camera.touches.has(event.index):
		follow_enabled = false
		camera.drag_touch(event.index, to_local(event.position), _camera_center())
		return true
	if event is InputEventScreenTouch:
		if event.canceled:
			camera.cancel_gesture()
			return false
		if not event.pressed:
			return camera.touches.erase(event.index)
		var point := to_local(event.position)
		if not _camera_area().has_point(point) or _over_button(point):
			return false
		if camera.touches.is_empty() and CHARACTER_AREA.has_point(_station_world().affine_inverse() * point):
			return false
		if camera.touches.size() < 2:
			camera.touches[event.index] = point
		return true
	if event is InputEventMouseButton:
		var point := to_local(event.position)
		if event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed and camera.mouse_drag:
			camera.mouse_drag = false
			return true
		if not event.pressed or not _camera_area().has_point(point) or _over_button(point):
			return false
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				follow_enabled = false
				camera.zoom(1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12, point, _camera_center())
				return true
			MOUSE_BUTTON_MIDDLE:
				follow_enabled = false
				camera.mouse_drag = true
				return true
	if event is InputEventMouseMotion and camera.mouse_drag:
		camera.pan(event.relative / scale)
		return true
	return false

func _bottleneck() -> String:
	var capacity := economy.facility_capacity("fuel")
	if not economy.entrance_open or not economy.exit_open or not economy.road_connected:
		return "access"
	var pressure := economy.constraint()
	if "Parking" in pressure or economy.connected_bays() <= 2:
		return "parking"
	if capacity > 0.0 and economy.fuel_requested(true) >= capacity:
		return "fuel"
	return ""

func _show_bottleneck() -> void:
	var kind := _bottleneck()
	if spotlight != kind:
		spotlight = kind
		_focus_station()
		return
	match kind:
		"fuel":
			_set_page(false, true)
			_open_shop()
			shop.select_kind("fuel")
		"parking":
			if economy.abandoned > 0:
				_tow()
			else:
				_set_page(false, true)
				_open_shop()
				shop.select_kind("parking")
		"access":
			_set_page(true, false)

func _draw_station_spotlight() -> void:
	if spotlight.is_empty() or building or managing:
		return
	var tint := Color(1.0, 0.77, 0.44, 0.75)
	match spotlight:
		"access":
			draw_circle(Vector2(437, 238) if not economy.entrance_open else Vector2(634, 237), 16.0, tint, false, 3.0)
		"fuel":
			for lot in _visible_lots(0, 2):
				if lot.type == "fuel":
					draw_rect(_tile_rect(layout.footprint(lot.type, lot.tile, lot.rotation)).grow(5.0), tint, false, 3.0)
		"parking":
			for lot in _visible_lots(0, 2):
				if _lot_parking(lot) > 0 and (lot.tile == highlighted_parking or (highlighted_parking.x < 0 and (economy.abandoned == 0 or _has_blocked_bay(lot)))):
					draw_rect(_tile_rect(layout.footprint(lot.type, lot.tile, lot.rotation)).grow(2.0), tint, false, 2.0)

func _has_blocked_bay(lot: Dictionary) -> bool:
	for index in range(_lot_parking(lot)):
		if _bay_id(lot.tile, index) in blocked_bays:
			return true
	return false

func _draw_lot_activity(lot: Dictionary, area: Rect2, connected: bool) -> void:
	if not connected:
		return
	var tier := int(lot.get("tier", 1))
	if lot.type == "coffee" and tier > 1:
		for table in range(tier):
			var point := area.end - Vector2(8 + 11 * table, -7)
			draw_circle(point, 4.0, Color("#c59661"))
			draw_rect(Rect2(point - Vector2(6, 2), Vector2(2, 4)), BROWN)
			draw_rect(Rect2(point + Vector2(4, -2), Vector2(2, 4)), BROWN)
	if lot.type == "fuel" and economy.admissions(hold.active) > 0.0 and economy.fuel_requested(hold.active) >= economy.facility_capacity("fuel"):
		for index in range(3):
			var p := area.position + Vector2(-3.0 + 12.0 * index, 0.0)
			draw_rect(Rect2(p, Vector2(10, 6)), PALETTE[index])
			draw_rect(Rect2(p + Vector2(3, 1), Vector2(3, 4)), Color("#476061"))

func _capture_towed_bays() -> void:
	towed_sprites.clear()
	for lot in _visible_lots(0, 2):
		var count := _lot_parking(lot)
		if count <= 0:
			continue
		var area := _tile_rect(layout.footprint(lot.type, lot.tile, lot.rotation))
		for index in range(count):
			if _bay_id(lot.tile, index) in blocked_bays and towed_sprites.size() < 12:
				towed_sprites.append(Forecourt.bay_box(area, count, index, int(lot.rotation)).get_center())

func _draw_recovery_anim() -> void:
	if reduced_motion or clock - tow_started >= 2.2:
		return
	for index in range(towed_sprites.size()):
		var time := clampf((clock - tow_started - index * 0.055) / 1.65, 0.0, 1.0)
		if time >= 1.0:
			continue
		var from := towed_sprites[index]
		var point := from.lerp(Vector2(653, 239), ease(time, 1.4))
		draw_texture_rect(ABANDONED_CAR, Rect2(point - Vector2(5, 7), Vector2(10, 14)), false, Color(1, 1, 1, 1.0 - time * 0.72))

func _expire_unsafe_undo() -> void:
	if last_edit.is_empty():
		return
	if clock > float(last_edit.expires):
		last_edit.clear()
		return
	var kind := str(last_edit.kind)
	if kind in ["road", "remove"]:
		return
	if (economy.businesses.has(kind) and economy.forecast(hold.active).sales.get(kind, {}).get("sold", 0.0) > 0.0
		or (_parking_count(kind) > 0 and economy.admissions(hold.active) > int(last_edit.old_bays) * B.ADMISSIONS_PER_BAY)
		or kind == "gantry"):
		last_edit.clear()

func _undo_build() -> void:
	_advance()
	if last_edit.is_empty():
		return
	var edit := last_edit.duplicate()
	var tile: Vector2i = edit.tile
	if edit.kind == "road":
		layout.roads.erase(tile)
	elif edit.kind == "remove":
		layout.roads[tile] = true
	else:
		var index := layout.lot_index(tile)
		if index < 0 or _has_blocked_bay(layout.lots[index]):
			last_edit.clear()
			return
		layout.lots.remove_at(index)
	economy.cash += int(edit.price)
	if pinned_build.is_empty():
		pinned_build = str(edit.get("fulfilled_pin", ""))
	_sync_layout()
	notice = "Last construction undone"
	_save_station()

func _draw_visit_panel(rect: Rect2, compact: bool) -> void:
	var visit := _tracked_visit()
	if visit.is_empty():
		return
	_hud_panel(rect, FOREST, PAPER_DARK)
	var shift := 12.0 if compact else 169.0
	_hud_text(_visit_status(visit), rect.position.x + shift, rect.position.y + (36 if compact else 24), 13, rect.size.x - shift - (205 if compact else 5), CREAM)

func _hide_guide() -> void:
	guide_hidden = true
	_save_station()

func _pin_build(kind: String) -> void:
	pinned_build = kind
	_save_station()

func _opening_options() -> Array[Dictionary]:
	var parking_note := "Parking · %s · more time offline" % _money(_cost("parking"), false)
	if economy.connected_bays() <= floori(economy.demand(true) / B.ADMISSIONS_PER_BAY):
		parking_note = "Parking · %s · helps access" % _money(_cost("parking"), false)
	return [
		{"key": "convenience", "text": "First shop · %s · earns per visitor" % _money(_cost("convenience"), false), "art": "convenience"},
		{"key": "fuel", "text": "Pumps · %s · %s" % [_money(_cost("fuel"), false), "serves waiting drivers" if economy.fuel_requested(false) > economy.facility_capacity("fuel") else "for higher demand"], "art": "fuel"},
		{"key": "parking", "text": parking_note, "art": "parking"},
		{"key": "coffee", "text": "Café · %s · sells on the same stop" % _money(_cost("coffee"), false), "art": "coffee"},
		{"key": "bakery", "text": "Bakery · %s · fits a small frontage" % _money(_cost("bakery"), false), "art": "bakery"},
	]

func _bottleneck_label(cause: String) -> String:
	match cause:
		"fuel": return "See pump upgrade" if spotlight == cause else "Pump capacity · locate"
		"parking":
			if spotlight == cause:
				return "Tow blocked cars" if economy.abandoned > 0 else "See parking options"
			return "Parking pressure · locate"
		"access": return "Manage access" if spotlight == cause else "Road access · locate"
	return ""

func _view_sighting() -> void:
	_open_catalogue("vehicles")
	var latest := str(economy.discoveries.keys().back()) if not economy.discoveries.is_empty() else ""
	var index := D.VEHICLES.keys().find(latest)
	if index >= 0:
		catalogue_page = floori(index / 5.0)
		_show_catalogue_page()
		_pick_catalogue(index % 5)


func _draw_frontage(tile: Vector2i, kind: String, to_map: Transform2D, visible_zone: Rect2i) -> void:
	var width := to_map.x.length()
	for cell in layout.frontage_tiles({"type": kind, "tile": tile, "rotation": facing}):
		if not visible_zone.has_point(cell):
			continue
		var point := to_map * (Vector2(cell) + Vector2(0.5, 0.5))
		var tint := MINT if layout.connections().has(cell) else AMBER
		draw_rect(Rect2(point - Vector2.ONE * width * 0.15, Vector2.ONE * width * 0.30), tint)
