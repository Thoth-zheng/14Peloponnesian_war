extends Control

enum Side { LEFT, RIGHT }

const CLICK_RADIUS := 38.0
const MAP_RECT := Rect2(0.0, 0.0, 1163.5431, 641.5)
const LEFT_FACTION := Faction.Type.PELOPONNESIAN
const RIGHT_FACTION := Faction.Type.DELIAN
const MAX_ZOOM := 6.0

@onready var _world_view: SubViewport = $WorldViewport
@onready var _main_map: Node2D = $WorldViewport/MainMap
@onready var _left_container: TextureRect = $LeftContainer
@onready var _right_container: TextureRect = $RightContainer
@onready var _left_view: SubViewport = $LeftContainer/LeftView
@onready var _right_view: SubViewport = $RightContainer/RightView
@onready var _left_camera: Camera2D = $LeftContainer/LeftView/LeftCamera
@onready var _right_camera: Camera2D = $RightContainer/RightView/RightCamera
@onready var _menu = $GameMenu
@onready var _menu_button_layer: CanvasLayer = $MenuButtonLayer

var _selected := {Side.LEFT: null, Side.RIGHT: null}
var _dragging := {Side.LEFT: false, Side.RIGHT: false}
var _drag_lines := {}
var _touch_side := {}
var _side_touches := {Side.LEFT: {}, Side.RIGHT: {}}
var _camera_pan := {Side.LEFT: false, Side.RIGHT: false}
var _pinch_active := {Side.LEFT: false, Side.RIGHT: false}
var _side_pinch_allowed := {Side.LEFT: false, Side.RIGHT: false}
var _pinch_last_center := {Side.LEFT: Vector2.ZERO, Side.RIGHT: Vector2.ZERO}
var _pinch_last_distance := {Side.LEFT: 0.0, Side.RIGHT: 0.0}
var _mouse_side := -1
var _mouse_unit := false
var _mouse_panning := false
var _mouse_suppressed_until := 0
var _cameras_initialized := false

func _ready() -> void:
	_left_view.world_2d = _world_view.world_2d
	_right_view.world_2d = _world_view.world_2d
	_left_container.texture = _left_view.get_texture()
	_right_container.texture = _right_view.get_texture()

	for camera in [_left_camera, _right_camera]:
		camera.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
		camera.position = MAP_RECT.get_center()
		camera.make_current()

	_isolate_main_map()
	_create_drag_lines()

	_left_container.resized.connect(_on_view_resized)
	_right_container.resized.connect(_on_view_resized)
	if get_window() != null:
		get_window().size_changed.connect(_update_view_sizes)
	_menu.menu_opened.connect(_on_menu_opened)
	call_deferred("_update_view_sizes")

func _isolate_main_map() -> void:
	_main_map.set_process_input(false)
	_main_map.set_process_unhandled_input(false)

	var old_menu = _main_map.get_node_or_null("GameMenu")
	if old_menu != null:
		old_menu.visible = false
		old_menu.set_process_unhandled_input(false)
		old_menu.queue_free()

	var old_menu_button = _main_map.get_node_or_null("MenuButtonLayer")
	if old_menu_button != null:
		old_menu_button.queue_free()

	var old_power_bar = _main_map.get_node_or_null("PowerBarLayer")
	if old_power_bar != null:
		old_power_bar.queue_free()

	var old_camera = _main_map.get_node_or_null("Camera2D")
	if old_camera != null:
		old_camera.enabled = false
		old_camera.set_process_unhandled_input(false)

	for p in _main_map.graph.polises:
		var button := p.get_node_or_null("Button") as Control
		if button != null:
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _create_drag_lines() -> void:
	for side in [Side.LEFT, Side.RIGHT]:
		var line := Line2D.new()
		line.width = 2.5
		line.antialiased = true
		line.visible = false
		_main_map.graph.add_child(line)
		_drag_lines[side] = line

