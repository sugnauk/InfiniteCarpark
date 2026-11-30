extends RefCounted

signal vehicle_abandoned
signal vehicles_recovered(connected: int, disconnected: int)
signal customer_arrived(visit: Dictionary)
signal sale_completed(visit_id: int, business: String, cents: int)
signal payout_paid(cents: int)

const B = preload("res://balance.gd")
const D = preload("res://development.gd")

var cash := float(B.START_CENTS)
var bays := B.START_BAYS
var abandoned := 0
var disconnected_abandoned := 0
var abandonment_progress := 0.0
var entrance_open := true
var exit_open := true
var levels := {}
var sign_message := "petrol"
var road_connected := true
var connected_capacity := {}
var charging_bays := 0
var general_road_capacity := D.STARTER_ROAD_CAPACITY
var motorway_pull := 0.0
var destination_pull := 0.0
var local_bonuses := {}
var district_scores := {}
var family_bays_free := 0
var automated_bays := 0
var freight_bays_free := 0
var coach_bays_free := 0
var volunteer_staff := false
var outfit := 0
var awarded_rank := 0
var achievement_records := {}
var rolling_visits: Array[float] = [0.0]
var current_hour_seconds := 0.0
var businesses := B.FACILITIES.duplicate()
var connected_types := {}
var reputation := {}
var freight_contract := false
var network_sites := 0
var research := false
var ownership := {}
var discoveries := {}
var event_progress := 0.0
var peak_foreground_rate := 0.0
var completed_projects := 0
var completed_landmark_types := {}
var cafe_charging_capacity := 0.0
var luxury_premium_capacity := 0.0
var recovery_level := 0
var recovery_seconds := 0.0
var billboard := false
var campaign_remaining := 0.0
var lifetime_revenue := 0.0
var lifetime_customers := 0.0
var lifetime_recovered := 0
var visits: Array[Dictionary] = []
var next_visit_id := 0
var arrival_progress := {"motorist": 0.78}
var offline_arrival_progress := {}
var arrival_baskets := {}
var offline_arrival_baskets := {}
var purchase_progress := {}
var offline_purchase_progress := {}
var network_order_progress := 0.0
var offline_network_order_progress := 0.0
var minute_seconds := 0.0
var minute_cars := 0
var last_minute_cars := -1
var minute_income := 0

func _init() -> void:
	for kind: String in D.CATALOGUE:
		if D.CATALOGUE[kind].has("capacity"):
			businesses[kind] = D.CATALOGUE[kind]
	for key in businesses:
		levels[key] = 1 if key == "fuel" else 0

func connected_bays() -> int:
	return maxi(0, bays - abandoned + disconnected_abandoned)

func motorist_demand(spinning: bool, campaign_active: bool = true) -> float:
	var total := B.PASSIVE_DEMAND + (D.STAFF_DEMAND if volunteer_staff else 0.0) + motorway_pull + destination_pull + (B.BILLBOARD_DEMAND if billboard else 0.0)
	if campaign_active and event_active():
		total += D.EVENT_DEMAND
		if connected_types.get("cinema", 0) > 0 or connected_types.get("cinema_complex", 0) > 0:
			total += 1.25
	if campaign_active and campaign_remaining > 0.0:
		total += float(B.CAMPAIGN.demand)
	if not campaign_active:
		total += minf(4.0, int(connected_types.get("hotel", 0)) * 0.65 + int(connected_types.get("grand_hotel", 0)) * 1.3)
	if spinning:
		total += float(B.SIGNS[sign_message].extra_demand)
	return total

func _access_open() -> bool:
	return entrance_open and exit_open and road_connected

func motorist_arrivals(spinning: bool, campaign_active: bool = true) -> float:
	if not _access_open():
		return 0.0
	var road_free := maxf(0.0, general_road_capacity - charging_arrivals() - commercial_arrivals())
	return minf(motorist_demand(spinning, campaign_active), minf(maxi(0, connected_bays() - freight_bays_free - coach_bays_free) * B.ADMISSIONS_PER_BAY, road_free))

func commercial_arrivals() -> float:
	if not _access_open():
		return 0.0
	var freight := minf(1.6, freight_bays_free * 0.55)
	var coaches := minf(1.4, coach_bays_free * 0.32)
	return minf(maxf(0.0, general_road_capacity - charging_arrivals()), freight + coaches)

