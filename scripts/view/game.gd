extends Control

const LEVEL_PATH := "res://resources/levels/level_001.json"
const LEVEL_COUNT := 20

@onready var _title: Label = $Title
@onready var _lives: Label = $Lives
@onready var _message: Label = $Message
@onready var _board: Board = $Board
@onready var _game_over: Control = $GameOver
@onready var _game_over_text: Label = $GameOver/Card/Text
@onready var _retry: Button = $GameOver/Card/Retry
@onready var _hint_button: Button = $Hint
@onready var _sound_button: Button = $SoundToggle
@onready var _vibration_button: Button = $VibrationToggle
@onready var _continue_button: Button = $GameOver/Card/Continue
@onready var _restore_button: Button = $RestoreLife

const _AudioService = preload("res://scripts/services/audio_service.gd")
const _AdPolicy = preload("res://scripts/services/ad_policy.gd")
const _YandexAdService = preload("res://scripts/services/yandex_ad_service.gd")
const _SaveManager = preload("res://scripts/services/save_manager.gd")
const _VictoryBurst = preload("res://scripts/view/victory_burst.gd")

var _session: LevelSession
var _font: SystemFont
var _audio: AudioService
var _ads: _YandexAdService
var _ad_policy: AdPolicy
var _save: SaveManager
var _menu: Control
var _level_select: Control
var _menu_button: Button
var _menu_play: Button
var _menu_levels: Button
var _menu_generator: Button
var _menu_language: Button
var _menu_subtitle: Label
var _menu_sound: Button
var _menu_vibration: Button
var _level_scroll: ScrollContainer
var _level_grid: GridContainer
var _level_buttons: Array[Button] = []
var _loaded_level: int = 0
var _level_title: Label
var _level_back: Button
var _victory: Control
var _victory_dimmer: ColorRect
var _victory_burst: _VictoryBurst
var _victory_card: Panel
var _victory_mark: Label
var _victory_text: Label
var _victory_next: Button
var _victory_menu: Button
var _victory_tween: Tween
var _victory_level: int = 0
var _victory_has_next: bool = false


func _ready() -> void:
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Segoe UI", "Roboto", "Noto Sans"])
	_title.add_theme_font_override("font", _font)
	_lives.add_theme_font_override("font", _font)
	_message.add_theme_font_override("font", _font)
	_game_over_text.add_theme_font_override("font", _font)
	_retry.add_theme_font_override("font", _font)
	_hint_button.add_theme_font_override("font", _font)
	_sound_button.add_theme_font_override("font", _font)
	_vibration_button.add_theme_font_override("font", _font)
	_continue_button.add_theme_font_override("font", _font)
	_restore_button.add_theme_font_override("font", _font)
	_audio = _AudioService.new()
	add_child(_audio)
	_save = _SaveManager.new()
	_save.load_from(_SaveManager.SAVE_PATH)
	TranslationServer.set_locale(_save.locale)
	_save.apply_to_audio(_audio)
	_ad_policy = _AdPolicy.new()
	_save.apply_to_policy(_ad_policy)
	_ads = _YandexAdService.new()
	_ads.ads_removed = _ad_policy.ads_removed
	add_child(_ads)
	_retry.pressed.connect(_on_retry)
	_hint_button.pressed.connect(_on_hint)
	_continue_button.pressed.connect(_on_continue)
	_restore_button.pressed.connect(_on_restore_life)
	_sound_button.pressed.connect(_on_sound_toggled)
	_vibration_button.pressed.connect(_on_vibration_toggled)
	_board.arrow_tapped.connect(_on_arrow_tapped)
	_apply_theme()
	_build_menu_button()
	_build_menu()
	_build_level_select()
	_build_victory()
	_apply_copy()
	get_viewport().size_changed.connect(_on_viewport_resized)
	_show_main_menu(false)


