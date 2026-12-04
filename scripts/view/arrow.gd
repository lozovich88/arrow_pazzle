class_name Arrow
extends Node2D

const HEAD_LENGTH := 0.40

var arrow_id: int = -1
var _cells: Array[Vector2i] = []
var _direction: Direction.Value = Direction.Value.RIGHT
var _length: int = 1
var _cell_size: float = 112.0
var _color: Color = Color.WHITE
var _board_width: int = 1
var _board_height: int = 1
var _tween: Tween
var _pulse: Tween
var _life_spent: bool = false
var _slide: float = 0.0
var hit_radius: float = 36.0


func setup(
	model: ArrowModel,
	cell_size: float,
	color: Color,
	board_width: int,
	board_height: int
) -> void:
	arrow_id = model.id
	_cells = model.cells()
	_direction = model.direction
	_length = model.length
	_cell_size = cell_size
	hit_radius = maxf(8.0, cell_size * 0.46)
	_color = color
	_board_width = board_width
	_board_height = board_height
	queue_redraw()


func distance_to_global_point(global_point: Vector2) -> float:
	var local_point := to_local(global_point)
	var centers := _centers()
	if centers.is_empty():
		return INF
	var best := INF
	if centers.size() == 1:
		best = local_point.distance_to(centers[0])
	else:
		for index in centers.size() - 1:
			best = minf(
				best,
				_distance_to_segment(local_point, centers[index], centers[index + 1])
			)
	var tip := centers[centers.size() - 1] + _step() * _cell_size * HEAD_LENGTH
	best = minf(best, _distance_to_segment(local_point, centers[centers.size() - 1], tip))
	return best


func play_exit(on_finished: Callable) -> void:
	_stop_tween()
	_stop_pulse()
	z_index = 3
	var path_length := _path_length(_centers())
	var travel := path_length + float(_cells_beyond_head()) * _cell_size + _cell_size
	_slide = 0.0
	_tween = create_tween()
	_tween.tween_method(_set_slide, 0.0, travel, 0.34 / 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.finished.connect(on_finished)


func _set_slide(value: float) -> void:
	_slide = value
	queue_redraw()


func mark_life_spent() -> void:
	_life_spent = true
	queue_redraw()


func play_reject(on_finished: Callable) -> void:
	_stop_tween()
	_stop_pulse()
	var origin := position
	var nudge := _step().orthogonal() * maxf(4.0, _cell_size * 0.15)
	_tween = create_tween()
	_tween.tween_property(self, "position", origin + nudge, 0.05)
	_tween.tween_property(self, "position", origin - nudge, 0.08)
	_tween.tween_property(self, "position", origin, 0.06)
	_tween.finished.connect(on_finished)


func play_hint() -> void:
	_stop_pulse()
	z_index = 2
	_pulse = create_tween()
	_pulse.tween_property(self, "modulate", Color(0.65, 0.88, 1.0), 0.12)
	_pulse.tween_property(self, "modulate", Color.WHITE, 0.12)
	_pulse.tween_property(self, "modulate", Color(0.65, 0.88, 1.0), 0.12)
	_pulse.tween_property(self, "modulate", Color.WHITE, 0.14)
	_pulse.finished.connect(func() -> void:
		z_index = 0
	)


func play_highlight() -> void:
	_stop_pulse()
	z_index = 2
	_pulse = create_tween()
	_pulse.tween_property(self, "modulate", Color(1.7, 1.35, 0.55), 0.08)
	_pulse.tween_property(self, "modulate", Color.WHITE, 0.16)
	_pulse.finished.connect(func() -> void:
		z_index = 0
	)


func _draw() -> void:
	var centers := _display_centers()
	if centers.is_empty():
		return
	var step := _step()
	var head: Vector2 = centers[centers.size() - 1]
	var shaft := maxf(2.0, _cell_size * 0.22)
	var first_step := step
	if centers.size() >= 2:
		first_step = (centers[1] - centers[0]).normalized()
	var tail := centers[0] - first_step * _cell_size * 0.28
	var approach := step
	if centers.size() >= 2:
		approach = (centers[centers.size() - 1] - centers[centers.size() - 2]).normalized()
	var neck := head - approach * _cell_size * 0.06
	var tip := head + step * _cell_size * HEAD_LENGTH
	var shaft_points := PackedVector2Array()
	shaft_points.append(tail)
	for index in range(1, centers.size() - 1):
		shaft_points.append(centers[index])
	shaft_points.append(neck)
	draw_polyline(shaft_points, _color, shaft, true)
	var side := Vector2(-step.y, step.x)
	var head_width := shaft * 1.15
	draw_colored_polygon(
		PackedVector2Array([tip, neck + side * head_width, neck - side * head_width]),
		_color
	)
	if _life_spent:
		draw_circle(tail - first_step * _cell_size * 0.02, maxf(3.0, _cell_size * 0.08), Color(0.91, 0.36, 0.30))


func _display_centers() -> Array[Vector2]:
	var centers := _centers()
	if _slide <= 0.0 or centers.is_empty():
		return centers
	var path_length := _path_length(centers)
	var points: Array[Vector2] = []
	points.append(_point_on_rail(centers, _slide))
	if centers.size() >= 2:
		var covered := 0.0
		for index in range(1, centers.size()):
			covered += centers[index - 1].distance_to(centers[index])
			if covered > _slide and covered < _slide + path_length:
				points.append(centers[index])
	var head_point := _point_on_rail(centers, _slide + path_length)
	if points.is_empty() or points[points.size() - 1].distance_to(head_point) > 0.5:
		points.append(head_point)
	return points


func _point_on_rail(centers: Array[Vector2], distance: float) -> Vector2:
	if centers.is_empty():
		return Vector2.ZERO
	if centers.size() == 1:
		return centers[0] + _step() * distance
	var remaining := distance
	for index in centers.size() - 1:
		var delta := centers[index + 1] - centers[index]
		var segment := delta.length()
		if segment > 0.0 and remaining <= segment:
			return centers[index] + delta * (remaining / segment)
		remaining -= segment
	return centers[centers.size() - 1] + _step() * remaining


func _path_length(centers: Array[Vector2]) -> float:
	var length := 0.0
	for index in range(1, centers.size()):
		length += centers[index - 1].distance_to(centers[index])
	return length


func _centers() -> Array[Vector2]:
	var centers: Array[Vector2] = []
	for cell in _cells:
		centers.append(Vector2(cell) * _cell_size + Vector2(_cell_size, _cell_size) * 0.5)
	return centers


func _step() -> Vector2:
	return Vector2(Direction.vector(_direction))


func _cells_beyond_head() -> int:
	var head := _cells[_cells.size() - 1]
	match _direction:
		Direction.Value.RIGHT:
			return _board_width - head.x
		Direction.Value.LEFT:
			return head.x + 1
		Direction.Value.DOWN:
			return _board_height - head.y
		Direction.Value.UP:
			return head.y + 1
		_:
			return 1


func _distance_to_segment(point: Vector2, start: Vector2, end: Vector2) -> float:
	var segment := end - start
	var length_sq := segment.length_squared()
	if length_sq == 0.0:
		return point.distance_to(start)
	var weight := clampf((point - start).dot(segment) / length_sq, 0.0, 1.0)
	return point.distance_to(start + segment * weight)


func _stop_tween() -> void:
	if _tween != null and _tween.is_valid() and _tween.is_running():
		_tween.kill()


func _stop_pulse() -> void:
	if _pulse != null and _pulse.is_valid() and _pulse.is_running():
		_pulse.kill()
	modulate = Color.WHITE
	z_index = 0
