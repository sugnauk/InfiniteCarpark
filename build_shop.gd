extends Control

signal dismissed
signal chosen(kind: String)
signal goal_pinned(kind: String)

const TITLE_FONT = preload("res://art/ui/DejaVuSerifCondensed-Bold.ttf")
const BODY_FONT = preload("res://art/ui/DejaVuSans.ttf")
const INK := Color("#192d26")
const SURFACE := Color("#263e34")
const RAISED := Color("#345144")
const STROKE := Color("#577665")
const PAPER := Color("#f8eed6")
const MUTED := Color("#c3d3c4")
const GOLD := Color("#f0c780")
const POOR := Color("#f5b6a8")
const GROUPS := ["All", "Food", "Retail", "Services", "Site", "Landmarks"]

var entries: Array[Dictionary] = []
var selected := {}
var category := 0
var wallet := 0.0
var affordable_only := false
var tabs: Array[Button] = []
var cards: Array[Button] = []
var card_status: Array[Label] = []
var card_items: Array[Dictionary] = []
var touch_index := -1
var touch_target: Control
var start_y := 0.0
var touch_scroll := false
var dragged := false
var portrait := false

var title := Label.new()
var wallet_label := Label.new()
var count_label := Label.new()
var close := Button.new()
var filter := Button.new()
var search := LineEdit.new()
var scroller := ScrollContainer.new()
var list := VBoxContainer.new()
var empty := Label.new()
var detail := Panel.new()
var preview := TextureRect.new()
var item_type := Label.new()
var item_name := Label.new()
var item_stats := Label.new()
var item_rules := Label.new()
var price := Label.new()
var action := Button.new()
var pin := Button.new()
var pinned_kind := ""

func _ready() -> void:
	z_index = 8
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	draw_panel()
	_label(title, self, 32, PAPER, true)
	title.text = "Build shop"
	_label(wallet_label, self, 19, GOLD)
	_label(count_label, self, 15, MUTED)
	_button(close, self, "Back to map", false)
	close.pressed.connect(func(): dismissed.emit())
	_button(filter, self, "Affordable only", false)
	filter.toggle_mode = true
	filter.toggled.connect(_filter_toggled)
	search.placeholder_text = "Find a build…"
	search.add_theme_font_override("font", BODY_FONT)
	search.add_theme_font_size_override("font_size", 17)
	search.add_theme_color_override("font_color", PAPER)
	search.add_theme_color_override("font_placeholder_color", MUTED)
	search.add_theme_stylebox_override("normal", _box(SURFACE, STROKE, 7, 12))
	search.add_theme_stylebox_override("focus", _box(SURFACE, GOLD, 7, 12))
	search.text_changed.connect(func(_query: String): _rebuild())
	add_child(search)
	for index in range(GROUPS.size()):
		var tab := Button.new()
		_button(tab, self, GROUPS[index], false)
		tab.toggle_mode = true
		tab.pressed.connect(_switch_category.bind(index))
		tabs.append(tab)
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroller.follow_focus = true
	add_child(scroller)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroller.add_child(list)
	_label(empty, self, 18, MUTED)
	empty.text = "No builds match these filters."
	detail.add_theme_stylebox_override("panel", _box(SURFACE, STROKE, 12))
	add_child(detail)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(preview)
	_label(item_type, detail, 14, GOLD)
	_label(item_name, detail, 25, PAPER, true)
	item_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(item_stats, detail, 16, MUTED)
	item_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(item_rules, detail, 15, MUTED)
	item_rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(price, detail, 19, GOLD)
	_button(action, detail, "", true)
	_button(pin, detail, "Pin goal", false)
	pin.pressed.connect(func():
		if not selected.is_empty():
			pinned_kind = "" if pinned_kind == selected.key else str(selected.key)
			goal_pinned.emit(pinned_kind)
			_refresh_detail())
	action.pressed.connect(func():
		if not selected.is_empty() and not action.disabled:
			chosen.emit(selected.key))
	hide()

func draw_panel() -> void:
	var background := Panel.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_theme_stylebox_override("panel", _box(INK, INK, 0))
	add_child(background)

func _label(label: Label, parent: Control, font_size: int, colour: Color, heading := false) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", colour)
	label.add_theme_font_override("font", TITLE_FONT if heading else BODY_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)

