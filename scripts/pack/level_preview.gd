class_name LevelPreview
extends RefCounted

const GAP := 28
const HEADER := 36

static var _cell: int = 32


static func render(board: BoardModel, solution: Array[int], title: String, removed_count: int) -> Image:
	var grid := board.width
	_cell = _cell_for(grid)
	var panel := grid * _cell
	var width := GAP + panel + GAP + panel + GAP
	var height := HEADER + panel + GAP
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.11, 0.14, 0.19))
	_text(image, Vector2i(GAP, 8), title, Color(0.93, 0.95, 0.98))
	var removed := {}
	var limit := mini(removed_count, solution.size())
	for index in limit:
		removed[solution[index]] = true
	var snapshot := board.clone()
	for arrow_id in removed.keys():
		snapshot.remove_arrow(int(arrow_id))
	var available := {}
	for arrow_id in snapshot.arrow_ids():
		var outcome := ArrowValidator.evaluate(snapshot, arrow_id)
		if outcome.kind == RemovalResult.Kind.CLEAR:
			available[arrow_id] = true
	var step_of := {}
	for index in solution.size():
		step_of[solution[index]] = index + 1
	_panel(image, Vector2i(GAP, HEADER), board, true, {}, {}, {})
	_panel(image, Vector2i(GAP + panel + GAP, HEADER), board, false, removed, available, step_of)
	return image


static func render_strip(board: BoardModel, solution: Array[int], title: String) -> Image:
	var fractions: Array[float] = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
	var frames: Array[Image] = []
	for fraction in fractions:
		var removed_count := int(round(float(solution.size()) * fraction))
		var caption := "%s %d" % [title, int(fraction * 100.0)]
		frames.append(render(board, solution, caption, removed_count))
	var frame: Image = frames[0]
	var columns := 3
	var rows := 2
	var image := Image.create(frame.get_width() * columns, frame.get_height() * rows, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.11, 0.14, 0.19))
	for index in frames.size():
		var source: Image = frames[index]
		var column := index % columns
		var row := int(index / columns)
		image.blit_rect(
			source,
			Rect2i(0, 0, source.get_width(), source.get_height()),
			Vector2i(column * source.get_width(), row * source.get_height())
		)
	return image


static func _cell_for(grid: int) -> int:
	if grid <= 16:
		return 32
	return maxi(3, int(floor(420.0 / float(grid))))


static func _panel(
	image: Image,
	origin: Vector2i,
	board: BoardModel,
	mask_only: bool,
	removed: Dictionary,
	available: Dictionary,
	step_of: Dictionary
) -> void:
	var border := Color(0.55, 0.62, 0.72)
	var panel_w := board.width * _cell
	var panel_h := board.height * _cell
	image.fill_rect(Rect2i(origin.x, origin.y, panel_w, 1), border)
	image.fill_rect(Rect2i(origin.x, origin.y + panel_h - 1, panel_w, 1), border)
	image.fill_rect(Rect2i(origin.x, origin.y, 1, panel_h), border)
	image.fill_rect(Rect2i(origin.x + panel_w - 1, origin.y, 1, panel_h), border)
	for y in board.height:
		for x in board.width:
			var cell := Vector2i(x, y)
			if board.occupant(cell) == -1:
				continue
			var color := Color(0.62, 0.67, 0.76) if mask_only else Color(0.2, 0.25, 0.33)
			image.fill_rect(Rect2i(origin.x + x * _cell, origin.y + y * _cell, _cell - 1, _cell - 1), color)
	if mask_only:
		return
	if board.arrow_ids().size() <= 80:
		_dependencies(image, origin, board, removed)
	for arrow_id in board.arrow_ids():
		if removed.has(arrow_id):
			continue
		var arrow: ArrowModel = board.arrows[arrow_id]
		var free := available.has(arrow_id)
		var color := Color(0.25, 0.86, 0.8) if free else Color(0.95, 0.96, 0.98)
		_arrow(image, origin, arrow, color)
		if _cell >= 12 and step_of.has(arrow_id):
			_text(
				image,
				origin + Vector2i(arrow.origin.x * _cell + 2, arrow.origin.y * _cell + 2),
				str(int(step_of[arrow_id])),
				Color(0.11, 0.14, 0.19)
			)


static func _dependencies(image: Image, origin: Vector2i, board: BoardModel, removed: Dictionary) -> void:
	for arrow_id in board.arrow_ids():
		if removed.has(arrow_id):
			continue
		var arrow: ArrowModel = board.arrows[arrow_id]
		var step := Direction.vector(arrow.direction)
		var cell := arrow.head() + step
		while board.contains(cell):
			var blocker_id := board.occupant(cell)
			if blocker_id != -1 and not removed.has(blocker_id):
				var blocker: ArrowModel = board.arrows[blocker_id]
				var from := Vector2(origin) + Vector2(arrow.origin.x + 0.5, arrow.origin.y + 0.5) * _cell
				var to := Vector2(origin) + Vector2(blocker.origin.x + 0.5, blocker.origin.y + 0.5) * _cell
				_line(image, from, to, Color(0.86, 0.34, 0.38))
				break
			cell += step


