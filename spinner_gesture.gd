extends RefCounted

const MIN_STEP := 2.5
const TAP_SLOP := 6.0
const MAX_SAMPLE_GAP := 0.9

var source := ""
var moved := false
var stop_on_tap := false
var blend := 0.0
var reach := Vector2.ZERO
var roll := 0.0
var feet := 0.0
var direction := 0
var direction_hint := Vector2.ZERO

var _origin := Vector2.ZERO
var _last := Vector2.ZERO
var _heading := Vector2.ZERO
var _last_sample := 0.0
var _orbit := 0.0
var _travel := 0.0
var _target_roll := 0.0
var _target_reach := Vector2.ZERO
var _nudge := Vector2.ZERO
var _target_feet := 0.0

func begin(pointer: String, point: Vector2, now: float, angle: float, tap_to_stop := false) -> void:
	source = pointer
	moved = false
	stop_on_tap = tap_to_stop
	_origin = point
	_last = point
	_last_sample = now
	_heading = Vector2.ZERO
	_orbit = 0.0
	_travel = 0.0
	_target_roll = angle
	roll = angle
	direction = 0
	direction_hint = Vector2.ZERO
	reach = Vector2.ZERO
	_target_reach = Vector2.ZERO
	_nudge = Vector2.ZERO
	_target_feet = 0.0
	feet = 0.0

func drag(point: Vector2, now: float) -> void:
	var step := point - _last
	var distance := step.length()
	if distance < MIN_STEP:
		return
	var seconds := now - _last_sample
	var heading := step / distance
	var turn := _heading.angle_to(heading) if seconds <= MAX_SAMPLE_GAP and not _heading.is_zero_approx() else 0.0
	_origin = _origin.lerp(point, clampf(seconds * 0.65, 0.0, 0.35))
	_last = point
	_last_sample = now
	_heading = heading
	_travel += distance
	moved = moved or _travel >= TAP_SLOP
	if not moved:
		return
	# A reversal or a new stroke starts a fresh arc. The board follows ordinary bends one-for-one.
	if absf(turn) > PI * 0.60:
		_orbit = 0.0
	elif absf(turn) > 0.035:
		_target_roll += turn
		_orbit = clampf(turn if _orbit * turn < 0.0 else _orbit + turn, -0.9, 0.9)
	else:
		_orbit = move_toward(_orbit, 0.0, distance / 48.0)
	direction = int(signf(_orbit)) if absf(_orbit) > 0.23 else 0
	direction_hint = heading
	_target_reach = (point - _origin).limit_length(58.0) / 58.0
	_nudge = heading * minf(distance / maxf(seconds, 0.012) / 340.0, 1.0)
	_target_feet += distance / 17.0

func advance(delta: float) -> void:
	var steering := not source.is_empty() and moved
	blend = move_toward(blend, 1.0 if steering else 0.0, delta * (16.0 if steering else 6.0))
	var response := 1.0 - exp(-delta * 28.0)
	roll = lerpf(roll, _target_roll, response)
	reach = reach.lerp((_target_reach + _nudge * 0.38).limit_length(1.0), response)
	feet = lerpf(feet, _target_feet, response)
	_nudge = _nudge.move_toward(Vector2.ZERO, delta * 6.0)

func end() -> void:
	source = ""
	stop_on_tap = false

func reset() -> void:
	end()
	moved = false
	blend = 0.0

func label() -> String:
	if source.is_empty() or not moved:
		return ""
	if direction != 0:
		return "Circle spin"
	if absf(direction_hint.x) >= absf(direction_hint.y):
		return "Left sweep" if direction_hint.x < 0.0 else "Right sweep"
	return "High lift" if direction_hint.y < 0.0 else "Low sweep"

func direction_label() -> String:
	return "Clockwise" if direction > 0 else "Anticlockwise" if direction < 0 else ""
