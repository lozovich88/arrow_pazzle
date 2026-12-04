extends RefCounted

const SETTINGS_PATH := "user://audio_settings_test.cfg"
const AudioServiceScript = preload("res://scripts/services/audio_service.gd")


func run() -> int:
	var failed := 0
	failed += _expect("WHEN settings are saved EXPECT both flags restored", _roundtrip())
	failed += _expect("WHEN sound is disabled EXPECT vibration stays enabled", _sound_off_keeps_vibration())
	failed += _expect("WHEN vibration is disabled EXPECT sound stays enabled", _vibration_off_keeps_sound())
	failed += _expect("WHEN settings file is broken EXPECT defaults", _broken_file())
	_delete_settings()
	return failed


func _roundtrip() -> bool:
	var original = AudioServiceScript.new()
	original.sound_enabled = false
	original.vibration_enabled = false
	original.save_to(SETTINGS_PATH)
	var restored = AudioServiceScript.new()
	restored.load_from(SETTINGS_PATH)
	var passed: bool = restored.sound_enabled == false and restored.vibration_enabled == false
	original.free()
	restored.free()
	return passed


func _sound_off_keeps_vibration() -> bool:
	var original = AudioServiceScript.new()
	original.sound_enabled = false
	original.vibration_enabled = true
	original.save_to(SETTINGS_PATH)
	var restored = AudioServiceScript.new()
	restored.load_from(SETTINGS_PATH)
	var passed: bool = restored.sound_enabled == false and restored.vibration_enabled == true
	original.free()
	restored.free()
	return passed


func _vibration_off_keeps_sound() -> bool:
	var original = AudioServiceScript.new()
	original.sound_enabled = true
	original.vibration_enabled = false
	original.save_to(SETTINGS_PATH)
	var restored = AudioServiceScript.new()
	restored.load_from(SETTINGS_PATH)
	var passed: bool = restored.sound_enabled == true and restored.vibration_enabled == false
	original.free()
	restored.free()
	return passed


func _broken_file() -> bool:
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	file.store_string("this is not a config")
	file.close()
	var audio = AudioServiceScript.new()
	audio.sound_enabled = false
	audio.vibration_enabled = false
	audio.load_from(SETTINGS_PATH)
	var passed: bool = audio.sound_enabled == true and audio.vibration_enabled == true
	audio.free()
	return passed


func _delete_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))


func _expect(test_name: String, passed: bool) -> int:
	if passed:
		print("PASS %s" % test_name)
		return 0
	push_error("FAIL %s" % test_name)
	return 1
