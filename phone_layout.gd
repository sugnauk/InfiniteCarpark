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
	"catalogue": Rect2(24, 659, 452, 73),
	"phone_confirm": Rect2(267, 928, 209, 61),
	"goal_shop": Rect2(39, 718, 423, 56),
	"all_trading": Rect2(39, 849, 423, 60),
	"phone_home": Rect2(24, NAV_Y, 144, 62),
	"portfolio": Rect2(29, 914, 218, 62),
	"vehicles": Rect2(257, 914, 214, 62),
	"phone_prev": Rect2(24, 89, 96, 61),
	"phone_plot": Rect2(128, 89, 97, 61),
	"settings": Rect2(346, 68, 136, 58),
	"field": Rect2(259, 831, 217, 65),
	"road": Rect2(24, 753, 217, 65),
	"remove": Rect2(259, 753, 217, 65),
	"move": Rect2(24, 831, 217, 65),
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
static func portrait_size(window_size: Vector2i) -> Vector2i:
	if window_size.x <= 0 or window_size.y <= 0:
		return Vector2i(1100, 680)
	return SIZE if float(window_size.x) / window_size.y < 1.05 else Vector2i(1100, 680)
