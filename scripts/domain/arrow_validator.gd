class_name ArrowValidator
extends RefCounted


static func evaluate(board: BoardModel, arrow_id: int) -> RemovalResult:
	if not board.arrows.has(arrow_id):
		return RemovalResult.ignored()
	var arrow: ArrowModel = board.arrows[arrow_id]
	if arrow.state != ArrowModel.State.IDLE:
		return RemovalResult.ignored()
	var step := Direction.vector(arrow.direction)
	var cell := arrow.head() + step
	while board.contains(cell):
		var blocker_id := _idle_occupant(board, cell)
		if blocker_id != -1:
			return RemovalResult.blocked(blocker_id, cell)
		cell += step
	return RemovalResult.clear()


static func _idle_occupant(board: BoardModel, cell: Vector2i) -> int:
	var occupant_id := board.occupant(cell)
	if occupant_id == -1 or not board.arrows.has(occupant_id):
		return -1
	var occupant: ArrowModel = board.arrows[occupant_id]
	if occupant.state != ArrowModel.State.IDLE:
		return -1
	return occupant_id
