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
const _MockAdService = preload("res://scripts/services/mock_ad_service.gd")
const _SaveManager = preload("res://scripts/services/save_manager.gd")

var _session: LevelSession
var _font: SystemFont
var _audio: AudioService
var _ads: MockAdService
var _ad_policy: AdPolicy
var _save: SaveManager
var _menu: Control
var _level_select: Control
var _menu_play: Button
var _menu_sound: Button
var _menu_vibration: Button
var _level_scroll: ScrollContainer
var _level_grid: GridContainer
var _level_buttons: Array[Button] = []
var _loaded_level: int = 0
var _victory: Control
var _victory_text: Label
var _victory_next: Button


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
	_save.apply_to_audio(_audio)
	_ad_policy = _AdPolicy.new()
	_save.apply_to_policy(_ad_policy)
	_ads = _MockAdService.new()
	_ads.ads_removed = _ad_policy.ads_removed
	add_child(_ads)
	_retry.pressed.connect(_on_retry)
	_hint_button.pressed.connect(_on_hint)
	_continue_button.pressed.connect(_on_continue)
	_restore_button.pressed.connect(_on_restore_life)
	_sound_button.pressed.connect(_on_sound_toggled)
	_vibration_button.pressed.connect(_on_vibration_toggled)
	_board.arrow_tapped.connect(_on_arrow_tapped)
	_build_menu_button()
	_build_menu()
	_build_level_select()
	_build_victory()
	_refresh_audio_buttons()
	get_viewport().size_changed.connect(_on_viewport_resized)
	_show_main_menu(false)


func _start_level(resume: bool) -> void:
	if _victory != null:
		_victory.visible = false
	var level := _load_level()
	_title.text = "Уровень %d" % _save.current_level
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
		_message.text = "Поле очищено"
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
		missing.errors.append("Файл уровня не найден")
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
		_message.text = "Реклама недоступна"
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
	_apply_toggle(_sound_button, "Звук", _audio.sound_enabled)
	_apply_toggle(_vibration_button, "Вибро", _audio.vibration_enabled)
	if _menu_sound != null:
		_apply_toggle(_menu_sound, "Звук", _audio.sound_enabled)
	if _menu_vibration != null:
		_apply_toggle(_menu_vibration, "Вибро", _audio.vibration_enabled)


func _apply_toggle(button: Button, label: String, enabled: bool) -> void:
	button.text = label if enabled else "%s выкл" % label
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
	var parts: PackedStringArray = PackedStringArray()
	for index in max_lives:
		if index < lives:
			parts.append("[color=#e85d4c]♥[/color]")
		else:
			parts.append("[color=#5c616b]♥[/color]")
	_lives.text = " ".join(parts)


func _build_menu_button() -> void:
	var button := Button.new()
	button.text = "Меню"
	button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	button.offset_left = 16.0
	button.offset_top = -108.0
	button.offset_right = 150.0
	button.offset_bottom = -40.0
	_style_button(button, Color(0.22, 0.38, 0.56))
	_apply_font(button, 20)
	button.pressed.connect(_on_menu_pressed)
	add_child(button)


func _build_menu() -> void:
	_menu = _screen()
	var box := _column(_menu)
	var title := Label.new()
	title.text = "Arrow Puzzle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(title, 52)
	title.add_theme_color_override("font_color", Color(0.93, 0.94, 0.95))
	box.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Снимай стрелки, пока поле не опустеет"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(subtitle, 22)
	subtitle.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
	box.add_child(subtitle)
	_menu_play = _action_button("Играть", Color(0.91, 0.365, 0.298))
	_menu_play.custom_minimum_size = Vector2(0, 76)
	_menu_play.pressed.connect(_on_play_pressed)
	box.add_child(_menu_play)
	var levels := _action_button("Уровни", Color(0.22, 0.38, 0.56))
	levels.custom_minimum_size = Vector2(0, 76)
	levels.pressed.connect(_show_level_select)
	box.add_child(levels)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 16)
	_menu_sound = _action_button("Звук", Color(0.22, 0.38, 0.56))
	_menu_sound.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_sound.custom_minimum_size = Vector2(0, 64)
	_menu_sound.pressed.connect(_on_sound_toggled)
	_menu_vibration = _action_button("Вибро", Color(0.22, 0.38, 0.56))
	_menu_vibration.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_vibration.custom_minimum_size = Vector2(0, 64)
	_menu_vibration.pressed.connect(_on_vibration_toggled)
	toggles.add_child(_menu_sound)
	toggles.add_child(_menu_vibration)
	box.add_child(toggles)
	add_child(_menu)


