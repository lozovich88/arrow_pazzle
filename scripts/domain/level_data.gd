class_name LevelData
extends RefCounted

var width: int = 0
var height: int = 0
var lives: int = 0
var difficulty: String = ""
var arrow_count: int = 0
var solution: Array[int] = []
var board: BoardModel
var errors: PackedStringArray = PackedStringArray()


static func from_json_text(text: String) -> LevelData:
	var level := LevelData.new()
	level.board = BoardModel.new(1, 1)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		level.errors.append("Файл уровня должен содержать объект JSON")
		return level
	var data: Dictionary = parsed
	level.width = int(data.get("width", 0))
	level.height = int(data.get("height", 0))
	level.lives = int(data.get("lives", 0))
	level.difficulty = str(data.get("difficulty", ""))
	if level.width < 1 or level.height < 1:
		level.errors.append("Размер поля должен быть больше нуля")
		return level
	if level.lives < 1:
		level.errors.append("Стартовое число жизней должно быть больше нуля")
	if level.difficulty.is_empty():
		level.errors.append("Не задана сложность")
	var draft := BoardModel.new(level.width, level.height)
	level.board = draft
	var arrows_value: Variant = data.get("arrows", null)
	if typeof(arrows_value) != TYPE_ARRAY:
		level.errors.append("Список стрелок отсутствует")
		return level
	var arrows: Array = arrows_value
	var seen_ids: Dictionary = {}
	for item in arrows:
		if typeof(item) != TYPE_DICTIONARY:
			level.errors.append("Описание стрелки должно быть объектом")
			continue
		var arrow_data: Dictionary = item
		if not arrow_data.has("id"):
			level.errors.append("У стрелки нет id")
			continue
		var arrow_id := int(arrow_data["id"])
		if seen_ids.has(arrow_id):
			level.errors.append("Повторяющийся id стрелки %d" % arrow_id)
			continue
		seen_ids[arrow_id] = true
		if (
			not arrow_data.has("x")
			or not arrow_data.has("y")
			or not arrow_data.has("dir")
			or not arrow_data.has("length")
		):
			level.errors.append("У стрелки %d неполное описание" % arrow_id)
			continue
		var direction_text := str(arrow_data["dir"])
		if not Direction.is_valid_name(direction_text):
			level.errors.append("Неизвестное направление у стрелки %d" % arrow_id)
			continue
		var arrow: ArrowModel
		if arrow_data.has("pts"):
			var built: Variant = _arrow_from_points(arrow_id, arrow_data, direction_text)
			if typeof(built) == TYPE_STRING:
				level.errors.append(str(built))
				continue
			arrow = built as ArrowModel
		else:
			arrow = ArrowModel.new(
				arrow_id,
				Vector2i(int(arrow_data["x"]), int(arrow_data["y"])),
				Direction.from_string(direction_text),
				int(arrow_data["length"])
			)
		var placement_error := draft.try_add_arrow(arrow)
		if not placement_error.is_empty():
			level.errors.append(placement_error)
	if not data.has("arrow_count"):
		level.errors.append("Не задано количество стрелок")
	else:
		level.arrow_count = int(data["arrow_count"])
		if level.arrow_count != arrows.size():
			level.errors.append("Количество стрелок не совпадает со списком")
	var solution_value: Variant = data.get("solution", null)
	if typeof(solution_value) != TYPE_ARRAY:
		level.errors.append("Решение уровня не задано")
		return level
	for step in solution_value:
		level.solution.append(int(step))
	if not level.errors.is_empty():
		return level
	var solved := LevelSolver.solve(draft)
	if not solved.solved:
		level.errors.append("Уровень не имеет решения")
		return level
	if not LevelSolver.replay(draft, level.solution):
		level.errors.append("Записанное решение не очищает поле")
	return level


func is_valid() -> bool:
	return errors.is_empty()


static func _arrow_from_points(arrow_id: int, arrow_data: Dictionary, direction_text: String) -> Variant:
	var points_value: Variant = arrow_data["pts"]
	if typeof(points_value) != TYPE_ARRAY:
		return "Путь стрелки %d должен быть списком" % arrow_id
	var points: Array = points_value
	if points.size() < 2 or points.size() % 2 != 0:
		return "Путь стрелки %d записан не парами координат" % arrow_id
	var cells: Array[Vector2i] = []
	for index in range(0, points.size(), 2):
		cells.append(Vector2i(int(points[index]), int(points[index + 1])))
	return ArrowModel.from_cells(
		arrow_id,
		cells,
		Direction.from_string(direction_text)
	)
