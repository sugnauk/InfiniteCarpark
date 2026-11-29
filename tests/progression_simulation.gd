extends SceneTree

const Economy = preload("res://economy.gd")
const B = preload("res://balance.gd")
const Layout = preload("res://layout.gd")
const HORIZONS := [5, 15, 60, 300, 1200, 3000, 6000]
const POLICIES := {
	"passive savings": [],
	"capacity first": ["fuel", "coffee", "groceries", "field"],
	"businesses first": ["coffee", "groceries", "fuel", "field"],
	"advertising first": ["coffee", "billboard", "sign", "field"],
}

func _initialize() -> void:
	for policy: String in POLICIES:
		_foreground(policy, POLICIES[policy])
	_offline()
	quit()

func _foreground(policy: String, purchases: Array) -> void:
	var model := Economy.new()
	var next := 0
	var timestamps := []
	var previous := 0
	print(policy)
	for minute: int in HORIZONS:
		for tick in range(previous * 60, minute * 60, 15):
			model.advance(15, policy == "advertising first" and tick % 60 < 15)
			if next >= purchases.size():
				continue
			var target: String = purchases[next]
			var bought := false
			if target == "field":
				if model.cash >= Layout.FIELD_COST:
					model.cash -= Layout.FIELD_COST
					bought = true
			elif target in ["sign", "billboard"]:
				bought = model.invest(target)
			else:
				bought = model.buy(target)
			if bought:
				timestamps.append("%s %.2fm" % [target, (tick + 15) / 60.0])
				next += 1
		print("  %dm: wallet £%.2f, passive £%.2f/min, active £%.2f/min" % [minute, model.cash / 100.0, model.earnings(false) / 100.0, model.earnings(true) / 100.0])
		previous = minute
	print("  purchases: ", ", ".join(timestamps) if not timestamps.is_empty() else "none")

func _offline() -> void:
	print("offline scenarios")
	for hours in [1, 8, 15, 24, 48]:
		for recovery in [0, 1, 2, 3]:
			var station := Economy.new()
			station.recovery_level = recovery
			var report := station.offline_report(hours * 3600.0)
			print("  %dh / tier %d: £%.2f, visits %.1f, %d new, %d recovered, %d still blocked, congestion %s" % [hours, recovery, report.earnings / 100.0, report.customers, report.abandoned, report.recovered, station.abandoned, str(report.congestion_at)])
