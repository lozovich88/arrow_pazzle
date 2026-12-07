class_name Palette
extends RefCounted

const INK := Color("021024")
const NAVY := Color("052659")
const BLUE := Color("5483B3")
const STEEL := Color("7DA0CA")
const ICE := Color("C1E8FF")


static func background() -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = _gradient()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func random_arrow_color() -> Color:
	var colors: Array[Color] = [
		Color("49225B"),
		Color("6E3482"),
		Color("A56ABD"),
		Color("E7DBEF"),
		Color("F5EBFA"),
	]
	return colors[randi() % colors.size()]


static func on_light(color: Color) -> bool:
	return color.r > 0.65 and color.g > 0.8 and color.b > 0.9


static func _gradient() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, STEEL)
	gradient.set_color(1, INK)
	gradient.add_point(0.38, BLUE)
	gradient.add_point(0.72, NAVY)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 16
	texture.height = 256
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	return texture
