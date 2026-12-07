extends SceneTree


func _initialize() -> void:
	var failed := 0
	failed += preload("res://tests/test_arrow_validator.gd").new().run()
	failed += preload("res://tests/test_level_solver.gd").new().run()
	failed += preload("res://tests/test_level_data.gd").new().run()
	failed += preload("res://tests/test_level_session.gd").new().run()
	failed += preload("res://tests/test_hint_service.gd").new().run()
	failed += preload("res://tests/test_audio_settings.gd").new().run()
	failed += preload("res://tests/test_monetization.gd").new().run()
	failed += preload("res://tests/test_save_manager.gd").new().run()
	failed += preload("res://tests/test_pack_solver.gd").new().run()
	failed += preload("res://tests/test_svg_mask.gd").new().run()
	failed += preload("res://tests/test_level_generator.gd").new().run()
	failed += preload("res://tests/test_locale.gd").new().run()
	failed += preload("res://tests/test_pack_levels.gd").new().run()
	if failed == 0:
		print("ALL TESTS PASSED")
	else:
		push_error("TESTS FAILED: %d" % failed)
	quit(failed)
