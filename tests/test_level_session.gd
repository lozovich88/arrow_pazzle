extends RefCounted


func run() -> int:
	var failed := 0
	failed += _expect("WHEN clear tap EXPECT leaving", _clear_sets_leaving())
	failed += _expect("WHEN clear tap EXPECT cell becomes free", _clear_frees_cell())
	failed += _expect("WHEN blocker starts moving EXPECT next arrow opens", _next_arrow_opens())
	failed += _expect("WHEN leaving commits EXPECT cell freed", _commit_removes())
	failed += _expect("WHEN path is blocked EXPECT arrow stays idle", _blocked_stays())
	failed += _expect("WHEN commit before accept EXPECT arrow remains", _early_commit())
	failed += _expect("WHEN tapped while leaving EXPECT still leaving", _second_tap())
	failed += _expect("WHEN last arrow commits EXPECT level cleared", _last_arrow_clears())
	failed += _expect("WHEN path is blocked EXPECT one life lost", _blocked_costs_one_life())
	failed += _expect("WHEN clear tap EXPECT lives unchanged", _clear_keeps_lives())
	failed += _expect("WHEN error repeats before feedback EXPECT one life lost", _repeat_during_feedback())
	failed += _expect("WHEN same arrow errs again EXPECT lives unchanged", _same_arrow_does_not_cost_again())
	failed += _expect("WHEN another arrow errs EXPECT another life lost", _other_arrow_costs_life())
	failed += _expect("WHEN spent arrow becomes free EXPECT no extra life", _spent_arrow_leaves_without_another_life())
	failed += _expect("WHEN lives reach zero EXPECT failure after feedback", _zero_lives_fail_after_feedback())
	failed += _expect("WHEN lives remain EXPECT no failure", _lives_remain())
	failed += _expect("WHEN level already failed EXPECT lives stay at zero", _no_loss_after_failure())
	failed += _expect("WHEN leaving arrow tapped EXPECT lives unchanged", _ignored_keeps_lives())
	failed += _expect("WHEN life restored after failure EXPECT play continues", _restore_after_failure())
	failed += _expect("WHEN lives are full EXPECT restore does nothing", _restore_at_full())
	return failed


func _clear_sets_leaving() -> bool:
	var session := _session_with([_spec(1, 0, 0, Direction.Value.RIGHT, 1)])
	session.try_remove(1)
	var arrow: ArrowModel = session.board.arrows[1]
	return arrow.state == ArrowModel.State.LEAVING


func _clear_frees_cell() -> bool:
	var session := _session_with([_spec(1, 0, 0, Direction.Value.RIGHT, 1)])
	session.try_remove(1)
	var arrow: ArrowModel = session.board.arrows[1]
	return arrow.state == ArrowModel.State.LEAVING and session.board.occupant(Vector2i(0, 0)) == -1


func _next_arrow_opens() -> bool:
	var session := _blocked_session()
	session.try_remove(2)
	var result := ArrowValidator.evaluate(session.board, 1)
	return result.kind == RemovalResult.Kind.CLEAR and session.board.arrows.has(2)


func _commit_removes() -> bool:
	var session := _session_with([_spec(1, 0, 0, Direction.Value.RIGHT, 1)])
	session.try_remove(1)
	session.commit_remove(1)
	return session.board.is_empty() and session.board.occupant(Vector2i(0, 0)) == -1


func _blocked_stays() -> bool:
	var session := _session_with([
		_spec(1, 0, 2, Direction.Value.RIGHT, 1),
		_spec(2, 2, 2, Direction.Value.DOWN, 1),
	])
	session.try_remove(1)
	var arrow: ArrowModel = session.board.arrows[1]
	return arrow.state == ArrowModel.State.IDLE and session.board.occupant(Vector2i(0, 2)) == 1


func _early_commit() -> bool:
	var session := _session_with([_spec(1, 0, 0, Direction.Value.RIGHT, 1)])
	session.commit_remove(1)
	return session.board.arrow_ids().size() == 1


func _second_tap() -> bool:
	var session := _session_with([_spec(1, 0, 0, Direction.Value.RIGHT, 1)])
	session.try_remove(1)
	session.try_remove(1)
	var arrow: ArrowModel = session.board.arrows[1]
	return arrow.state == ArrowModel.State.LEAVING and session.board.occupant(Vector2i(0, 0)) == -1


