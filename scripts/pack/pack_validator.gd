class_name PackValidator
extends RefCounted


static func validate(level_text: String, svg_text: String) -> PackedStringArray:
	var errors := PackedStringArray()
	var level := LevelData.from_json_text(level_text)
	if not level.is_valid():
		for message in level.errors:
			errors.append(message)
		return errors
	var parsed: Variant = JSON.parse_string(level_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("Файл уровня должен содержать объект JSON")
		return errors
	var data: Dictionary = parsed
	if data.get("solution_verified", false) != true:
		errors.append("Решение не отмечено как проверенное")
	if level.width != level.height:
		errors.append("Поле силуэта должно быть квадратным")
	var mask := SvgMask.rasterize(svg_text, level.width)
	if not SvgMask.cells_connected(mask, level.width):
		errors.append("Силуэт не связный")
	if not _covers_mask(mask, level.board, level.width):
		errors.append("Стрелки не совпадают с силуэтом")
	if not _mostly_long(level.board):
		errors.append("Меньше 80% стрелок длиннее одной клетки")
	var pack := PackSolver.solve(level.board)
	if not pack.solved:
		errors.append("Независимый решатель не нашёл решение")
	elif not PackSolver.replay(level.board, pack.order):
		errors.append("Порядок решателя не очищает поле")
	if not PackSolver.replay(level.board, level.solution):
		errors.append("Записанное решение не очищает поле")
	var solved := LevelSolver.solve(level.board)
	if solved.order != level.solution:
		errors.append("Записанное решение не совпадает с решателем уровня")
	return errors


static func _covers_mask(mask: PackedByteArray, board: BoardModel, grid_size: int) -> bool:
	var seen := {}
	for arrow_id in board.arrow_ids():
		var arrow: ArrowModel = board.arrows[arrow_id]
		if arrow.length < 1:
			return false
		for cell in arrow.cells():
			if not board.contains(cell):
				return false
			var index := cell.y * grid_size + cell.x
			if mask[index] == 0 or seen.has(index):
				return false
			seen[index] = true
	for index in mask.size():
		if mask[index] == 1 and not seen.has(index):
			return false
	return true


static func _mostly_long(board: BoardModel) -> bool:
	var ids := board.arrow_ids()
	if ids.is_empty():
		return false
	var long_count := 0
	for arrow_id in ids:
		var arrow: ArrowModel = board.arrows[arrow_id]
		if arrow.length >= 2:
			long_count += 1
	return float(long_count) / float(ids.size()) >= 0.8
