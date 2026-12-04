class_name SvgMask
extends RefCounted

const SAMPLES := 4


static func svg_from_rows(rows: Array, grid_size: int) -> String:
	var body := PackedStringArray()
	body.append("<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 %d %d\">" % [grid_size, grid_size])
	for y in grid_size:
		var row := str(rows[y])
		for x in grid_size:
			if row[x] != "#":
				continue
			body.append("<rect x=\"%d\" y=\"%d\" width=\"1\" height=\"1\"/>" % [x, y])
	body.append("</svg>")
	return "\n".join(body)


static func rasterize(svg_text: String, grid_size: int) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(grid_size * grid_size)
	mask.fill(0)
	var box := _view_box(svg_text)
	var shapes := _shapes(svg_text)
	if _rects_only(shapes):
		return _stamp_rects(shapes, box, grid_size)
	var sample_count := SAMPLES * SAMPLES
	var need := int(ceil(0.45 * float(sample_count)))
	for y in grid_size:
		for x in grid_size:
			var hits := 0
			for sy in SAMPLES:
				for sx in SAMPLES:
					var px := box.position.x + (float(x) + (float(sx) + 0.5) / float(SAMPLES)) / float(grid_size) * box.size.x
					var py := box.position.y + (float(y) + (float(sy) + 0.5) / float(SAMPLES)) / float(grid_size) * box.size.y
					if _covered(Vector2(px, py), shapes):
						hits += 1
			if hits >= need:
				mask[y * grid_size + x] = 1
	return mask


static func _rects_only(shapes: Array) -> bool:
	if shapes.is_empty():
		return false
	for shape in shapes:
		var item: Dictionary = shape
		if str(item.get("kind", "")) != "rect":
			return false
	return true


static func _stamp_rects(shapes: Array, box: Rect2, grid_size: int) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(grid_size * grid_size)
	mask.fill(0)
	var cell_w := box.size.x / float(grid_size)
	var cell_h := box.size.y / float(grid_size)
	if cell_w <= 0.0 or cell_h <= 0.0:
		return mask
	for y in grid_size:
		var top := box.position.y + float(y) * cell_h
		var bottom := top + cell_h
		for x in grid_size:
			var left := box.position.x + float(x) * cell_w
			var right := left + cell_w
			var covered := 0.0
			for shape in shapes:
				var item: Dictionary = shape
				var rect: Rect2 = item.rect
				var overlap_left := maxf(left, rect.position.x)
				var overlap_top := maxf(top, rect.position.y)
				var overlap_right := minf(right, rect.end.x)
				var overlap_bottom := minf(bottom, rect.end.y)
				if overlap_right <= overlap_left or overlap_bottom <= overlap_top:
					continue
				covered += (overlap_right - overlap_left) * (overlap_bottom - overlap_top)
			if covered / (cell_w * cell_h) >= 0.45:
				mask[y * grid_size + x] = 1
	return mask


static func cells_connected(mask: PackedByteArray, grid_size: int) -> bool:
	var start := -1
	var occupied := 0
	for index in mask.size():
		if mask[index] == 0:
			continue
		occupied += 1
		if start == -1:
			start = index
	if occupied == 0:
		return false
	var seen := {}
	var queue: Array[int] = [start]
	var cursor := 0
	seen[start] = true
	while cursor < queue.size():
		var current: int = queue[cursor]
		cursor += 1
		var x := current % grid_size
		var y := int(current / grid_size)
		var neighbors: Array[Vector2i] = [
			Vector2i(x - 1, y),
			Vector2i(x + 1, y),
			Vector2i(x, y - 1),
			Vector2i(x, y + 1),
		]
		for neighbor in neighbors:
			if neighbor.x < 0 or neighbor.y < 0 or neighbor.x >= grid_size or neighbor.y >= grid_size:
				continue
			var next := neighbor.y * grid_size + neighbor.x
			if mask[next] == 0 or seen.has(next):
				continue
			seen[next] = true
			queue.append(next)
	return seen.size() == occupied


static func ascii(mask: PackedByteArray, grid_size: int) -> String:
	var rows: PackedStringArray = PackedStringArray()
	for y in grid_size:
		var row := ""
		for x in grid_size:
			if mask[y * grid_size + x] == 1:
				row += "#"
			else:
				row += "."
		rows.append(row)
	return "\n".join(rows)


