extends RefCounted

const NORTH := Vector2i.UP
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const FOOTPRINTS := {
	"fuel": Vector2i(4, 3), "parking": Vector2i(2, 2),
	"coffee": Vector2i(2, 2), "groceries": Vector2i(3, 3),
}
const ROAD_COST := 200
const FIELD_COST := 24000

var field_owned := false
var roads := {}
var lots: Array[Dictionary] = []

func _init() -> void:
	for x in range(16):
		roads[Vector2i(x, 1)] = true
	for y in range(2, 11):
		roads[Vector2i(4, y)] = true
	for x in range(5, 15):
		roads[Vector2i(x, 5)] = true
	lots.append({"type": "fuel", "tile": Vector2i(5, 2), "rotation": 0})
	for x in [6, 8, 10]:
		lots.append({"type": "parking", "tile": Vector2i(x, 6), "rotation": 0})

func footprint(type: String, tile: Vector2i, rotation: int) -> Rect2i:
	var size: Vector2i = FOOTPRINTS.get(type, Vector2i.ONE)
	return Rect2i(tile, Vector2i(size.y, size.x) if rotation % 2 else size)

func zone() -> Rect2i:
	return Rect2i(0, 0, 32 if field_owned else 16, 16)

func lot_index(tile: Vector2i) -> int:
	for i in range(lots.size()):
		var lot := lots[i]
		if footprint(lot.type, lot.tile, lot.rotation).has_point(tile):
			return i
	return -1

func can_place(type: String, tile: Vector2i, rotation: int) -> bool:
	var area := footprint(type, tile, rotation)
	if not zone().encloses(area):
		return false
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var point := Vector2i(x, y)
			if roads.has(point) or lot_index(point) != -1:
				return false
	return true

func connections() -> Dictionary:
	var reached := {}
	var entrance := Vector2i(0, 1)
	if not roads.has(entrance):
		return reached
	var queue: Array[Vector2i] = [entrance]
	reached[entrance] = true
	var index := 0
	while index < queue.size():
		var point := queue[index]
		index += 1
		for step: Vector2i in DIRECTIONS:
			var next: Vector2i = point + step
			if roads.has(next) and not reached.has(next):
				reached[next] = true
				queue.append(next)
	return reached

func connected(lot: Dictionary, reached: Dictionary) -> bool:
	var area := footprint(lot.type, lot.tile, lot.rotation)
	var direction: Vector2i = DIRECTIONS[lot.rotation]
	var horizontal := direction.x == 0
	var length := area.size.x if horizontal else area.size.y
	for i in range(length):
		var offset := Vector2i(i, -1 if direction.y < 0 else area.size.y) if horizontal else Vector2i(-1 if direction.x < 0 else area.size.x, i)
		if reached.has(area.position + offset):
			return true
	return false

func snapshot() -> Dictionary:
	var tiles := []
	for point: Vector2i in roads:
		tiles.append([point.x, point.y])
	var saved_lots := []
	for lot in lots:
		saved_lots.append([lot.type, lot.tile.x, lot.tile.y, lot.rotation])
	return {"field": field_owned, "roads": tiles, "lots": saved_lots}

func restore(data: Dictionary) -> void:
	if not data.has("roads") or not data.has("lots"):
		return
	field_owned = bool(data.get("field", false))
	roads.clear()
	lots.clear()
	for entry in data.roads:
		var point := Vector2i(int(entry[0]), int(entry[1]))
		if zone().has_point(point):
			roads[point] = true
	for entry in data.lots:
		var type := str(entry[0])
		var tile := Vector2i(int(entry[1]), int(entry[2]))
		var rotation := posmod(int(entry[3]), 4)
		if FOOTPRINTS.has(type) and can_place(type, tile, rotation):
			lots.append({"type": type, "tile": tile, "rotation": rotation})
