class_name Board
extends Node2D

signal arrow_tapped(arrow_id: int)

const CELL_SIZE := 112.0
const TOP_MARGIN := 176.0
const BOTTOM_MARGIN := 120.0
const SIDE_MARGIN := 28.0

var _session: LevelSession
var _views: Dictionary = {}
var _generation: int = 0
var _cell_size: float = 112.0
var _zoom: float = 1.0
var _pan: Vector2 = Vector2.ZERO
var _fit_scale: float = 1.0
var _viewport_size: Vector2 = Vector2(720, 1280)
var _pressing: bool = false
var _dragged: bool = false
var _pinching: bool = false
var _last_screen: Vector2 = Vector2.ZERO
var _press_screen: Vector2 = Vector2.ZERO
var _pointers: Dictionary = {}
var _pinch_distance: float = 0.0
var _pinch_center: Vector2 = Vector2.ZERO
var _gesture_driven: bool = false


func setup(session: LevelSession) -> void:
	_disconnect_session()
	_generation += 1
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_views.clear()
	_session = session
	var renderer := BoardRenderer.new()
	renderer.columns = session.board.width
	renderer.rows = session.board.height
	_cell_size = _logical_cell(session.board.width)
	_zoom = 1.0
	_pan = Vector2.ZERO
	_pressing = false
	_dragged = false
	_pinching = false
	_pointers.clear()
	_pinch_distance = 0.0
	_pinch_center = Vector2.ZERO
	_gesture_driven = false
	renderer.cell_size = _cell_size
	add_child(renderer)
	var palette_index := 0
	for arrow_id in session.board.arrow_ids():
		var model: ArrowModel = session.board.arrows[arrow_id]
		var view := Arrow.new()
		view.setup(
			model,
			_cell_size,
			_color_for(palette_index),
			session.board.width,
			session.board.height
		)
		add_child(view)
		_views[arrow_id] = view
		palette_index += 1
	_session.removal_accepted.connect(_on_removal_accepted)
	_session.removal_blocked.connect(_on_removal_blocked)


func layout(viewport_size: Vector2) -> void:
	if _session == null:
		return
	_viewport_size = viewport_size
	var raw := Vector2(_session.board.width, _session.board.height) * _cell_size
	var available := Vector2(
		viewport_size.x - SIDE_MARGIN * 2.0,
		viewport_size.y - TOP_MARGIN - BOTTOM_MARGIN
	)
	if raw.x <= 0.0 or raw.y <= 0.0:
		return
	_fit_scale = minf(available.x / raw.x, available.y / raw.y)
	if _fit_scale <= 0.0:
		_fit_scale = 1.0
	_zoom = clampf(_zoom, 1.0, _max_zoom())
	_apply_camera()


func _input(event: InputEvent) -> void:
	if _session == null:
		return
	if event is InputEventMagnifyGesture:
		_handle_magnify(event as InputEventMagnifyGesture)
		return
	if event is InputEventPanGesture:
		_handle_pan_gesture(event as InputEventPanGesture)
		return
	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
		return
	if event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)


func _unhandled_input(event: InputEvent) -> void:
	if _session == null:
		return
	if not _pointers.is_empty() or _gesture_driven:
		return
	if event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
		return
	if event is InputEventMouseMotion and _pressing:
		_handle_mouse_motion(event as InputEventMouseMotion)


func _handle_magnify(magnify: InputEventMagnifyGesture) -> void:
	if _pointers.size() >= 2 and not _gesture_driven:
		return
	if not _pinching and _ui_blocks(magnify.position):
		return
	_gesture_driven = true
	_pinching = true
	_dragged = true
	_zoom_at(_zoom * magnify.factor, magnify.position)
	get_viewport().set_input_as_handled()


func _handle_pan_gesture(pan_event: InputEventPanGesture) -> void:
	if _pointers.size() >= 2 and not _gesture_driven:
		return
	if not _pinching and _ui_blocks(pan_event.position):
		return
	_gesture_driven = true
	_pinching = true
	_dragged = true
	_pan += pan_event.delta
	_apply_camera()
	get_viewport().set_input_as_handled()


