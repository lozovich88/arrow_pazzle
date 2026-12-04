class_name BoardModel
extends RefCounted

var width: int
var height: int
var arrows: Dictionary = {}
var _occupancy: PackedInt32Array = PackedInt32Array()


func _init(board_width: int, board_height: int) -> void:
	width = board_width
	height = board_height
	if width > 0 and height > 0:
		_occupancy.resize(width * height)
		_occupancy.fill(-1)


func contains(cell: Vector2i) -> bool:
	return (
		cell.x >= 0
		and cell.y >= 0
		and cell.x < width
		and cell.y < height
	)


func occupant(cell: Vector2i) -> int:
	return _occupancy[_index(cell)]


func arrow_ids() -> Array[int]:
	var ids: Array[int] = []
	for key in arrows.keys():
		ids.append(int(key))
	ids.sort()
	return ids


func is_empty() -> bool:
	return arrows.is_empty()


func try_add_arrow(arrow: ArrowModel) -> String:
	if arrows.has(arrow.id):
		return "Повторяющийся id стрелки %d" % arrow.id
	if arrow.length < 1:
		return "Длина стрелки %d должна быть больше нуля" % arrow.id
	var step := Direction.vector(arrow.direction)
	if step == Vector2i.ZERO:
		return "У стрелки %d нет направления" % arrow.id
	var own_cells: Dictionary = {}
	var arrow_cells := arrow.cells()
	if arrow_cells.size() != arrow.length:
		return "Длина стрелки %d не совпадает с её клетками" % arrow.id
	var previous := Vector2i(-1, -1)
	for index in arrow_cells.size():
		var cell: Vector2i = arrow_cells[index]
		if not contains(cell):
			return "Стрелка %d выходит за поле в клетке %d,%d" % [arrow.id, cell.x, cell.y]
		if index > 0:
			var delta := cell - previous
			if absi(delta.x) + absi(delta.y) != 1:
				return "Стрелка %d разорвана" % arrow.id
		var cell_index := _index(cell)
		if own_cells.has(cell_index):
			return "Стрелка %d пересекает сама себя" % arrow.id
		if _occupancy[cell_index] != -1:
			return "Стрелка %d пересекает стрелку %d" % [arrow.id, _occupancy[cell_index]]
		own_cells[cell_index] = true
		previous = cell
	var ray := arrow.head() + step
	while contains(ray):
		if own_cells.has(_index(ray)):
			return "Стрелка %d блокирует сама себя" % arrow.id
		ray += step
	arrows[arrow.id] = arrow
	for cell in arrow.cells():
		_occupancy[_index(cell)] = arrow.id
	return ""


func release_cells(arrow_id: int) -> void:
	var arrow: ArrowModel = arrows[arrow_id]
	for cell in arrow.cells():
		var cell_index := _index(cell)
		if _occupancy[cell_index] == arrow_id:
			_occupancy[cell_index] = -1
	arrow.state = ArrowModel.State.LEAVING


func remove_arrow(arrow_id: int) -> void:
	var arrow: ArrowModel = arrows[arrow_id]
	for cell in arrow.cells():
		var cell_index := _index(cell)
		if _occupancy[cell_index] == arrow_id:
			_occupancy[cell_index] = -1
	arrow.state = ArrowModel.State.REMOVED
	arrows.erase(arrow_id)


func clone() -> BoardModel:
	var copy := BoardModel.new(width, height)
	for arrow_id in arrow_ids():
		var source: ArrowModel = arrows[arrow_id]
		if source.state == ArrowModel.State.LEAVING:
			copy.arrows[source.id] = source.duplicate_model()
			continue
		var arrow := source.duplicate_model()
		var saved_state := arrow.state
		arrow.state = ArrowModel.State.IDLE
		var error := copy.try_add_arrow(arrow)
		arrow.state = saved_state
		if not error.is_empty():
			push_error(error)
	return copy


func _index(cell: Vector2i) -> int:
	return cell.y * width + cell.x