func _build_level_select() -> void:
	_level_select = _screen()
	var box := _column(_level_select)
	var title := Label.new()
	title.text = "Уровни"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(title, 40)
	title.add_theme_color_override("font_color", Color(0.93, 0.94, 0.95))
	box.add_child(title)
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
	for level_id in LEVEL_COUNT:
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 108)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_level_picked.bind(level_id + 1))
		_apply_font(button, 18)
		_level_grid.add_child(button)
		_level_buttons.append(button)
	var back := _action_button("Назад", Color(0.22, 0.38, 0.56))
	back.custom_minimum_size = Vector2(0, 68)
	back.pressed.connect(_show_main_menu.bind(true))
	box.add_child(back)
	_level_select.visible = false
	add_child(_level_select)


func _build_victory() -> void:
	_victory = Control.new()
	_victory.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory.visible = false
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.04, 0.045, 0.05, 0.62)
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory.add_child(dimmer)
	var card := Panel.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -220.0
	card.offset_top = -160.0
	card.offset_right = 220.0
	card.offset_bottom = 160.0
	card.add_theme_stylebox_override("panel", _flat(Color(0.16, 0.176, 0.204)))
	_victory.add_child(card)
	_victory_text = Label.new()
	_victory_text.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_victory_text.offset_left = 24.0
	_victory_text.offset_top = 28.0
	_victory_text.offset_right = -24.0
	_victory_text.offset_bottom = 108.0
	_victory_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_victory_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_victory_text, 28)
	_victory_text.add_theme_color_override("font_color", Color(0.95, 0.95, 0.96))
	card.add_child(_victory_text)
	_victory_next = _action_button("Дальше", Color(0.22, 0.38, 0.56))
	_victory_next.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_victory_next.offset_left = -140.0
	_victory_next.offset_top = -148.0
	_victory_next.offset_right = 140.0
	_victory_next.offset_bottom = -84.0
	_victory_next.pressed.connect(_on_next_level)
	card.add_child(_victory_next)
	var menu := _action_button("В меню", Color(0.24, 0.27, 0.32))
	menu.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	menu.offset_left = -140.0
	menu.offset_top = -72.0
	menu.offset_right = 140.0
	menu.offset_bottom = -16.0
	menu.pressed.connect(_on_victory_menu)
	card.add_child(menu)
	add_child(_victory)


func _show_victory(completed: int, has_next: bool) -> void:
	if has_next:
		_victory_text.text = "Уровень %d пройден" % completed
	else:
		_victory_text.text = "Все уровни пройдены"
	_victory_next.visible = has_next
	_victory.visible = true


func _on_next_level() -> void:
	_audio.play_tap()
	_victory.visible = false
	_start_level(true)


func _on_victory_menu() -> void:
	_victory.visible = false
	_show_main_menu(true)


func _show_main_menu(play_sound: bool) -> void:
	if play_sound:
		_audio.play_tap()
	if _victory != null:
		_victory.visible = false
	_persist_run()
	_menu_play.text = "Продолжить" if _save.run_active else "Играть"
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
			_style_button(button, Color(0.18, 0.2, 0.23))
		else:
			button.text = "%d\n%s" % [level_id, _level_name(level_id)]
			if level_id == _save.current_level:
				_style_button(button, Color(0.22, 0.38, 0.56))
			elif level_id < _save.max_unlocked_level:
				_style_button(button, Color(0.18, 0.34, 0.3))
			else:
				_style_button(button, Color(0.24, 0.27, 0.32))


func _fit_level_grid() -> void:
	if _level_scroll == null or _level_grid == null:
		return
	_level_grid.custom_minimum_size.x = _level_scroll.size.x


func _level_name(level_id: int) -> String:
	var names := PackedStringArray([
		"Звезда",
		"Сердце",
		"Дом",
		"Молния",
		"Лапа",
		"Лампа",
		"Ракета",
		"Кофе",
		"Нота",
		"Бриллиант",
		"Тележка",
		"Зонт",
		"Мяч",
		"Пицца",
		"Робот",
		"Самолёт",
		"Подарок",
		"Машина",
		"Пазл",
		"Замок",
	])
	if level_id < 1 or level_id > names.size():
		return "Уровень %d" % level_id
	return names[level_id - 1]


func _screen() -> Control:
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = Color(0.109804, 0.121569, 0.141176)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(background)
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
	button.add_theme_stylebox_override("disabled", _flat(Color(0.16, 0.17, 0.19)))
	button.add_theme_color_override("font_color", Color(0.95, 0.96, 0.97))
	button.add_theme_color_override("font_disabled_color", Color(0.45, 0.48, 0.52))


func _flat(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.corner_radius_top_left = 16
	box.corner_radius_top_right = 16
	box.corner_radius_bottom_right = 16
	box.corner_radius_bottom_left = 16
	return box


func _apply_font(control: Control, size: int) -> void:
	control.add_theme_font_override("font", _font)
	control.add_theme_font_size_override("font_size", size)