func charging_arrivals() -> float:
	if not _access_open():
		return 0.0
	return minf(B.EV_DEMAND, minf(general_road_capacity, minf(charging_bays * B.EV_SESSIONS_PER_BAY, facility_capacity("ev"))))

func demand(spinning: bool, campaign_active: bool = true) -> float:
	return motorist_demand(spinning, campaign_active) + (B.EV_DEMAND if charging_bays > 0 else 0.0) + commercial_arrivals()

func admissions(spinning: bool, campaign_active: bool = true) -> float:
	return motorist_arrivals(spinning, campaign_active) + charging_arrivals() + commercial_arrivals()

func commuter_share(campaign_active: bool = true) -> float:
	return 0.5 + (B.COMMUTER_CAMPAIGN_BIAS if campaign_active and campaign_remaining > 0.0 else 0.0)

func _business_sales(key: String, motorists: float, charging: float, campaign_active: bool, requested_only: bool = false, visitor: String = "") -> float:
	var item: Dictionary = businesses[key]
	var capacity := facility_capacity(key)
	if key == "ev":
		return charging if visitor in ["", "ev"] else 0.0
	var mix := 2.0 * commuter_share(campaign_active) - 1.0
	var requested := motorists * (float(item.share) + float(B.COMMUTER_PREFERENCES.get(key, 0.0)) * mix + float(local_bonuses.get(key, 0.0)))
	if key in ["hotel", "grand_hotel"] and not campaign_active:
		requested += minf(motorists * 0.12, float(connected_types.get(key, 0)) * 0.6)
	if key in ["groceries", "fast_food", "cinema", "theme_park"] and family_bays_free > 0:
		requested += minf(motorists * 0.04, family_bays_free * 0.08)
	var commercial_requested := 0.0
	if key in ["fuel", "fast_food", "warehouse", "fleet", "cinema", "cinema_complex", "convention"]:
		commercial_requested = commercial_arrivals() * (0.62 if key in ["warehouse", "fleet"] else 0.32)
		requested += commercial_requested
	var fulfilled := minf(requested, capacity)
	var commercial_sales := fulfilled * commercial_requested / requested if requested > 0.0 else 0.0
	var charging_sales := 0.0
	if key == "coffee":
		var base_cross_sales := charging * B.BASE_EV_SHARE
		var local_cross_sales := charging * (B.CAFE_EV_SHARE - B.BASE_EV_SHARE)
		requested += base_cross_sales + (local_cross_sales if cafe_charging_capacity > 0.0 else 0.0)
		charging_sales = minf(capacity - fulfilled, base_cross_sales)
		charging_sales += minf(capacity - fulfilled - charging_sales, minf(cafe_charging_capacity, local_cross_sales))
		fulfilled += charging_sales
	elif key == "luxury" and luxury_premium_capacity > 0.0:
		var uplift := motorists * B.PREMIUM_LUXURY_SHARE
		requested += uplift
		fulfilled += minf(capacity - fulfilled, minf(luxury_premium_capacity, uplift))
	if requested_only:
		return requested
	match visitor:
		"motorist": return maxf(0.0, fulfilled - commercial_sales - charging_sales)
		"commercial": return commercial_sales
		"ev": return charging_sales
	return fulfilled

func fuel_requested(spinning: bool) -> float:
	return _business_sales("fuel", motorist_arrivals(spinning), charging_arrivals(), true, true)

func facility_capacity(key: String) -> float:
	var facility: Dictionary = businesses[key]
	var capacity: float = levels[key] * float(facility.capacity)
	if key == "fuel" and levels.fuel > 1:
		capacity = float(facility.upgrade_capacity)
	return float(connected_capacity.get(key, capacity))

func forecast(spinning: bool, campaign_active: bool = true) -> Dictionary:
	var motorists := motorist_arrivals(spinning, campaign_active)
	var charging := charging_arrivals()
	var cents := 0.0
	var sales := {}
	for key in businesses:
		if levels[key] == 0:
			continue
		var result := _business_sales(key, motorists, charging, campaign_active)
		var net := _sales_income(key, result)
		sales[key] = {"sold": result, "capacity": facility_capacity(key), "requested": _business_sales(key, motorists, charging, campaign_active, true), "earnings": net}
		cents += net
	return {
		"demand": demand(spinning, campaign_active), "arrivals": motorists + charging + commercial_arrivals(), "earnings": cents + _enterprise_income(), "sales": sales,
		"destination": destination_pull, "road_capacity": general_road_capacity, "enterprise": _enterprise_income(),
		"commuters": motorists * commuter_share(campaign_active), "families": motorists * (1.0 - commuter_share(campaign_active)),
		"charging": charging, "commercial": commercial_arrivals(),
	}

