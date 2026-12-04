class_name ArrowModel
extends RefCounted

enum State { IDLE, LEAVING, REMOVED }

var id: int
var origin: Vector2i
var direction: Direction.Value
var length: int
var state: State
var life_spent: bool
var _path: Array[Vector2i] = []


func _init(
	arrow_id: int,
	arrow_origin: Vector2i,
	arrow_direction: Direction.Value,
	arrow_length: int
) -> void:
	id = arrow_id
	origin = arrow_origin
	direction = arrow_direction
	length = arrow_length
	state = State.IDLE
	life_spent = false
	var step := Direction.vector(direction)
	for offset in length:
		_path.append(origin + step * offset)


static func from_cells(
	arrow_id: int,
	cells: Array[Vector2i],
	exit_direction: Direction.Value
) -> ArrowModel:
	var arrow := ArrowModel.new(arrow_id, cells[0], exit_direction, cells.size())
	arrow._path = cells.duplicate()
	return arrow


func head() -> Vector2i:
	return _path[_path.size() - 1]


func cells() -> Array[Vector2i]:
	return _path.duplicate()


func duplicate_model() -> ArrowModel:
	var copy := from_cells(id, _path, direction)
	copy.state = state
	copy.life_spent = life_spent
	return copy
