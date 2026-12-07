class_name SaveManager
extends RefCounted

const SAVE_PATH := "user://save.cfg"
const DEFAULT_LIVES := 3
const CONTENT_VERSION := 4

var content_version: int = CONTENT_VERSION
var current_level: int = 1
var max_unlocked_level: int = 1
var lives: int = DEFAULT_LIVES
var hints: int = 0
var sound_enabled: bool = true
var vibration_enabled: bool = true
var locale: String = "en"
var ads_removed: bool = false
var completed_since_interstitial: int = 0
var skip_next_interstitial: bool = false
var victories: int = 0
var failures: int = 0
var hints_used: int = 0
var run_active: bool = false
var run_level: int = 1
var run_failed: bool = false
var run_cleared: bool = false
var remaining_arrow_ids: Array[int] = []
var penalized_arrow_ids: Array[int] = []


func load_from(path: String) -> void:
	if not FileAccess.file_exists(path):
		_apply_defaults()
		_migrate_legacy()
		return
	var config := ConfigFile.new()
	if config.load(path) != OK:
		_apply_defaults()
		return
	current_level = maxi(int(config.get_value("progress", "current_level", 1)), 1)
	max_unlocked_level = maxi(int(config.get_value("progress", "max_unlocked_level", current_level)), current_level)
	lives = maxi(int(config.get_value("progress", "lives", DEFAULT_LIVES)), 0)
	hints = maxi(int(config.get_value("progress", "hints", 0)), 0)
	sound_enabled = bool(config.get_value("settings", "sound", true))
	vibration_enabled = bool(config.get_value("settings", "vibration", true))
	locale = str(config.get_value("settings", "locale", "en"))
	if not locale.begins_with("ru"):
		locale = "en"
	else:
		locale = "ru"
	ads_removed = bool(config.get_value("ads", "removed", false))
	completed_since_interstitial = maxi(int(config.get_value("ads", "completed_since_interstitial", 0)), 0)
	skip_next_interstitial = bool(config.get_value("ads", "skip_next_interstitial", false))
	victories = maxi(int(config.get_value("statistics", "victories", 0)), 0)
	failures = maxi(int(config.get_value("statistics", "failures", 0)), 0)
	hints_used = maxi(int(config.get_value("statistics", "hints_used", 0)), 0)
	run_active = bool(config.get_value("run", "active", false))
	run_level = maxi(int(config.get_value("run", "level", current_level)), 1)
	run_failed = bool(config.get_value("run", "failed", false))
	run_cleared = bool(config.get_value("run", "cleared", false))
	remaining_arrow_ids = _read_ids(config, "remaining")
	penalized_arrow_ids = _read_ids(config, "penalized")
	content_version = int(config.get_value("progress", "content_version", 0))
	if content_version != CONTENT_VERSION:
		run_active = false
		run_failed = false
		run_cleared = false
		remaining_arrow_ids = []
		penalized_arrow_ids = []
		content_version = CONTENT_VERSION


func save_to(path: String) -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "content_version", content_version)
	config.set_value("progress", "current_level", current_level)
	config.set_value("progress", "max_unlocked_level", max_unlocked_level)
	config.set_value("progress", "lives", lives)
	config.set_value("progress", "hints", hints)
	config.set_value("settings", "sound", sound_enabled)
	config.set_value("settings", "vibration", vibration_enabled)
	config.set_value("settings", "locale", locale)
	config.set_value("ads", "removed", ads_removed)
	config.set_value("ads", "completed_since_interstitial", completed_since_interstitial)
	config.set_value("ads", "skip_next_interstitial", skip_next_interstitial)
	config.set_value("statistics", "victories", victories)
	config.set_value("statistics", "failures", failures)
	config.set_value("statistics", "hints_used", hints_used)
	config.set_value("run", "active", run_active)
	config.set_value("run", "level", run_level)
	config.set_value("run", "failed", run_failed)
	config.set_value("run", "cleared", run_cleared)
	config.set_value("run", "remaining", _plain_ids(remaining_arrow_ids))
	config.set_value("run", "penalized", _plain_ids(penalized_arrow_ids))
	config.save(path)


