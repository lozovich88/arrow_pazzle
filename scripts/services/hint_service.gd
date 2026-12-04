class_name HintService
extends RefCounted


static func guidance(board: BoardModel) -> int:
	for arrow_id in board.arrow_ids():
		var arrow: ArrowModel = board.arrows[arrow_id]
		if arrow.state != ArrowModel.State.IDLE:
			continue
		if ArrowValidator.evaluate(board, arrow_id).kind == RemovalResult.Kind.CLEAR:
			return arrow_id
	return -1


static func hint(board: BoardModel) -> int:
	var solution := LevelSolver.solve(board)
	if not solution.solved or solution.order.is_empty():
		return -1
	return solution.order[0]