func _start_level(resume: bool) -> void:
	_hide_victory()
	var level := _load_level()
	_title.text = tr("Level %d") % _save.current_level
	_loaded_level = _save.current_level
	if not level.is_valid():
		_lives.text = ""
		_message.text = "\n".join(level.errors)
		_message.visible = true
		_game_over.visible = false
		return
	_message.visible = false
	_game_over.visible = false
	_session = LevelSession.new()
	_session.lives_changed.connect(_on_lives_changed)
	_session.removal_accepted.connect(_on_arrow_removed)
	_session.removal_blocked.connect(_on_arrow_blocked)
	_session.level_cleared.connect(_on_level_cleared)
	_session.level_failed.connect(_on_level_failed)
	_session.setup(level.board, level.lives)
	var resume_run: bool = resume and _save.run_active and _save.run_level == _save.current_level
	if resume_run:
		_save.apply_run(level.board)
		if _save.lives <= 0 and not _save.run_failed and not _save.run_cleared:
			_save.failures += 1
			_save.run_failed = true
			_persist()
		if level.board.is_empty() and not _save.run_cleared:
			_save.victories += 1
			_save.run_cleared = true
			_persist()
		_session.restore_progress(_save.lives, _save.run_failed, _save.run_cleared)
	else:
		_save.capture_run(level.board, level.lives, false, false)
		_persist()
	_show_lives(_session.lives, _session.max_lives)
	_update_restore_button()
	_board.setup(_session)
	for arrow_id in _save.penalized_arrow_ids:
		_board.mark_life_spent(arrow_id)
	if _session.is_failed():
		_game_over.visible = true
	if _session.is_cleared():
		_message.text = tr("Board cleared")
		_message.visible = true
	_on_viewport_resized()


func _load_level() -> LevelData:
	var path: String = "res://resources/levels/level_%03d.json" % _save.current_level
	if not FileAccess.file_exists(path):
		_save.current_level = 1
		_save.max_unlocked_level = maxi(_save.max_unlocked_level, 1)
		path = LEVEL_PATH
	if not FileAccess.file_exists(path):
		var missing := LevelData.new()
		missing.errors.append(tr("Level file was not found"))
		return missing
	return LevelData.from_json_text(FileAccess.get_file_as_string(path))


func _on_viewport_resized() -> void:
	_board.layout(get_viewport_rect().size)
	_fit_level_grid()


func _on_lives_changed(lives: int) -> void:
	_show_lives(lives, _session.max_lives)
	_update_restore_button()
	_persist_run()


func _on_level_cleared() -> void:
	_message.visible = false
	_audio.play_win()
	_update_restore_button()
	_save.victories += 1
	var completed: int = _save.current_level
	var next_level: int = completed + 1
	var next_path: String = "res://resources/levels/level_%03d.json" % next_level
	var advanced: bool = FileAccess.file_exists(next_path)
	if advanced:
		_save.current_level = next_level
		_save.max_unlocked_level = maxi(_save.max_unlocked_level, next_level)
		_save.run_active = false
		_save.run_cleared = false
		_save.run_failed = false
		_save.remaining_arrow_ids = []
		_save.penalized_arrow_ids = []
	_show_completion_interstitial(completed)
	if advanced:
		_persist()
	else:
		_persist_run()
	_show_victory(completed, advanced)


func _on_arrow_tapped(_arrow_id: int) -> void:
	_audio.play_tap()


func _on_arrow_removed(_arrow_id: int) -> void:
	_audio.play_remove()
	_persist_run()


func _on_arrow_blocked(_arrow_id: int, _blocker_id: int, _cell: Vector2i) -> void:
	_audio.play_error()


func _on_level_failed() -> void:
	if _session.board.is_empty():
		return
	_game_over.visible = true
	_update_restore_button()
	_save.failures += 1
	_persist_run()


func _on_retry() -> void:
	_audio.play_tap()
	_start_level(false)


func _on_hint() -> void:
	_audio.play_tap()
	if _session == null or not _session.can_hint():
		return
	if _save.hints > 0:
		_save.hints -= 1
		_record_hint_use()
		_show_hint()
		return
	_request_reward("hint", _on_hint_reward)


func _on_restore_life() -> void:
	_audio.play_tap()
	if _session == null or not _session.can_top_up_life():
		return
	_request_reward("restore_life", _grant_life)


func _on_continue() -> void:
	_audio.play_tap()
	if _session == null or not _session.is_failed():
		return
	_request_reward("extra_attempt", _grant_life)


func _request_reward(placement: String, on_success: Callable) -> void:
	_ads.ads_removed = _ad_policy.ads_removed
	if _ad_policy.ads_removed:
		on_success.call()
		return
	if not _ads.is_rewarded_available():
		_message.text = tr("Ads unavailable")
		_message.visible = true
		return
	_ads.show_rewarded(placement, func(success: bool) -> void:
		if not success:
			return
		_ad_policy.note_rewarded_shown()
		_save.take_policy(_ad_policy)
		_persist()
		on_success.call()
	)


