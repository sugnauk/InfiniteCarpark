extends RefCounted

const D = preload("res://development.gd")
const NORTH := Vector2i.UP
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const FOOTPRINTS := {
	"fuel": Vector2i(4, 3), "parking": Vector2i(2, 2),
	"coffee": Vector2i(2, 2), "groceries": Vector2i(3, 3),
	"fast_food": Vector2i(3, 2), "luxury": Vector2i(4, 3),
	"ev": Vector2i(3, 2), "premium": Vector2i(2, 2),
}
const PARKING_TYPES := ["parking", "premium"]
const ROAD_COST := 200
const FIELD_COST := 24000

var plot_count := 1
var field_owned: bool:
	get: return plot_count > 1
	set(value): plot_count = maxi(2, plot_count) if value else 1
var world_seed := 61823
var _cached_reach := {}
var _reach_valid := false
var _occupied := {}
var _lots_valid := false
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
	var size: Vector2i = FOOTPRINTS.get(type, D.CATALOGUE.get(type, {}).get("footprint", Vector2i.ONE))
	return Rect2i(tile, Vector2i(size.y, size.x) if rotation % 2 else size)

func zone() -> Rect2i:
	return Rect2i(0, 0, plot_count * 16, 16)

func lot_index(tile: Vector2i) -> int:
	if not _lots_valid:
		_occupied.clear()
		for index in range(lots.size()):
			_index_lot(index)
		_lots_valid = true
	return int(_occupied.get(tile, -1))

func _index_lot(index: int) -> void:
	var lot := lots[index]
	var area := footprint(lot.type, lot.tile, lot.rotation)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			_occupied[Vector2i(x, y)] = index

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

func invalidate() -> void:
	_reach_valid = false
	_lots_valid = false

func connections() -> Dictionary:
	if _reach_valid:
		return _cached_reach
	_cached_reach = _find_connections()
	_reach_valid = true
	return _cached_reach

func _find_connections() -> Dictionary:
	var reached := {}
	var entrance := Vector2i(0, 1)
	var queue: Array[Vector2i] = []
	if roads.has(entrance):
		queue.append(entrance)
		reached[entrance] = true
	for lot in lots:
		if lot.type == "interchange" and D.phase_ready(lot):
			for tile in frontage_tiles(lot):
				if roads.has(tile) and not reached.has(tile):
					queue.append(tile)
					reached[tile] = true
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
	for tile in frontage_tiles(lot):
		if reached.has(tile):
			return true
	return false

func frontage_tiles(lot: Dictionary) -> Array[Vector2i]:
	var area := footprint(lot.type, lot.tile, lot.rotation)
	var direction: Vector2i = DIRECTIONS[lot.rotation]
	var horizontal := direction.x == 0
	var length := area.size.x if horizontal else area.size.y
	var tiles: Array[Vector2i] = []
	for i in range(length):
		var offset := Vector2i(i, -1 if direction.y < 0 else area.size.y) if horizontal else Vector2i(-1 if direction.x < 0 else area.size.x, i)
		tiles.append(area.position + offset)
	return tiles

func snapshot() -> Dictionary:
	var tiles := []
	for point: Vector2i in roads:
		tiles.append([point.x, point.y])
	var saved_lots := []
	for lot in lots:
		saved_lots.append([lot.type, lot.tile.x, lot.tile.y, lot.rotation, lot.get("phase", 0), lot.get("tier", 1)])
	return {"field": field_owned, "plots": plot_count, "seed": world_seed, "roads": tiles, "lots": saved_lots}

func restore(data: Dictionary) -> void:
	if not data.has("roads") or not data.has("lots"):
		return
	plot_count = maxi(1, int(data.get("plots", 2 if data.get("field", false) else 1)))
	world_seed = int(data.get("seed", world_seed))
	invalidate()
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
		if (FOOTPRINTS.has(type) or D.CATALOGUE.has(type)) and can_place(type, tile, rotation):
			lots.append({"type": type, "tile": tile, "rotation": rotation, "phase": clampi(int(entry[4]), 0, D.PROJECT_PHASES.size()) if entry.size() > 4 else 0, "tier": clampi(int(entry[5]), 1, D.UPGRADES.size()) if entry.size() > 5 else 1})
			_index_lot(lots.size() - 1)

# Edge-to-edge gap in tiles. Buildings across a one-tile road can collaborate.
func gap_between(first: Dictionary, second: Dictionary) -> int:
	var a := footprint(first.type, first.tile, first.rotation)
	var b := footprint(second.type, second.tile, second.rotation)
	var dx := maxi(0, maxi(a.position.x - b.end.x, b.position.x - a.end.x))
	var dy := maxi(0, maxi(a.position.y - b.end.y, b.position.y - a.end.y))
	return dx + dy


func land_cost() -> int:
	return roundi(FIELD_COST * (1.0 + sqrt(float(plot_count - 1)) * 0.6))

func terrain_colour(plot: int) -> Color:
	var colours := [Color("#718055"), Color("#7c855a"), Color("#697b58"), Color("#898359"), Color("#687f67")]
	return colours[posmod(hash(Vector2i(world_seed, plot)), colours.size())]
