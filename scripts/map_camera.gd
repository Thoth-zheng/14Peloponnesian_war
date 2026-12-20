extends Camera2D

@export var map_rect := Rect2(0.0, 0.0, 1163.5431, 641.5)
@export var min_zoom := 0.9
@export var max_zoom := 4.0
@export var wheel_zoom_step := 1.1

var _panning := false
var _touches: Dictionary = {}
var _pinch_distance := 0.0
var _pinch_center := Vector2.ZERO

func _ready() -> void:
	anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	zoom = Vector2.ONE
	position = map_rect.get_center()
	_clamp_position()
	make_current()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom_at(event.position, wheel_zoom_step)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom_at(event.position, 1.0 / wheel_zoom_step)
		elif event.button_index == MOUSE_BUTTON_MIDDLE or event.button_index == MOUSE_BUTTON_RIGHT:
			_panning = event.pressed
	elif event is InputEventMouseMotion and _panning:
		position -= event.relative / zoom.x
		_clamp_position()
	elif event is InputEventMagnifyGesture:
		_zoom_at(event.position, event.factor)
	elif event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)

func _zoom_at(screen_pos: Vector2, factor: float) -> void:
	var new_zoom := clampf(zoom.x * factor, min_zoom, max_zoom)
	if is_equal_approx(new_zoom, zoom.x):
		return

	var view_size := get_viewport().get_visible_rect().size
	var offset := screen_pos - view_size * 0.5
	var world_before := position + offset / zoom.x

	zoom = Vector2(new_zoom, new_zoom)
	position = world_before - offset / new_zoom
	_clamp_position()

func _clamp_position() -> void:
	var half := get_viewport().get_visible_rect().size / (2.0 * zoom.x)
	var map_center := map_rect.get_center()

	if half.x * 2.0 >= map_rect.size.x:
		position.x = map_center.x
	else:
		position.x = clampf(position.x, map_rect.position.x + half.x, map_rect.end.x - half.x)

	if half.y * 2.0 >= map_rect.size.y:
		position.y = map_center.y
	else:
		position.y = clampf(position.y, map_rect.position.y + half.y, map_rect.end.y - half.y)

func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_touches[event.index] = event.position
	else:
		_touches.erase(event.index)
	_reset_pinch()

func _handle_drag(event: InputEventScreenDrag) -> void:
	if not _touches.has(event.index):
		return

	_touches[event.index] = event.position
	if _touches.size() == 1:
		position -= event.relative / zoom.x
		_clamp_position()
	elif _touches.size() == 2:
		var center := _touch_center()
		var distance := _touch_distance()
		if _pinch_distance > 0.0:
			_zoom_at(center, distance / _pinch_distance)
			position += (_pinch_center - center) / zoom.x
			_clamp_position()
		_pinch_distance = distance
		_pinch_center = center

func _reset_pinch() -> void:
	if _touches.size() == 2:
		_pinch_distance = _touch_distance()
		_pinch_center = _touch_center()
	else:
		_pinch_distance = 0.0

func _touch_center() -> Vector2:
	var center := Vector2.ZERO
	for pos in _touches.values():
		center += pos
	return center / float(_touches.size())

func _touch_distance() -> float:
	var points := _touches.values()
	if points.size() < 2:
		return 0.0
	return points[0].distance_to(points[1])