func _update_view_sizes() -> void:
	if not is_inside_tree():
		return
	var root_size := get_viewport().get_visible_rect().size
	var window := get_window()
	if window == null or root_size.x <= 0.0 or root_size.y <= 0.0:
		return
	var scale_factor := minf(float(window.size.x) / root_size.x, float(window.size.y) / root_size.y)
	if scale_factor <= 0.0:
		return

	_configure_view(_left_container, _left_view, scale_factor)
	_configure_view(_right_container, _right_view, scale_factor)

	if not _cameras_initialized:
		_initialize_cameras()
	else:
		_clamp_camera(_left_view, _left_camera)
		_clamp_camera(_right_view, _right_camera)

func _configure_view(container: TextureRect, view: SubViewport, scale_factor: float) -> void:
	var logical_size := Vector2i(container.size.round())
	if logical_size.x <= 0 or logical_size.y <= 0:
		return
	view.size_2d_override = logical_size
	view.size_2d_override_stretch = true
	var physical_size := Vector2i((Vector2(logical_size) * scale_factor).round())
	if view.size != physical_size:
		view.size = physical_size

func _view_size(view: SubViewport) -> Vector2:
	if view.size_2d_override_stretch and view.size_2d_override.x > 0 and view.size_2d_override.y > 0:
		return Vector2(view.size_2d_override)
	return Vector2(view.size)

func _initialize_cameras() -> void:
	if _cameras_initialized:
		return
	_initialize_camera(_left_view, _left_camera)
	_initialize_camera(_right_view, _right_camera)
	_cameras_initialized = true

func _initialize_camera(view: SubViewport, camera: Camera2D) -> void:
	var view_size := _view_size(view)
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return
	# 竖向取景：铺满视口高度，允许横向裁切。
	var s := maxf(view_size.x / MAP_RECT.size.x, view_size.y / MAP_RECT.size.y)
	camera.zoom = Vector2(s, s)
	camera.position = MAP_RECT.get_center()
	_clamp_camera(view, camera)

func _on_view_resized() -> void:
	_update_view_sizes()

func _min_zoom(view: SubViewport) -> float:
	var view_size := _view_size(view)
	return minf(view_size.x / MAP_RECT.size.x, view_size.y / MAP_RECT.size.y)

func _clamp_camera(view: SubViewport, camera: Camera2D) -> void:
	var view_size := _view_size(view)
	var half := view_size / (2.0 * camera.zoom.x)
	var center := MAP_RECT.get_center()

	if half.x * 2.0 >= MAP_RECT.size.x:
		camera.position.x = center.x
	else:
		camera.position.x = clampf(camera.position.x, MAP_RECT.position.x + half.x, MAP_RECT.end.x - half.x)

	if half.y * 2.0 >= MAP_RECT.size.y:
		camera.position.y = center.y
	else:
		camera.position.y = clampf(camera.position.y, MAP_RECT.position.y + half.y, MAP_RECT.end.y - half.y)

func _zoom_camera_at(side: int, screen_pos: Vector2, factor: float) -> void:
	var container := _left_container if side == Side.LEFT else _right_container
	var view := _left_view if side == Side.LEFT else _right_view
	var camera := _left_camera if side == Side.LEFT else _right_camera
	var local := container.get_global_transform_with_canvas().affine_inverse() * screen_pos
	var offset := local - _view_size(view) * 0.5
	var world_before := camera.position + offset / camera.zoom.x
	var new_zoom := clampf(camera.zoom.x * factor, _min_zoom(view), MAX_ZOOM)
	camera.zoom = Vector2(new_zoom, new_zoom)
	camera.position = world_before - offset / new_zoom
	_clamp_camera(view, camera)

func _pan_camera(side: int, relative: Vector2) -> void:
	var camera := _left_camera if side == Side.LEFT else _right_camera
	var view := _left_view if side == Side.LEFT else _right_view
	camera.position -= relative / camera.zoom.x
	_clamp_camera(view, camera)

func _point_over_menu_button(pos: Vector2) -> bool:
	if _menu_button_layer == null or not _menu_button_layer.visible:
		return false
	var button := _menu_button_layer.get_node_or_null("MenuButton") as Control
	return button != null and button.get_global_rect().has_point(pos)