func earnings(spinning: bool, campaign_active: bool = true) -> float:
	var motorists := motorist_arrivals(spinning, campaign_active)
	var charging := charging_arrivals()
	var cents := 0.0
	for key in businesses:
		if levels[key] > 0:
			cents += _sales_income(key, _business_sales(key, motorists, charging, campaign_active))
	return cents + _enterprise_income()

func _sales_income(key: String, sold: float) -> float:
	return sold * _sale_price(key)

func _sale_price(key: String) -> int:
	var mode := int(ownership.get(key, 0))
	var multiplier := [1.0, 0.70, D.FRANCHISE_MULTIPLIER, D.ACQUIRED_MULTIPLIER][mode] as float
	var net := float(businesses[key].net) * multiplier * (D.RESEARCH_MULTIPLIER if research else 1.0)
	if mode == 1:
		net += D.TENANT_NET
	if key == "warehouse" and freight_contract and freight_ready() and freight_bays_free > 0:
		net += D.FREIGHT_INCOME
	return roundi(net)

func _enterprise_income() -> float:
	var cents := 0.0
	for index in range(network_sites):
		cents += _network_sale_price(index)
	return cents

func _network_sale_price(index: int) -> int:
	return roundi(float(D.NETWORK_SITES[index].income) * (D.RESEARCH_MULTIPLIER if research else 1.0))

func freight_ready() -> bool:
	return connected_types.get("hgv_bays", 0) * 4 >= D.FLEET_THRESHOLD and connected_types.get("warehouse", 0) > 0 and connected_types.get("fleet", 0) > 0

func event_active() -> bool:
	return event_progress >= D.EVENT_PERIOD and fmod(event_progress, D.EVENT_PERIOD) < D.EVENT_LENGTH

func event_label() -> String:
	return D.EVENTS[posmod(floori(event_progress / D.EVENT_PERIOD) - 1, D.EVENTS.size())] if event_active() else ""

func _next_event_boundary(spinning: bool) -> float:
	var arrivals := admissions(spinning)
	if arrivals <= 0.0:
		return INF
	var offset := fmod(event_progress, D.EVENT_PERIOD)
	var target := D.EVENT_LENGTH if event_active() else D.EVENT_PERIOD
	return maxf(0.0001, (target - offset) * 60.0 / arrivals)

func _track_vehicles(before: float, after: float) -> void:
	var divisor := 360 if reputation.get("luxury", 0) > 0 else 480
	if sign_message == "illuminated":
		divisor -= 90
	var triggers := {"hatch": 1, "estate": 9, "classic": 46, "coach": 125, "supercar": divisor, "secret": 1800}
	for key: String in triggers:
		var threshold: int = triggers[key]
		if not discoveries.has(key) and floori(after / threshold) > floori(before / threshold):
			discoveries[key] = true

func portfolio_cost(action: String, brand: String = "") -> int:
	match action:
		"freight": return D.FREIGHT_COST if not freight_contract and freight_ready() else -1
		"network": return roundi(D.NETWORK_COST * (1.0 + sqrt(network_sites))) if connected_types.get("headquarters", 0) > 0 and network_sites < D.NETWORK_SITES.size() else -1
		"staff": return D.STAFF_COST if not volunteer_staff else -1
		"outfit": return 0
		"research": return D.RESEARCH_COST if prestige_level() >= 2 and not research else -1
		"ownership":
			if not businesses.has(brand) or facility_capacity(brand) <= 0:
				return -1
			match int(ownership.get(brand, 0)):
				0: return 0
				1: return D.FRANCHISE_COST
				2: return D.ACQUISITION_COST if connected_types.get("headquarters", 0) > 0 else -1
	return -1

func portfolio_buy(action: String, brand: String = "") -> bool:
	var cost := portfolio_cost(action, brand)
	if cost < 0 or cash < cost:
		return false
	cash -= cost
	match action:
		"freight": freight_contract = true
		"network": network_sites += 1
		"research": research = true
		"staff": volunteer_staff = true
		"outfit": outfit = (outfit + 1) % 3
		"ownership": ownership[brand] = int(ownership.get(brand, 0)) + 1
	return true

