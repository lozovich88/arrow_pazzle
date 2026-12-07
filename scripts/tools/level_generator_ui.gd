extends Control

const DIFFICULTIES: Array[String] = [
	"very_easy",
	"easy",
	"medium",
	"hard",
	"very_hard",
]
const DIFFICULTY_LABELS: Array[String] = [
	"Very easy",
	"Easy",
	"Medium",
	"Hard",
	"Very hard",
]

var _font: SystemFont
var _pad: MaskPad
var _shapes: OptionButton
var _name_edit: LineEdit
var _id_spin: SpinBox
var _difficulty: OptionButton
var _grid_spin: SpinBox
var _target_spin: SpinBox
var _len_min: SpinBox
var _len_max: SpinBox
var _bends: SpinBox
var _open_min: SpinBox
var _open_max: SpinBox
var _seg: SpinBox
var _relax: CheckBox
var _draw_button: Button
var _erase_button: Button
var _generate_button: Button
var _save_button: Button
var _play_button: Button
var _step_button: Button
var _reset_button: Button
var _status: Label
var _cells_label: Label
var _preview_caption: Label
var _preview: TextureRect
var _shape_lock: bool = false
var _generating: bool = false
var _mask_version: int = 0
var _job_mask_version: int = 0
var _pending_id: int = 1
var _pending_name: String = ""
var _result_id: int = 0
var _result_name: String = ""
var _json: String = ""
var _level: LevelData
var _removed: int = 0
var _thread: Thread
var _job: GenerateJob
var _dot_tick: int = 0


func _ready() -> void:
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Segoe UI", "Roboto", "Noto Sans"])
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	_apply_profile(1)
	_id_spin.set_value_no_signal(_next_level_id())
	_select_shape(1)
	_refresh_actions()
	_show_preview()
	_set_status(tr("Draw a shape and press Build."), false)


func _exit_tree() -> void:
	_join_generation()


func _process(_delta: float) -> void:
	if _generating:
		_dot_tick += 1
		if _dot_tick % 18 == 0:
			var dots := ".".repeat(int(_dot_tick / 18) % 3 + 1)
			_status.text = tr("Building%s") % dots
	if not _generation_done():
		return
	var result := _join_generation()
	_apply_result(result)


func _build() -> void:
	add_child(Palette.background())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(column)
	column.add_child(_header())
	_pad = MaskPad.new()
	_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pad.size_flags_stretch_ratio = 5.0
	_pad.custom_minimum_size = Vector2(0, 240)
	_pad.mask_edited.connect(_on_mask_edited)
	column.add_child(_pad)
	column.add_child(_paint_row())
	column.add_child(_action_row())
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(0, 52)
	_apply_font(_status, 16)
	column.add_child(_status)
	_preview_caption = Label.new()
	_preview_caption.text = tr("The board appears after you build")
	_apply_font(_preview_caption, 15)
	_preview_caption.add_theme_color_override("font_color", Palette.STEEL)
	column.add_child(_preview_caption)
	_preview = TextureRect.new()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.custom_minimum_size = Vector2(0, 160)
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.size_flags_stretch_ratio = 4.0
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_preview)
	column.add_child(_playback_row())
	column.add_child(_settings())


func _header() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var back := _button(tr("Menu"), Palette.BLUE)
	back.custom_minimum_size = Vector2(108, 44)
	back.pressed.connect(_on_back)
	row.add_child(back)
	var title := Label.new()
	title.text = tr("Level generator")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apply_font(title, 26)
	title.add_theme_color_override("font_color", Palette.ICE)
	row.add_child(title)
	var language := _button("RU" if Locale.language() == "ru" else "EN", Palette.NAVY)
	language.custom_minimum_size = Vector2(72, 44)
	language.pressed.connect(_on_language)
	row.add_child(language)
	_cells_label = Label.new()
	_cells_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apply_font(_cells_label, 15)
	_cells_label.add_theme_color_override("font_color", Palette.STEEL)
	row.add_child(_cells_label)
	return row


