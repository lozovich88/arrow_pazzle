class_name Direction
extends RefCounted

enum Value { UP, DOWN, LEFT, RIGHT }


static func vector(direction: Value) -> Vector2i:
	match direction:
		Value.RIGHT:
			return Vector2i(1, 0)
		Value.LEFT:
			return Vector2i(-1, 0)
		Value.DOWN:
			return Vector2i(0, 1)
		Value.UP:
			return Vector2i(0, -1)
		_:
			return Vector2i.ZERO


static func is_valid_name(text: String) -> bool:
	match text:
		"UP", "DOWN", "LEFT", "RIGHT":
			return true
		_:
			return false


static func from_string(text: String) -> Value:
	match text:
		"UP":
			return Value.UP
		"DOWN":
			return Value.DOWN
		"LEFT":
			return Value.LEFT
		"RIGHT":
			return Value.RIGHT
		_:
			return Value.RIGHT