func valuation() -> float:
	var value := cash
	for key: String in businesses:
		if key != "fuel":
			value += int(levels[key]) * float(businesses[key].cost)
	return value + completed_projects * 250000.0 + network_sites * D.NETWORK_COST

func prestige_level() -> int:
	var level := 1 if lifetime_revenue >= 100000.0 and valuation() >= 275000.0 else 0
	if level == 1 and lifetime_customers >= 300.0 and completed_projects > 0 and connected_types.get("headquarters", 0) > 0:
		level = 2
	if level == 2 and network_sites >= 2 and ownership.values().has(3) and prestige_goals().values().count(true) >= 5:
		level = 3
	return maxi(level, awarded_rank)

func record_achievements() -> void:
	awarded_rank = prestige_level()
	for goal in prestige_goals():
		if prestige_goals()[goal]:
			achievement_records[goal] = true

func prestige_goals() -> Dictionary:
	return {
		"10,000 visits per day": daily_customers() >= 10000.0,
		"Complete the vehicle collection": discoveries.size() == D.VEHICLES.size(),
		"Open a landmark": completed_projects > 0,
		"Open every landmark": completed_landmark_types.size() == _project_categories(),
		"Acquire every business": ownership.values().count(3) == businesses.size(),
		"Run a freight contract": freight_contract and freight_ready(),
		"Acquire a retail brand": ownership.values().has(3),
		"Build a luxury district": reputation.get("luxury", 0) >= 3,
		"Run two satellite stations": network_sites >= 2,
		"Reach £50,000 valuation": valuation() >= 5000000.0,
	}

func constraint() -> String:
	if not exit_open:
		return "Exit blocked"
	if not entrance_open:
		return "Entrance blocked"
	if not road_connected:
		return "Road to exit disconnected"
	if connected_bays() == 0:
		return "No general bays · chargers still open" if charging_arrivals() > 0.0 else "No usable connected bays"
	var joined := admissions(true)
	if joined + 0.001 >= general_road_capacity and demand(true) > joined:
		return "Motorway access limits arrivals"
	if admissions(true) <= admissions(false):
		return "Parking limits both traffic rates"
	if earnings(true) <= earnings(false):
		return "Facilities are at sales capacity"
	if motorist_arrivals(true) < motorist_demand(true):
		return "Motorway access limits arrivals" if motorist_arrivals(true) + charging_arrivals() >= general_road_capacity else "Parking limits extra arrivals"
	return ""

func _project_categories() -> int:
	var count := 0
	for kind: String in D.CATALOGUE:
		if D.is_project(kind):
			count += 1
	return count

func _trade(seconds: float, spinning: bool, offline: bool, report: Dictionary) -> void:
	var productivity := B.OFFLINE_PRODUCTIVITY if offline else 1.0
	var minutes := seconds * productivity / 60.0
	var motorists := motorist_arrivals(spinning, not offline)
	var charging := charging_arrivals()
	var commercial := commercial_arrivals()
	var market := {"motorist": motorists, "ev": charging, "commercial": commercial}
	var phase := offline_arrival_progress if offline else arrival_progress
	var partial_baskets := offline_arrival_baskets if offline else arrival_baskets
	var arrivals: Array[Dictionary] = []
	for visitor: String in market:
		var rate := float(market[visitor])
		if rate <= 0.0:
			continue
		var start := float(phase.get(visitor, 0.0))
		var progress := start + rate * minutes
		var count := floori(progress + 0.000000001)
		var remainder := maxf(0.0, progress - count)
		phase[visitor] = remainder
		var shares := _purchase_shares(visitor, rate, motorists, charging, not offline)
		var first_basket := _arrival_basket(visitor, shares, partial_baskets, start, remainder, count)
		if count <= 0:
			continue
		if offline:
			_record_customers(count)
			var completed := {}
			for key: String in shares:
				completed[key] = float(first_basket[key]) + (count - 1) * float(shares[key])
			for purchase in _purchases(visitor, completed, offline_purchase_progress, 0.0):
				_credit_offline_sales(purchase.kind, purchase.cents, purchase.count, report)
		else:
			var gap := 60.0 / rate
			for index in range(count):
				arrivals.append({"at": clampf((1.0 + index - start) * gap, 0.0, seconds), "kind": visitor, "shares": first_basket if index == 0 else shares})
	if offline:
		_record_daily(seconds)
	else:
		arrivals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
		var cursor := 0.0
		for arrival in arrivals:
			var step := float(arrival.at) - cursor
			_finish_visits(step)
			_record_daily(step)
			_admit_visitor(arrival.kind, arrival.shares, spinning)
			cursor = arrival.at
		_finish_visits(seconds - cursor)
		_record_daily(seconds - cursor)
		var total_rate := motorists + charging + commercial
		event_progress += total_rate * minutes
		peak_foreground_rate = maxf(peak_foreground_rate, total_rate)
	_trade_network(minutes, offline, report)

