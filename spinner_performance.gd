extends RefCounted

const Gesture = preload("res://spinner_gesture.gd")
const BASE := Vector2(306, 263)
const HITBOX := Rect2(252, 210, 109, 63)
const BODY = preload("res://art/ui/DejaVuSans.ttf")
const TRICKS := ["Helicopter", "Figure eight", "Waist wrap", "Pop toss"]
const LENGTHS := [1.7, 1.85, 1.7, 1.95]
const CYCLE := 7.2

static func trick_index(seconds: float) -> int:
	var remaining := fposmod(seconds, CYCLE)
	for index in range(LENGTHS.size()):
		if remaining < LENGTHS[index]:
			return index
		remaining -= LENGTHS[index]
	return 0

static func _trick(index: int, t: float) -> Array[float]:
	var wave := t * TAU
	# x, height, roll, foreshortening, body lean, knee flex and release.
	match index:
		0:
			return [sin(wave) * 12.0, -65.0 + sin(wave) * 3.0, sin(wave) * 0.22, maxf(0.14, absf(cos(wave * 1.5))), cos(wave) * 5.0, 0.0, 0.0]
		1:
			return [sin(wave) * 35.0, -49.0 + sin(wave * 2.0) * 13.0, wave - 0.12, 0.92, sin(wave) * 8.0, 2.0, 0.0]
		2:
			return [sin(wave) * 32.0, -27.0 + cos(wave) * 8.0, sin(wave) * 0.72, maxf(0.20, absf(cos(wave))), sin(wave) * 9.0, 4.0, 0.0]
	var air := clampf((t - 0.22) / 0.55, 0.0, 1.0)
	var arc := sin(PI * air)
	var release := smoothstep(0.0, 0.25, arc)
	var crouch := (1.0 - smoothstep(0.12, 0.23, absf(t - 0.16))) * 7.0 + (1.0 - smoothstep(0.05, 0.17, absf(t - 0.81))) * 6.0
	return [sin(PI * air) * 11.0, -52.0 - arc * 27.0 + crouch, TAU * air, 1.0 - arc * 0.24, sin(wave) * 4.0, crouch, release]

static func _pose(seconds: float) -> Array[float]:
	var index := trick_index(seconds)
	var local := fposmod(seconds, CYCLE)
	for prior in range(index):
		local -= LENGTHS[prior]
	var t := clampf(local / LENGTHS[index], 0.0, 1.0)
	var pose := _trick(index, t)
	if t > 0.84:
		var next := _trick((index + 1) % TRICKS.size(), 0.0)
		var weight := smoothstep(0.84, 1.0, t)
		for field in range(pose.size()):
			pose[field] = lerp_angle(pose[field], next[field], weight) if field == 2 else lerpf(pose[field], next[field], weight)
	return pose

static func board_roll(seconds: float) -> float:
	return _pose(seconds)[2]

static func _steered_pose(gesture: Gesture) -> Array[float]:
	var reach := gesture.reach
	var circling := gesture.direction != 0
	var step := sin(gesture.feet)
	return [
		reach.x * 37.0, -52.0 + reach.y * 30.0,
		gesture.roll + (0.0 if circling else reach.x * 0.35),
		lerpf(0.57, 1.0, absf(cos(gesture.roll))) if circling else 1.0,
		reach.x * 12.0 + step * 2.0,
		maxf(0.0, reach.y) * 8.0,
		0.0,
	]

