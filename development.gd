extends RefCounted

# Build list order doubles as the catalogue order. Costs and net receipts are in pence.
const CATALOGUE := {
	"convenience": {"label": "Miles Better", "role": "convenience", "footprint": Vector2i(2, 2), "cost": 9200, "share": 0.26, "capacity": 2.0, "net": 170, "art": "shop", "tint": Color("#e8b586")},
	"bakery": {"label": "Crumbs Away", "role": "food", "footprint": Vector2i(2, 2), "cost": 14500, "share": 0.24, "capacity": 2.5, "net": 240, "art": "shop", "tint": Color("#f0a986")},
	"clothes": {"label": "Sliproad Stitches", "role": "retail", "footprint": Vector2i(3, 2), "cost": 26000, "share": 0.15, "capacity": 2.0, "net": 510, "art": "shop", "tint": Color("#c8a2d5")},
	"electronics": {"label": "Plug & Play", "role": "retail", "footprint": Vector2i(3, 2), "cost": 36000, "share": 0.11, "capacity": 2.0, "net": 850, "art": "shop", "tint": Color("#80c8ce")},
	"sports": {"label": "Second Wind Sports", "role": "entertainment", "footprint": Vector2i(3, 2), "cost": 41000, "share": 0.09, "capacity": 2.0, "net": 990, "art": "shop", "tint": Color("#b8c988")},
	"autoparts": {"label": "Spare Lane", "role": "automotive", "footprint": Vector2i(3, 2), "cost": 37500, "share": 0.10, "capacity": 2.0, "net": 760, "art": "hall", "tint": Color("#d19c7a")},
	"garden": {"label": "Lay-by Leaves", "role": "sustainability", "footprint": Vector2i(3, 3), "cost": 41000, "share": 0.10, "capacity": 2.0, "net": 830, "art": "garden", "tint": Color("#a0cd80")},
	"furniture": {"label": "The Rest Stop", "role": "retail", "footprint": Vector2i(4, 3), "cost": 55000, "share": 0.08, "capacity": 2.0, "net": 1450, "art": "hall", "tint": Color("#ddb478")},
	"dining": {"label": "Junction & Thyme", "role": "food", "footprint": Vector2i(3, 3), "cost": 68000, "share": 0.13, "capacity": 2.0, "net": 1500, "art": "shop", "tint": Color("#d5ad9a")},
	"supermarket": {"label": "Big Basket", "role": "convenience", "footprint": Vector2i(4, 3), "cost": 86000, "share": 0.22, "capacity": 4.0, "net": 730, "pull": 0.8, "art": "hall", "tint": Color("#b6cb91")},
	"hotel": {"label": "Night Miles", "role": "hospitality", "footprint": Vector2i(4, 3), "cost": 105000, "share": 0.12, "capacity": 3.0, "net": 2050, "pull": 1.0, "art": "tower", "tint": Color("#ddc5a0")},
	"cinema": {"label": "The Last Picture Stop", "role": "entertainment", "footprint": Vector2i(4, 3), "cost": 123000, "share": 0.14, "capacity": 3.0, "net": 1800, "pull": 1.4, "art": "hall", "tint": Color("#c3a0d0")},
	"showroom": {"label": "Mileage Motors", "role": "automotive", "footprint": Vector2i(4, 3), "cost": 175000, "share": 0.05, "capacity": 1.0, "net": 7800, "pull": 0.6, "art": "hall", "tint": Color("#a8bacd")},
	"family_bays": {"label": "Family parking", "role": "parking", "footprint": Vector2i(2, 2), "cost": 7000, "bays": 4, "art": "parking", "tint": Color("#c9d693")},
	"hgv_bays": {"label": "HGV parking", "role": "freight", "footprint": Vector2i(3, 2), "cost": 14500, "bays": 4, "art": "parking", "tint": Color("#cdb88c")},
	"coach": {"label": "Coach terminal", "role": "parking", "footprint": Vector2i(3, 2), "cost": 48000, "bays": 6, "pull": 0.75, "art": "parking", "tint": Color("#93b7d4")},
	"fleet": {"label": "Fleet service", "role": "freight", "footprint": Vector2i(3, 2), "cost": 68000, "share": 0.12, "capacity": 2.0, "net": 1500, "art": "hall", "tint": Color("#b4a294")},
	"warehouse": {"label": "Freight warehouse", "role": "freight", "footprint": Vector2i(4, 3), "cost": 105000, "share": 0.08, "capacity": 2.0, "net": 1600, "art": "hall", "tint": Color("#c0a78d")},
	"gantry": {"label": "Electronic gantry", "role": "infrastructure", "footprint": Vector2i(3, 1), "cost": 98000, "road": 3.0, "art": "gantry", "tint": Color("#b2c6aa")},
	"garden_decor": {"label": "Wildflower garden", "role": "sustainability", "footprint": Vector2i(2, 2), "cost": 3200, "art": "garden", "tint": Color("#e1bfc4")},
	"automated_bays": {"label": "Park & Stack", "role": "parking", "footprint": Vector2i(3, 3), "cost": 180000, "bays": 18, "art": "tower", "tint": Color("#b4c8bb")},
	"multistorey": {"label": "Skypark", "role": "parking", "footprint": Vector2i(4, 3), "cost": 250000, "bays": 36, "project": true, "art": "tower", "tint": Color("#b3c8b6")},
	"mall": {"label": "The Motor Arcade", "role": "retail", "footprint": Vector2i(7, 5), "cost": 440000, "share": 0.26, "capacity": 8.0, "net": 2000, "pull": 5.0, "project": true, "art": "hall", "tint": Color("#dec98d")},
	"grand_hotel": {"label": "The Mile Grand", "role": "hospitality", "footprint": Vector2i(6, 5), "cost": 660000, "share": 0.20, "capacity": 6.0, "net": 3300, "pull": 4.0, "project": true, "art": "tower", "tint": Color("#f2ccaa")},
	"outlet": {"label": "The Off-Ramp Outlets", "role": "retail", "footprint": Vector2i(7, 4), "cost": 730000, "share": 0.19, "capacity": 8.0, "net": 3200, "pull": 4.0, "project": true, "art": "hall", "tint": Color("#c7b3df")},
	"cinema_complex": {"label": "Junction Pictures", "role": "entertainment", "footprint": Vector2i(6, 4), "cost": 805000, "share": 0.22, "capacity": 7.0, "net": 2600, "pull": 4.0, "project": true, "art": "hall", "tint": Color("#e39eb1")},
	"theme_park": {"label": "Slipstream Park", "role": "entertainment", "footprint": Vector2i(8, 6), "cost": 1250000, "share": 0.28, "capacity": 10.0, "net": 4200, "pull": 8.0, "project": true, "art": "garden", "tint": Color("#edb68b")},
	"convention": {"label": "Junction Exchange", "role": "hospitality", "footprint": Vector2i(7, 5), "cost": 950000, "share": 0.16, "capacity": 6.0, "net": 4500, "pull": 6.0, "project": true, "art": "hall", "tint": Color("#a9c9ce")},
	"distribution": {"label": "Wayline Distribution", "role": "freight", "footprint": Vector2i(7, 5), "cost": 740000, "share": 0.13, "capacity": 6.0, "net": 2900, "project": true, "art": "hall", "tint": Color("#caaa8b")},
	"headquarters": {"label": "Motorway House", "role": "corporate", "footprint": Vector2i(6, 5), "cost": 1100000, "project": true, "art": "tower", "tint": Color("#aabfce")},
	"interchange": {"label": "Motorway interchange", "role": "infrastructure", "footprint": Vector2i(6, 4), "cost": 1050000, "road": 12.0, "project": true, "art": "gantry", "tint": Color("#c3d1a5")},
}
const STAFF_COST := 72000
const STAFF_DEMAND := 1.5
const UPGRADES := [1.0, 1.28, 1.62]
const NETWORK_SITES := [
	{"name": "Crossing Mews", "market": "Commuters", "income": 2600.0},
	{"name": "Dune Road", "market": "Tourists", "income": 3450.0},
	{"name": "Ironway Services", "market": "Freight", "income": 4500.0},
	{"name": "Crown Causeway", "market": "Luxury", "income": 5700.0},
	{"name": "Stonebridge Stop", "market": "Rural", "income": 3800.0},
	{"name": "Harbour Channel", "market": "International", "income": 7400.0},
]
const PROJECT_PHASES := ["Site preparation", "Foundations", "Structure", "Fit-out", "Opening"]
const FLEET_THRESHOLD := 4
const FREIGHT_COST := 53000
const FREIGHT_INCOME := 1350.0
const NETWORK_COST := 2200000
const NETWORK_INCOME := 3200.0
const RESEARCH_COST := 650000
const ACQUISITION_COST := 410000
const FRANCHISE_COST := 95000
const TENANT_NET := 160.0
const FRANCHISE_MULTIPLIER := 1.16
const ACQUIRED_MULTIPLIER := 1.30
const RESEARCH_MULTIPLIER := 1.08
const PROJECT_DRAW_LIMIT := 26.0
const STARTER_ROAD_CAPACITY := 12.0
const DISTRICT_LABELS := {"convenience": "Convenience", "retail": "Retail", "luxury": "Luxury", "hospitality": "Hospitality", "entertainment": "Entertainment", "sustainability": "Sustainability", "automotive": "Automotive", "freight": "Logistics", "food": "Dining"}
const VEHICLES := {
	"hatch": {"label": "Little Finch", "rarity": "Common", "tint": Color("#9fc6a6"), "length": 17},
	"estate": {"label": "Moorland Estate", "rarity": "Uncommon", "tint": Color("#b1adce"), "length": 20},
	"classic": {"label": "Copper Comet", "rarity": "Rare", "tint": Color("#e8a06f"), "length": 18},
	"coach": {"label": "Golden Moor Coach", "rarity": "Epic", "tint": Color("#edca83"), "length": 27},
	"supercar": {"label": "Velvet Kestrel", "rarity": "Legendary", "tint": Color("#d883a6"), "length": 19},
	"secret": {"label": "Midnight Service", "rarity": "Secret", "tint": Color("#89b5dd"), "length": 23},
}
const EVENTS := ["Bank holiday rush", "County show traffic", "Match day coaches", "Motorway diversion", "Midnight shopping"]
const EVENT_PERIOD := 150
const EVENT_LENGTH := 24
const EVENT_DEMAND := 2.5

static func is_project(kind: String) -> bool:
	return bool(CATALOGUE.get(kind, {}).get("project", false))

static func phase_ready(lot: Dictionary) -> bool:
	return not is_project(lot.type) or int(lot.get("phase", 0)) >= PROJECT_PHASES.size()

static func phase_price(kind: String, phase: int) -> int:
	var total := int(CATALOGUE[kind].cost)
	return floori(total * float(phase + 1) / 6.0) - floori(total * float(phase) / 6.0)


# Visitor-facing landmarks and car parks can open a usable wing during fit-out.
# Headquarters, freight and motorway connections remain gated on completion.
static func opening_share(lot: Dictionary) -> float:
	if phase_ready(lot):
		return 1.0
	var role := str(CATALOGUE[lot.type].role)
	if int(lot.get("phase", 0)) >= 3 and role in ["parking", "retail", "hospitality", "entertainment"]:
		return 0.35
	return 0.0