func _paint_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_draw_button = _button(tr("Draw"), Palette.ICE)
	_erase_button = _button(tr("Erase"), Palette.BLUE)
	var clear := _button(tr("Clear"), Palette.NAVY)
	var fill := _button(tr("Fill"), Palette.NAVY)
	var invert := _button(tr("Invert"), Palette.NAVY)
	_draw_button.pressed.connect(_on_draw_mode)
	_erase_button.pressed.connect(_on_erase_mode)
	clear.pressed.connect(_on_clear)
	fill.pressed.connect(_on_fill)
	invert.pressed.connect(_on_invert)
	for button in [ _draw_button, _erase_button, clear, fill, invert ]:
		var item: Button = button
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.custom_minimum_size = Vector2(0, 42)
		row.add_child(item)
	return row


func _action_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_generate_button = _button(tr("Build"), Palette.ICE)
	_save_button = _button(tr("Save"), Palette.BLUE)
	_play_button = _button(tr("Play level"), Palette.NAVY)
	_generate_button.pressed.connect(_on_generate)
	_save_button.pressed.connect(_on_save)
	_play_button.pressed.connect(_on_play)
	for button in [ _generate_button, _save_button, _play_button ]:
		var item: Button = button
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.custom_minimum_size = Vector2(0, 48)
		row.add_child(item)
	return row


func _playback_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_step_button = _button(tr("Step"), Palette.BLUE)
	_reset_button = _button(tr("Reset"), Palette.NAVY)
	_step_button.pressed.connect(_on_step)
	_reset_button.pressed.connect(_on_reset_preview)
	for button in [ _step_button, _reset_button ]:
		var item: Button = button
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.custom_minimum_size = Vector2(0, 42)
		row.add_child(item)
	return row


func _settings() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 3.0
	scroll.custom_minimum_size = Vector2(0, 150)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	_shapes = OptionButton.new()
	_shapes.add_item(tr("Custom"))
	var entries := SilhouetteMasks.all()
	for index in entries.size():
		var entry: Dictionary = entries[index]
		var label := Locale.level_name(index)
		if label.is_empty():
			label = str(entry["name"])
		_shapes.add_item("%d. %s" % [int(entry["level_id"]), label])
	_style_field(_shapes)
	_shapes.item_selected.connect(_on_shape_selected)
	box.add_child(_row(tr("Shape"), _shapes))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = tr("Name")
	_style_field(_name_edit)
	box.add_child(_row(tr("Name"), _name_edit))
	_id_spin = _spin(1, 999, 1)
	box.add_child(_row(tr("Number"), _id_spin))
	_difficulty = OptionButton.new()
	for label in DIFFICULTY_LABELS:
		_difficulty.add_item(tr(label))
	_difficulty.select(2)
	_style_field(_difficulty)
	box.add_child(_row(tr("Difficulty"), _difficulty))
	_grid_spin = _spin(4, 24, 7)
	_grid_spin.value_changed.connect(_on_grid_changed)
	box.add_child(_row(tr("Cells"), _grid_spin))
	_target_spin = _spin(4, 48, 7)
	box.add_child(_row(tr("Board"), _target_spin))
	var profile := _button(tr("Profile from number"), Palette.BLUE)
	profile.custom_minimum_size = Vector2(0, 40)
	profile.pressed.connect(_on_profile_from_id)
	box.add_child(profile)
	_len_min = _spin(2, 20, 3)
	_len_max = _spin(2, 24, 8)
	box.add_child(_row(tr("Length from"), _len_min))
	box.add_child(_row(tr("Length to"), _len_max))
	_bends = _spin(0, 8, 3)
	_seg = _spin(1, 6, 2)
	box.add_child(_row(tr("Bends"), _bends))
	box.add_child(_row(tr("Straight segment"), _seg))
	_open_min = _spin(0, 20, 4)
	_open_max = _spin(0, 30, 8)
	box.add_child(_row(tr("Openings from"), _open_min))
	box.add_child(_row(tr("Openings to"), _open_max))
	_relax = CheckBox.new()
	_relax.text = tr("Allow short arrows")
	_apply_font(_relax, 15)
	_relax.add_theme_color_override("font_color", Palette.ICE)
	box.add_child(_relax)
	return scroll


