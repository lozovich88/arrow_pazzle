extends Control

var _entries: Array = []
var _index: int = 0
var _removed: int = 0
var _title: Label
var _view: TextureRect


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_entries = SilhouetteMasks.all()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Roboto", "Noto Sans"])
	var bar := HBoxContainer.new()
	bar.position = Vector2(16, 12)
	bar.add_theme_font_override("font", font)
	_add_button(bar, tr("Back"), _previous_level)
	_add_button(bar, tr("Next"), _next_level)
	_add_button(bar, tr("Step"), _step)
	_add_button(bar, tr("Reset"), _reset)
	add_child(bar)
	_title = Label.new()
	_title.position = Vector2(16, 52)
	_title.add_theme_font_override("font", font)
	_title.add_theme_color_override("font_color", Palette.ICE)
	add_child(_title)
	_view = TextureRect.new()
	_view.position = Vector2(16, 84)
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_view)
	_show_level()


func _previous_level() -> void:
	_index = (_index + _entries.size() - 1) % _entries.size()
	_removed = 0
	_show_level()


func _next_level() -> void:
	_index = (_index + 1) % _entries.size()
	_removed = 0
	_show_level()


func _step() -> void:
	_removed += 1
	_show_level()


func _reset() -> void:
	_removed = 0
	_show_level()


func _show_level() -> void:
	var entry: Dictionary = _entries[_index]
	var path := "res://resources/levels/level_%03d.json" % int(entry["level_id"])
	if not FileAccess.file_exists(path):
		_title.text = tr("Missing file %s") % path
		return
	var level := LevelData.from_json_text(FileAccess.get_file_as_string(path))
	if not level.is_valid():
		_title.text = "\n".join(level.errors)
		return
	if _removed > level.solution.size():
		_removed = level.solution.size()
	var image := LevelPreview.render(
		level.board,
		level.solution,
		"%d %s" % [int(entry["level_id"]), str(entry["name"])],
		_removed
	)
	_view.texture = ImageTexture.create_from_image(image)
	_view.custom_minimum_size = Vector2(image.get_width(), image.get_height())
	_title.text = tr("Level %d, %s. Removed %d of %d. Silhouette on the left, board on the right.") % [
		int(entry["level_id"]),
		str(entry["name"]),
		_removed,
		level.solution.size(),
	]


func _add_button(bar: HBoxContainer, text: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	bar.add_child(button)