func _handle_screen_touch(touch: InputEventScreenTouch) -> void:
	if touch.pressed:
		if _pointers.is_empty():
			_gesture_driven = false
			_pinching = false
		if _ui_blocks(touch.position) and _pointers.is_empty():
			return
		_pointers[touch.index] = touch.position
		if _pointers.size() >= 2:
			_pinching = true
			_dragged = true
			_pinch_distance = _pointer_distance()
			_pinch_center = _pointer_center()
		else:
			_pressing = true
			_dragged = false
			_press_screen = touch.position
			_last_screen = touch.position
		get_viewport().set_input_as_handled()
		return
	_pointers.erase(touch.index)
	if touch.canceled:
		_gesture_driven = true
		_pinching = true
		_dragged = true
		_pinch_distance = 0.0
		get_viewport().set_input_as_handled()
		return
	if _pointers.size() < 2:
		_pinch_distance = 0.0
	if _pointers.size() == 1:
		_last_screen = _pointer_position()
		_press_screen = _last_screen
	if _pointers.is_empty():
		if (
			not _gesture_driven
			and _pressing
			and not _dragged
			and not _pinching
			and _session.accepts_input()
		):
			_tap(touch.position)
		_pressing = false
		_pinching = false
		_gesture_driven = false
	get_viewport().set_input_as_handled()


func _handle_screen_drag(drag: InputEventScreenDrag) -> void:
	if not _pointers.has(drag.index):
		if _ui_blocks(drag.position):
			return
		_pointers[drag.index] = drag.position
	if _gesture_driven:
		_pointers[drag.index] = drag.position
		get_viewport().set_input_as_handled()
		return
	_pointers[drag.index] = drag.position
	if _pointers.size() >= 2:
		_pinching = true
		_dragged = true
		var distance := _pointer_distance()
		var center := _pointer_center()
		if _pinch_distance > 0.0 and distance > 0.0:
			_zoom_at(_zoom * distance / _pinch_distance, _pinch_center)
			_pan += center - _pinch_center
			_apply_camera()
		_pinch_distance = distance
		_pinch_center = center
	elif _pressing:
		if _can_pan() and _press_screen.distance_to(drag.position) >= 16.0:
			_dragged = true
		if _dragged:
			_pan += drag.position - _last_screen
			_apply_camera()
		_last_screen = drag.position
	get_viewport().set_input_as_handled()


func _handle_mouse_button(mouse: InputEventMouseButton) -> void:
	if mouse.button_index == MOUSE_BUTTON_WHEEL_UP:
		_zoom_at(_zoom * 1.12, mouse.position)
		get_viewport().set_input_as_handled()
		return
	if mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_zoom_at(_zoom / 1.12, mouse.position)
		get_viewport().set_input_as_handled()
		return
	if mouse.button_index != MOUSE_BUTTON_LEFT:
		return
	if mouse.pressed:
		_pressing = true
		_dragged = false
		_press_screen = mouse.position
		_last_screen = mouse.position
	else:
		if _pressing and not _dragged and _session.accepts_input():
			_tap(mouse.position)
		_pressing = false
	get_viewport().set_input_as_handled()


