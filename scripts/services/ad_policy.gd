class_name AdPolicy
extends RefCounted

const SETTINGS_PATH := "user://ad_policy.cfg"
const TRAINING_LEVELS := 5
const COMPLETED_PER_INTERSTITIAL := 3

var ads_removed: bool = false
var completed_since_interstitial: int = 0
var skip_next_interstitial: bool = false


func note_rewarded_shown() -> void:
	skip_next_interstitial = true


func evaluate_completion(level_number: int) -> String:
	if ads_removed or level_number <= TRAINING_LEVELS:
		return "none"
	completed_since_interstitial += 1
	if completed_since_interstitial < COMPLETED_PER_INTERSTITIAL:
		return "none"
	completed_since_interstitial = 0
	if skip_next_interstitial:
		skip_next_interstitial = false
		return "skip"
	return "show"


func wants_interstitial(level_number: int, during_gameplay: bool, is_retry: bool) -> bool:
	if (
		ads_removed
		or during_gameplay
		or is_retry
		or level_number <= TRAINING_LEVELS
		or skip_next_interstitial
	):
		return false
	return completed_since_interstitial >= COMPLETED_PER_INTERSTITIAL


func defer_interstitial() -> void:
	completed_since_interstitial = COMPLETED_PER_INTERSTITIAL


func save_to(path: String) -> void:
	var config := ConfigFile.new()
	config.set_value("ads", "removed", ads_removed)
	config.set_value("ads", "completed_since_interstitial", completed_since_interstitial)
	config.set_value("ads", "skip_next_interstitial", skip_next_interstitial)
	config.save(path)


func load_from(path: String) -> void:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		ads_removed = false
		completed_since_interstitial = 0
		skip_next_interstitial = false
		return
	ads_removed = bool(config.get_value("ads", "removed", false))
	completed_since_interstitial = int(config.get_value("ads", "completed_since_interstitial", 0))
	skip_next_interstitial = bool(config.get_value("ads", "skip_next_interstitial", false))
