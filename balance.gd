extends RefCounted

const START_CENTS := 6000
const STARTER_PRICES := {"parking": 900, "fuel": 1700, "convenience": 1700, "coffee": 1300, "bakery": 700}
const STARTER_FITOUT_PRICES := {"convenience": 300, "coffee": 400, "bakery": 500}
const STARTER_FITOUT_DEMAND := 0.5
const PASSIVE_DEMAND := 4.0
const SIGNS := {
	"petrol": {"label": "Petrol", "extra_demand": 4.0, "cost": 0},
	"painted": {"label": "Fuel & food", "extra_demand": 6.0, "cost": 8000},
	"illuminated": {"label": "Service area", "extra_demand": 9.0, "cost": 21500},
}
const START_BAYS := 12
const ADMISSIONS_PER_BAY := 4.0 / 3.0
const VISIT_PARKED_AT := 4.0
const VISIT_LEAVES_AT := 6.0
const VISIT_ENDS_AT := 12.0
const TRADING_MINUTE := 60.0
const PAYOUT_SECONDS := 30.0
const OFFLINE_PRODUCTIVITY := 0.05
const ABANDONMENTS_PER_HOUR := 0.8
const FACILITIES := {
	"fuel": {"label": "Pump upgrade", "share": 0.65, "capacity": 4.0, "net": 300, "cost": STARTER_PRICES.fuel, "upgrade_capacity": 5.0},
	"coffee": {"label": "Bean There", "share": 0.45, "capacity": 3.0, "net": 200, "cost": 12000},
	"groceries": {"label": "Aisle Be Back", "share": 0.30, "capacity": 2.0, "net": 350, "cost": 15500},
	"fast_food": {"label": "Cluck Lane", "share": 0.38, "capacity": 3.0, "net": 280, "cost": 18500},
	"luxury": {"label": "Hard Shoulder Atelier", "share": 0.12, "capacity": 1.5, "net": 900, "cost": 31000},
	"ev": {"label": "Watt Now?", "share": 0.0, "capacity": 1.2, "net": 420, "cost": 17500},
}
const BAY_COST := 4500
const PREMIUM_BAY_COST := 17500
const EV_DEMAND := 1.5
const EV_SESSIONS_PER_BAY := 0.6
const EV_BAYS_PER_HUB := 2
const SYNERGY_RANGE := 2
const CAFE_EV_SHARE := 0.60
const BASE_EV_SHARE := 0.20
const PREMIUM_LUXURY_SHARE := 0.06
const COMMUTER_CAMPAIGN_BIAS := 0.15
# Symmetric changes retain the established average shares with the default 50/50 mix.
const COMMUTER_PREFERENCES := {"fuel": 0.05, "coffee": 0.15, "groceries": -0.06, "fast_food": -0.12, "luxury": -0.03}
const MAX_OFFLINE_SECONDS := 48 * 3600.0

# All operations prices are in pennies. Recovery figures are per real hour.
const SIGN_ORDER := ["petrol", "painted", "illuminated"]
const RECOVERY := [
	{"label": "Manual recovery", "cost": 0, "hours": 0.0, "tow": 0},
	{"label": "Tow truck", "cost": 14500, "hours": 3.0, "tow": 2},
	{"label": "Recovery crew", "cost": 46000, "hours": 2.0, "tow": 3},
	{"label": "Recovery depot", "cost": 140000, "hours": 1.0, "tow": 5},
]
const BILLBOARD_COST := 28000
const BILLBOARD_DEMAND := 2.0
const CAMPAIGN := {"cost": 3500, "duration": 12.0 * 60.0, "demand": 3.0}
