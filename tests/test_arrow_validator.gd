extends RefCounted


func run() -> int:
	var failed := 0
	failed += _expect("WHEN open path EXPECT clear", _open_path())
	failed += _expect("WHEN path is blocked EXPECT blocker cell", _blocked_path())
	failed += _expect("WHEN head is on right edge EXPECT clear", _edge(Direction.Value.RIGHT, Vector2i(4, 2)))
	failed += _expect("WHEN head is on left edge EXPECT clear", _edge(Direction.Value.LEFT, Vector2i(0, 2)))
	failed += _expect("WHEN head is on bottom edge EXPECT clear", _edge(Direction.Value.DOWN, Vector2i(2, 4)))
	failed += _expect("WHEN head is on top edge EXPECT clear", _edge(Direction.Value.UP, Vector2i(2, 0)))
	failed += _expect("WHEN long arrow has empty ray EXPECT clear", _long_arrow_does_not_block_itself())
	failed += _expect("WHEN cell beyond long body is occupied EXPECT that blocker", _long_arrow_sees_far_blocker())
	failed += _expect("WHEN right ray is blocked EXPECT that blocker", _blocked_direction(Direction.Value.RIGHT, Vector2i(3, 2)))
	failed += _expect("WHEN left ray is blocked EXPECT that blocker", _blocked_direction(Direction.Value.LEFT, Vector2i(1, 2)))
	failed += _expect("WHEN down ray is blocked EXPECT that blocker", _blocked_direction(Direction.Value.DOWN, Vector2i(2, 3)))
	failed += _expect("WHEN up ray is blocked EXPECT that blocker", _blocked_direction(Direction.Value.UP, Vector2i(2, 1)))
	failed += _expect("WHEN arrows face each other EXPECT both blocked", _mutual_block())
	failed += _expect("WHEN two arrows stand on one ray EXPECT nearest blocker", _nearest_blocker())
	failed += _expect("WHEN arrow is leaving EXPECT ignored", _leaving_is_ignored())
	failed += _expect("WHEN leaving arrow releases cells EXPECT it does not block", _leaving_releases_cells())
	return failed


func _open_path() -> bool:
	var board := _board([_spec(1, 0, 2, Direction.Value.RIGHT, 2)])
	var result := ArrowValidator.evaluate(board, 1)
	return result.kind == RemovalResult.Kind.CLEAR


func _blocked_path() -> bool:
	var board := _board([
		_spec(1, 0, 2, Direction.Value.RIGHT, 2),
		_spec(2, 3, 2, Direction.Value.DOWN, 1),
	])
	var result := ArrowValidator.evaluate(board, 1)
	var expected_cell := Vector2i(3, 2)
	return (
		result.kind == RemovalResult.Kind.BLOCKED
		and result.blocker_id == 2
		and result.cell == expected_cell
	)


func _edge(direction: Direction.Value, origin: Vector2i) -> bool:
	var board := _board([_spec(1, origin.x, origin.y, direction, 1)])
	var result := ArrowValidator.evaluate(board, 1)
	return result.kind == RemovalResult.Kind.CLEAR


func _long_arrow_does_not_block_itself() -> bool:
	var board := _board([_spec(1, 0, 0, Direction.Value.RIGHT, 3)])
	var result := ArrowValidator.evaluate(board, 1)
	return result.kind == RemovalResult.Kind.CLEAR


func _long_arrow_sees_far_blocker() -> bool:
	var board := _board([
		_spec(1, 0, 0, Direction.Value.RIGHT, 3),
		_spec(2, 4, 0, Direction.Value.DOWN, 1),
	])
	var result := ArrowValidator.evaluate(board, 1)
	return result.kind == RemovalResult.Kind.BLOCKED and result.blocker_id == 2 and result.cell == Vector2i(4, 0)


func _blocked_direction(direction: Direction.Value, blocker_origin: Vector2i) -> bool:
	var board := _board([
		_spec(1, 2, 2, direction, 1),
		_spec(2, blocker_origin.x, blocker_origin.y, Direction.Value.DOWN, 1),
	])
	var result := ArrowValidator.evaluate(board, 1)
	return result.kind == RemovalResult.Kind.BLOCKED and result.blocker_id == 2 and result.cell == blocker_origin


func _mutual_block() -> bool:
	var board := _board([
		_spec(1, 2, 2, Direction.Value.RIGHT, 1),
		_spec(2, 3, 2, Direction.Value.LEFT, 1),
	])
	var first := ArrowValidator.evaluate(board, 1)
	var second := ArrowValidator.evaluate(board, 2)
	return first.kind == RemovalResult.Kind.BLOCKED and second.kind == RemovalResult.Kind.BLOCKED


func _nearest_blocker() -> bool:
	var board := _board([
		_spec(1, 0, 2, Direction.Value.RIGHT, 1),
		_spec(2, 2, 2, Direction.Value.DOWN, 1),
		_spec(3, 4, 2, Direction.Value.DOWN, 1),
	])
	var result := ArrowValidator.evaluate(board, 1)
	return result.kind == RemovalResult.Kind.BLOCKED and result.blocker_id == 2 and result.cell == Vector2i(2, 2)


func _leaving_is_ignored() -> bool:
	var board := _board([_spec(1, 0, 2, Direction.Value.RIGHT, 1)])
	var arrow: ArrowModel = board.arrows[1]
	arrow.state = ArrowModel.State.LEAVING
	var result := ArrowValidator.evaluate(board, 1)
	return result.kind == RemovalResult.Kind.IGNORED


func _leaving_releases_cells() -> bool:
	var board := _board([
		_spec(1, 3, 2, Direction.Value.UP, 1),
		_spec(2, 0, 2, Direction.Value.RIGHT, 1),
	])
	board.release_cells(1)
	var result := ArrowValidator.evaluate(board, 2)
	return result.kind == RemovalResult.Kind.CLEAR and board.occupant(Vector2i(3, 2)) == -1


func _board(specs: Array) -> BoardModel:
	var board := BoardModel.new(5, 5)
	for spec in specs:
		var data: Dictionary = spec
		var error := board.try_add_arrow(ArrowModel.new(
			int(data["id"]),
			Vector2i(int(data["x"]), int(data["y"])),
			data["dir"],
			int(data["length"])
		))
		if not error.is_empty():
			push_error(error)
	return board


func _spec(arrow_id: int, x: int, y: int, direction: Direction.Value, length: int) -> Dictionary:
	return {"id": arrow_id, "x": x, "y": y, "dir": direction, "length": length}


func _expect(test_name: String, passed: bool) -> int:
	if passed:
		print("PASS %s" % test_name)
		return 0
	push_error("FAIL %s" % test_name)
	return 1