func _last_arrow_clears() -> bool:
	var session := _session_with([_spec(1, 0, 0, Direction.Value.RIGHT, 1)])
	var flag := {"cleared": false}
	session.level_cleared.connect(func() -> void:
		flag["cleared"] = true
	)
	session.try_remove(1)
	var cleared_before_commit: bool = flag["cleared"]
	session.commit_remove(1)
	var cleared_after_commit: bool = flag["cleared"]
	return not cleared_before_commit and cleared_after_commit


func _blocked_costs_one_life() -> bool:
	var session := _blocked_session()
	session.try_remove(1)
	return session.lives == 2


func _clear_keeps_lives() -> bool:
	var session := _session_with([_spec(1, 0, 0, Direction.Value.RIGHT, 1)])
	session.try_remove(1)
	return session.lives == session.max_lives


func _repeat_during_feedback() -> bool:
	var session := _blocked_session()
	session.try_remove(1)
	session.try_remove(1)
	return session.lives == 2


func _same_arrow_does_not_cost_again() -> bool:
	var session := _blocked_session()
	session.try_remove(1)
	session.finish_error_feedback()
	session.try_remove(1)
	var arrow: ArrowModel = session.board.arrows[1]
	return session.lives == 2 and arrow.life_spent


func _other_arrow_costs_life() -> bool:
	var session := _session_with([
		_spec(1, 0, 2, Direction.Value.RIGHT, 1),
		_spec(2, 4, 2, Direction.Value.LEFT, 1),
		_spec(3, 2, 2, Direction.Value.DOWN, 1),
	])
	session.try_remove(1)
	session.finish_error_feedback()
	session.try_remove(2)
	var first: ArrowModel = session.board.arrows[1]
	var second: ArrowModel = session.board.arrows[2]
	return session.lives == 1 and first.life_spent and second.life_spent


func _spent_arrow_leaves_without_another_life() -> bool:
	var session := _blocked_session()
	session.try_remove(1)
	session.finish_error_feedback()
	session.try_remove(2)
	session.try_remove(1)
	var arrow: ArrowModel = session.board.arrows[1]
	return session.lives == 2 and arrow.state == ArrowModel.State.LEAVING


func _zero_lives_fail_after_feedback() -> bool:
	var session := _blocked_session(1)
	var flag := {"failed": false}
	session.level_failed.connect(func() -> void:
		flag["failed"] = true
	)
	session.try_remove(1)
	var failed_before_feedback: bool = flag["failed"]
	session.finish_error_feedback()
	var failed_after_feedback: bool = flag["failed"]
	return session.lives == 0 and not failed_before_feedback and failed_after_feedback


func _lives_remain() -> bool:
	var session := _blocked_session()
	var flag := {"failed": false}
	session.level_failed.connect(func() -> void:
		flag["failed"] = true
	)
	session.try_remove(1)
	session.finish_error_feedback()
	var failed: bool = flag["failed"]
	return session.lives == 2 and not failed


func _no_loss_after_failure() -> bool:
	var session := _blocked_session(1)
	session.try_remove(1)
	session.finish_error_feedback()
	session.try_remove(1)
	return session.lives == 0


func _restore_after_failure() -> bool:
	var session := _blocked_session(1)
	session.try_remove(1)
	session.finish_error_feedback()
	var restored := session.restore_life()
	return restored and session.lives == 1 and session.accepts_input() and session.board.arrows.has(1)


func _restore_at_full() -> bool:
	var session := _session_with([_spec(1, 0, 0, Direction.Value.RIGHT, 1)])
	var restored := session.restore_life()
	return not restored and session.lives == session.max_lives


func _ignored_keeps_lives() -> bool:
	var session := _session_with([_spec(1, 0, 0, Direction.Value.RIGHT, 1)])
	session.try_remove(1)
	session.try_remove(1)
	return session.lives == session.max_lives


func _blocked_session(starting_lives: int = 3) -> LevelSession:
	return _session_with([
		_spec(1, 0, 2, Direction.Value.RIGHT, 1),
		_spec(2, 2, 2, Direction.Value.DOWN, 1),
	], starting_lives)


func _session_with(specs: Array, starting_lives: int = 3) -> LevelSession:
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
	var session := LevelSession.new()
	session.setup(board, starting_lives)
	return session


func _spec(arrow_id: int, x: int, y: int, direction: Direction.Value, length: int) -> Dictionary:
	return {"id": arrow_id, "x": x, "y": y, "dir": direction, "length": length}


func _expect(test_name: String, passed: bool) -> int:
	if passed:
		print("PASS %s" % test_name)
		return 0
	push_error("FAIL %s" % test_name)
	return 1
