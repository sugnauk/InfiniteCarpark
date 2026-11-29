extends RefCounted

var magnification := 1.0
var offset := Vector2.ZERO
var touches := {}
var mouse_drag := false

func transform(base: Transform2D, center: Vector2) -> Transform2D:
	var shift := center + offset - center * magnification
	return Transform2D(0, Vector2.ONE * magnification, 0, shift) * base

func zoom(factor: float, anchor: Vector2, center: Vector2) -> void:
	var next := clampf(magnification * factor, 0.72, 2.5)
	var ratio := next / magnification
	offset = anchor - center - (anchor - center - offset) * ratio
	magnification = next
	_clamp_pan()

func pan(delta: Vector2) -> void:
	offset += delta
	_clamp_pan()

func _clamp_pan() -> void:
	var limit := Vector2(640, 375) * magnification
	offset = offset.clamp(-limit, limit)

func focus() -> void:
	magnification = 1.0
	offset = Vector2.ZERO
	cancel_gesture()

func cancel_gesture() -> void:
	touches.clear()
	mouse_drag = false

func drag_touch(index: int, point: Vector2, center: Vector2) -> void:
	if not touches.has(index):
		return
	var old: Vector2 = touches[index]
	if touches.size() == 2:
		for other in touches:
			if other == index:
				continue
			var anchor: Vector2 = touches[other]
			var previous := old.distance_to(anchor)
			if previous > 6.0:
				zoom(point.distance_to(anchor) / previous, (anchor + point) / 2.0, center)
			pan((point - old) / 2.0)
	else:
		pan(point - old)
	touches[index] = point