func _on_back() -> void:
	get_tree().change_scene_to_file("res://scenes/game/Game.tscn")


func _on_language() -> void:
	var next := "en" if Locale.language() == "ru" else "ru"
	Locale.set_language(next)
	get_tree().reload_current_scene()


func _on_draw_mode() -> void:
	_pad.erase = false
	_style_button(_draw_button, Palette.ICE)
	_style_button(_erase_button, Palette.BLUE)


func _on_erase_mode() -> void:
	_pad.erase = true
	_style_button(_draw_button, Palette.BLUE)
	_style_button(_erase_button, Palette.ICE)


func _on_clear() -> void:
	_pad.clear_all()


func _on_fill() -> void:
	_pad.fill_all()


func _on_invert() -> void:
	_pad.invert_cells()


func _on_mask_edited() -> void:
	_mask_version += 1
	_refresh_cells()
	if _shape_lock or _shapes.selected == 0:
		return
	_shapes.set_block_signals(true)
	_shapes.select(0)
	_shapes.set_block_signals(false)


func _on_shape_selected(index: int) -> void:
	if _shape_lock or index <= 0:
		return
	_select_shape(index)


func _select_shape(index: int) -> void:
	var entries := SilhouetteMasks.all()
	if index <= 0 or index > entries.size():
		return
	var entry: Dictionary = entries[index - 1]
	_shape_lock = true
	var grid := int(entry["size"])
	_grid_spin.set_value_no_signal(grid)
	_target_spin.min_value = grid
	_target_spin.set_value_no_signal(grid)
	_pad.load_rows(entry["rows"])
	var label := Locale.level_name(index - 1)
	if label.is_empty():
		label = str(entry["name"])
	_name_edit.text = label
	_set_difficulty(str(entry["difficulty"]))
	_shapes.set_block_signals(true)
	_shapes.select(index)
	_shapes.set_block_signals(false)
	_shape_lock = false
	_mask_version += 1
	_refresh_cells()


func _on_grid_changed(value: float) -> void:
	var next := int(value)
	_target_spin.min_value = next
	if int(_target_spin.value) < next:
		_target_spin.value = next
	if next == _pad.grid_size:
		return
	_pad.resize_grid(next)


func _on_profile_from_id() -> void:
	_apply_profile(int(_id_spin.value))


func _on_generate() -> void:
	if _generating:
		return
	if _pad.filled_count() < 2:
		_set_status(tr("At least two cells are required."), true)
		return
	if not SvgMask.cells_connected(_pad.mask(), _pad.grid_size):
		_set_status(tr("Silhouette cells must share sides."), true)
		return
	_pending_id = int(_id_spin.value)
	_pending_name = _name_text()
	_job_mask_version = _mask_version
	_generating = true
	_dot_tick = 0
	_refresh_actions()
	_set_status(tr("Building the level."), false)
	var entry := _entry()
	_job = GenerateJob.new()
	_thread = Thread.new()
	var started := _thread.start(_job.run.bind(entry))
	if started != OK:
		_thread = null
		_job = null
		_generating = false
		_refresh_actions()
		_set_status(tr("Could not start the build."), true)


func _generation_done() -> bool:
	return _thread != null and _job != null and _job.is_ready()


func _join_generation() -> Dictionary:
	if _thread == null:
		return {}
	_thread.wait_to_finish()
	_thread = null
	if _job == null:
		return {}
	var result := _job.take()
	_job = null
	return result


