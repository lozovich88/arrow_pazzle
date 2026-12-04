extends RefCounted


func run() -> int:
	var failed := 0
	failed += _expect("WHEN chain level EXPECT dependency order", _chain_order())
	failed += _expect("WHEN chain solution replayed EXPECT empty board", _chain_replay())
	failed += _expect("WHEN replay runs EXPECT source board unchanged", _replay_keeps_source())
	failed += _expect("WHEN order is illegal EXPECT replay rejected", _illegal_order())
	failed += _expect("WHEN arrows block each other EXPECT unsolved", _cycle())
	failed += _expect("WHEN board is empty EXPECT solved", _empty_board())
	failed += _expect("WHEN arrows are independent EXPECT id order", _independent())
	return failed


func _chain_order() -> bool:
	var solution := LevelSolver.solve(_chain())
	var expected: Array[int] = [3, 2, 1, 4, 5]
	return solution.solved and solution.order == expected


func _chain_replay() -> bool:
	return LevelSolver.replay(_chain(), [3, 2, 1, 4, 5])


func _replay_keeps_source() -> bool:
	var board := _chain()
	var before := board.arrow_ids().size()
	var played := LevelSolver.replay(board, [3, 2, 1, 4, 5])
	return played and board.arrow_ids().size() == before


func _illegal_order() -> bool:
	return not LevelSolver.replay(_chain(), [1, 2, 3, 4, 5])


func _cycle() -> bool:
	var board := BoardModel.new(5, 5)
	_add(board, 1, 2, 2, Direction.Value.RIGHT, 1)
	_add(board, 2, 3, 2, Direction.Value.LEFT, 1)
	var solution := LevelSolver.solve(board)
	return not solution.solved and solution.stuck_ids == [1, 2]


func _empty_board() -> bool:
	var solution := LevelSolver.solve(BoardModel.new(5, 5))
	return solution.solved and solution.order.is_empty()


func _independent() -> bool:
	var board := BoardModel.new(5, 5)
	_add(board, 1, 0, 0, Direction.Value.RIGHT, 1)
	_add(board, 2, 0, 2, Direction.Value.RIGHT, 1)
	var solution := LevelSolver.solve(board)
	var expected: Array[int] = [1, 2]
	return solution.solved and solution.order == expected and LevelSolver.replay(board, solution.order)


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