func _input(event: InputEvent) -> void:
	if get_tree().paused or _menu.visible:
		return
	if event is InputEventScreenTouch and event.pressed and _point_over_menu_button(event.position):
		return
	if event is InputEventMouseButton and event.pressed and _point_over_menu_button(event.position):
		return

	if event is InputEventMouseButton or event is InputEventMouseMotion:
		if Time.get_ticks_msec() < _mouse_suppressed_until:
			return

	if event is InputEventScreenTouch:
		_mouse_suppressed_until = Time.get_ticks_msec() + 400
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_mouse_suppressed_until = Time.get_ticks_msec() + 400
		_handle_touch_drag(event)
	elif event is InputEventMouseButton:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event)

func _handle_touch(event: InputEventScreenTouch) -> void:
	var side := _side_at(event.position)
	if event.pressed:
		var touches: Dictionary = _side_touches[side]
		if touches.size() >= 2:
			return
		var world_pos := _world_from_screen(side, event.position)
		var hit_polis := _polis_at(world_pos) != null

		if touches.size() == 0:
			touches[event.index] = event.position
			_touch_side[event.index] = side
			var started := _begin_drag(side, world_pos)
			_camera_pan[side] = not started
			_pinch_active[side] = false
			_side_pinch_allowed[side] = not hit_polis
		else:
			# 双指缩放必须从两个空白位置开始，且不能有手指落在城邦上。
			if not _side_pinch_allowed[side] or hit_polis:
				return
			touches[event.index] = event.position
			_touch_side[event.index] = side
			_clear_selection(side)
			_camera_pan[side] = false
			_pinch_active[side] = true
			_begin_pinch(side)
	else:
		if not _touch_side.has(event.index):
			return
		var release_side: int = _touch_side[event.index]
		var touches: Dictionary = _side_touches[release_side]
		touches.erase(event.index)
		_touch_side.erase(event.index)

		if _pinch_active[release_side]:
			if touches.size() < 2:
				_pinch_active[release_side] = false
				_camera_pan[release_side] = false
				_side_pinch_allowed[release_side] = false
		elif _dragging[release_side]:
			_end_drag(release_side, _world_from_screen(release_side, event.position))
			_camera_pan[release_side] = false
		elif _camera_pan[release_side]:
			_camera_pan[release_side] = false

		if touches.is_empty():
			_side_pinch_allowed[release_side] = false

func _handle_touch_drag(event: InputEventScreenDrag) -> void:
	if not _touch_side.has(event.index):
		return
	var side: int = _touch_side[event.index]
	var touches: Dictionary = _side_touches[side]
	touches[event.index] = event.position

	if _pinch_active[side]:
		_update_pinch(side)
	elif _dragging[side]:
		_update_drag(side, _world_from_screen(side, event.position))
	elif _camera_pan[side]:
		_pan_camera(side, event.relative)

func _begin_pinch(side: int) -> void:
	var touches: Dictionary = _side_touches[side]
	var points := touches.values()
	if points.size() < 2:
		return
	_pinch_last_center[side] = (points[0] + points[1]) * 0.5
	_pinch_last_distance[side] = points[0].distance_to(points[1])

func _update_pinch(side: int) -> void:
	var touches: Dictionary = _side_touches[side]
	var points := touches.values()
	if points.size() < 2:
		return
	var center: Vector2 = (points[0] + points[1]) * 0.5
	var distance: float = points[0].distance_to(points[1])
	var last_distance: float = _pinch_last_distance[side]
	if last_distance > 0.0:
		_zoom_camera_at(side, center, distance / last_distance)
		_pan_camera(side, _pinch_last_center[side] - center)
	_pinch_last_center[side] = center
	_pinch_last_distance[side] = distance

func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
		_zoom_camera_at(_side_at(event.position), event.position, 1.1)
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
		_zoom_camera_at(_side_at(event.position), event.position, 1.0 / 1.1)
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return

	if event.pressed:
		if _mouse_side != -1:
			return
		var side := _side_at(event.position)
		_mouse_side = side
		_mouse_unit = _begin_drag(side, _world_from_screen(side, event.position))
		_mouse_panning = not _mouse_unit
	else:
		if _mouse_side == -1:
			return
		if _mouse_unit:
			_end_drag(_mouse_side, _world_from_screen(_mouse_side, event.position))
		_mouse_side = -1
		_mouse_unit = false
		_mouse_panning = false