func _apply_result(result: Dictionary) -> void:
	_generating = false
	_generate_button.text = tr("Build")
	if result.is_empty() or result.has("error"):
		var message := tr("Could not build the level")
		if result.has("error_key"):
			message = tr(str(result["error_key"])) % result["error_args"]
		elif result.has("error"):
			message = tr(str(result["error"]))
		_refresh_actions()
		_set_status(message, true)
		return
	var level := LevelData.from_json_text(str(result["json"]))
	if not level.is_valid():
		_json = ""
		_level = null
		_refresh_actions()
		_show_preview()
		_set_status("\n".join(level.errors), true)
		return
	_json = str(result["json"])
	_level = level
	_result_id = _pending_id
	_result_name = _pending_name
	_removed = 0
	_refresh_actions()
	_show_preview()
	var note := (
		tr("Board %d · arrows %d · average %.1f · max %d\nOpenings %d · chain %d · solutions %s\n%s")
		% [
			int(result["grid"]),
			int(result["arrows"]),
			float(result["avg_length"]),
			int(result["max_length"]),
			int(result["openings"]),
			int(result["chain"]),
			str(result["solutions"]),
			_directions(str(result["directions"])),
		]
	)
	if _mask_version != _job_mask_version:
		note += "\n" + tr("The silhouette changed. Build again to save the new shape.")
	_set_status(note, false)


func _on_step() -> void:
	if _level == null:
		return
	if _removed < _level.solution.size():
		_removed += 1
	_show_preview()


func _on_reset_preview() -> void:
	_removed = 0
	_show_preview()


func _show_preview() -> void:
	if _level == null:
		_step_button.disabled = true
		_reset_button.disabled = true
		_preview.texture = null
		_preview_caption.text = tr("The board appears after you build")
		return
	_step_button.disabled = _removed >= _level.solution.size()
	_reset_button.disabled = _removed == 0
	var image := LevelPreview.render(
		_level.board,
		_level.solution,
		"%d %s" % [_result_id, _result_name],
		_removed
	)
	_preview.texture = ImageTexture.create_from_image(image)
	_preview_caption.text = tr("Removed %d of %d. The silhouette is on the left, the arrows are on the right.") % [
		_removed,
		_level.solution.size(),
	]


func _on_save() -> void:
	_write_level()


func _on_play() -> void:
	if not _write_level():
		return
	var save := SaveManager.new()
	save.load_from(SaveManager.SAVE_PATH)
	save.current_level = _result_id
	save.max_unlocked_level = maxi(save.max_unlocked_level, _result_id)
	save.run_active = false
	save.run_level = _result_id
	save.run_failed = false
	save.run_cleared = false
	save.remaining_arrow_ids = []
	save.penalized_arrow_ids = []
	save.save_to(SaveManager.SAVE_PATH)
	get_tree().change_scene_to_file("res://scenes/game/Game.tscn")


func _write_level() -> bool:
	if _json.is_empty() or _result_id < 1:
		_set_status(tr("Build a level first."), true)
		return false
	var path := "res://resources/levels/level_%03d.json" % _result_id
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_set_status(tr("Could not write %s") % path, true)
		return false
	file.store_string(_json)
	file.close()
	_set_status(tr("Saved %s") % path, false)
	return true


func _entry() -> Dictionary:
	return {
		"level_id": int(_id_spin.value),
		"name": _name_text(),
		"size": _pad.grid_size,
		"target_size": int(_target_spin.value),
		"difficulty": _difficulty_id(),
		"rows": _pad.to_rows(),
		"profile": _profile(),
		"relax": _relax.button_pressed,
	}


func _profile() -> Dictionary:
	var len_min := int(_len_min.value)
	var len_max := int(_len_max.value)
	if len_min > len_max:
		var swap := len_min
		len_min = len_max
		len_max = swap
	var open_min := int(_open_min.value)
	var open_max := int(_open_max.value)
	if open_min > open_max:
		var swap_open := open_min
		open_min = open_max
		open_max = swap_open
	return {
		"len_min": len_min,
		"len_max": len_max,
		"open_min": open_min,
		"open_max": open_max,
		"bends": int(_bends.value),
		"seg": int(_seg.value),
	}


