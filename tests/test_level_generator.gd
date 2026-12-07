extends RefCounted


func run() -> int:
	var failed := 0
	failed += _expect("WHEN square silhouette is generated EXPECT solvable level", _square())
	failed += _expect("WHEN custom profile is passed EXPECT solvable level", _custom_profile())
	return failed


func _square() -> bool:
	var entry := {
		"level_id": 1,
		"name": "Square",
		"size": 3,
		"target_size": 3,
		"difficulty": "very_easy",
		"rows": ["###", "###", "###"],
	}
	var result: Dictionary = LevelGenerator.generate(entry)
	if result.has("error"):
		push_error(str(result["error"]))
		return false
	var level := LevelData.from_json_text(str(result["json"]))
	var pack := PackSolver.solve(level.board)
	var covered := 0
	var longest := 0
	for arrow_id in level.board.arrow_ids():
		var arrow: ArrowModel = level.board.arrows[arrow_id]
		covered += arrow.length
		longest = maxi(longest, arrow.length)
	return (
		level.is_valid()
		and level.width == 3
		and pack.solved
		and PackSolver.replay(level.board, level.solution)
		and covered == 9
		and longest >= 2
	)


func _custom_profile() -> bool:
	var entry := {
		"level_id": 20,
		"name": "Square",
		"size": 3,
		"target_size": 3,
		"difficulty": "very_easy",
		"rows": ["###", "###", "###"],
		"profile": LevelGenerator.profile_for(1),
		"relax": true,
	}
	var result: Dictionary = LevelGenerator.generate(entry)
	if result.has("error"):
		push_error(str(result["error"]))
		return false
	return int(result["grid"]) == 3 and bool(result["verified"])


func _expect(test_name: String, passed: bool) -> int:
	if passed:
		print("PASS %s" % test_name)
		return 0
	push_error("FAIL %s" % test_name)
	return 1
