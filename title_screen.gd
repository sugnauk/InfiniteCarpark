extends Node2D

const STATION = preload("res://main.tscn")
const SAVE_PATH = preload("res://station.gd").SAVE
const PHONE = preload("res://phone_layout.gd")
const LANDSCAPE = preload("res://art/roadside.png")
const GRASS = preload("res://art/grass.png")
const SIGN = preload("res://art/ui/route.png")
const FORECOURT = preload("res://art/fuel.png")
const PUMP = preload("res://art/pump.png")
const PARKING = preload("res://art/parking.png")
const HEADING = preload("res://art/ui/DejaVuSerifCondensed-Bold.ttf")
const BODY = preload("res://art/ui/DejaVuSans.ttf")

const CREAM := Color("#fae9c9")
const FOREST := Color("#273d33")
const WOOD := Color("#4c352b")
const GOLD := Color("#e6b773")

var play := Button.new()
var portrait := false
var canvas_size := Vector2(1100, 680)
var board := Rect2()
var version := ""
var touch_index := -1
var starting := false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	version = str(ProjectSettings.get_setting("application/config/version"))
	var saved_station = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH)) if FileAccess.file_exists(SAVE_PATH) else null
	play.text = "Continue station" if saved_station is Dictionary else "Start station"
	play.add_theme_font_override("font", BODY)
	play.add_theme_font_size_override("font_size", 23)
	for state in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = {"normal": GOLD, "hover": Color("#f8dc95"), "pressed": Color("#d6a866")}[state]
		box.border_color = WOOD
		box.set_border_width_all(3)
		box.border_width_bottom = 6 if state != "pressed" else 3
		box.set_corner_radius_all(4)
		box.anti_aliasing = false
		play.add_theme_stylebox_override(state, box)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		play.add_theme_color_override(state, WOOD)
	var focus_frame := StyleBoxFlat.new()
	focus_frame.draw_center = false
	focus_frame.border_color = CREAM
	focus_frame.set_border_width_all(2)
	focus_frame.set_corner_radius_all(4)
	play.add_theme_stylebox_override("focus", focus_frame)
	play.pressed.connect(_enter_station)
	add_child(play)
	play.grab_focus()
	get_viewport().size_changed.connect(_resize, CONNECT_DEFERRED)
	_resize()

func _resize() -> void:
	var available := get_viewport_rect().size
	var logical := PHONE.portrait_size(get_window().size)
	portrait = logical == PHONE.SIZE
	canvas_size = Vector2(logical)
	var fit := maxf(0.001, minf(available.x / canvas_size.x, available.y / canvas_size.y))
	scale = Vector2.ONE * fit
	position = (available - canvas_size * fit) / 2.0
	board = Rect2(25, 263, 450, 504) if portrait else Rect2(67, 100, 520, 492)
	play.position = board.position + Vector2(42, board.size.y - 107)
	play.size = Vector2(board.size.x - 84, 64)
	touch_index = -1
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch or starting:
		return
	if event.canceled:
		touch_index = -1
		return
	var inside := play.get_global_rect().has_point(event.position)
	if event.pressed and inside and touch_index == -1:
		touch_index = event.index
		get_viewport().set_input_as_handled()
	elif not event.pressed and event.index == touch_index:
		touch_index = -1
		get_viewport().set_input_as_handled()
		if inside:
			_enter_station()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		touch_index = -1

func _enter_station() -> void:
	if starting:
		return
	starting = true
	get_tree().change_scene_to_packed(STATION)

func _draw() -> void:
	var view := Rect2(-position / maxf(scale.x, 0.001), get_viewport_rect().size / maxf(scale.x, 0.001))
	draw_texture_rect(GRASS, view, true)
	if portrait:
		draw_texture_rect_region(LANDSCAPE, Rect2(0, 64, 500, 339), Rect2(119, 0, 265, 180))
		draw_texture_rect_region(LANDSCAPE, Rect2(0, 698, 500, 339), Rect2(118, 0, 265, 180))
		_draw_service_stop(Vector2(251, 909), 1.25)
	else:
		draw_texture_rect_region(LANDSCAPE, Rect2(0, 57, 1100, 514), Rect2(51, 0, 385, 180))
		_draw_service_stop(Vector2(805, 356), 2.8)
	draw_rect(view, Color(0.12, 0.20, 0.13, 0.24))
	draw_rect(Rect2(board.position + Vector2(5, 9), board.size), Color(0.10, 0.16, 0.11, 0.68))
	draw_rect(board, WOOD)
	draw_rect(board.grow(-4), GOLD)
	draw_rect(board.grow(-8), FOREST)
	draw_rect(board.grow(-15), Color("#6d8b6a"), false, 2)
	var x := board.get_center().x
	draw_texture_rect(SIGN, Rect2(x - 35, board.position.y + 30, 70, 70), false)
	_centered("Motorway", x, board.position.y + 183, 58, HEADING, CREAM)
	_centered("Tycoon", x, board.position.y + 257, 73, HEADING, CREAM)
	draw_line(Vector2(x - 106, board.position.y + 281), Vector2(x + 106, board.position.y + 281), GOLD, 2)
	_centered("Build your British motorway service stop", x, board.position.y + 330, 17, BODY, CREAM)
	_centered("v" + version, x, board.end.y - 20, 15, BODY, CREAM)

func _centered(value: String, x: float, y: float, font_size: int, font: Font, tint: Color) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2(x - width / 2.0, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)

func _draw_service_stop(center: Vector2, size: float) -> void:
	draw_texture_rect(FORECOURT, Rect2(center - Vector2(38, 34) * size, FORECOURT.get_size() * size), false)
	for x in [-24, -7]:
		draw_texture_rect(PUMP, Rect2(center + Vector2(x, -11) * size, PUMP.get_size() * size), false)
	draw_texture_rect(PARKING, Rect2(center + Vector2(18, -14) * size, PARKING.get_size() * size), false)