func _apply_profile(level_id: int) -> void:
	var profile := LevelGenerator.profile_for(level_id)
	_len_min.set_value_no_signal(int(profile["len_min"]))
	_len_max.set_value_no_signal(int(profile["len_max"]))
	_open_min.set_value_no_signal(int(profile["open_min"]))
	_open_max.set_value_no_signal(int(profile["open_max"]))
	_bends.set_value_no_signal(int(profile["bends"]))
	_seg.set_value_no_signal(int(profile["seg"]))


func _name_text() -> String:
	var raw := _name_edit.text.strip_edges()
	raw = raw.replace("\\", "")
	raw = raw.replace("\"", "")
	if raw.is_empty():
		return tr("Level %d") % int(_id_spin.value)
	return raw


func _difficulty_id() -> String:
	var index := _difficulty.selected
	if index < 0 or index >= DIFFICULTIES.size():
		return "medium"
	return DIFFICULTIES[index]


func _set_difficulty(value: String) -> void:
	var index := DIFFICULTIES.find(value)
	if index == -1:
		index = 2
	_difficulty.select(index)


func _next_level_id() -> int:
	var next := 1
	while FileAccess.file_exists("res://resources/levels/level_%03d.json" % next):
		next += 1
		if next > 999:
			return 999
	return next


func _refresh_cells() -> void:
	_cells_label.text = tr("Cells %d") % _pad.filled_count()


func _refresh_actions() -> void:
	var ready := not _json.is_empty() and not _generating
	_generate_button.disabled = _generating
	_generate_button.text = tr("Building…") if _generating else tr("Build")
	_save_button.disabled = not ready
	_play_button.disabled = not ready


func _directions(text: String) -> String:
	return text.replace("U", "↑").replace("D", "↓").replace("L", "←").replace("R", "→")


func _set_status(text: String, is_error: bool) -> void:
	_status.text = text
	var color := Palette.ICE if is_error else Palette.STEEL
	_status.add_theme_color_override("font_color", color)