func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if _mouse_side == -1:
		return
	if _mouse_unit:
		_update_drag(_mouse_side, _world_from_screen(_mouse_side, event.position))
	elif _mouse_panning:
		_pan_camera(_mouse_side, event.relative)

func _side_at(screen_pos: Vector2) -> int:
	if _left_container.get_global_rect().has_point(screen_pos):
		return Side.LEFT
	return Side.RIGHT

func _side_faction(side: int) -> Faction.Type:
	return LEFT_FACTION if side == Side.LEFT else RIGHT_FACTION

func _world_from_screen(side: int, screen_pos: Vector2) -> Vector2:
	var container := _left_container if side == Side.LEFT else _right_container
	var view := _left_view if side == Side.LEFT else _right_view
	var local := container.get_global_transform_with_canvas().affine_inverse() * screen_pos
	local.x = clampf(local.x, 0.0, container.size.x)
	local.y = clampf(local.y, 0.0, container.size.y)
	return view.get_canvas_transform().affine_inverse() * local

func _begin_drag(side: int, world_pos: Vector2) -> bool:
	_clear_selection(side)
	var p := _polis_at(world_pos)
	if p == null:
		return false
	if p.get_faction() != _side_faction(side):
		return false
	if GameSettings.is_ai_faction(p.get_faction()):
		return false
	_selected[side] = p
	p.set_selected(true)
	_dragging[side] = true
	_drag_lines[side].visible = true
	_update_drag(side, world_pos)
	return true

func _update_drag(side: int, world_pos: Vector2) -> void:
	if not _dragging[side]:
		return
	var p: Polis = _selected[side]
	if p == null:
		return

	var target := _polis_at(world_pos)
	var valid := (
		target != null
		and target != p
		and p.is_neighbour(target)
		and p.population_now > 0
	)
	var line: Line2D = _drag_lines[side]
	line.points = PackedVector2Array([
		line.to_local(p.global_position),
		line.to_local(world_pos),
	])
	if valid:
		line.default_color = Color(0.9, 0.35, 0.35, 0.95) if side == Side.LEFT else Color(0.4, 0.68, 1.0, 0.95)
	else:
		line.default_color = Color(0.95, 0.75, 0.2, 0.75)

func _end_drag(side: int, world_pos: Vector2) -> void:
	if not _dragging[side]:
		_clear_selection(side)
		return
	var p: Polis = _selected[side]
	var target := _polis_at(world_pos)
	if (
		p != null
		and p.population_now > 0
		and target != null
		and target != p
		and p.is_neighbour(target)
	):
		p.send_army_to(target)
	_clear_selection(side)

func _clear_selection(side: int) -> void:
	var p: Polis = _selected[side]
	if p != null and is_instance_valid(p):
		p.set_selected(false)
	_selected[side] = null
	_dragging[side] = false
	var line: Line2D = _drag_lines[side]
	if line != null:
		line.clear_points()
		line.visible = false

func _on_menu_opened() -> void:
	_clear_selection(Side.LEFT)
	_clear_selection(Side.RIGHT)
	_touch_side.clear()
	_side_touches[Side.LEFT].clear()
	_side_touches[Side.RIGHT].clear()
	_camera_pan[Side.LEFT] = false
	_camera_pan[Side.RIGHT] = false
	_pinch_active[Side.LEFT] = false
	_pinch_active[Side.RIGHT] = false
	_side_pinch_allowed[Side.LEFT] = false
	_side_pinch_allowed[Side.RIGHT] = false
	_mouse_side = -1
	_mouse_unit = false
	_mouse_panning = false

func _polis_at(world_pos: Vector2) -> Polis:
	var best: Polis = null
	var best_distance := CLICK_RADIUS
	for p in _main_map.graph.polises:
		var distance: float = p.global_position.distance_to(world_pos)
		if distance <= best_distance:
			best_distance = distance
			best = p
	return best