static func render(canvas: CanvasItem, world: Transform2D, seconds: float, lift: float, outfit: int, tier: int, message: String, reduced: bool, focused: bool, gesture: Gesture) -> void:
	var action: Array[float] = [8.0, -63.0, 0.0, 1.0, 0.0, 0.0, 0.0] if reduced else _pose(seconds)
	var footwork := sin(seconds * 5.0) * 7.0
	if not reduced and gesture.blend > 0.0:
		var guided := _steered_pose(gesture)
		for field in range(action.size()):
			action[field] = lerp_angle(action[field], guided[field], gesture.blend) if field == 2 else lerpf(action[field], guided[field], gesture.blend)
		footwork = lerpf(footwork, sin(gesture.feet) * 5.0 + gesture.reach.x * 4.0, gesture.blend)
	var weight := smoothstep(0.0, 1.0, lift)
	var sign := BASE + Vector2(lerpf(16.0, action[0], weight), lerpf(-23.0, action[1], weight))
	var turn := lerp_angle(-0.15, action[2], weight)
	var width := lerpf(1.0, action[3], weight)
	var lean := action[4] * weight
	var flex := action[5] * weight
	var body := BASE + Vector2(lean, flex)
	var skin := Color("#e3a97d")
	var ink := Color("#322d2b")
	var jacket: Color = [Color("#dc8958"), Color("#58988b"), Color("#af94c2")][outfit]
	var gold: Color = [Color("#f6bc65"), Color("#bce4b5"), Color("#f8e9a5")][tier]
	canvas.draw_set_transform_matrix(world)
	canvas.draw_set_transform_matrix(world * Transform2D(0.0, Vector2(1.0, 0.32), 0.0, BASE + Vector2(0.0, 3.0)))
	canvas.draw_circle(Vector2.ZERO, 24.0, Color("#303a305d"))
	canvas.draw_set_transform_matrix(world)
	var stride := footwork * weight if not reduced else 0.0
	var hip := body + Vector2(0, -19)
	for side in [-1, 1]:
		var foot := BASE + Vector2(side * (10.0 + absf(stride) * 0.42) + stride, -1 if side == 1 else 1)
		var knee := hip.lerp(foot, 0.53) + Vector2(side * (3.0 + flex * 0.34), -1.0)
		canvas.draw_polyline(PackedVector2Array([hip + Vector2(side * 6, 0), knee, foot]), ink, 8)
		canvas.draw_polyline(PackedVector2Array([hip + Vector2(side * 6, 0), knee, foot]), Color("#465664"), 5)
		canvas.draw_rect(Rect2(foot + Vector2(-4, -2), Vector2(10, 4)), ink)
	canvas.draw_colored_polygon(PackedVector2Array([body + Vector2(-13, -39), body + Vector2(12, -39), body + Vector2(10, -17), body + Vector2(-10, -17)]), ink)
	canvas.draw_rect(Rect2(body + Vector2(-10, -36), Vector2(20, 16)), jacket)
	canvas.draw_rect(Rect2(body + Vector2(-9, -27), Vector2(18, 3)), Color("#ecd297"))
	canvas.draw_rect(Rect2(body + Vector2(-7, -54), Vector2(15, 15)), skin)
	canvas.draw_rect(Rect2(body + Vector2(-10, -57), Vector2(19, 7)), Color("#60433a"))
	canvas.draw_rect(Rect2(body + Vector2(-7, -59), Vector2(13, 3)), Color("#906756"))
	var looking_left := not reduced and gesture.reach.x * gesture.blend < -0.18
	canvas.draw_rect(Rect2(body + Vector2(-5 if looking_left else 4, -49), Vector2(2, 2)), ink)
	var released := action[6] * weight
	for side in [-1, 1]:
		var shoulder := body + Vector2(side * 11, -35)
		var on_board := sign + Vector2(side * 13 * width, 4).rotated(turn)
		var ready := body + Vector2(side * 18, -55)
		var hand := on_board.lerp(ready, released)
		var elbow := shoulder.lerp(hand, 0.50) + Vector2(side * 4, 6)
		canvas.draw_polyline(PackedVector2Array([shoulder, elbow, hand]), ink, 7)
		canvas.draw_polyline(PackedVector2Array([shoulder, elbow]), jacket.darkened(0.12), 5)
		canvas.draw_line(elbow, hand, skin, 4)
	canvas.draw_set_transform_matrix(world * Transform2D(turn, Vector2(width, 1.0), 0.0, sign))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-52,-13), Vector2(32,-13), Vector2(53,0), Vector2(32,13), Vector2(-52,13)]), ink)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-49,-10), Vector2(31,-10), Vector2(47,0), Vector2(31,10), Vector2(-49,10)]), gold)
	canvas.draw_string(BODY, Vector2(-42, 4), message, HORIZONTAL_ALIGNMENT_LEFT, 77.0, 11 if tier > 0 else 14, ink)
	canvas.draw_set_transform_matrix(world)
	if reduced and weight > 0.9:
		canvas.draw_circle(sign + Vector2(61, 0), 4.0, gold)
	if focused:
		canvas.draw_arc(BASE, 20.0, 0.0, TAU, 30, Color("#e4e4a8"), 1.5, true)