func _handle_mouse_motion(motion: InputEventMouseMotion) -> void:
	if (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
		return
	if _can_pan() and _press_screen.distance_to(motion.position) >= 10.0:
		_dragged = true
	if _dragged:
		_pan += motion.position - _last_screen
		_apply_camera()
	_last_screen = motion.position
	get_viewport().set_input_as_handled()


func _tap(screen_point: Vector2) -> void:
	var point := get_canvas_transform().affine_inverse() * screen_point
	var arrow_id := _arrow_at(point)
	if arrow_id == -1:
		return
	arrow_tapped.emit(arrow_id)
	_session.try_remove(arrow_id)


func _zoom_at(next: float, focus: Vector2) -> void:
	var old_scale := _fit_scale * _zoom
	if old_scale <= 0.0:
		return
	var local := (focus - position) / old_scale
	_zoom = clampf(next, 1.0, _max_zoom())
	var new_scale := _fit_scale * _zoom
	_pan = focus - _base_origin() - local * new_scale
	_apply_camera()


func _apply_camera() -> void:
	if _session == null:
		return
	scale = Vector2.ONE * (_fit_scale * _zoom)
	_clamp_pan()
	position = _base_origin() + _pan


func _base_origin() -> Vector2:
	var raw := Vector2(_session.board.width, _session.board.height) * _cell_size
	var scaled := raw * _fit_scale * _zoom
	var available := Vector2(
		_viewport_size.x - SIDE_MARGIN * 2.0,
		_viewport_size.y - TOP_MARGIN - BOTTOM_MARGIN
	)
	return Vector2(
		(_viewport_size.x - scaled.x) * 0.5,
		TOP_MARGIN + (available.y - scaled.y) * 0.5
	)


func _clamp_pan() -> void:
	var raw := Vector2(_session.board.width, _session.board.height) * _cell_size
	var scaled := raw * _fit_scale * _zoom
	var view := Rect2(
		SIDE_MARGIN,
		TOP_MARGIN,
		_viewport_size.x - SIDE_MARGIN * 2.0,
		_viewport_size.y - TOP_MARGIN - BOTTOM_MARGIN
	)
	var base := _base_origin()
	if scaled.x <= view.size.x:
		_pan.x = 0.0
	else:
		var min_x := view.position.x + view.size.x - scaled.x
		var max_x := view.position.x
		_pan.x = clampf(base.x + _pan.x, min_x, max_x) - base.x
	if scaled.y <= view.size.y:
		_pan.y = 0.0
	else:
		var min_y := view.position.y + view.size.y - scaled.y
		var max_y := view.position.y
		_pan.y = clampf(base.y + _pan.y, min_y, max_y) - base.y


func _max_zoom() -> float:
	var screen_cell := _cell_size * _fit_scale
	if screen_cell <= 1.0:
		return 8.0
	return maxf(1.0, 72.0 / screen_cell)


func _logical_cell(grid: int) -> float:
	return minf(CELL_SIZE, 2048.0 / float(maxi(grid, 1)))


func _can_pan() -> bool:
	if _session == null:
		return false
	var raw := Vector2(_session.board.width, _session.board.height) * _cell_size
	var scaled := raw * _fit_scale * _zoom
	var view_width := _viewport_size.x - SIDE_MARGIN * 2.0
	var view_height := _viewport_size.y - TOP_MARGIN - BOTTOM_MARGIN
	return scaled.x > view_width + 1.0 or scaled.y > view_height + 1.0


func _ui_blocks(point: Vector2) -> bool:
	var root := get_parent()
	if root == null:
		return false
	return _control_blocks(root, point)


func _control_blocks(node: Node, point: Vector2) -> bool:
	for child in node.get_children():
		if _control_blocks(child, point):
			return true
	if node is Control:
		var control := node as Control
		if (
			control.mouse_filter == Control.MOUSE_FILTER_STOP
			and control.is_visible_in_tree()
			and control.get_global_rect().has_point(point)
		):
			return true
	return false


func _pointer_position() -> Vector2:
	var points: Array = _pointers.values()
	if points.is_empty():
		return Vector2.ZERO
	return points[0] as Vector2


func _pointer_distance() -> float:
	var points: Array = _pointers.values()
	if points.size() < 2:
		return 0.0
	var first: Vector2 = points[0]
	var second: Vector2 = points[1]
	return first.distance_to(second)


func _pointer_center() -> Vector2:
	var points: Array = _pointers.values()
	if points.size() < 2:
		return Vector2.ZERO
	var first: Vector2 = points[0]
	var second: Vector2 = points[1]
	return (first + second) * 0.5


func _arrow_at(global_point: Vector2) -> int:
	var found_id := -1
	var best_distance := INF
	for key in _views.keys():
		var view: Arrow = _views[key]
		var distance := view.distance_to_global_point(global_point)
		if distance <= view.hit_radius and distance < best_distance:
			best_distance = distance
			found_id = int(key)
	return found_id


func _on_removal_accepted(arrow_id: int) -> void:
	var view: Arrow = _views[arrow_id]
	var generation := _generation
	view.play_exit(func() -> void:
		if generation != _generation:
			return
		_session.commit_remove(arrow_id)
		_views.erase(arrow_id)
		view.queue_free()
	)


func _on_removal_blocked(arrow_id: int, blocker_id: int, _cell: Vector2i) -> void:
	var view: Arrow = _views[arrow_id]
	view.mark_life_spent()
	if blocker_id != arrow_id and _views.has(blocker_id):
		var blocker: Arrow = _views[blocker_id]
		blocker.play_highlight()
	var generation := _generation
	view.play_reject(func() -> void:
		if generation != _generation:
			return
		_session.finish_error_feedback()
	)


func mark_life_spent(arrow_id: int) -> void:
	if not _views.has(arrow_id):
		return
	var view: Arrow = _views[arrow_id]
	view.mark_life_spent()


func show_hint(arrow_id: int) -> void:
	if not _views.has(arrow_id):
		return
	var view: Arrow = _views[arrow_id]
	view.play_hint()


func _disconnect_session() -> void:
	if _session == null:
		return
	if _session.removal_accepted.is_connected(_on_removal_accepted):
		_session.removal_accepted.disconnect(_on_removal_accepted)
	if _session.removal_blocked.is_connected(_on_removal_blocked):
		_session.removal_blocked.disconnect(_on_removal_blocked)


func _color_for(index: int) -> Color:
	var palette: Array[Color] = [
		Color(0.910, 0.365, 0.298),
		Color(0.239, 0.545, 0.992),
		Color(0.949, 0.757, 0.306),
		Color(0.235, 0.749, 0.478),
		Color(0.780, 0.490, 1.0),
	]
	return palette[index % palette.size()]
