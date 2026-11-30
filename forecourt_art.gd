extends RefCounted

const ASPHALT := Color("#454c4a")
const KERB := Color("#b6ac89")
const PAINT := Color("#ebdbae")
const PARKED_CAR := preload("res://art/abandoned_car.png")

static func road(canvas: CanvasItem, cell: Rect2, links: Array[bool], connected: bool, mark: int) -> void:
	var edge := cell.grow(2.0)
	var face := ASPHALT if connected else Color("#68665a")
	canvas.draw_rect(edge, KERB)
	canvas.draw_rect(cell, face)
	var x := cell.position.x
	var y := cell.position.y
	var w := cell.size.x
	var h := cell.size.y
	if links[0]:
		canvas.draw_rect(Rect2(x, y - 2, w, 2), face)
	if links[1]:
		canvas.draw_rect(Rect2(x + w, y, 2, h), face)
	if links[2]:
		canvas.draw_rect(Rect2(x, y + h, w, 2), face)
	if links[3]:
		canvas.draw_rect(Rect2(x - 2, y, 2, h), face)
	if not connected or mark % 2 != 0:
		return
	if links[1] and links[3] and not links[0] and not links[2]:
		canvas.draw_rect(Rect2(x + 4, floorf(y + h / 2.0), w - 6, 1), PAINT)
	elif links[0] and links[2] and not links[1] and not links[3]:
		canvas.draw_rect(Rect2(floorf(x + w / 2.0), y + 4, 1, h - 6), PAINT)

static func bay_box(area: Rect2, count: int, index: int, facing: int) -> Rect2:
	var columns := ceili(sqrt(float(count)))
	var rows := ceili(float(count) / columns)
	var cell := Vector2i(index % columns, floori(float(index) / columns))
	var grid := Vector2i(columns, rows)
	match facing:
		1:
			cell = Vector2i(rows - cell.y - 1, cell.x)
			grid = Vector2i(rows, columns)
		2:
			cell = grid - cell - Vector2i.ONE
		3:
			cell = Vector2i(cell.y, columns - cell.x - 1)
			grid = Vector2i(rows, columns)
	var size := area.size / Vector2(grid)
	return Rect2(area.position + Vector2(cell) * size, size)

static func parking(canvas: CanvasItem, area: Rect2, count: int, facing: int, connected: bool, colour: Color, blocked: Array[bool]) -> void:
	canvas.draw_rect(Rect2(area.position + Vector2(1, 3), area.size), Color("#43523a"))
	canvas.draw_rect(area, KERB if connected else Color("#85765d"))
	canvas.draw_rect(area.grow(-1.0), ASPHALT if connected else Color("#635e52"))
	for index in range(count):
		var bay := bay_box(area, count, index, facing).grow(-1.0)
		var band := Rect2(bay.position, Vector2(bay.size.x, 2))
		if facing % 2 == 1:
			band.size = Vector2(2, bay.size.y)
		canvas.draw_rect(band, colour if connected else Color("#aa8971"))
		canvas.draw_rect(bay, Color("#b4b393") if connected else Color("#8c7b66"), false, 1.0)
		if blocked[index]:
			var car := Rect2(bay.get_center() - Vector2(4, 5), Vector2(8, 10))
			canvas.draw_texture_rect(PARKED_CAR, car, false)

static func crossing(canvas: CanvasItem, point: Vector2) -> void:
	for index in range(4):
		canvas.draw_rect(Rect2(point + Vector2(float(index) * 3.0, 0), Vector2(2, 11)), PAINT)

static func parking_sign(canvas: CanvasItem, point: Vector2) -> void:
	canvas.draw_rect(Rect2(point + Vector2(5, 7), Vector2(2, 9)), KERB)
	canvas.draw_rect(Rect2(point, Vector2(12, 12)), PAINT)
	canvas.draw_rect(Rect2(point + Vector2.ONE, Vector2(10, 10)), Color("#4c7880"))
	canvas.draw_rect(Rect2(point + Vector2(3, 3), Vector2(2, 6)), PAINT)
	canvas.draw_rect(Rect2(point + Vector2(5, 3), Vector2(3, 1)), PAINT)
	canvas.draw_rect(Rect2(point + Vector2(5, 6), Vector2(3, 1)), PAINT)
	canvas.draw_rect(Rect2(point + Vector2(8, 4), Vector2(1, 2)), PAINT)

static func planter(canvas: CanvasItem, point: Vector2) -> void:
	canvas.draw_rect(Rect2(point + Vector2(2, 3), Vector2(27, 14)), Color("#45533a"))
	canvas.draw_rect(Rect2(point, Vector2(27, 14)), KERB)
	canvas.draw_rect(Rect2(point + Vector2(2, 2), Vector2(23, 10)), Color("#596f43"))
	for index in range(5):
		var plant := point + Vector2(3 + index * 4, 4 + (index % 2) * 2)
		canvas.draw_rect(Rect2(plant, Vector2(3, 4)), Color("#88a253"))
		canvas.draw_rect(Rect2(plant, Vector2(2, 2)), Color("#e5b975") if index % 2 == 0 else Color("#d78b78"))
