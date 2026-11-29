extends SceneTree

const Economy = preload("res://economy.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func _run() -> void:
	var model := Economy.new()
	var active := Economy.new()
	check(is_equal_approx(model.earnings(false), 780.0), "Passive rate is £7.80/min")
	check(is_equal_approx(model.earnings(true), 1200.0), "Active rate is £12/min")
	model.advance(30.0, false)
	active.advance(30.0, true)
	check(is_equal_approx(active.cash - model.cash, 210.0), "A 30-second hold adds £2.10")
	model.advance(210.0, false)
	check(model.buy("fuel") and model.levels.fuel == 2, "Four passive minutes fund the pump")
	model = Economy.new()
	model.bays = 3
	check(is_equal_approx(model.earnings(false), 780.0) and is_equal_approx(model.earnings(true), 780.0), "Three bays cap both states")
	check(model.constraint().contains("Parking"), "Parking constraint is reported")
	model.bays = 0
	check(model.earnings(false) == 0 and model.earnings(true) == 0 and model.constraint().contains("bays"), "Zero bays close both states")
	model.exit_open = false
	check(model.constraint() == "Exit blocked", "Blocked exit is reported")

	model = Economy.new()
	check(is_equal_approx(model.settle_offline(28800.0), 18720.0), "Overnight settlement is £187.20")
	check(model.abandoned == 6 and is_equal_approx(model.abandonment_progress, 0.4), "Overnight abandonment is 6.4")
	model.settle_offline(25200.0)
	check(model.connected_bays() == 0 and model.earnings(false) == 0, "15-hour closure")

	var station = load("res://main.tscn").instantiate()
	root.add_child(station)
	station.has_focus = true
	station._pointer(Vector2(750, 520), "touch0", true, false)
	station._spin_input("key", true)
	station._pointer(Vector2(100, 100), "touch0", false, false)
	check(station.hold.active, "Overlapping input keeps one hold")
	await create_timer(2.0).timeout
	station._advance()
	check(station.cars.any(func(car): return car.visit), "First visitor responds within seconds")
	station._spin_input("key", false)
	check(not station.hold.active and station.cars.any(func(car): return car.visit), "Releasing preserves committed arrivals")
	station._pointer(Vector2(750, 520), "touch0", true, false)
	station._pointer(Vector2.ZERO, "touch0", false, true)
	check(not station.hold.active, "Touch cancellation lowers sign")
	station._spin_input("key", true)
	station._change_mode()
	station._pointer(Vector2(750, 520), "mouse", true, false)
	check(not station.hold.active, "Construction cancels hold and ignores sign area")
	station._change_mode()
	station._spin_input("key", true)
	station._settings()
	check(not station.hold.active, "Opening settings lowers sign")
	station._settings()
	station._spin_input("key", true)
	station._browser_event(["blur"])
	check(not station.hold.active, "Blur lowers sign")
	station._browser_event(["focus"])
	station.hold.toggle = true
	station._spin_input("key", true)
	station._spin_input("key", false)
	check(station.hold.active, "Toggle stays active on release")
	station.economy = Economy.new()
	station._set_visible(false)
	check(not station.hold.active, "Hiding clears toggle too")
	station.offline_since = Time.get_unix_time_from_system() - 28800.0
	station.settled_at = station.offline_since
	station._save_station()
	var resumed = load("res://main.tscn").instantiate()
	root.add_child(resumed)
	check(not resumed.hold.active and roundi(resumed.economy.cash) == 24720, "Refresh settles at passive rate")
	var reloaded = load("res://main.tscn").instantiate()
	root.add_child(reloaded)
	check(roundi(reloaded.economy.cash) == 24720, "Reload does not settle the same absence twice")
	check(reloaded.blocked_bays.size() == 6, "Six bay assignments persist")
	reloaded._tow()
	check(reloaded.economy.connected_bays() == 12 and roundi(reloaded.economy.cash) == 24720, "Free towing restores capacity")
	reloaded._select_build("remove")
	reloaded._edit(Vector2i(8, 1))
	check(reloaded.economy.earnings(false) == 0, "Removing the connected exit route stops sales")
	reloaded._select_build("road")
	reloaded._edit(Vector2i(8, 1))
	check(is_equal_approx(reloaded.economy.earnings(false), 780.0), "Rebuilding a connection restores sales")
	reloaded._select_build("coffee")
	reloaded._edit(Vector2i(10, 2))
	check(is_equal_approx(reloaded.economy.earnings(false), 1140.0), "Connected coffee raises passive sales")
	var paid: float = reloaded.economy.cash
	reloaded._select_build("coffee")
	reloaded._edit(Vector2i(10, 2))
	check(is_equal_approx(reloaded.economy.cash, paid), "Overlapping placement does not debit")
	print("Motorway Tycoon acceptance failures: ", failures)
	quit(1 if failures else 0)