func _on_hint_reward() -> void:
	_record_hint_use()
	_show_hint()


func _record_hint_use() -> void:
	_save.hints_used += 1
	_persist()


func _show_hint() -> void:
	if _session == null or not _session.can_hint():
		return
	var arrow_id := HintService.hint(_session.board)
	if arrow_id == -1:
		return
	_message.visible = false
	_board.show_hint(arrow_id)


func _grant_life() -> void:
	if _session == null or not _session.restore_life():
		return
	_game_over.visible = false
	_message.visible = false


func _show_completion_interstitial(completed_level: int) -> void:
	var decision: String = _ad_policy.evaluate_completion(completed_level)
	_ads.ads_removed = _ad_policy.ads_removed
	if decision == "show" and _ads.is_interstitial_available():
		_ads.show_interstitial("level_complete")
	elif decision == "show":
		_ad_policy.defer_interstitial()
	_save.take_policy(_ad_policy)


func _on_sound_toggled() -> void:
	if _audio.sound_enabled:
		_audio.play_tap()
		_audio.sound_enabled = false
	else:
		_audio.sound_enabled = true
		_audio.play_tap()
	_save.take_audio(_audio)
	_persist()
	_refresh_audio_buttons()


func _on_vibration_toggled() -> void:
	if _audio.vibration_enabled:
		_audio.vibrate(18)
		_audio.vibration_enabled = false
	else:
		_audio.vibration_enabled = true
		_audio.vibrate(18)
	_save.take_audio(_audio)
	_persist()
	_refresh_audio_buttons()


func _refresh_audio_buttons() -> void:
	_apply_toggle(_sound_button, tr("Sound"), _audio.sound_enabled)
	_apply_toggle(_vibration_button, tr("Vibration"), _audio.vibration_enabled)
	if _menu_sound != null:
		_apply_toggle(_menu_sound, tr("Sound"), _audio.sound_enabled)
	if _menu_vibration != null:
		_apply_toggle(_menu_vibration, tr("Vibration"), _audio.vibration_enabled)


func _apply_toggle(button: Button, label: String, enabled: bool) -> void:
	button.text = label if enabled else tr("%s off") % label
	button.modulate = Color(1, 1, 1, 1) if enabled else Color(1, 1, 1, 0.45)


func _persist_run() -> void:
	if _session == null or _loaded_level != _save.current_level:
		return
	_save.capture_run(
		_session.board,
		_session.lives,
		_session.is_failed(),
		_session.is_cleared()
	)
	_persist()


func _persist() -> void:
	_save.save_to(_SaveManager.SAVE_PATH)


func _update_restore_button() -> void:
	_restore_button.visible = _session != null and _session.can_top_up_life()


func _show_lives(lives: int, max_lives: int) -> void:
	_lives.add_theme_color_override("font_color", Palette.INK)
	var parts: PackedStringArray = PackedStringArray()
	for index in max_lives:
		parts.append("♥" if index < lives else "♡")
	_lives.text = "  ".join(parts)


func _build_menu_button() -> void:
	_menu_button = Button.new()
	_menu_button.text = tr("Menu")
	_menu_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_menu_button.offset_left = 16.0
	_menu_button.offset_top = -108.0
	_menu_button.offset_right = 150.0
	_menu_button.offset_bottom = -40.0
	_style_button(_menu_button, Palette.BLUE)
	_apply_font(_menu_button, 20)
	_menu_button.pressed.connect(_on_menu_pressed)
	add_child(_menu_button)