func _arrival_basket(visitor: String, shares: Dictionary, partial_baskets: Dictionary, start: float, remainder: float, count: int) -> Dictionary:
	# Integrate purchase intent across the next arrival, even when the sign changes mid-approach.
	var previous: Dictionary = partial_baskets.get(visitor, {})
	var first_basket := {}
	var remaining_basket := {}
	for key: String in shares:
		var share := float(shares[key])
		var carried := float(previous.get(key, share * start if not partial_baskets.has(visitor) else 0.0))
		if count == 0:
			remaining_basket[key] = carried + share * (remainder - start)
		else:
			first_basket[key] = carried + share * (1.0 - start)
			remaining_basket[key] = share * remainder
	partial_baskets[visitor] = remaining_basket
	return first_basket

func _purchase_shares(visitor: String, rate: float, motorists: float, charging: float, campaign_active: bool) -> Dictionary:
	var shares := {}
	for key: String in levels:
		if levels[key] <= 0:
			continue
		var sales := _business_sales(key, motorists, charging, campaign_active, false, visitor)
		if sales > 0.0:
			shares[key] = clampf(sales / rate, 0.0, 1.0)
	return shares

func _purchases(visitor: String, shares: Dictionary, progress: Dictionary, starting_share: float) -> Array[Dictionary]:
	var basket: Array[Dictionary] = []
	if shares.is_empty():
		return basket
	if not progress.has(visitor):
		progress[visitor] = {}
	var carry: Dictionary = progress[visitor]
	for key: String in shares:
		# Carry only the fractional purchase chance forward to this class of customer.
		var accrued := float(carry.get(key, starting_share)) + float(shares[key])
		var sold := floori(accrued + 0.000000001)
		carry[key] = maxf(0.0, accrued - sold)
		if sold > 0:
			basket.append({"kind": key, "cents": _sale_price(key), "count": sold})
	return basket

func _record_customers(count: int) -> void:
	var prior := lifetime_customers
	lifetime_customers += count
	rolling_visits[rolling_visits.size() - 1] += count
	_track_vehicles(prior, lifetime_customers)

func _admit_visitor(visitor: String, shares: Dictionary, spinning: bool) -> void:
	var prior := discoveries.size()
	_record_customers(1)
	minute_cars += 1
	next_visit_id += 1
	var visit := {
		"id": next_visit_id, "kind": visitor, "responded": spinning,
		"vehicle": str(discoveries.keys().back()) if discoveries.size() > prior else "",
		"age": 0.0, "next_purchase": 0, "spent": 0,
		"basket": _purchases(visitor, shares, purchase_progress, 0.5),
	}
	visits.append(visit)
	customer_arrived.emit(visit)

static func sale_time(index: int, count: int) -> float:
	return lerpf(B.VISIT_PARKED_AT, B.VISIT_LEAVES_AT, float(index + 1) / (count + 1))

func _finish_visits(seconds: float, announce_sales := true) -> void:
	for visit in visits:
		visit.age = float(visit.age) + seconds
		var basket: Array = visit.basket
		while int(visit.next_purchase) < basket.size() and float(visit.age) >= sale_time(int(visit.next_purchase), basket.size()):
			var purchase: Dictionary = basket[visit.next_purchase]
			visit.next_purchase += 1
			visit.spent += int(purchase.cents)
			_queue_sale(visit.id, purchase.kind, purchase.cents, announce_sales)
	while not visits.is_empty() and float(visits[0].age) >= B.VISIT_ENDS_AT:
		visits.pop_front()

