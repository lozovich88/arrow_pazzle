extends RefCounted


func run() -> int:
	var failed := 0
	failed += _expect("WHEN chain level searched EXPECT recorded depth", _chain_depth())
	failed += _expect("WHEN chain order replayed EXPECT empty board", _chain_replay())
	failed += _expect("WHEN search runs EXPECT source board unchanged", _keeps_source())
	failed += _expect("WHEN arrows face each other EXPECT search stops", _cycle())
	failed += _expect("WHEN board is empty EXPECT zero depth", _empty_board())
	failed += _expect("WHEN two arrows are free EXPECT both orders clear", _either_opening())
	failed += _expect("WHEN long arrow is blocked EXPECT blocker leaves first", _long_arrow())
	failed += _expect("WHEN stored order skips a blocker EXPECT replay rejected", _illegal_order())
	return failed


func _chain_depth() -> bool:
	var result := PackSolver.solve(_chain())
	var expected: Array[int] = [3, 2, 1, 4, 5]
	return (
		result.solved
		and result.order == expected
		and result.states_checked == 6
		and result.max_depth == 5
	)


func _chain_replay() -> bool:
	var board := _chain()
	var result := PackSolver.solve(board)
	return PackSolver.replay(board, result.order)


func _keeps_source() -> bool:
	var board := _chain()
	var before := board.arrow_ids().size()
	var result := PackSolver.solve(board)
	return result.solved and board.arrow_ids().size() == before


func _cycle() -> bool:
	var board := BoardModel.new(5, 5)
	_add(board, 1, 2, 2, Direction.Value.RIGHT, 1)
	_add(board, 2, 3, 2, Direction.Value.LEFT, 1)
	var result := PackSolver.solve(board)
	return not result.solved and result.states_checked == 1 and result.max_depth == 0 and result.order.is_empty()


func _empty_board() -> bool:
	var result := PackSolver.solve(BoardModel.new(5, 5))
	return result.solved and result.order.is_empty() and result.states_checked == 1 and result.max_depth == 0


func _either_opening() -> bool:
	var board := BoardModel.new(5, 5)
	_add(board, 1, 0, 0, Direction.Value.RIGHT, 1)
	_add(board, 2, 0, 2, Direction.Value.RIGHT, 1)
	var result := PackSolver.solve(board)
	var expected: Array[int] = [1, 2]
	var reverse: Array[int] = [2, 1]
	return result.solved and result.order == expected and PackSolver.replay(board, result.order) and PackSolver.replay(board, reverse)


func _long_arrow() -> bool:
	var board := BoardModel.new(5, 5)
	_add(board, 1, 0, 1, Direction.Value.RIGHT, 2)
	_add(board, 2, 3, 1, Direction.Value.RIGHT, 1)
	var result := PackSolver.solve(board)
	var expected: Array[int] = [2, 1]
	return result.solved and result.order == expected and PackSolver.replay(board, result.order)


func _illegal_order() -> bool:
	return not PackSolver.replay(_chain(), [1, 2, 3, 4, 5])


func _chain() -> BoardModel:
	var board := BoardModel.new(5, 5)
	_add(board, 1, 0, 2, Direction.Value.RIGHT, 2)
	_add(board, 2, 3, 2, Direction.Value.UP, 1)
	_add(board, 3, 3, 0, Direction.Value.LEFT, 1)
	_add(board, 4, 0, 4, Direction.Value.UP, 1)
	_add(board, 5, 4, 4, Direction.Value.LEFT, 2)
	return board


func _add(
	board: BoardModel,
	arrow_id: int,
	x: int,
	y: int,
	direction: Direction.Value,
	length: int
) -> void:
	var error := board.try_add_arrow(ArrowModel.new(arrow_id, Vector2i(x, y), direction, length))
	if not error.is_empty():
		push_error(error)


func _expect(test_name: String, passed: bool) -> int:
	if passed:
		print("PASS %s" % test_name)
		return 0
	push_error("FAIL %s" % test_name)
	return 1