func _row(caption: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size = Vector2(132, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apply_font(label, 15)
	label.add_theme_color_override("font_color", Palette.STEEL)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(control)
	return row


func _spin(min_value: int, max_value: int, value: int) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = min_value
	spin.max_value = max_value
	spin.step = 1
	spin.rounded = true
	spin.value = value
	spin.custom_minimum_size = Vector2(0, 36)
	_style_field(spin)
	return spin


func _button(text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	_style_button(button, color)
	_apply_font(button, 16)
	return button


func _style_button(button: Button, color: Color) -> void:
	var normal := _flat(color, 22)
	var pressed := _flat(color.darkened(0.12), 22)
	var label := Palette.INK if Palette.on_light(color) else Palette.ICE
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", _flat(Palette.INK, 22))
	button.add_theme_color_override("font_color", label)
	button.add_theme_color_override("font_hover_color", label)
	button.add_theme_color_override("font_pressed_color", label)
	button.add_theme_color_override("font_disabled_color", Palette.STEEL)


func _style_field(control: Control) -> void:
	control.add_theme_stylebox_override("normal", _flat(Palette.NAVY, 12))
	control.add_theme_stylebox_override("hover", _flat(Palette.BLUE, 12))
	control.add_theme_stylebox_override("focus", _flat(Palette.BLUE, 12))
	control.add_theme_color_override("font_color", Palette.ICE)
	control.add_theme_color_override("font_placeholder_color", Palette.STEEL)
	_apply_font(control, 16)


func _flat(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_right = radius
	box.corner_radius_bottom_left = radius
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box


func _apply_font(control: Control, size: int) -> void:
	control.add_theme_font_override("font", _font)
	control.add_theme_font_size_override("font_size", size)


class GenerateJob extends RefCounted:

	var mutex: Mutex
	var result: Dictionary = {}
	var ready: bool = false


	func _init() -> void:
		mutex = Mutex.new()


	func run(entry: Dictionary) -> void:
		var generated := LevelGenerator.generate(entry)
		mutex.lock()
		result = generated
		ready = true
		mutex.unlock()


	func is_ready() -> bool:
		mutex.lock()
		var done := ready
		mutex.unlock()
		return done


	func take() -> Dictionary:
		mutex.lock()
		var copy := result.duplicate(true)
		result = {}
		ready = false
		mutex.unlock()
		return copy


class MaskPad extends Control:

	signal mask_edited

	var grid_size: int = 7
	var cells: PackedByteArray = PackedByteArray()
	var erase: bool = false

	var _drawing: bool = false


	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_blank(7)


	func _process(_delta: float) -> void:
		if _drawing and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_drawing = false


	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()


	func load_rows(rows: Array) -> void:
		var size := rows.size()
		if size < 1:
			return
		_blank(size)
		for y in size:
			var row := str(rows[y])
			var width := mini(size, row.length())
			for x in width:
				if row[x] == "#":
					cells[y * size + x] = 1
		queue_redraw()


	func resize_grid(next: int) -> void:
		if next == grid_size or next < 1:
			return
		var previous := cells.duplicate()
		var old := grid_size
		_blank(next)
		var limit := mini(old, next)
		for y in limit:
			for x in limit:
				cells[y * next + x] = previous[y * old + x]
		queue_redraw()
		mask_edited.emit()


	func clear_all() -> void:
		cells.fill(0)
		queue_redraw()
		mask_edited.emit()


	func fill_all() -> void:
		cells.fill(1)
		queue_redraw()
		mask_edited.emit()


	func invert_cells() -> void:
		for index in cells.size():
			cells[index] = 0 if cells[index] == 1 else 1
		queue_redraw()
		mask_edited.emit()


	func filled_count() -> int:
		var count := 0
		for value in cells:
			if value == 1:
				count += 1
		return count


	func mask() -> PackedByteArray:
		return cells.duplicate()


	func to_rows() -> Array:
		var rows: Array = []
		for y in grid_size:
			var line := ""
			for x in grid_size:
				line += "#" if cells[y * grid_size + x] == 1 else "."
			rows.append(line)
		return rows


	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var button := event as InputEventMouseButton
			if button.button_index != MOUSE_BUTTON_LEFT:
				return
			_drawing = button.pressed
			if button.pressed:
				_paint_at(button.position)
			accept_event()
		elif event is InputEventMouseMotion and _drawing:
			var motion := event as InputEventMouseMotion
			_paint_at(motion.position)
			accept_event()


	func _paint_at(point: Vector2) -> void:
		var cell := _cell_span()
		if cell <= 0.0:
			return
		var local := point - _origin()
		var x := int(floor(local.x / cell))
		var y := int(floor(local.y / cell))
		if x < 0 or y < 0 or x >= grid_size or y >= grid_size:
			return
		var index := y * grid_size + x
		var value := 0 if erase else 1
		if int(cells[index]) == value:
			return
		cells[index] = value
		queue_redraw()
		mask_edited.emit()


	func _draw() -> void:
		var cell := _cell_span()
		if cell <= 0.0:
			return
		var origin := _origin()
		var gap := maxf(1.0, cell * 0.08)
		var span := cell * float(grid_size)
		draw_rect(Rect2(origin, Vector2(span, span)), Palette.INK)
		for y in grid_size:
			for x in grid_size:
				var filled := cells[y * grid_size + x] == 1
				var color := Palette.ICE if filled else Palette.NAVY
				draw_rect(
					Rect2(
						origin.x + float(x) * cell + gap * 0.5,
						origin.y + float(y) * cell + gap * 0.5,
						cell - gap,
						cell - gap
					),
					color
				)


	func _cell_span() -> float:
		if grid_size < 1:
			return 0.0
		return minf(size.x, size.y) / float(grid_size)


	func _origin() -> Vector2:
		var span := _cell_span() * float(grid_size)
		return Vector2((size.x - span) * 0.5, (size.y - span) * 0.5)


	func _blank(size: int) -> void:
		grid_size = size
		cells = PackedByteArray()
		cells.resize(size * size)
		cells.fill(0)