func _trade_network(minutes: float, offline: bool, report: Dictionary) -> void:
	if network_sites <= 0:
		return
	var progress := (offline_network_order_progress if offline else network_order_progress) + minutes
	var orders := floori(progress + 0.000000001)
	if offline:
		offline_network_order_progress = maxf(0.0, progress - orders)
	else:
		network_order_progress = maxf(0.0, progress - orders)
	if orders > 0:
		for index in range(network_sites):
			var price := _network_sale_price(index)
			if offline:
				_credit_offline_sales("enterprise", price, orders, report)
			else:
				_queue_sale(-1, "enterprise", price * orders)

func _queue_sale(visit_id: int, business: String, cents: int, announce := true) -> void:
	minute_income += cents
	if announce:
		sale_completed.emit(visit_id, business, cents)

func _credit_offline_sales(business: String, cents: int, count: int, report: Dictionary) -> void:
	var total := cents * count
	cash += total
	lifetime_revenue += total
	report.income[business] = int(report.income.get(business, 0)) + total
	report.sales[business] = int(report.sales.get(business, 0)) + count

func seconds_to_payout() -> float:
	var target := B.PAYOUT_SECONDS if minute_seconds < B.PAYOUT_SECONDS else B.TRADING_MINUTE
	return target - minute_seconds

func _pay_sales() -> void:
	var total := minute_income
	cash += total
	lifetime_revenue += total
	minute_income = 0
	payout_paid.emit(total)

func _record_daily(seconds: float) -> void:
	current_hour_seconds += seconds
	while current_hour_seconds >= 3600.0:
		current_hour_seconds -= 3600.0
		rolling_visits.append(0.0)
		if rolling_visits.size() > 25:
			rolling_visits.pop_front()

func daily_customers() -> float:
	var total := 0.0
	for count: float in rolling_visits:
		total += count
	if rolling_visits.size() == 25:
		total -= rolling_visits[0] * current_hour_seconds / 3600.0
	return total

func advance(seconds: float, spinning: bool) -> void:
	_run_intervals(maxf(0.0, seconds), spinning, false)

func settle_offline(seconds: float) -> float:
	return offline_report(seconds).earnings

func offline_report(seconds: float) -> Dictionary:
	var report := {
		"seconds": clampf(seconds, 0.0, B.MAX_OFFLINE_SECONDS), "earnings": 0.0, "customers": 0.0,
		"abandoned": 0, "recovered": 0, "congestion_at": -1.0, "income": {}, "sales": {},
	}
	var before_cash := cash
	var before_customers := lifetime_customers
	var prior_discoveries := discoveries.keys()
	_finish_visits(report.seconds, false)
	_run_intervals(report.seconds, false, true, report)
	report.earnings = cash - before_cash
	report.customers = lifetime_customers - before_customers
	report.discoveries = []
	for key in discoveries:
		if key not in prior_discoveries:
			report.discoveries.append(key)
	return report

func _run_intervals(seconds: float, spinning: bool, offline: bool, report := {}) -> void:
	var remaining := seconds
	var parking_assistance := minf(0.65, automated_bays * 0.0125)
	var abandonment_interval := 3600.0 / (B.ABANDONMENTS_PER_HOUR * (1.0 - parking_assistance))
	var shift := float(B.RECOVERY[recovery_level].hours) * 3600.0
	while remaining > 0.000001:
		var until_abandoned := INF
		if offline and connected_bays() > 0:
			until_abandoned = (1.0 - abandonment_progress) * abandonment_interval
		var until_recovery := maxf(0.0, shift - recovery_seconds) if shift > 0.0 and abandoned > 0 else INF
		var until_campaign := campaign_remaining if not offline and campaign_remaining > 0.0 else INF
		var until_event := _next_event_boundary(spinning) if not offline else INF
		var until_payout := seconds_to_payout() if not offline else INF
		var elapsed := minf(remaining, minf(until_event, minf(until_abandoned, minf(until_recovery, until_campaign))))
		elapsed = minf(elapsed, until_payout)
		if offline:
			elapsed = minf(elapsed, 3600.0 - current_hour_seconds)
		if offline and report.congestion_at < 0.0 and motorist_arrivals(false, false) < minf(motorist_demand(false, false), bays * B.ADMISSIONS_PER_BAY) and entrance_open and exit_open and road_connected:
			report.congestion_at = seconds - remaining
		_trade(elapsed, spinning, offline, report)
		remaining -= elapsed
		if not offline:
			campaign_remaining = maxf(0.0, campaign_remaining - elapsed)
			minute_seconds += elapsed
			if until_payout <= elapsed + 0.000000001:
				if minute_seconds >= B.TRADING_MINUTE - 0.000000001:
					last_minute_cars = minute_cars
					minute_cars = 0
					minute_seconds = 0.0
				else:
					minute_seconds = B.PAYOUT_SECONDS
				_pay_sales()
		if until_recovery != INF:
			recovery_seconds += elapsed
		if until_recovery <= elapsed:
			recovery_seconds = 0.0
			var cleared := _recover(int(B.RECOVERY[recovery_level].tow))
			if offline:
				report.recovered += cleared
		if until_abandoned != INF:
			if until_abandoned <= elapsed:
				abandoned += 1
				abandonment_progress = 0.0
				report.abandoned += 1
				vehicle_abandoned.emit()
			else:
				abandonment_progress += elapsed / abandonment_interval