static func _arrow(image: Image, origin: Vector2i, arrow: ArrowModel, color: Color) -> void:
	var cells := arrow.cells()
	if cells.is_empty():
		return
	var exit_step := Vector2(Direction.vector(arrow.direction))
	var first_step := exit_step
	if cells.size() >= 2:
		first_step = Vector2(cells[1] - cells[0])
	var previous := Vector2(origin) + Vector2(cells[0].x + 0.5, cells[0].y + 0.5) * float(_cell)
	var tail := previous - first_step * float(_cell) * 0.28
	_line(image, tail, previous, color)
	for index in range(1, cells.size()):
		var center := Vector2(origin) + Vector2(cells[index].x + 0.5, cells[index].y + 0.5) * float(_cell)
		var finish := center
		if index == cells.size() - 1:
			finish = center - exit_step * float(_cell) * 0.05
		_line(image, previous, finish, color)
		previous = finish
	var head_center := Vector2(origin) + Vector2(arrow.head().x + 0.5, arrow.head().y + 0.5) * float(_cell)
	var neck := head_center - exit_step * float(_cell) * 0.05
	var tip := head_center + exit_step * float(_cell) * 0.42
	var side := Vector2(-exit_step.y, exit_step.x)
	var wing := maxf(2.0, float(_cell) * 0.38)
	_line(image, tip, neck + side * wing, color)
	_line(image, tip, neck - side * wing, color)


static func _line(image: Image, start: Vector2, finish: Vector2, color: Color) -> void:
	var delta := finish - start
	var steps := int(max(abs(delta.x), abs(delta.y)))
	if steps == 0:
		_dot(image, start, color)
		return
	for step in steps + 1:
		var point := start + delta * float(step) / float(steps)
		_dot(image, point, color)


static func _dot(image: Image, point: Vector2, color: Color) -> void:
	var x := int(round(point.x))
	var y := int(round(point.y))
	for oy in 2:
		for ox in 2:
			var px := x + ox
			var py := y + oy
			if px < 0 or py < 0 or px >= image.get_width() or py >= image.get_height():
				continue
			image.set_pixel(px, py, color)


static func _text(image: Image, origin: Vector2i, text: String, color: Color) -> void:
	var cursor := origin
	for index in text.length():
		var glyph := _glyph(text[index])
		for y in glyph.size():
			var bits: int = glyph[y]
			for x in 4:
				if bits & (1 << (3 - x)) == 0:
					continue
				var px := cursor.x + x
				var py := cursor.y + y
				if px < 0 or py < 0 or px >= image.get_width() or py >= image.get_height():
					continue
				image.set_pixel(px, py, color)
		cursor.x += 5


static func _glyph(symbol: String) -> Array:
	var glyphs := {
		" ": [0, 0, 0, 0, 0],
		"0": [0b1111, 0b1001, 0b1001, 0b1001, 0b1111],
		"1": [0b0010, 0b0110, 0b0010, 0b0010, 0b0111],
		"2": [0b1110, 0b0001, 0b0110, 0b1000, 0b1111],
		"3": [0b1110, 0b0001, 0b0110, 0b0001, 0b1110],
		"4": [0b1001, 0b1001, 0b1111, 0b0001, 0b0001],
		"5": [0b1111, 0b1000, 0b1110, 0b0001, 0b1110],
		"6": [0b0111, 0b1000, 0b1110, 0b1001, 0b0110],
		"7": [0b1111, 0b0001, 0b0010, 0b0100, 0b0100],
		"8": [0b0110, 0b1001, 0b0110, 0b1001, 0b0110],
		"9": [0b0110, 0b1001, 0b0111, 0b0001, 0b1110],
		"A": [0b0110, 0b1001, 0b1111, 0b1001, 0b1001],
		"B": [0b1110, 0b1001, 0b1110, 0b1001, 0b1110],
		"C": [0b0111, 0b1000, 0b1000, 0b1000, 0b0111],
		"D": [0b1110, 0b1001, 0b1001, 0b1001, 0b1110],
		"E": [0b1111, 0b1000, 0b1110, 0b1000, 0b1111],
		"F": [0b1111, 0b1000, 0b1110, 0b1000, 0b1000],
		"G": [0b0111, 0b1000, 0b1011, 0b1001, 0b0111],
		"H": [0b1001, 0b1001, 0b1111, 0b1001, 0b1001],
		"I": [0b1110, 0b0100, 0b0100, 0b0100, 0b1110],
		"K": [0b1001, 0b1010, 0b1100, 0b1010, 0b1001],
		"L": [0b1000, 0b1000, 0b1000, 0b1000, 0b1111],
		"M": [0b1001, 0b1111, 0b1111, 0b1001, 0b1001],
		"N": [0b1001, 0b1101, 0b1011, 0b1001, 0b1001],
		"O": [0b0110, 0b1001, 0b1001, 0b1001, 0b0110],
		"P": [0b1110, 0b1001, 0b1110, 0b1000, 0b1000],
		"R": [0b1110, 0b1001, 0b1110, 0b1010, 0b1001],
		"S": [0b0111, 0b1000, 0b0110, 0b0001, 0b1110],
		"T": [0b1111, 0b0100, 0b0100, 0b0100, 0b0100],
		"U": [0b1001, 0b1001, 0b1001, 0b1001, 0b0110],
		"V": [0b1001, 0b1001, 0b1001, 0b1010, 0b0100],
		"W": [0b1001, 0b1001, 0b1111, 0b1111, 0b1001],
		"Y": [0b1001, 0b1001, 0b0110, 0b0100, 0b0100],
		"Z": [0b1111, 0b0001, 0b0010, 0b0100, 0b1111],
	}
	var key := symbol.to_upper()
	if glyphs.has(key):
		return glyphs[key]
	return [0, 0, 0, 0, 0]
