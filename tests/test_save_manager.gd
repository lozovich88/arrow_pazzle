extends RefCounted

const SAVE_PATH := "user://save_manager_test.cfg"
const SaveManagerScript = preload("res://scripts/services/save_manager.gd")


func run() -> int:
	var failed := 0
	failed += _expect("WHEN progress saved EXPECT values restored", _roundtrip())
	failed += _expect("WHEN run saved EXPECT board restored", _run_restored())
	failed += _expect("WHEN leaving arrow saved EXPECT it stays gone", _leaving_stays_gone())
	failed += _expect("WHEN save file is missing EXPECT defaults", _missing_file())
	failed += _expect("WHEN save file is broken EXPECT defaults", _broken_file())
	failed += _expect("WHEN save is from an older pack EXPECT run dropped", _old_pack())
	_delete_save()
	return failed


func _roundtrip() -> bool:
	var original = SaveManagerScript.new()
	original.current_level = 1
	original.max_unlocked_level = 1
	original.lives = 2
	original.hints = 4
	original.sound_enabled = false
	original.vibration_enabled = true
	original.ads_removed = true
	original.completed_since_interstitial = 2
	original.skip_next_interstitial = true
	original.victories = 3
	original.failures = 1
	original.hints_used = 5
	original.save_to(SAVE_PATH)
	var loaded = SaveManagerScript.new()
	loaded.load_from(SAVE_PATH)
	return (
		loaded.current_level == 1
		and loaded.max_unlocked_level == 1
		and loaded.lives == 2
		and loaded.hints == 4
		and loaded.sound_enabled == false
		and loaded.vibration_enabled == true
		and loaded.ads_removed == true
		and loaded.completed_since_interstitial == 2
		and loaded.skip_next_interstitial == true
		and loaded.victories == 3
		and loaded.failures == 1
		and loaded.hints_used == 5
	)


func _run_restored() -> bool:
	var original_board := _board_with_two()
	original_board.remove_arrow(2)
	var kept: ArrowModel = original_board.arrows[1]
	kept.life_spent = true
	var original = SaveManagerScript.new()
	original.capture_run(original_board, 2, false, false)
	original.save_to(SAVE_PATH)
	var loaded = SaveManagerScript.new()
	loaded.load_from(SAVE_PATH)
	var restored := _board_with_two()
	loaded.apply_run(restored)
	var arrow: ArrowModel = restored.arrows[1]
	return (
		loaded.lives == 2
		and restored.arrows.has(1)
		and not restored.arrows.has(2)
		and arrow.life_spent
	)


func _leaving_stays_gone() -> bool:
	var original_board := _board_with_two()
	original_board.release_cells(2)
	var original = SaveManagerScript.new()
	original.capture_run(original_board, 3, false, false)
	original.save_to(SAVE_PATH)
	var loaded = SaveManagerScript.new()
	loaded.load_from(SAVE_PATH)
	var restored := _board_with_two()
	loaded.apply_run(restored)
	return restored.arrows.has(1) and not restored.arrows.has(2)


func _missing_file() -> bool:
	_delete_save()
	var loaded = SaveManagerScript.new()
	loaded.lives = 1
	loaded.load_from(SAVE_PATH)
	return loaded.lives == 3 and loaded.current_level == 1 and not loaded.run_active


func _broken_file() -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string("this is not a config")
	file.close()
	var loaded = SaveManagerScript.new()
	loaded.lives = 1
	loaded.current_level = 4
	loaded.load_from(SAVE_PATH)
	return loaded.lives == 3 and loaded.current_level == 1 and loaded.hints == 0


func _old_pack() -> bool:
	var config := ConfigFile.new()
	config.set_value("progress", "content_version", 0)
	config.set_value("progress", "current_level", 1)
	config.set_value("run", "active", true)
	config.set_value("run", "remaining", [1, 2, 3])
	config.save(SAVE_PATH)
	var loaded = SaveManagerScript.new()
	loaded.load_from(SAVE_PATH)
	return not loaded.run_active and loaded.remaining_arrow_ids.is_empty() and loaded.current_level == 1


func _board_with_two() -> BoardModel:
	var board := BoardModel.new(5, 5)
	board.try_add_arrow(ArrowModel.new(1, Vector2i(0, 0), Direction.Value.RIGHT, 1))
	board.try_add_arrow(ArrowModel.new(2, Vector2i(0, 2), Direction.Value.RIGHT, 1))
	return board


func _delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _expect(test_name: String, passed: bool) -> int:
	if passed:
		print("PASS %s" % test_name)
		return 0
	push_error("FAIL %s" % test_name)
	return 1
