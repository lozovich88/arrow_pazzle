extends Node

## Yandex demo units. Replace both with the real ad unit ids before release.
const INTERSTITIAL_UNIT := "demo-interstitial-yandex"
const REWARDED_UNIT := "demo-rewarded-yandex"
const MAX_ATTEMPTS := 3

const _MockAdService = preload("res://scripts/services/mock_ad_service.gd")

var ads_removed: bool = false:
	set(value):
		ads_removed = value
		if _mock != null:
			_mock.ads_removed = value

var _plugin
var _mock: _MockAdService
var _rewarded_ready: bool = false
var _interstitial_ready: bool = false
var _rewarded_attempts: int = 0
var _interstitial_attempts: int = 0
var _reward_callback: Callable = Callable()
var _interstitial_pending: bool = false


func _ready() -> void:
	if OS.get_name() == "Android" and Engine.has_singleton("YandexAds"):
		_plugin = Engine.get_singleton("YandexAds")
		_plugin.interstitial_loaded.connect(_on_interstitial_loaded)
		_plugin.interstitial_load_failed.connect(_on_interstitial_load_failed)
		_plugin.interstitial_closed.connect(_on_interstitial_closed)
		_plugin.rewarded_loaded.connect(_on_rewarded_loaded)
		_plugin.rewarded_load_failed.connect(_on_rewarded_load_failed)
		_plugin.rewarded_closed.connect(_on_rewarded_closed)
		_plugin.initialize(INTERSTITIAL_UNIT, REWARDED_UNIT)
		return
	_mock = _MockAdService.new()
	_mock.ads_removed = ads_removed
	add_child(_mock)


func is_rewarded_available() -> bool:
	if ads_removed:
		return false
	if _plugin != null:
		if _reward_callback.is_valid():
			return false
		return _rewarded_ready or _rewarded_attempts < MAX_ATTEMPTS
	if _mock == null:
		return false
	return _mock.is_rewarded_available()


func is_interstitial_available() -> bool:
	if ads_removed:
		return false
	if _plugin != null:
		if _interstitial_pending:
			return false
		return _interstitial_ready or _interstitial_attempts < MAX_ATTEMPTS
	if _mock == null:
		return false
	return _mock.is_interstitial_available()


func show_rewarded(placement: String, callback: Callable) -> void:
	if ads_removed:
		callback.call(false)
		return
	if _plugin == null:
		if _mock == null:
			callback.call(false)
			return
		_mock.show_rewarded(placement, callback)
		return
	if _reward_callback.is_valid() or (not _rewarded_ready and _rewarded_attempts >= MAX_ATTEMPTS):
		callback.call(false)
		return
	_reward_callback = callback
	if _rewarded_ready:
		_plugin.showRewarded()
		return
	_plugin.loadRewarded()


func show_interstitial(placement: String) -> void:
	if ads_removed or _interstitial_pending:
		return
	if _plugin == null:
		if _mock != null:
			_mock.show_interstitial(placement)
		return
	if not _interstitial_ready and _interstitial_attempts >= MAX_ATTEMPTS:
		return
	_interstitial_pending = true
	if _interstitial_ready:
		_plugin.showInterstitial()
		return
	_plugin.loadInterstitial()


func _on_interstitial_loaded() -> void:
	_interstitial_ready = true
	_interstitial_attempts = 0
	if _interstitial_pending:
		_plugin.showInterstitial()


func _on_interstitial_load_failed(_reason: String) -> void:
	_interstitial_ready = false
	_interstitial_attempts += 1
	_interstitial_pending = false
	_schedule_interstitial_retry()


func _on_interstitial_closed() -> void:
	_interstitial_ready = false
	_interstitial_pending = false


func _on_rewarded_loaded() -> void:
	_rewarded_ready = true
	_rewarded_attempts = 0
	if _reward_callback.is_valid():
		_plugin.showRewarded()


func _on_rewarded_load_failed(_reason: String) -> void:
	_rewarded_ready = false
	_rewarded_attempts += 1
	_finish_reward(false)
	_schedule_rewarded_retry()


func _on_rewarded_closed(success: bool) -> void:
	_rewarded_ready = false
	_finish_reward(success)


func _finish_reward(success: bool) -> void:
	var callback := _reward_callback
	_reward_callback = Callable()
	if callback.is_valid():
		callback.call(success)


func _schedule_interstitial_retry() -> void:
	if _interstitial_attempts >= MAX_ATTEMPTS or _plugin == null:
		return
	get_tree().create_timer(20.0).timeout.connect(_preload_interstitial, CONNECT_ONE_SHOT)


func _schedule_rewarded_retry() -> void:
	if _rewarded_attempts >= MAX_ATTEMPTS or _plugin == null:
		return
	get_tree().create_timer(20.0).timeout.connect(_preload_rewarded, CONNECT_ONE_SHOT)


func _preload_interstitial() -> void:
	if _plugin == null or _interstitial_ready:
		return
	_plugin.loadInterstitial()


func _preload_rewarded() -> void:
	if _plugin == null or _rewarded_ready:
		return
	_plugin.loadRewarded()