func _build_menu() -> void:
	_menu = _screen()
	var box := _column(_menu)
	var title := Label.new()
	title.text = "Arrow Puzzle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(title, 52)
	title.add_theme_color_override("font_color", Palette.ICE)
	box.add_child(title)
	_menu_subtitle = Label.new()
	_menu_subtitle.text = tr("Clear the arrows until the board is empty")
	_menu_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_menu_subtitle, 22)
	_menu_subtitle.add_theme_color_override("font_color", Palette.STEEL)
	box.add_child(_menu_subtitle)
	_menu_play = _action_button(tr("Play"), Palette.ICE)
	_menu_play.custom_minimum_size = Vector2(0, 76)
	_menu_play.pressed.connect(_on_play_pressed)
	box.add_child(_menu_play)
	_menu_levels = _action_button(tr("Levels"), Palette.BLUE)
	_menu_levels.custom_minimum_size = Vector2(0, 76)
	_menu_levels.pressed.connect(_show_level_select)
	box.add_child(_menu_levels)
	_menu_generator = _action_button(tr("Generator"), Palette.BLUE)
	_menu_generator.custom_minimum_size = Vector2(0, 76)
	_menu_generator.pressed.connect(_open_generator)
	box.add_child(_menu_generator)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 16)
	_menu_sound = _action_button(tr("Sound"), Palette.NAVY)
	_menu_sound.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_sound.custom_minimum_size = Vector2(0, 64)
	_menu_sound.pressed.connect(_on_sound_toggled)
	_menu_vibration = _action_button(tr("Vibration"), Palette.NAVY)
	_menu_vibration.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_vibration.custom_minimum_size = Vector2(0, 64)
	_menu_vibration.pressed.connect(_on_vibration_toggled)
	_menu_language = _action_button("EN", Palette.NAVY)
	_menu_language.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_language.custom_minimum_size = Vector2(0, 64)
	_menu_language.pressed.connect(_on_language)
	toggles.add_child(_menu_sound)
	toggles.add_child(_menu_vibration)
	toggles.add_child(_menu_language)
	box.add_child(toggles)
	add_child(_menu)


func _build_level_select() -> void:
	_level_select = _screen()
	var box := _column(_level_select)
	_level_title = Label.new()
	_level_title.text = tr("Levels")
	_level_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_level_title, 40)
	_level_title.add_theme_color_override("font_color", Palette.ICE)
	box.add_child(_level_title)
	_level_scroll = ScrollContainer.new()
	_level_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_level_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_level_grid = GridContainer.new()
	_level_grid.columns = 4
	_level_grid.add_theme_constant_override("h_separation", 12)
	_level_grid.add_theme_constant_override("v_separation", 12)
	_level_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_scroll.resized.connect(_fit_level_grid)
	_level_scroll.add_child(_level_grid)
	box.add_child(_level_scroll)
	for level_id in _level_count():
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 108)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_level_picked.bind(level_id + 1))
		_apply_font(button, 18)
		_level_grid.add_child(button)
		_level_buttons.append(button)
	_level_back = _action_button(tr("Back"), Palette.BLUE)
	_level_back.custom_minimum_size = Vector2(0, 68)
	_level_back.pressed.connect(_show_main_menu.bind(true))
	box.add_child(_level_back)
	_level_select.visible = false
	add_child(_level_select)


func _build_victory() -> void:
	_victory = Control.new()
	_victory.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory.visible = false
	_victory_dimmer = ColorRect.new()
	_victory_dimmer.color = Color(Palette.INK, 0.78)
	_victory_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory.add_child(_victory_dimmer)
	_victory_burst = _VictoryBurst.new()
	_victory_burst.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_victory.add_child(_victory_burst)
	_victory_card = Panel.new()
	_victory_card.set_anchors_preset(Control.PRESET_CENTER)
	_victory_card.offset_left = -220.0
	_victory_card.offset_top = -180.0
	_victory_card.offset_right = 220.0
	_victory_card.offset_bottom = 180.0
	_victory_card.pivot_offset = Vector2(220.0, 180.0)
	_victory_card.add_theme_stylebox_override("panel", _flat(Palette.NAVY))
	_victory.add_child(_victory_card)
	_victory_mark = Label.new()
	_victory_mark.text = "✓"
	_victory_mark.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_victory_mark.offset_left = -48.0
	_victory_mark.offset_top = 16.0
	_victory_mark.offset_right = 48.0
	_victory_mark.offset_bottom = 92.0
	_victory_mark.pivot_offset = Vector2(48.0, 38.0)
	_victory_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apply_font(_victory_mark, 56)
	_victory_mark.add_theme_color_override("font_color", Color("F5EBFA"))
	_victory_card.add_child(_victory_mark)
	_victory_text = Label.new()
	_victory_text.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_victory_text.offset_left = 24.0
	_victory_text.offset_top = 100.0
	_victory_text.offset_right = -24.0
	_victory_text.offset_bottom = 176.0
	_victory_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_victory_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_victory_text, 28)
	_victory_text.add_theme_color_override("font_color", Palette.ICE)
	_victory_card.add_child(_victory_text)
	_victory_next = _action_button(tr("Next"), Palette.ICE)
	_victory_next.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_victory_next.offset_left = -140.0
	_victory_next.offset_top = -148.0
	_victory_next.offset_right = 140.0
	_victory_next.offset_bottom = -84.0
	_victory_next.pressed.connect(_on_next_level)
	_victory_card.add_child(_victory_next)
	_victory_menu = _action_button(tr("Menu"), Palette.NAVY)
	_victory_menu.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_victory_menu.offset_left = -140.0
	_victory_menu.offset_top = -72.0
	_victory_menu.offset_right = 140.0
	_victory_menu.offset_bottom = -16.0
	_victory_menu.pressed.connect(_on_victory_menu)
	_victory_card.add_child(_victory_menu)
	add_child(_victory)


