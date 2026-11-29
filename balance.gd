extends RefCounted

const START_CENTS := 6000
const PASSIVE_DEMAND := 4.0
const SIGNS := {
	"petrol": {"label": "Petrol", "extra_demand": 4.0},
}
const START_BAYS := 12
const ADMISSIONS_PER_BAY := 4.0 / 3.0
const OFFLINE_PRODUCTIVITY := 0.05
const ABANDONMENTS_PER_HOUR := 0.8
const FACILITIES := {
	"fuel": {"label": "Pump upgrade", "share": 0.65, "capacity": 4.0, "net": 300, "cost": 9000, "upgrade_capacity": 5.0},
	"coffee": {"label": "Coffee kiosk", "share": 0.45, "capacity": 3.0, "net": 200, "cost": 12000},
	"groceries": {"label": "Groceries", "share": 0.30, "capacity": 2.0, "net": 350, "cost": 15500},
}
const BAY_COST := 4500
const MAX_OFFLINE_SECONDS := 48 * 3600.0
