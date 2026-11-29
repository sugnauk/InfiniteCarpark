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

	var fresh := Economy.new()
	fresh.cash = 1000000.0
	check(fresh.invest("sign") and fresh.sign_message == "painted", "Sign investment progresses to the next tier")
	check(fresh.demand(false) == 4.0 and fresh.demand(true) == 10.0, "Handheld upgrade changes active demand only")
	check(fresh.invest("billboard") and fresh.demand(false) == 6.0, "Billboard changes passive demand")
	check(fresh.invest("campaign"), "Local campaign starts")
	var campaign_time := fresh.campaign_remaining
	var campaign_offline := fresh.offline_report(20.0)
	check(fresh.campaign_remaining == campaign_time and is_equal_approx(campaign_offline.customers, 0.1), "Offline time never spends a campaign or uses its demand")
	fresh.advance(campaign_time + 1.0, false)
	check(fresh.campaign_remaining == 0.0 and fresh.demand(false) == 6.0, "Campaign expires at the foreground boundary")
	check(not fresh.invest("billboard"), "Repeating a unique investment does not debit")
	var report_model := Economy.new()
	var receipt := report_model.offline_report(28800.0)
	check(is_equal_approx(receipt.customers, 96.0) and receipt.abandoned == 6, "Receipt counts productive visits and new abandoned vehicles")
	var automated := Economy.new()
	automated.cash = 50000.0
	check(automated.invest("recovery"), "Tow truck is purchasable")
	var managed := automated.offline_report(86400.0)
	var manual := Economy.new().offline_report(86400.0)
	check(managed.recovered > 0 and managed.earnings > manual.earnings, "Automated towing improves long absences")
	check(manual.congestion_at >= 0.0, "Offline report records first congestion boundary")
	var resumed_recovery := Economy.new()
	resumed_recovery.restore(automated.snapshot())
	check(resumed_recovery.recovery_level == 1 and resumed_recovery.lifetime_recovered == automated.lifetime_recovered, "Automation and lifetime metrics persist")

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
	station._set_visible(false)
	station.economy = Economy.new()
	check(not station.hold.active, "Hiding clears toggle too")
	station.offline_since = Time.get_unix_time_from_system() - 28800.0
	station.settled_at = station.offline_since
	station._save_station()
	var resumed = load("res://main.tscn").instantiate()
	root.add_child(resumed)
	check(not resumed.hold.active and roundi(resumed.receipt_metrics.earnings) == 18720, "Refresh credits the passive eight-hour receipt")
	var before_reload: float = resumed.settled_at
	var reloaded = load("res://main.tscn").instantiate()
	root.add_child(reloaded)
	var live_trading_tolerance := 1.0 + (Time.get_unix_time_from_system() - before_reload) * 780.0 / 60.0
	check(absf(reloaded.economy.cash - resumed.economy.cash) <= live_trading_tolerance and roundi(reloaded.receipt_metrics.earnings) == 18720, "Reload preserves the original receipt without crediting it again")
	check(reloaded.blocked_bays.size() == 6, "Six bay assignments persist")
	var before_tow: float = reloaded.economy.cash
	reloaded._tow()
	check(reloaded.economy.connected_bays() == 12 and reloaded.economy.cash >= before_tow, "Free towing restores capacity without a debit")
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
	reloaded.economy.cash = 100000.0
	reloaded._select_build("fast_food")
	reloaded._edit(Vector2i(12, 2))
	check(is_equal_approx(reloaded.economy.earnings(false), 1565.60), "Connected Cluck Lane serves food")
	reloaded._select_build("luxury")
	reloaded._edit(Vector2i(0, 2))
	check(is_equal_approx(reloaded.economy.earnings(false), 1997.60), "Connected atelier earns luxury sales")
	var reopened = load("res://main.tscn").instantiate()
	root.add_child(reopened)
	check(reopened.economy.levels.fast_food == 1 and reopened.economy.levels.luxury == 1, "New shop types survive save/reload")
	check(is_equal_approx(reopened.economy.earnings(false), 1997.60), "Reopened shops retain connected capacity")
	var phone = preload("res://phone_layout.gd")
	check(phone.portrait_size(Vector2i(390, 844)) == phone.SIZE, "Phone selects portrait layout")
	check(phone.portrait_size(Vector2i(844, 390)) == Vector2i(1100, 680), "Rotation selects landscape layout")
	reopened.portrait = true
	reopened._set_page(false, true)
	reopened._select_build("road")
	var tile := Vector2i(15, 2)
	var screen_point: Vector2 = phone.GRID.position + (Vector2(tile) + Vector2(0.5, 0.5)) * 25
	reopened._phone_map_input(screen_point)
	check(reopened.selected_tile == tile and not reopened.layout.roads.has(tile), "A phone tap selects without purchasing")
	reopened._confirm_tile()
	check(reopened.layout.roads.has(tile), "Confirm commits a phone placement")
	reopened._request_purchase("field")
	check(not reopened.layout.field_owned, "Selecting the field shows a quote without purchasing")
	reopened._confirm_tile()
	check(reopened.layout.field_owned and reopened.phone_plot == 1, "Confirm buys and displays the field")
	reopened.economy.cash = 100000.0
	reopened._invest("recovery")
	reopened._settle(24 * 3600.0)
	check(reopened.blocked_bays.size() == reopened.economy.abandoned, "Recovery and abandonment reconcile physical bay assignments")
	check(reopened.receipt_metrics.recovered > 0, "Receipt records tows performed while away")
	var before_preview: float = reopened.economy.cash
	reopened._select_investment("billboard")
	check(not reopened.economy.billboard and reopened.economy.cash == before_preview, "Preview never charges for an investment")
	reopened._select_investment("billboard")
	check(reopened.economy.billboard, "Second press commits the quoted investment")

	var spinner = preload("res://spinner_performance.gd")
	check([spinner.trick_index(0.3), spinner.trick_index(2.0), spinner.trick_index(4.0), spinner.trick_index(6.0)] == [0, 1, 2, 3], "Spinner routine cycles through all four tricks")
	reopened.portrait = false
	reopened._set_page(false, true)
	reopened._open_shop()
	var balance: float = reopened.economy.cash
	check(reopened.shop.visible and reopened.shop.entries.size() > 35, "Shop includes the whole build inventory")
	reopened.shop._switch_category(4)
	check(reopened.shop.card_items.all(func(item): return item.group == "Site"), "Category filter limits the build cards")
	reopened.shop.search.text = "Wildflower"
	reopened.shop._rebuild()
	check(reopened.shop.card_items.size() == 1 and reopened.shop.selected.key == "garden_decor", "Search selects the matching build")
	reopened._choose_shop_item("garden_decor")
	check(reopened.economy.cash == balance and not reopened.shop.visible, "Shop selection queues placement without charging")
	var planned := Vector2i(15, 11)
	reopened._pick_map_tile(planned)
	check(reopened.layout.lot_index(planned) < 0 and reopened._can_confirm(), "Desktop tile preview does not build automatically")
	reopened._confirm_tile()
	check(reopened.layout.lot_index(planned) >= 0, "Confirmed placement adds the selected item")
	print("Motorway Tycoon acceptance failures: ", failures)
	quit(1 if failures else 0)
