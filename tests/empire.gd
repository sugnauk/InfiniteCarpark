extends SceneTree

const Economy = preload("res://economy.gd")
const Layout = preload("res://layout.gd")
const Data = preload("res://development.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func place(station, kind: String, tile: Vector2i, facing: int = 0) -> void:
	station._select_build(kind)
	station.facing = facing
	station._edit(tile)

func finish(station, tile: Vector2i) -> void:
	station._cancel_placement()
	station._edit(tile)
	for phase in Data.PROJECT_PHASES:
		station._fund_project()

func _run() -> void:
	var station = load("res://main.tscn").instantiate()
	root.add_child(station)
	station.economy.cash = 100000000.0
	place(station, "coffee", Vector2i(10, 2))
	place(station, "ev", Vector2i(12, 2))
	check(station.economy.charging_bays == 2 and station.economy.charging_arrivals() > 1.0, "Connected charger generates its own visits")
	check(station.economy.forecast(false).sales.coffee.sold > 2.4, "Cafe near chargers gains trade")
	place(station, "luxury", Vector2i(0, 2))
	var before: float = station.economy.forecast(false).sales.luxury.earnings
	place(station, "premium", Vector2i(2, 5), 1)
	check(station.economy.forecast(false).sales.luxury.earnings > before, "Connected premium parking helps a nearby boutique")
	station._cancel_placement()
	station._edit(Vector2i(10, 2))
	var capacity: float = station.economy.facility_capacity("coffee")
	station._upgrade_lot()
	check(station.economy.facility_capacity("coffee") == capacity, "Upgrade preview preserves capacity and cash")
	station._upgrade_lot()
	station._close_catalogue()
	check(station.economy.facility_capacity("coffee") > capacity, "Second tier upgrades operating capacity")

	station._buy_field()
	station._buy_field()
	check(station.layout.plot_count == 3 and station.layout.zone().size.x == 48, "Expandable plots go beyond the original field")
	for x in range(16, 48):
		station.layout.roads[Vector2i(x, 1)] = true
	station._sync_layout()
	place(station, "hgv_bays", Vector2i(16, 2))
	place(station, "warehouse", Vector2i(20, 2))
	place(station, "fleet", Vector2i(25, 2))
	check(station.economy.freight_ready() and station.economy.commercial_arrivals() > 0, "Dedicated bays support the logistics loop")
	check(station.economy.portfolio_buy("freight"), "Qualified freight contract can be signed")

	place(station, "headquarters", Vector2i(32, 2))
	check(station.economy.portfolio_cost("network") < 0, "An unfinished project does not unlock satellites")
	finish(station, Vector2i(32, 2))
	check(station.economy.connected_types.get("headquarters", 0) == 1, "Final stage opens headquarters")
	check(station.economy.portfolio_buy("network"), "Headquarters unlocks an automated satellite")
	for mode in range(3):
		check(station.economy.portfolio_buy("ownership", "coffee"), "Retail ownership advances one model")
	check(station.economy.ownership.coffee == 3, "Corporate acquisition completes")
	place(station, "interchange", Vector2i(41, 2))
	finish(station, Vector2i(41, 2))
	check(station.economy.general_road_capacity > 12.0, "Open interchange expands road throughput")
	check(station.economy.valuation() > station.economy.cash, "Valuation includes operating assets")
	check(station.economy.daily_customers() < 10000.0, "Daily milestone measures served traffic")
	station.economy.advance(3600.0, false)
	check(not station.economy.discoveries.is_empty(), "Vehicle catalogue tracks real economic visits")
	check(station.economy.daily_customers() > 0.0, "Visits populate the rolling day")
	for x in range(16, 24):
		station.layout.roads[Vector2i(x, 5)] = true
	for y in range(1, 6):
		station.layout.roads[Vector2i(19, y)] = true
	station._sync_layout()
	place(station, "multistorey", Vector2i(20, 6))
	station._cancel_placement()
	station._edit(Vector2i(20, 6))
	var parking_before: int = station.economy.bays
	for stage in range(3):
		station._fund_project()
	check(station.economy.bays == parking_before + 12 and station.economy.completed_projects == 2, "A phased car park opens its first wing without granting completion")
	station._close_catalogue()
	station._save_station()
	var reopened = load("res://main.tscn").instantiate()
	root.add_child(reopened)
	check(reopened.layout.plot_count == 3 and reopened.economy.completed_projects == 2, "Expanded land and project stages survive reload")
	check(reopened.economy.network_sites == 1 and reopened.economy.ownership.coffee == 3, "Portfolio survives reload")
	check(reopened.economy.freight_contract and not reopened.economy.discoveries.is_empty(), "Contracts and discoveries survive reload")
	check(reopened.economy.bays == parking_before + 12, "Partial parking capacity persists through save and reload")

	for chunks in [16, 64, 256]:
		var site := Layout.new()
		site.plot_count = chunks
		for x in range(16, chunks * 16):
			site.roads[Vector2i(x, 1)] = true
		for index in range(1, chunks):
			site.lots.append({"type": "ev", "tile": Vector2i(index * 16, 2), "rotation": 0})
			site.lots.append({"type": "coffee", "tile": Vector2i(index * 16 + 4, 2), "rotation": 0})
			site.lots.append({"type": "parking", "tile": Vector2i(index * 16 + 7, 2), "rotation": 0})
		var start := Time.get_ticks_usec()
		var restored := Layout.new()
		restored.restore(site.snapshot())
		var model := Economy.new()
		station._apply_layout(model, restored)
		check(restored.plot_count == chunks and model.charging_bays == (chunks - 1) * 2, "Stress layout connects all developed chunks")
		print("%d plots, %d lots: snapshot + restore + topology in %.2fms" % [chunks, restored.lots.size(), (Time.get_ticks_usec() - start) / 1000.0])
	print("Motorway Tycoon empire failures: ", failures)
	quit(1 if failures else 0)
