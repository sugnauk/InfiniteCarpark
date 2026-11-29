extends RefCounted

const SIZE := Vector2i(500, 1080)
const SPIN := Rect2(24, 815, 452, 111)
const MAP := Rect2(0, 243, 500, 328)
const GRID := Rect2(50, 159, 400, 400)
const NAV_Y := 997
const CONTROLS := {
	"build": Rect2(182, NAV_Y, 136, 62),
	"invest_sign": Rect2(29, 579, 442, 62),
	"invest_billboard": Rect2(29, 649, 442, 62),
	"invest_campaign": Rect2(29, 719, 442, 62),
	"invest_recovery": Rect2(29, 789, 442, 62),
	"catalogue": Rect2(330, 653, 146, 62),
	"portfolio": Rect2(29, 914, 218, 62),
	"vehicles": Rect2(257, 914, 214, 62),
	"phone_prev": Rect2(24, 89, 96, 61),
	"phone_plot": Rect2(128, 89, 97, 61),
	"settings": Rect2(346, 68, 136, 58),
	"fuel": Rect2(24, 723, 217, 62),
	"coffee": Rect2(259, 723, 217, 62),
	"groceries": Rect2(24, 791, 217, 62),
	"fast_food": Rect2(259, 791, 217, 62),
	"luxury": Rect2(24, 859, 217, 62),
	"ev": Rect2(259, 859, 217, 62),
	"premium": Rect2(259, 859, 217, 62),
	"bay": Rect2(24, 723, 217, 62),
	"field": Rect2(259, 723, 217, 62),
	"road": Rect2(24, 791, 217, 62),
	"remove": Rect2(259, 791, 217, 62),
	"move": Rect2(24, 859, 217, 62),
	"rotate": Rect2(24, 928, 110, 61),
	"cancel": Rect2(145, 928, 111, 61),
	"exit": Rect2(29, 345, 212, 63),
	"entrance": Rect2(259, 345, 212, 63),
	"tow": Rect2(29, 451, 442, 63),
	"roadside_tow": Rect2(253, 730, 213, 62),
	"dismiss": Rect2(33, 730, 206, 62),
	"toggle": Rect2(242, 81, 192, 61),
	"motion": Rect2(242, 151, 192, 61),
	"binding": Rect2(242, 221, 192, 61),
	"close": Rect2(311, 304, 123, 61),
	"fullscreen": Rect2(30, 304, 228, 61),
}
const SHOPS := ["fuel", "coffee", "groceries", "fast_food", "luxury", "ev"]
const SITE_TOOLS := ["bay", "field", "road", "remove", "move", "premium"]

static func portrait_size(window_size: Vector2i) -> Vector2i:
	if window_size.x <= 0 or window_size.y <= 0:
		return Vector2i(1100, 680)
	return SIZE if float(window_size.x) / window_size.y < 1.05 else Vector2i(1100, 680)