func _show_victory(completed: int, has_next: bool) -> void:
	var opening := not _victory.visible
	_victory_level = completed
	_victory_has_next = has_next
	if has_next:
		_victory_text.text = tr("Level %d complete") % completed
	else:
		_victory_text.text = tr("All levels complete")
	_victory_next.visible = has_next
	if opening:
		_prepare_victory_animation()
	_victory.visible = true
	if opening:
		_play_victory_animation()


func _prepare_victory_animation() -> void:
	if _victory_tween != null and _victory_tween.is_valid():
		_victory_tween.kill()
	_victory_dimmer.color = Color(Palette.INK, 0.0)
	_victory_card.scale = Vector2(0.7, 0.7)
	_victory_card.modulate.a = 0.0
	_victory_mark.scale = Vector2(0.15, 0.15)


func _play_victory_animation() -> void:
	_victory_burst.play()
	_victory_tween = create_tween()
	_victory_tween.set_parallel(true)
	_victory_tween.tween_property(_victory_dimmer, "color:a", 0.78, 0.26)
	_victory_tween.tween_property(_victory_card, "modulate:a", 1.0, 0.2)
	_victory_tween.tween_property(_victory_card, "scale", Vector2.ONE, 0.46) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	_victory_tween.tween_property(_victory_mark, "scale", Vector2.ONE, 0.42) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT) \
		.set_delay(0.16)


func _hide_victory() -> void:
	if _victory == null:
		return
	if _victory_tween != null and _victory_tween.is_valid():
		_victory_tween.kill()
	if _victory_burst != null:
		_victory_burst.stop()
	_victory.visible = false


func _on_next_level() -> void:
	_audio.play_tap()
	_hide_victory()
	_start_level(true)


func _on_victory_menu() -> void:
	_hide_victory()
	_show_main_menu(true)


func _show_main_menu(play_sound: bool) -> void:
	if play_sound:
		_audio.play_tap()
	_hide_victory()
	_persist_run()
	_menu_play.text = tr("Continue") if _save.run_active else tr("Play")
	_menu.visible = true
	_level_select.visible = false


func _show_level_select() -> void:
	_audio.play_tap()
	_refresh_level_buttons()
	_menu.visible = false
	_level_select.visible = true
	_fit_level_grid()


func _on_menu_pressed() -> void:
	_show_main_menu(true)


func _on_language() -> void:
	_audio.play_tap()
	_save.locale = "en" if _save.locale == "ru" else "ru"
	TranslationServer.set_locale(_save.locale)
	_persist()
	_apply_copy()
	if _victory != null and _victory.visible:
		_show_victory(_victory_level, _victory_has_next)


func _apply_theme() -> void:
	var background := $Background as ColorRect
	background.color = Palette.STEEL
	background.visible = true
	_title.add_theme_color_override("font_color", Palette.INK)
	_message.add_theme_color_override("font_color", Palette.INK)
	_game_over_text.add_theme_color_override("font_color", Palette.ICE)
	_style_button(_retry, Palette.ICE)
	_style_button(_continue_button, Palette.BLUE)
	_style_button(_hint_button, Palette.BLUE)
	_style_button(_sound_button, Palette.NAVY)
	_style_button(_vibration_button, Palette.NAVY)
	_style_button(_restore_button, Palette.BLUE)
	var dimmer := $GameOver/Dimmer as ColorRect
	dimmer.color = Color(Palette.INK, 0.78)
	var card := $GameOver/Card as Panel
	card.add_theme_stylebox_override("panel", _flat(Palette.NAVY))


