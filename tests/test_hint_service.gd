extends RefCounted


func run() -> int:
	var failed := 0
	failed += _expect("WHEN one arrow is free EXPECT guidance and hint match", _single_free_arrow())
	failed += _expect("WHEN blocker starts moving EXPECT hint follows the opened arrow", _hint_after_release())
	failed += _expect("WHEN arrow is leaving EXPECT hint skips it", _hint_skips_leaving())
	failed += _expect("WHEN arrows block each other EXPECT no hint", _cycle_has_no_hint())
	failed += _expect("WHEN board is empty EXPECT no hint", _empty_has_no_hint())
	failed += _expect("WHEN several arrows are free EXPECT hint is a legal move", _independent_hint_is_legal())
	return failed


func _single_free_arrow() -> bool:
	var board := _chain()
	return HintService.guidance(board) == 3 and HintService.hint(board) == 3


func _hint_after_release() -> bool:
	var board := _chain()
	board.release_cells(3)
	return HintService.guidance(board) == 2 and HintService.hint(board) == 2


func _hint_skips_leaving() -> bool:
	var board := _chain()
	board.release_cells(3)
	var hinted := HintService.hint(board)
	var arrow: ArrowModel = board.arrows[3]
	return hinted != 3 and arrow.state == ArrowModel.State.LEAVING


func _cycle_has_no_hint() -> bool:
	var board := BoardModel.new(5, 5)
	_add(board, 1, 2, 2, Direction.Value.RIGHT, 1)
	_add(board, 2, 3, 2, Direction.Value.LEFT, 1)
	return HintService.guidance(board) == -1 and HintService.hint(board) == -1


func _empty_has_no_hint() -> bool:
	var board := BoardModel.new(5, 5)
	return HintService.guidance(board) == -1 and HintService.hint(board) == -1


func _independent_hint_is_legal() -> bool:
	var board := BoardModel.new(5, 5)
	_add(board, 1, 0, 0, Direction.Value.RIGHT, 1)
	_add(board, 2, 0, 2, Direction.Value.RIGHT, 1)
	var hinted := HintService.hint(board)
	if hinted != 1 and hinted != 2:
		return false
	return ArrowValidator.evaluate(board, hinted).kind == RemovalResult.Kind.CLEAR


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