func _box(face: Color, edge: Color, radius: int, margin := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = face
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	if margin > 0:
		box.content_margin_left = margin
		box.content_margin_right = margin
	return box

func _button(button: Button, parent: Control, label: String, primary: bool) -> void:
	button.text = label
	button.add_theme_font_override("font", BODY_FONT)
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", INK if primary else PAPER)
	button.add_theme_color_override("font_hover_color", INK if primary else PAPER)
	button.add_theme_color_override("font_pressed_color", PAPER)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_stylebox_override("normal", _box(GOLD if primary else SURFACE, GOLD if primary else STROKE, 8))
	button.add_theme_stylebox_override("hover", _box(PAPER if primary else RAISED, GOLD, 8))
	button.add_theme_stylebox_override("pressed", _box(RAISED, GOLD, 8))
	button.add_theme_stylebox_override("hover_pressed", _box(RAISED, GOLD, 8))
	button.add_theme_stylebox_override("disabled", _box(INK, STROKE, 8))
	var focus := _box(INK, PAPER, 8)
	focus.draw_center = false
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	parent.add_child(button)

func arrange(is_portrait: bool) -> void:
	portrait = is_portrait
	size = Vector2(500, 1080) if portrait else Vector2(1100, 680)
	title.position = Vector2(24, 22)
	wallet_label.position = Vector2(24, 66) if portrait else Vector2(690, 31)
	close.position = Vector2(318, 25) if portrait else Vector2(895, 22)
	close.size = Vector2(158, 57) if portrait else Vector2(181, 48)
	search.position = Vector2(24, 103) if portrait else Vector2(24, 78)
	search.size = Vector2(232, 53) if portrait else Vector2(485, 47)
	filter.position = Vector2(270, 103) if portrait else Vector2(523, 78)
	filter.size = Vector2(206, 53) if portrait else Vector2(161, 47)
	for index in range(tabs.size()):
		tabs[index].position = Vector2(24 + (index % 3) * 154, 170 + floori(index / 3.0) * 58) if portrait else Vector2(24 + index * 177, 140)
		tabs[index].size = Vector2(144, 51) if portrait else Vector2(165, 46)
	count_label.position = Vector2(24, 292) if portrait else Vector2(24, 201)
	scroller.position = Vector2(24, 323) if portrait else Vector2(24, 229)
	scroller.size = Vector2(452, 406) if portrait else Vector2(655, 427)
	empty.position = scroller.position + Vector2(12, 18)
	detail.position = Vector2(24, 747) if portrait else Vector2(704, 201)
	detail.size = Vector2(452, 306) if portrait else Vector2(372, 455)
	preview.position = Vector2(19, 20) if portrait else Vector2(23, 18)
	preview.size = Vector2(103, 91) if portrait else Vector2(326, 107)
	item_type.position = Vector2(142, 23) if portrait else Vector2(23, 136)
	item_name.position = Vector2(142, 50) if portrait else Vector2(23, 161)
	item_name.size = Vector2(291, 60) if portrait else Vector2(326, 68)
	item_stats.position = Vector2(19, 122) if portrait else Vector2(23, 240)
	item_stats.size = Vector2(414, 49) if portrait else Vector2(326, 68)
	item_rules.position = Vector2(19, 179) if portrait else Vector2(23, 305)
	item_rules.size = Vector2(414, 44) if portrait else Vector2(326, 45)
	price.position = Vector2(19, 228) if portrait else Vector2(23, 356)
	pin.position = Vector2(17, 253) if portrait else Vector2(21, 386)
	pin.size = Vector2(168, 37) if portrait else Vector2(154, 38)
	action.position = Vector2(235, 232) if portrait else Vector2(192, 356)
	action.size = Vector2(198, 58) if portrait else Vector2(157, 62)
	_reset_touch()
	if visible:
		_rebuild()

func present(new_entries: Array[Dictionary], balance: float) -> void:
	entries = new_entries
	wallet = balance
	filter.set_pressed_no_signal(affordable_only)
	show()
	_rebuild()

func refresh_wallet(balance: float) -> void:
	var before := floori(wallet)
	wallet = balance
	wallet_label.text = "Cash  " + _money(wallet, true)
	if before == floori(wallet):
		return
	for entry in entries:
		if affordable_only and entry.cost > before and entry.cost <= wallet:
			_rebuild(true)
			return
	_refresh_amounts()

func _money(pennies: float, decimals := false) -> String:
	return ("£%.2f" if decimals else "£%.0f") % (pennies / 100.0)

func _filter_toggled(value: bool) -> void:
	affordable_only = value
	_rebuild()

func _switch_category(index: int) -> void:
	category = index
	_rebuild()

func _rebuild(keep_scroll := false) -> void:
	var current_scroll := scroller.scroll_vertical
	_reset_touch()
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	cards.clear()
	card_status.clear()
	card_items.clear()
	var query := search.text.strip_edges().to_lower()
	for index in range(tabs.size()):
		tabs[index].set_pressed_no_signal(index == category)
	for entry in entries:
		if category != 0 and entry.group != GROUPS[category]:
			continue
		if affordable_only and (entry.cost > wallet or entry.get("installed", false)):
			continue
		var text := "%s %s %s %s" % [entry.name, entry.group, entry.stats, entry.rules]
		if not query.is_empty() and not text.to_lower().contains(query):
			continue
		_card(entry)
	if card_items.is_empty():
		selected = {}
	elif not card_items.has(selected):
		selected = card_items.front()
	for index in range(cards.size()):
		cards[index].set_pressed_no_signal(card_items[index] == selected)
	count_label.text = "%d available to browse" % cards.size()
	empty.visible = cards.is_empty()
	scroller.set_deferred("scroll_vertical", current_scroll if keep_scroll else 0)
	_refresh_detail()
	_refresh_amounts()

func _card(entry: Dictionary) -> void:
	var button := Button.new()
	_button(button, list, "", false)
	button.toggle_mode = true
	button.custom_minimum_size.y = 78
	button.pressed.connect(_select.bind(entry))
	var artwork := TextureRect.new()
	artwork.texture = entry.art
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	artwork.position = Vector2(12, 8)
	artwork.size = Vector2(72, 62)
	artwork.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(artwork)
	var name := Label.new()
	_label(name, button, 16 if portrait else 18, PAPER)
	name.text = entry.name
	name.position = Vector2(94, 10)
	name.size.x = 214 if portrait else 408
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var stats := Label.new()
	_label(stats, button, 13 if portrait else 15, MUTED)
	stats.text = entry.short
	stats.position = Vector2(94, 42)
	stats.size.x = name.size.x
	stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var badge := Label.new()
	_label(badge, button, 16, GOLD)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	badge.position = Vector2(309 if portrait else 522, 27)
	badge.size.x = 112
	cards.append(button)
	card_status.append(badge)
	card_items.append(entry)

func _select(entry: Dictionary) -> void:
	selected = entry
	for index in range(cards.size()):
		cards[index].set_pressed_no_signal(card_items[index] == entry)
	_refresh_detail()
	_refresh_amounts()

func _refresh_detail() -> void:
	var has_item := not selected.is_empty()
	preview.texture = selected.art if has_item else null
	item_type.text = str(selected.group) if has_item else ""
	item_name.text = selected.name if has_item else "Choose a build"
	item_stats.text = selected.stats if has_item else ""
	item_rules.text = selected.rules if has_item else ""
	price.visible = has_item
	action.visible = has_item
	pin.visible = has_item and not selected.get("installed", false)
	pin.text = "Unpin goal" if has_item and selected.key == pinned_kind else "Pin goal"

func _refresh_amounts() -> void:
	wallet_label.text = "Cash  " + _money(wallet, true)
	for index in range(card_items.size()):
		var entry := card_items[index]
		card_status[index].text = "Installed" if entry.get("installed", false) else _money(entry.cost)
		card_status[index].add_theme_color_override("font_color", GOLD if entry.cost <= wallet else POOR)
	if selected.is_empty():
		return
	var installed := bool(selected.get("installed", false))
	price.text = _money(selected.cost)
	action.disabled = installed or selected.cost > wallet
	if installed:
		action.text = "Installed"
	elif action.disabled:
		action.text = "%s short" % _money(ceilf((selected.cost - wallet) / 100.0) * 100.0)
	else:
		action.text = "Buy upgrade" if selected.key == "fuel" else "Choose placement"

func handle_touch(event: InputEvent) -> bool:
	if event is InputEventScreenDrag and event.index == touch_index:
		if touch_scroll:
			dragged = dragged or absf(event.position.y - start_y) > 12.0
			if dragged:
				scroller.scroll_vertical -= roundi(event.relative.y / maxf(get_global_transform().get_scale().y, 0.001))
		return true
	if not event is InputEventScreenTouch:
		return false
	if event.canceled:
		_reset_touch()
		return true
	if event.pressed and touch_index == -1:
		touch_index = event.index
		start_y = event.position.y
		touch_scroll = scroller.get_global_rect().has_point(event.position)
		touch_target = _at(event.position)
	elif not event.pressed and event.index == touch_index:
		var picked := touch_target
		var hit := _at(event.position)
		var is_tap := not dragged and is_instance_valid(picked) and picked == hit
		_reset_touch()
		if is_tap:
			if picked == search:
				search.grab_focus()
				if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
					DisplayServer.virtual_keyboard_show(search.text, search.get_global_rect())
			elif picked == filter:
				filter.button_pressed = not filter.button_pressed
			elif picked is Button and not picked.disabled:
				picked.pressed.emit()
	return true

func _at(point: Vector2) -> Control:
	for button: Control in [search, close, filter, action, pin] + tabs:
		if button.is_visible_in_tree() and button.get_global_rect().has_point(point):
			return button
	if scroller.get_global_rect().has_point(point):
		for card in cards:
			if card.get_global_rect().has_point(point):
				return card
	return null

func cancel_touch() -> void:
	_reset_touch()

func _reset_touch() -> void:
	touch_index = -1
	touch_target = null
	touch_scroll = false
	dragged = false


func select_kind(kind: String) -> void:
	for entry in entries:
		if entry.key == kind:
			category = maxi(0, GROUPS.find(entry.group))
			affordable_only = false
			filter.set_pressed_no_signal(false)
			search.clear()
			selected = entry
			_rebuild()
			return