func _apply_copy() -> void:
	_menu_button.text = tr("Menu")
	_menu_subtitle.text = tr("Clear the arrows until the board is empty")
	_menu_levels.text = tr("Levels")
	_menu_generator.text = tr("Generator")
	_menu_language.text = "RU" if Locale.language() == "ru" else "EN"
	_level_title.text = tr("Levels")
	_level_back.text = tr("Back")
	_hint_button.text = tr("Hint")
	_restore_button.text = tr("Life")
	_retry.text = tr("Retry")
	_continue_button.text = tr("Continue")
	_game_over_text.text = tr("Out of lives")
	_victory_next.text = tr("Next")
	_victory_menu.text = tr("Menu")
	if _menu.visible:
		_menu_play.text = tr("Continue") if _save.run_active else tr("Play")
	if _loaded_level > 0:
		_title.text = tr("Level %d") % _save.current_level
	if _message.visible and _session != null and _session.is_cleared():
		_message.text = tr("Board cleared")
	_refresh_audio_buttons()
	_refresh_level_buttons()


func _open_generator() -> void:
	_audio.play_tap()
	get_tree().change_scene_to_file("res://scenes/tools/LevelGenerator.tscn")


func _on_play_pressed() -> void:
	_audio.play_tap()
	if _session != null and _loaded_level == _save.current_level and not _session.is_cleared():
		_close_screens()
		return
	_close_screens()
	_start_level(true)


func _on_level_picked(level_id: int) -> void:
	_audio.play_tap()
	if level_id > _save.max_unlocked_level:
		return
	if _session != null and _loaded_level == level_id and _save.current_level == level_id and not _session.is_cleared():
		_close_screens()
		return
	_save.current_level = level_id
	_close_screens()
	_start_level(false)


func _close_screens() -> void:
	_menu.visible = false
	_level_select.visible = false


func _refresh_level_buttons() -> void:
	for index in _level_buttons.size():
		var level_id := index + 1
		var button := _level_buttons[index]
		var locked := level_id > _save.max_unlocked_level
		button.disabled = locked
		if locked:
			button.text = str(level_id)
			_style_button(button, Palette.INK)
		else:
			button.text = "%d\n%s" % [level_id, _level_name(level_id)]
			if level_id == _save.current_level:
				_style_button(button, Palette.ICE)
			elif level_id < _save.max_unlocked_level:
				_style_button(button, Palette.BLUE)
			else:
				_style_button(button, Palette.NAVY)


func _fit_level_grid() -> void:
	if _level_scroll == null or _level_grid == null:
		return
	_level_grid.custom_minimum_size.x = _level_scroll.size.x


func _level_name(level_id: int) -> String:
	var named := Locale.level_name(level_id - 1)
	if not named.is_empty():
		return named
	var path := "res://resources/levels/level_%03d.json" % level_id
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) == TYPE_DICTIONARY:
			var data: Dictionary = parsed
			var level_name := str(data.get("name", ""))
			if not level_name.is_empty():
				return tr(level_name)
	return tr("Level %d") % level_id


func _level_count() -> int:
	var count := LEVEL_COUNT
	var next := count + 1
	while FileAccess.file_exists("res://resources/levels/level_%03d.json" % next):
		count = next
		next += 1
		if next > 999:
			break
	return count


func _screen() -> Control:
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	screen.add_child(Palette.background())
	return screen


func _column(screen: Control) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 72)
	margin.add_theme_constant_override("margin_bottom", 36)
	margin.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)
	screen.add_child(margin)
	return box


func _action_button(text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	_style_button(button, color)
	_apply_font(button, 26)
	return button


func _style_button(button: Button, color: Color) -> void:
	var normal := _flat(color)
	var pressed := _flat(color.darkened(0.12))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", pressed)
	var label := Palette.INK if Palette.on_light(color) else Palette.ICE
	button.add_theme_stylebox_override("disabled", _flat(Palette.INK))
	button.add_theme_color_override("font_color", label)
	button.add_theme_color_override("font_hover_color", label)
	button.add_theme_color_override("font_pressed_color", label)
	button.add_theme_color_override("font_disabled_color", Palette.STEEL)


func _flat(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.corner_radius_top_left = 24
	box.corner_radius_top_right = 24
	box.corner_radius_bottom_right = 24
	box.corner_radius_bottom_left = 24
	return box


func _apply_font(control: Control, size: int) -> void:
	control.add_theme_font_override("font", _font)
	control.add_theme_font_size_override("font_size", size)