static func _view_box(svg_text: String) -> Rect2:
	var expression := RegEx.new()
	expression.compile("viewBox\\s*=\\s*\"([^\"]+)\"")
	var found := expression.search(svg_text)
	if found == null:
		return Rect2(0, 0, 1, 1)
	var parts := found.get_string(1).replace(",", " ").split(" ", false)
	if parts.size() < 4:
		return Rect2(0, 0, 1, 1)
	return Rect2(float(parts[0]), float(parts[1]), float(parts[2]), float(parts[3]))


static func _shapes(svg_text: String) -> Array:
	var shapes: Array = []
	var expression := RegEx.new()
	expression.compile("<(polygon|circle|ellipse|rect|path)\\b([^>]*)/?>")
	var matches := expression.search_all(svg_text)
	for found in matches:
		var tag := found.get_string(1)
		var attrs := _attributes(found.get_string(2))
		var fill := str(attrs.get("fill", "#000"))
		if fill == "none":
			continue
		if tag == "rect":
			var origin := Vector2(float(attrs.get("x", 0.0)), float(attrs.get("y", 0.0)))
			var rect_size := Vector2(float(attrs.get("width", 0.0)), float(attrs.get("height", 0.0)))
			shapes.append({"kind": "rect", "rect": Rect2(origin, rect_size)})
		elif tag == "circle":
			shapes.append({
				"kind": "circle",
				"center": Vector2(float(attrs.get("cx", 0.0)), float(attrs.get("cy", 0.0))),
				"radius": float(attrs.get("r", 0.0)),
			})
		elif tag == "ellipse":
			shapes.append({
				"kind": "ellipse",
				"center": Vector2(float(attrs.get("cx", 0.0)), float(attrs.get("cy", 0.0))),
				"radius": Vector2(float(attrs.get("rx", 0.0)), float(attrs.get("ry", 0.0))),
			})
		elif tag == "polygon":
			shapes.append({"kind": "polygon", "points": _points(str(attrs.get("points", "")))})
		elif tag == "path":
			shapes.append({
				"kind": "path",
				"subpaths": _path_subpaths(str(attrs.get("d", ""))),
				"evenodd": str(attrs.get("fill-rule", "nonzero")) == "evenodd",
			})
	return shapes


static func _attributes(text: String) -> Dictionary:
	var attrs := {}
	var expression := RegEx.new()
	expression.compile("([\\w:-]+)\\s*=\\s*\"([^\"]*)\"")
	for found in expression.search_all(text):
		attrs[found.get_string(1)] = found.get_string(2)
	return attrs


static func _points(text: String) -> PackedVector2Array:
	var parts := text.replace(",", " ").split(" ", false)
	var points := PackedVector2Array()
	var index := 0
	while index + 1 < parts.size():
		points.append(Vector2(float(parts[index]), float(parts[index + 1])))
		index += 2
	return points


static func _path_subpaths(data: String) -> Array:
	var subpaths: Array = []
	var current := PackedVector2Array()
	var index := 0
	var command := ""
	var cursor := Vector2.ZERO
	var start := Vector2.ZERO
	while index < data.length():
		var symbol := data[index]
		if symbol == " " or symbol == "," or symbol == "\n" or symbol == "\t" or symbol == "\r":
			index += 1
			continue
		if (symbol >= "A" and symbol <= "Z") or (symbol >= "a" and symbol <= "z"):
			command = symbol
			index += 1
			if command == "Z" or command == "z":
				if current.size() > 0:
					subpaths.append(current)
				current = PackedVector2Array()
				cursor = start
			continue
		if command == "M" or command == "L":
			var point := _read_pair(data, index)
			index = int(point.z)
			cursor = Vector2(point.x, point.y)
			if command == "M":
				if current.size() > 0:
					subpaths.append(current)
				current = PackedVector2Array()
				start = cursor
			current.append(cursor)
			command = "L" if command == "M" else command
		elif command == "m" or command == "l":
			var point := _read_pair(data, index)
			index = int(point.z)
			cursor += Vector2(point.x, point.y)
			if command == "m":
				if current.size() > 0:
					subpaths.append(current)
				current = PackedVector2Array()
				start = cursor
			current.append(cursor)
			command = "l" if command == "m" else command
		elif command == "H":
			var value := _read_number(data, index)
			index = int(value.y)
			cursor.x = value.x
			current.append(cursor)
		elif command == "h":
			var value := _read_number(data, index)
			index = int(value.y)
			cursor.x += value.x
			current.append(cursor)
		elif command == "V":
			var value := _read_number(data, index)
			index = int(value.y)
			cursor.y = value.x
			current.append(cursor)
		elif command == "v":
			var value := _read_number(data, index)
			index = int(value.y)
			cursor.y += value.x
			current.append(cursor)
		else:
			index += 1
	if current.size() > 0:
		subpaths.append(current)
	return subpaths


