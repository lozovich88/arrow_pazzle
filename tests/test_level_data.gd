extends RefCounted


func run() -> int:
	var failed := 0
	failed += _expect("WHEN level file loaded EXPECT valid board", _level_file_valid())
	failed += _expect("WHEN level file solved EXPECT stored order", _level_file_order())
	failed += _expect("WHEN arrows overlap EXPECT invalid level", _overlap())
	failed += _expect("WHEN arrow leaves board EXPECT invalid level", _out_of_bounds())
	failed += _expect("WHEN level has a cycle EXPECT invalid level", _cycle())
	failed += _expect("WHEN stored order is illegal EXPECT invalid level", _bad_solution())
	failed += _expect("WHEN arrow count mismatches EXPECT invalid level", _bad_count())
	return failed


func _level_file_valid() -> bool:
	var level := _load_file()
	return level.is_valid() and level.lives == 3 and level.width == level.height


func _level_file_order() -> bool:
	var level := _load_file()
	var solution := LevelSolver.solve(level.board)
	return level.is_valid() and solution.order == level.solution


func _overlap() -> bool:
	var level := LevelData.from_json_text(_json([
		_arrow(1, 1, 1, "RIGHT", 2),
		_arrow(2, 2, 1, "DOWN", 1),
	], [2, 1]))
	return not level.is_valid()


func _out_of_bounds() -> bool:
	var level := LevelData.from_json_text(_json([
		_arrow(1, 4, 0, "RIGHT", 2),
	], [1]))
	return not level.is_valid()


func _cycle() -> bool:
	var level := LevelData.from_json_text(_json([
		_arrow(1, 2, 2, "RIGHT", 1),
		_arrow(2, 3, 2, "LEFT", 1),
	], [1, 2]))
	return not level.is_valid()


func _bad_solution() -> bool:
	var level := LevelData.from_json_text(_json([
		_arrow(1, 0, 2, "RIGHT", 2),
		_arrow(2, 3, 2, "UP", 1),
		_arrow(3, 3, 0, "LEFT", 1),
		_arrow(4, 0, 4, "UP", 1),
		_arrow(5, 4, 4, "LEFT", 2),
	], [1, 2, 3, 4, 5]))
	return not level.is_valid()


func _bad_count() -> bool:
	var level := LevelData.from_json_text(_json([
		_arrow(1, 0, 0, "RIGHT", 1),
	], [1], 2))
	return not level.is_valid()


func _load_file() -> LevelData:
	return LevelData.from_json_text(FileAccess.get_file_as_string("res://resources/levels/level_001.json"))


func _json(arrows: Array, solution: Array, arrow_count: int = -1) -> String:
	var count := arrow_count
	if count == -1:
		count = arrows.size()
	return JSON.stringify({
		"width": 5,
		"height": 5,
		"lives": 3,
		"difficulty": "tutorial",
		"arrow_count": count,
		"arrows": arrows,
		"solution": solution,
	})


func _arrow(arrow_id: int, x: int, y: int, direction: String, length: int) -> Dictionary:
	return {"id": arrow_id, "x": x, "y": y, "dir": direction, "length": length}


func _expect(test_name: String, passed: bool) -> int:
	if passed:
		print("PASS %s" % test_name)
		return 0
	push_error("FAIL %s" % test_name)
	return 1