func _recover(limit: int) -> int:
	var connected := mini(limit, maxi(0, abandoned - disconnected_abandoned))
	var disconnected := mini(limit - connected, disconnected_abandoned)
	var recovered := connected + disconnected
	abandoned -= recovered
	disconnected_abandoned -= disconnected
	lifetime_recovered += recovered
	if abandoned == 0:
		recovery_seconds = 0.0
	vehicles_recovered.emit(connected, disconnected)
	return recovered

func next_sign() -> String:
	var index := B.SIGN_ORDER.find(sign_message) + 1
	return str(B.SIGN_ORDER[index]) if index < B.SIGN_ORDER.size() else ""

func investment_cost(kind: String) -> int:
	match kind:
		"sign":
			var next := next_sign()
			return int(B.SIGNS[next].cost) if not next.is_empty() else -1
		"recovery":
			return int(B.RECOVERY[recovery_level + 1].cost) if recovery_level + 1 < B.RECOVERY.size() else -1
		"billboard":
			return -1 if billboard else B.BILLBOARD_COST
		"campaign":
			return int(B.CAMPAIGN.cost) if campaign_remaining <= 0.0 else -1
	return -1

func invest(kind: String) -> bool:
	var cost := investment_cost(kind)
	if cost < 0 or cash < cost:
		return false
	cash -= cost
	match kind:
		"sign": sign_message = next_sign()
		"recovery":
			recovery_level += 1
			recovery_seconds = 0.0
		"billboard": billboard = true
		"campaign": campaign_remaining = float(B.CAMPAIGN.duration)
	return true

func buy(key: String) -> bool:
	var cost := B.BAY_COST if key == "bay" else int(B.FACILITIES[key].cost) * maxi(1, levels[key])
	if cash + 0.000001 < cost:
		return false
	cash -= cost
	if key == "bay":
		bays += 1
	else:
		levels[key] += 1
	return true

func tow() -> bool:
	if abandoned == 0:
		return false
	_recover(abandoned)
	return true

func snapshot() -> Dictionary:
	return {
		"cash": str(floori(cash)), "carry": cash - floorf(cash), "bays": bays, "abandoned": abandoned, "progress": abandonment_progress,
		"entrance": entrance_open, "exit": exit_open, "levels": levels.duplicate(), "sign_message": sign_message,
		"recovery": recovery_level, "recovery_seconds": recovery_seconds, "billboard": billboard,
		"campaign_remaining": campaign_remaining, "lifetime_revenue": str(lifetime_revenue),
		"lifetime_customers": lifetime_customers, "lifetime_recovered": lifetime_recovered,
		"ownership": ownership.duplicate(), "freight": freight_contract, "network": network_sites, "research": research,
		"discoveries": discoveries.duplicate(), "event_progress": event_progress, "peak": peak_foreground_rate,
		"staff": volunteer_staff, "outfit": outfit, "rolling_visits": rolling_visits.duplicate(), "current_hour": current_hour_seconds, "awarded_rank": awarded_rank, "achievement_records": achievement_records.duplicate(),
		"visits": visits.duplicate(true), "next_visit_id": next_visit_id,
		"arrival_progress": arrival_progress.duplicate(), "offline_arrival_progress": offline_arrival_progress.duplicate(),
		"arrival_baskets": arrival_baskets.duplicate(true), "offline_arrival_baskets": offline_arrival_baskets.duplicate(true),
		"purchase_progress": purchase_progress.duplicate(true), "offline_purchase_progress": offline_purchase_progress.duplicate(true),
		"network_order_progress": network_order_progress, "offline_network_order_progress": offline_network_order_progress,
		"minute_seconds": minute_seconds, "minute_cars": minute_cars, "last_minute_cars": last_minute_cars, "minute_income": str(minute_income),
	}

