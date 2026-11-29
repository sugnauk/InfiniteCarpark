extends RefCounted

const B = preload("res://balance.gd")

var cash := float(B.START_CENTS)
var bays := B.START_BAYS
var abandoned := 0
var disconnected_abandoned := 0
var abandonment_progress := 0.0
var entrance_open := true
var exit_open := true
var levels := {"fuel": 1, "coffee": 0, "groceries": 0}
var sign_message := "petrol"
var road_connected := true
var connected_capacity := {}

func connected_bays() -> int:
	return maxi(0, bays - abandoned + disconnected_abandoned)

func admissions(spinning: bool) -> float:
	if not entrance_open or not exit_open or not road_connected:
		return 0.0
	var demand := B.PASSIVE_DEMAND
	if spinning:
		demand += float(B.SIGNS[sign_message].extra_demand)
	return minf(demand, connected_bays() * B.ADMISSIONS_PER_BAY)

func earnings(spinning: bool) -> float:
	var arrivals := admissions(spinning)
	var cents := 0.0
	for key in B.FACILITIES:
		var facility: Dictionary = B.FACILITIES[key]
		var capacity: float = levels[key] * float(facility.capacity)
		if key == "fuel" and levels.fuel > 1:
			capacity = float(facility.upgrade_capacity)
		cents += minf(arrivals * facility.share, float(connected_capacity.get(key, capacity))) * facility.net
	return cents

func constraint() -> String:
	if not exit_open:
		return "Exit blocked"
	if not entrance_open:
		return "Entrance blocked"
	if not road_connected:
		return "Road to exit disconnected"
	if connected_bays() == 0:
		return "No usable connected bays"
	if admissions(true) <= admissions(false):
		return "Parking limits both traffic rates"
	if earnings(true) <= earnings(false):
		return "Facilities are at sales capacity"
	if admissions(true) < B.PASSIVE_DEMAND + float(B.SIGNS[sign_message].extra_demand):
		return "Parking limits extra arrivals"
	return ""

func advance(seconds: float, spinning: bool) -> void:
	cash += earnings(spinning) * maxf(0.0, seconds) / 60.0

func settle_offline(seconds: float) -> float:
	var before := cash
	var until_abandonment := 3600.0 / B.ABANDONMENTS_PER_HOUR
	var remaining := clampf(seconds, 0.0, B.MAX_OFFLINE_SECONDS)
	while remaining > 0.0 and connected_bays() > 0:
		var next_interval := (1.0 - abandonment_progress) * until_abandonment
		var elapsed := minf(remaining, next_interval)
		advance(elapsed * B.OFFLINE_PRODUCTIVITY, false)
		remaining -= elapsed
		if elapsed >= next_interval:
			abandoned += 1
			abandonment_progress = 0.0
		else:
			abandonment_progress += elapsed / until_abandonment
	return cash - before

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
	abandoned = 0
	return true

func snapshot() -> Dictionary:
	return {
		"cash": str(floori(cash)), "carry": cash - floorf(cash), "bays": bays, "abandoned": abandoned, "progress": abandonment_progress,
		"entrance": entrance_open, "exit": exit_open, "levels": levels, "sign_message": sign_message,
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
	var message := str(data.get("sign_message", "petrol"))
	if B.SIGNS.has(message):
		sign_message = message
