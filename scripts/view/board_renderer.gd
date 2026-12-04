class_name BoardRenderer
extends Node2D

var columns: int = 1
var rows: int = 1
var cell_size: float = 112.0


func _draw() -> void:
	var board_size := Vector2(columns, rows) * cell_size
	draw_rect(Rect2(Vector2.ZERO, board_size), Color(1, 1, 1, 0.035), true)
	var line := Color(1, 1, 1, 0.12)
	var thickness := maxf(1.0, cell_size * 0.04)
	for column in columns + 1:
		var x := float(column) * cell_size
		draw_line(Vector2(x, 0.0), Vector2(x, board_size.y), line, thickness, true)
	for row in rows + 1:
		var y := float(row) * cell_size
		draw_line(Vector2(0.0, y), Vector2(board_size.x, y), line, thickness, true)
