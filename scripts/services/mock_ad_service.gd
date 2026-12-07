class_name MockAdService
extends Node

var rewarded_fill: bool = true
var interstitial_fill: bool = true
var ads_removed: bool = false

var _layer: CanvasLayer
var _title: Label
var _success_button: Button
var _close_button: Button
var _callback: Callable = Callable()
var _rewarded: bool = false
var _open: bool = false


func is_rewarded_available() -> bool:
	return rewarded_fill and not ads_removed


func is_interstitial_available() -> bool:
	return interstitial_fill and not ads_removed


func show_rewarded(placement: String, callback: Callable) -> void:
	if not is_rewarded_available():
		callback.call(false)
		return
	if _open:
		callback.call(false)
		return
	_callback = callback
	_rewarded = true
	_open_overlay(placement)


func show_interstitial(placement: String) -> void:
	if not is_interstitial_available() or _open:
		return
	_callback = Callable()
	_rewarded = false
	_open_overlay(placement)


func _open_overlay(placement: String) -> void:
	_ensure_overlay()
	_title.text = tr("Test ad\n%s") % tr(_placement_title(placement))
	_success_button.text = tr("Reward")
	_close_button.text = tr("Close")
	_success_button.visible = _rewarded
	_layer.visible = true
	_open = true


func _ensure_overlay() -> void:
	if _layer != null:
		return
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Roboto", "Noto Sans"])
	_layer = CanvasLayer.new()
	_layer.layer = 20
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(root)
	var dimmer := ColorRect.new()
	dimmer.color = Color(Palette.INK, 0.78)
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dimmer)
	var card := Panel.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -220.0
	card.offset_top = -160.0
	card.offset_right = 220.0
	card.offset_bottom = 160.0
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.NAVY
	style.corner_radius_top_left = 18
	style.corner_radius_top_right = 18
	style.corner_radius_bottom_right = 18
	style.corner_radius_bottom_left = 18
	card.add_theme_stylebox_override("panel", style)
	root.add_child(card)
	_title = Label.new()
	_title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title.offset_left = 24.0
	_title.offset_top = 28.0
	_title.offset_right = -24.0
	_title.offset_bottom = 120.0
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_override("font", font)
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Palette.ICE)
	card.add_child(_title)
	_success_button = _make_button(tr("Reward"), font, Palette.ICE)
	_success_button.offset_top = 130.0
	_success_button.offset_bottom = 190.0
	_success_button.pressed.connect(_on_success)
	card.add_child(_success_button)
	_close_button = _make_button(tr("Close"), font, Palette.BLUE)
	_close_button.offset_top = 204.0
	_close_button.offset_bottom = 264.0
	_close_button.pressed.connect(_on_close)
	card.add_child(_close_button)


func _make_button(text: String, font: SystemFont, color: Color) -> Button:
	var button := Button.new()
	button.set_anchors_preset(Control.PRESET_CENTER_TOP)
	button.offset_left = -120.0
	button.offset_right = 120.0
	button.text = text
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", 22)
	var label := Palette.INK if Palette.on_light(color) else Palette.ICE
	button.add_theme_color_override("font_color", label)
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_right = 12
	style.corner_radius_bottom_left = 12
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	return button


func _placement_title(placement: String) -> String:
	match placement:
		"hint":
			return "Hint"
		"restore_life":
			return "Restore a life"
		"extra_attempt":
			return "Extra attempt"
		"level_complete":
			return "Between levels"
		_:
			return placement


func _on_success() -> void:
	_finish(true)


func _on_close() -> void:
	_finish(false)


func _finish(success: bool) -> void:
	_open = false
	if _layer != null:
		_layer.visible = false
	var callback := _callback
	_callback = Callable()
	if _rewarded and callback.is_valid():
		callback.call(success)