func capture_run(board: BoardModel, saved_lives: int, failed: bool, cleared: bool) -> void:
	lives = maxi(saved_lives, 0)
	run_active = true
	run_level = current_level
	run_failed = failed
	run_cleared = cleared
	remaining_arrow_ids = []
	penalized_arrow_ids = []
	for arrow_id in board.arrow_ids():
		var arrow: ArrowModel = board.arrows[arrow_id]
		if arrow.state != ArrowModel.State.IDLE:
			continue
		remaining_arrow_ids.append(arrow_id)
		if arrow.life_spent:
			penalized_arrow_ids.append(arrow_id)


func apply_run(board: BoardModel) -> void:
	if not run_active or run_level != current_level:
		return
	var keep := {}
	for arrow_id in remaining_arrow_ids:
		keep[arrow_id] = true
	var gone: Array[int] = []
	for arrow_id in board.arrow_ids():
		if not keep.has(arrow_id):
			gone.append(arrow_id)
	for arrow_id in gone:
		board.remove_arrow(arrow_id)
	for arrow_id in penalized_arrow_ids:
		if board.arrows.has(arrow_id):
			var arrow: ArrowModel = board.arrows[arrow_id]
			arrow.life_spent = true


func apply_to_audio(audio: AudioService) -> void:
	audio.sound_enabled = sound_enabled
	audio.vibration_enabled = vibration_enabled


func take_audio(audio: AudioService) -> void:
	sound_enabled = audio.sound_enabled
	vibration_enabled = audio.vibration_enabled


func apply_to_policy(policy: AdPolicy) -> void:
	policy.ads_removed = ads_removed
	policy.completed_since_interstitial = completed_since_interstitial
	policy.skip_next_interstitial = skip_next_interstitial


func take_policy(policy: AdPolicy) -> void:
	ads_removed = policy.ads_removed
	completed_since_interstitial = policy.completed_since_interstitial
	skip_next_interstitial = policy.skip_next_interstitial


func _apply_defaults() -> void:
	content_version = CONTENT_VERSION
	current_level = 1
	max_unlocked_level = 1
	lives = DEFAULT_LIVES
	hints = 0
	sound_enabled = true
	vibration_enabled = true
	locale = "en"
	ads_removed = false
	completed_since_interstitial = 0
	skip_next_interstitial = false
	victories = 0
	failures = 0
	hints_used = 0
	run_active = false
	run_level = 1
	run_failed = false
	run_cleared = false
	remaining_arrow_ids = []
	penalized_arrow_ids = []


func _migrate_legacy() -> void:
	var audio := ConfigFile.new()
	if audio.load("user://audio_settings.cfg") == OK:
		sound_enabled = bool(audio.get_value("audio", "sound", sound_enabled))
		vibration_enabled = bool(audio.get_value("audio", "vibration", vibration_enabled))
	var ads := ConfigFile.new()
	if ads.load("user://ad_policy.cfg") == OK:
		ads_removed = bool(ads.get_value("ads", "removed", ads_removed))
		completed_since_interstitial = maxi(
			int(ads.get_value("ads", "completed_since_interstitial", completed_since_interstitial)),
			0
		)
		skip_next_interstitial = bool(ads.get_value("ads", "skip_next_interstitial", skip_next_interstitial))


func _plain_ids(ids: Array[int]) -> Array:
	var plain: Array = []
	for arrow_id in ids:
		plain.append(arrow_id)
	return plain


func _read_ids(config: ConfigFile, key: String) -> Array[int]:
	var result: Array[int] = []
	var value: Variant = config.get_value("run", key, [])
	if typeof(value) != TYPE_ARRAY and typeof(value) != TYPE_PACKED_INT32_ARRAY:
		return result
	for item in value:
		result.append(int(item))
	return result