func restore(data: Dictionary) -> void:
	cash = float(data.get("cash", cash)) + float(data.get("carry", 0.0))
	bays = int(data.get("bays", bays))
	abandoned = maxi(0, int(data.get("abandoned", 0)))
	abandonment_progress = clampf(float(data.get("progress", 0.0)), 0.0, 0.999999)
	entrance_open = bool(data.get("entrance", true))
	exit_open = bool(data.get("exit", true))
	for key in levels:
		levels[key] = maxi(0, int(data.get("levels", {}).get(key, levels[key])))
	recovery_level = clampi(int(data.get("recovery", 0)), 0, B.RECOVERY.size() - 1)
	recovery_seconds = clampf(float(data.get("recovery_seconds", 0)), 0.0, float(B.RECOVERY[recovery_level].hours) * 3600.0)
	billboard = bool(data.get("billboard", false))
	campaign_remaining = clampf(float(data.get("campaign_remaining", 0)), 0.0, float(B.CAMPAIGN.duration))
	lifetime_revenue = maxf(0.0, float(data.get("lifetime_revenue", 0)))
	lifetime_customers = maxf(0.0, float(data.get("lifetime_customers", 0)))
	lifetime_recovered = maxi(0, int(data.get("lifetime_recovered", 0)))
	visits.assign(data.get("visits", []).duplicate(true))
	for visit in visits:
		visit.id = int(visit.id)
		visit.next_purchase = int(visit.next_purchase)
		visit.spent = int(visit.spent)
	next_visit_id = int(data.get("next_visit_id", 0))
	arrival_progress = data.get("arrival_progress", {"motorist": 0.0 if lifetime_customers >= 1.0 else 0.78}).duplicate()
	offline_arrival_progress = data.get("offline_arrival_progress", {}).duplicate()
	arrival_baskets = data.get("arrival_baskets", {}).duplicate(true)
	offline_arrival_baskets = data.get("offline_arrival_baskets", {}).duplicate(true)
	purchase_progress = data.get("purchase_progress", {}).duplicate(true)
	offline_purchase_progress = data.get("offline_purchase_progress", {}).duplicate(true)
	network_order_progress = float(data.get("network_order_progress", 0.0))
	offline_network_order_progress = float(data.get("offline_network_order_progress", 0.0))
	minute_seconds = clampf(float(data.get("minute_seconds", 0.0)), 0.0, B.TRADING_MINUTE)
	minute_cars = maxi(0, int(data.get("minute_cars", 0)))
	last_minute_cars = maxi(-1, int(data.get("last_minute_cars", -1)))
	minute_income = maxi(0, int(data.get("minute_income", 0)))
	ownership.clear()
	for key in data.get("ownership", {}):
		if businesses.has(key):
			ownership[key] = clampi(int(data.ownership[key]), 0, 3)
	freight_contract = bool(data.get("freight", false))
	network_sites = clampi(int(data.get("network", 0)), 0, D.NETWORK_SITES.size())
	volunteer_staff = bool(data.get("staff", false))
	outfit = clampi(int(data.get("outfit", 0)), 0, 2)
	awarded_rank = clampi(int(data.get("awarded_rank", 0)), 0, 3)
	achievement_records = data.get("achievement_records", {}).duplicate()
	rolling_visits.assign(data.get("rolling_visits", [0.0]))
	if rolling_visits.is_empty() or rolling_visits.size() > 25:
		rolling_visits = [0.0]
	current_hour_seconds = clampf(float(data.get("current_hour", 0.0)), 0.0, 3599.99999)
	research = bool(data.get("research", false))
	discoveries.clear()
	for key in data.get("discoveries", {}):
		if D.VEHICLES.has(key):
			discoveries[key] = true
	event_progress = maxf(0.0, float(data.get("event_progress", 0.0)))
	peak_foreground_rate = maxf(0.0, float(data.get("peak", 0.0)))
	var message := str(data.get("sign_message", "petrol"))
	if B.SIGNS.has(message):
		sign_message = message