static func _read_pair(data: String, index: int) -> Vector3:
	var first := _read_number(data, index)
	var second := _read_number(data, int(first.y))
	return Vector3(first.x, second.x, second.y)


static func _read_number(data: String, index: int) -> Vector2:
	while index < data.length():
		var symbol := data[index]
		if symbol == " " or symbol == "," or symbol == "\n" or symbol == "\t" or symbol == "\r":
			index += 1
			continue
		break
	var end := index
	if end < data.length() and (data[end] == "-" or data[end] == "+"):
		end += 1
	while end < data.length():
		var symbol := data[end]
		if (symbol >= "0" and symbol <= "9") or symbol == ".":
			end += 1
			continue
		break
	return Vector2(float(data.substr(index, end - index)), end)


static func _covered(point: Vector2, shapes: Array) -> bool:
	for shape in shapes:
		var item: Dictionary = shape
		var kind := str(item.get("kind", ""))
		if kind == "rect":
			var rect: Rect2 = item.rect
			if point.x >= rect.position.x and point.x < rect.end.x and point.y >= rect.position.y and point.y < rect.end.y:
				return true
		elif kind == "circle":
			var center: Vector2 = item.center
			var radius := float(item.radius)
			if point.distance_squared_to(center) <= radius * radius:
				return true
		elif kind == "ellipse":
			var center: Vector2 = item.center
			var radius: Vector2 = item.radius
			if radius.x <= 0.0 or radius.y <= 0.0:
				continue
			var dx := (point.x - center.x) / radius.x
			var dy := (point.y - center.y) / radius.y
			if dx * dx + dy * dy <= 1.0:
				return true
		elif kind == "polygon":
			if _winding(point, item.points) != 0:
				return true
		elif kind == "path":
			if _path_covers(point, item.subpaths, bool(item.evenodd)):
				return true
	return false


static func _path_covers(point: Vector2, subpaths: Array, evenodd: bool) -> bool:
	if evenodd:
		var crossings := 0
		for subpath in subpaths:
			crossings += _crossings(point, subpath)
		return crossings % 2 == 1
	var winding := 0
	for subpath in subpaths:
		winding += _winding(point, subpath)
	return winding != 0


static func _winding(point: Vector2, poly: PackedVector2Array) -> int:
	var winding := 0
	var count := poly.size()
	for index in count:
		var start: Vector2 = poly[index]
		var finish: Vector2 = poly[(index + 1) % count]
		if start.y <= point.y:
			if finish.y > point.y and _is_left(start, finish, point) > 0.0:
				winding += 1
		elif finish.y <= point.y and _is_left(start, finish, point) < 0.0:
			winding -= 1
	return winding


static func _crossings(point: Vector2, poly: PackedVector2Array) -> int:
	var crossings := 0
	var count := poly.size()
	for index in count:
		var start: Vector2 = poly[index]
		var finish: Vector2 = poly[(index + 1) % count]
		var intersects := (start.y > point.y) != (finish.y > point.y)
		if not intersects:
			continue
		var cross_x := (finish.x - start.x) * (point.y - start.y) / (finish.y - start.y) + start.x
		if point.x < cross_x:
			crossings += 1
	return crossings


static func _is_left(start: Vector2, finish: Vector2, point: Vector2) -> float:
	return (finish.x - start.x) * (point.y - start.y) - (point.x - start.x) * (finish.y - start.y)
