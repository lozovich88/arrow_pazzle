class_name LevelGenerator
extends RefCounted

const DIRECTIONS: Array[Direction.Value] = [
	Direction.Value.UP,
	Direction.Value.DOWN,
	Direction.Value.LEFT,
	Direction.Value.RIGHT,
]
const GRID_SIZES: Array[int] = [
	35, 35, 35,
	40, 40, 40,
	45, 45, 45, 45,
	50, 50, 50, 50, 50,
	55, 55, 55, 55, 55,
]


static func grid_size_for(level_id: int) -> int:
	if level_id < 1 or level_id > GRID_SIZES.size():
		return 100
	return GRID_SIZES[level_id - 1]


static func generate(entry: Dictionary) -> Dictionary:
	var source_size: int = int(entry["size"])
	var target: int = source_size
	if entry.has("target_size"):
		target = int(entry["target_size"])
	else:
		target = grid_size_for(int(entry["level_id"]))
	var svg := SvgMask.svg_from_rows(entry["rows"], source_size)
	var mask := SvgMask.rasterize(svg, target)
	if not SvgMask.cells_connected(mask, target):
		return _fail("Silhouette %s fell apart", [str(entry["name"])])
	var profile := profile_for(int(entry["level_id"]))
	if entry.has("profile"):
		profile = entry["profile"]
	var carved := _carve(mask, target, profile)
	if carved.is_empty():
		return _fail("Could not place arrows for %s", [str(entry["name"])])
	var level_text := _json(entry, carved, target)
	if level_text.is_empty():
		return _fail("An arrow did not fit on %s", [str(entry["name"])])
	var level := LevelData.from_json_text(level_text)
	if not level.is_valid():
		return {"error": "\n".join(level.errors)}
	var pack := PackSolver.solve(level.board)
	if not pack.solved or not PackSolver.replay(level.board, pack.order):
		return _fail("Independent solver rejected %s", [str(entry["name"])])
	if not PackSolver.replay(level.board, level.solution):
		return _fail("Recorded solution does not clear %s", [str(entry["name"])])
	var metrics := _measure(level.board)
	if (
		not bool(entry.get("relax", false))
		and target >= 8
		and float(metrics["long_ratio"]) < 0.8
	):
		return _fail("Too many short arrows in %s (%s)", [str(entry["name"]), str(metrics["length_hist"])])
	metrics["json"] = level_text
	metrics["svg"] = svg
	metrics["states"] = pack.states_checked
	metrics["search_depth"] = pack.max_depth
	metrics["grid"] = target
	metrics["verified"] = true
	return metrics


static func _fail(key: String, args: Array) -> Dictionary:
	return {
		"error": key % args,
		"error_key": key,
		"error_args": args,
	}


static func profile_for(level_id: int) -> Dictionary:
	return _profile(level_id)


static func _profile(level_id: int) -> Dictionary:
	if level_id <= 5:
		return {"len_min": 3, "len_max": 8, "open_min": 4, "open_max": 8, "bends": 3, "seg": 2}
	if level_id <= 10:
		return {"len_min": 4, "len_max": 10, "open_min": 2, "open_max": 5, "bends": 4, "seg": 2}
	if level_id <= 15:
		return {"len_min": 4, "len_max": 12, "open_min": 1, "open_max": 3, "bends": 4, "seg": 2}
	return {"len_min": 4, "len_max": 12, "open_min": 1, "open_max": 2, "bends": 5, "seg": 2}


static func _carve(mask: PackedByteArray, grid_size: int, profile: Dictionary) -> Array:
	var filled := mask.duplicate()
	var arrows: Array = []
	var dir_count: Array[int] = [0, 0, 0, 0]
	var openings := 0
	var cell_count := 0
	for value in mask:
		if value == 1:
			cell_count += 1
	while cell_count > 0:
		if arrows.size() > mask.size():
			return []
		var chosen := _best_arrow(filled, mask, grid_size, profile, dir_count, openings, arrows.size())
		if chosen.is_empty():
			return []
		var path: Array = chosen["path"]
		for point in path:
			var cell: Vector2i = point
			filled[cell.y * grid_size + cell.x] = 0
		cell_count -= path.size()
		var direction: Direction.Value = chosen["direction"]
		dir_count[int(direction)] += 1
		if bool(chosen["outward"]):
			openings += 1
		arrows.append(chosen)
	_absorb_stubs(arrows)
	return arrows


static func _absorb_stubs(arrows: Array) -> void:
	var changed := true
	while changed:
		changed = false
		var tail_owner := {}
		for index in arrows.size():
			var item: Dictionary = arrows[index]
			var path: Array = item["path"]
			var tail: Vector2i = path[0]
			tail_owner[_cell_key(tail)] = index
		for index in arrows.size():
			var item: Dictionary = arrows[index]
			var path: Array = item["path"]
			if path.size() != 1:
				continue
			var cell: Vector2i = path[0]
			var host := -1
			for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var key := _cell_key(cell + step)
				if tail_owner.has(key) and int(tail_owner[key]) != index:
					host = int(tail_owner[key])
					break
			if host == -1:
				continue
			var host_item: Dictionary = arrows[host]
			var host_path: Array = host_item["path"]
			var host_head: Vector2i = host_path[host_path.size() - 1]
			var host_direction: Direction.Value = host_item["direction"]
			if _on_exit_ray(cell, host_head, host_direction):
				continue
			host_path.insert(0, cell)
			host_item["path"] = host_path
			host_item["length"] = host_path.size()
			host_item["tail"] = cell
			arrows.remove_at(index)
			changed = true
			break


static func _cell_key(cell: Vector2i) -> int:
	return cell.y * 1000 + cell.x


static func _best_arrow(
	filled: PackedByteArray,
	mask: PackedByteArray,
	grid_size: int,
	profile: Dictionary,
	dir_count: Array[int],
	openings: int,
	placed: int
) -> Dictionary:
	var len_min: int = int(profile["len_min"])
	var len_max: int = int(profile["len_max"])
	var heads := _heads(filled, grid_size)
	var inward: Array = []
	var outward_list: Array = []
	for direction in DIRECTIONS:
		var points: Array = heads[int(direction)]
		for point in points:
			var head: Vector2i = point
			var available := _run_length(filled, grid_size, head, direction, len_max)
			if available < 1:
				continue
			var candidate := {
				"direction": direction,
				"length": available,
				"head": head,
				"tail": head - Direction.vector(direction) * (available - 1),
				"outward": _outward(mask, grid_size, head, direction),
				"key": head.y * grid_size + head.x,
			}
			if bool(candidate["outward"]):
				outward_list.append(candidate)
			else:
				inward.append(candidate)
	var usable := _usable_candidates(inward, outward_list, openings, profile)
	usable = _reinforce_lagging(
		usable,
		inward,
		outward_list,
		dir_count,
		placed,
		openings,
		profile,
		mask,
		grid_size
	)
	var chosen := _pick_balanced(usable, dir_count, placed % DIRECTIONS.size(), len_min)
	if chosen.is_empty():
		return chosen
	var head: Vector2i = chosen["head"]
	var direction: Direction.Value = chosen["direction"]
	var path := _grow_path(filled, grid_size, head, direction, profile, placed)
	chosen["path"] = path
	chosen["length"] = path.size()
	chosen["tail"] = path[0]
	return chosen


static func _reinforce_lagging(
	usable: Array,
	inward: Array,
	outward_list: Array,
	dir_count: Array[int],
	placed: int,
	openings: int,
	profile: Dictionary,
	mask: PackedByteArray,
	grid_size: int
) -> Array:
	if placed <= 24 or openings >= int(profile["open_max"]) + 4:
		return usable
	var present: Array[bool] = [false, false, false, false]
	for item in usable:
		var candidate: Dictionary = item
		present[int(candidate["direction"])] = true
	var lagging := -1
	var lagging_count := 1000000
	for direction in DIRECTIONS:
		var index := int(direction)
		if present[index] or dir_count[index] * 5 + 20 >= placed:
			continue
		if dir_count[index] < lagging_count:
			lagging_count = dir_count[index]
			lagging = index
	if lagging == -1:
		return usable
	var all: Array = []
	all.append_array(inward)
	all.append_array(outward_list)
	var best: Dictionary = {}
	var best_seed := 2
	for item in all:
		var candidate: Dictionary = item
		if int(candidate["length"]) < 2:
			continue
		var seeded := _seed_count(candidate, lagging, mask, grid_size)
		if seeded < best_seed:
			continue
		if (
			best.is_empty()
			or seeded > best_seed
			or int(candidate["length"]) > int(best["length"])
		):
			best = candidate
			best_seed = seeded
	if best.is_empty():
		return usable
	return [best]


static func _seed_count(
	candidate: Dictionary,
	lagging: int,
	mask: PackedByteArray,
	grid_size: int
) -> int:
	var direction: Direction.Value = candidate["direction"]
	var step := Direction.vector(direction)
	var cell: Vector2i = candidate["tail"]
	var seeded := 0
	for _offset in int(candidate["length"]):
		if _outward(mask, grid_size, cell, DIRECTIONS[lagging]):
			seeded += 1
		cell += step
	return seeded


static func _usable_candidates(
	inward: Array,
	outward_list: Array,
	openings: int,
	profile: Dictionary
) -> Array:
	if openings < int(profile["open_min"]) and _has_length(outward_list, 2):
		return outward_list
	if _has_length(inward, 2):
		return inward
	if _has_length(outward_list, 2):
		return outward_list
	if not inward.is_empty():
		return inward
	return outward_list


static func _has_length(candidates: Array, minimum: int) -> bool:
	for item in candidates:
		var candidate: Dictionary = item
		if int(candidate["length"]) >= minimum:
			return true
	return false


static func _pick_balanced(
	usable: Array,
	dir_count: Array[int],
	cycle: int,
	len_min: int
) -> Dictionary:
	if usable.is_empty():
		return {}
	var long_pool: Array = []
	for item in usable:
		var candidate: Dictionary = item
		if int(candidate["length"]) >= 2:
			long_pool.append(candidate)
	var pool: Array = long_pool if not long_pool.is_empty() else usable
	var lowest := 1000000
	for item in pool:
		var candidate: Dictionary = item
		lowest = mini(lowest, dir_count[int(candidate["direction"])])
	var preferred: Array = []
	for item in pool:
		var candidate: Dictionary = item
		if dir_count[int(candidate["direction"])] != lowest:
			continue
		if int(candidate["length"]) >= len_min:
			preferred.append(candidate)
	if preferred.is_empty():
		preferred = pool
	var best: Dictionary = {}
	for item in preferred:
		var candidate: Dictionary = item
		if dir_count[int(candidate["direction"])] != lowest:
			continue
		if best.is_empty() or _better_balanced(candidate, best, cycle):
			best = candidate
	return best


static func _better_balanced(candidate: Dictionary, current: Dictionary, cycle: int) -> bool:
	if int(candidate["length"]) != int(current["length"]):
		return int(candidate["length"]) > int(current["length"])
	var candidate_cycle := int(candidate["direction"]) == cycle
	var current_cycle := int(current["direction"]) == cycle
	if candidate_cycle != current_cycle:
		return candidate_cycle
	return int(candidate["key"]) < int(current["key"])


static func _heads(filled: PackedByteArray, grid_size: int) -> Array:
	var up: Array[Vector2i] = []
	var down: Array[Vector2i] = []
	var left: Array[Vector2i] = []
	var right: Array[Vector2i] = []
	var up_y := PackedInt32Array()
	var down_y := PackedInt32Array()
	var left_x := PackedInt32Array()
	var right_x := PackedInt32Array()
	up_y.resize(grid_size)
	down_y.resize(grid_size)
	left_x.resize(grid_size)
	right_x.resize(grid_size)
	up_y.fill(-1)
	down_y.fill(-1)
	left_x.fill(-1)
	right_x.fill(-1)
	for y in grid_size:
		for x in grid_size:
			if filled[y * grid_size + x] == 0:
				continue
			if up_y[x] == -1:
				up_y[x] = y
			down_y[x] = y
			if left_x[y] == -1:
				left_x[y] = x
			right_x[y] = x
	for x in grid_size:
		if up_y[x] != -1:
			up.append(Vector2i(x, up_y[x]))
		if down_y[x] != -1:
			down.append(Vector2i(x, down_y[x]))
	for y in grid_size:
		if left_x[y] != -1:
			left.append(Vector2i(left_x[y], y))
		if right_x[y] != -1:
			right.append(Vector2i(right_x[y], y))
	var grouped: Array = [up, down, left, right]
	return grouped


static func _grow_path(
	filled: PackedByteArray,
	grid_size: int,
	head: Vector2i,
	direction: Direction.Value,
	profile: Dictionary,
	placed: int
) -> Array:
	var len_max: int = int(profile["len_max"])
	var bend_target: int = int(profile["bends"])
	var seg_min: int = int(profile["seg"])
	var walk := -Direction.vector(direction)
	var path: Array[Vector2i] = [head]
	var used := {}
	used[head.y * grid_size + head.x] = true
	var segment := 1
	var bends := 0
	while path.size() < len_max:
		var tip: Vector2i = path[path.size() - 1]
		var turned := _weave_turn(
			filled,
			grid_size,
			used,
			head,
			direction,
			tip,
			walk,
			placed,
			bends,
			segment,
			seg_min,
			bend_target
		)
		if turned != Vector2i.ZERO:
			walk = turned
			bends += 1
			segment = 0
		var next := tip + walk
		if not _can_step(filled, grid_size, used, head, direction, next):
			if turned != Vector2i.ZERO:
				break
			var recovery := _weave_turn(
				filled,
				grid_size,
				used,
				head,
				direction,
				tip,
				walk,
				placed,
				0,
				seg_min,
				seg_min,
				bend_target + 2
			)
			if recovery == Vector2i.ZERO:
				break
			walk = recovery
			bends += 1
			segment = 0
			next = tip + walk
		path.append(next)
		used[next.y * grid_size + next.x] = true
		segment += 1
	path.reverse()
	return path


static func _weave_turn(
	filled: PackedByteArray,
	grid_size: int,
	used: Dictionary,
	head: Vector2i,
	direction: Direction.Value,
	tip: Vector2i,
	walk: Vector2i,
	placed: int,
	bends: int,
	segment: int,
	seg_min: int,
	bend_target: int
) -> Vector2i:
	if segment < seg_min or bends >= bend_target + 2:
		return Vector2i.ZERO
	var left := _turn_left(walk)
	var right := _turn_right(walk)
	var left_cell := tip + left
	var right_cell := tip + right
	var left_open := _can_step(filled, grid_size, used, head, direction, left_cell)
	var right_open := _can_step(filled, grid_size, used, head, direction, right_cell)
	if not left_open and not right_open:
		return Vector2i.ZERO
	var chosen := Vector2i.ZERO
	var chosen_score := -1
	if left_open:
		chosen = left
		chosen_score = _hug(filled, grid_size, left_cell)
	if right_open:
		var right_score := _hug(filled, grid_size, right_cell)
		var prefer_right := (placed + bends) % 2 == 1
		if right_score > chosen_score or (right_score == chosen_score and prefer_right):
			chosen = right
			chosen_score = right_score
	if bends >= bend_target:
		var straight := tip + walk
		var straight_score := 0
		if _can_step(filled, grid_size, used, head, direction, straight):
			straight_score = _hug(filled, grid_size, straight)
		if chosen_score < straight_score + 2:
			return Vector2i.ZERO
	return chosen


static func _hug(filled: PackedByteArray, grid_size: int, cell: Vector2i) -> int:
	var score := 0
	var neighbors: Array[Vector2i] = [
		cell + Vector2i(1, 0),
		cell + Vector2i(-1, 0),
		cell + Vector2i(0, 1),
		cell + Vector2i(0, -1),
	]
	for neighbor in neighbors:
		if (
			neighbor.x < 0
			or neighbor.y < 0
			or neighbor.x >= grid_size
			or neighbor.y >= grid_size
			or filled[neighbor.y * grid_size + neighbor.x] == 0
		):
			score += 1
	return score


static func _can_step(
	filled: PackedByteArray,
	grid_size: int,
	used: Dictionary,
	head: Vector2i,
	direction: Direction.Value,
	cell: Vector2i
) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= grid_size or cell.y >= grid_size:
		return false
	var index := cell.y * grid_size + cell.x
	if filled[index] == 0 or used.has(index):
		return false
	return not _on_exit_ray(cell, head, direction)


static func _on_exit_ray(cell: Vector2i, head: Vector2i, direction: Direction.Value) -> bool:
	var delta := cell - head
	match direction:
		Direction.Value.RIGHT:
			return delta.y == 0 and delta.x > 0
		Direction.Value.LEFT:
			return delta.y == 0 and delta.x < 0
		Direction.Value.DOWN:
			return delta.x == 0 and delta.y > 0
		_:
			return delta.x == 0 and delta.y < 0


static func _turn_left(step: Vector2i) -> Vector2i:
	return Vector2i(step.y, -step.x)


static func _turn_right(step: Vector2i) -> Vector2i:
	return Vector2i(-step.y, step.x)


static func _run_length(
	filled: PackedByteArray,
	grid_size: int,
	head: Vector2i,
	direction: Direction.Value,
	len_max: int
) -> int:
	var back := -Direction.vector(direction)
	var length := 1
	var cell := head
	while length < len_max:
		var behind := cell + back
		if behind.x < 0 or behind.y < 0 or behind.x >= grid_size or behind.y >= grid_size:
			break
		if filled[behind.y * grid_size + behind.x] == 0:
			break
		length += 1
		cell = behind
	return length


static func _outward(
	mask: PackedByteArray,
	grid_size: int,
	head: Vector2i,
	direction: Direction.Value
) -> bool:
	var step := Direction.vector(direction)
	var cell := head + step
	while cell.x >= 0 and cell.y >= 0 and cell.x < grid_size and cell.y < grid_size:
		if mask[cell.y * grid_size + cell.x] == 1:
			return false
		cell += step
	return true


static func _json(entry: Dictionary, carved: Array, grid_size: int) -> String:
	var ordered: Array = carved.duplicate()
	ordered.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		var left_tail: Vector2i = left["tail"]
		var right_tail: Vector2i = right["tail"]
		if left_tail.y == right_tail.y:
			return left_tail.x < right_tail.x
		return left_tail.y < right_tail.y
	)
	var board := BoardModel.new(grid_size, grid_size)
	var arrow_id := 1
	for item in ordered:
		var direction: Direction.Value = item["direction"]
		var raw_path: Array = item["path"]
		var cells: Array[Vector2i] = []
		for point in raw_path:
			cells.append(point as Vector2i)
		var error := board.try_add_arrow(ArrowModel.from_cells(arrow_id, cells, direction))
		if not error.is_empty():
			push_error(error)
		arrow_id += 1
	if board.arrow_ids().size() != ordered.size():
		return ""
	var solution := LevelSolver.solve(board)
	var lines: PackedStringArray = PackedStringArray()
	lines.append("{")
	lines.append("  \"level_id\": %d," % int(entry["level_id"]))
	lines.append("  \"name\": \"%s\"," % str(entry["name"]))
	lines.append("  \"width\": %d," % grid_size)
	lines.append("  \"height\": %d," % grid_size)
	lines.append("  \"lives\": 3,")
	lines.append("  \"difficulty\": \"%s\"," % str(entry["difficulty"]))
	lines.append("  \"arrow_count\": %d," % board.arrow_ids().size())
	lines.append("  \"arrows\": [")
	var ids := board.arrow_ids()
	for index in ids.size():
		var current: int = ids[index]
		var arrow: ArrowModel = board.arrows[current]
		var comma := "," if index + 1 < ids.size() else ""
		var points := PackedStringArray()
		for cell in arrow.cells():
			points.append(str(cell.x))
			points.append(str(cell.y))
		lines.append(
			"    {\"id\": %d, \"x\": %d, \"y\": %d, \"dir\": \"%s\", \"length\": %d, \"pts\": [%s]}%s"
			% [
				arrow.id,
				arrow.origin.x,
				arrow.origin.y,
				_dir_name(arrow.direction),
				arrow.length,
				", ".join(points),
				comma,
			]
		)
	lines.append("  ],")
	var steps := PackedStringArray()
	for step_id in solution.order:
		steps.append(str(step_id))
	lines.append("  \"solution\": [%s]," % ", ".join(steps))
	lines.append("  \"solution_verified\": true")
	lines.append("}")
	return "\n".join(lines)


static func _measure(board: BoardModel) -> Dictionary:
	var ids := board.arrow_ids()
	var total_length := 0
	var max_length := 0
	var long_count := 0
	var dir_count: Array[int] = [0, 0, 0, 0]
	var length_bins: Array[int] = []
	length_bins.resize(32)
	length_bins.fill(0)
	for arrow_id in ids:
		var arrow: ArrowModel = board.arrows[arrow_id]
		total_length += arrow.length
		max_length = maxi(max_length, arrow.length)
		if arrow.length >= 2:
			long_count += 1
		if arrow.length < length_bins.size():
			length_bins[arrow.length] += 1
		dir_count[int(arrow.direction)] += 1
	var length_hist := ""
	for length in length_bins.size():
		if length_bins[length] == 0:
			continue
		length_hist += "%d:%d " % [length, length_bins[length]]
	var blockers_of := {}
	var blocking := {}
	var critical := {}
	for arrow_id in ids:
		var unique := _ray_blockers(board, arrow_id)
		blockers_of[arrow_id] = unique
		for blocker_id in unique:
			blocking[blocker_id] = true
		if unique.size() == 1:
			critical[unique[0]] = true
	var openings := 0
	var dependents := {}
	for arrow_id in ids:
		dependents[arrow_id] = []
	for arrow_id in ids:
		var blocking_ids: Array = blockers_of[arrow_id]
		if blocking_ids.is_empty():
			openings += 1
		for blocker_id in blocking_ids:
			var waiting: Array = dependents[int(blocker_id)]
			waiting.append(arrow_id)
	var indegree := {}
	for arrow_id in ids:
		var blocking_ids: Array = blockers_of[arrow_id]
		indegree[arrow_id] = blocking_ids.size()
	var depth := {}
	var ready: Array[int] = []
	for arrow_id in ids:
		depth[arrow_id] = 1
		if int(indegree[arrow_id]) == 0:
			ready.append(arrow_id)
	var cursor := 0
	var widest := ready.size()
	var chain := 1 if not ids.is_empty() else 0
	while cursor < ready.size():
		var current: int = ready[cursor]
		cursor += 1
		chain = maxi(chain, int(depth[current]))
		var waiting: Array = dependents[current]
		for dependent_id in waiting:
			var next_id := int(dependent_id)
			var next_depth := int(depth[current]) + 1
			if next_depth > int(depth[next_id]):
				depth[next_id] = next_depth
			indegree[next_id] = int(indegree[next_id]) - 1
			if int(indegree[next_id]) == 0:
				ready.append(next_id)
		widest = maxi(widest, ready.size() - cursor)
	var solutions := "1" if widest <= 1 else ">=%d" % widest
	var average := 0.0
	if not ids.is_empty():
		average = float(total_length) / float(ids.size())
	var ratio := 0.0
	if not ids.is_empty():
		ratio = float(long_count) / float(ids.size())
	return {
		"arrows": ids.size(),
		"avg_length": average,
		"max_length": max_length,
		"long_ratio": ratio,
		"openings": openings,
		"chain": chain,
		"blocking": blocking.size(),
		"critical": critical.size(),
		"solutions": solutions,
		"directions": "U%d D%d L%d R%d" % [dir_count[0], dir_count[1], dir_count[2], dir_count[3]],
		"length_hist": length_hist,
	}


static func _ray_blockers(board: BoardModel, arrow_id: int) -> Array:
	var unique: Array = []
	var seen := {}
	var arrow: ArrowModel = board.arrows[arrow_id]
	var step := Direction.vector(arrow.direction)
	var cell := arrow.head() + step
	while board.contains(cell):
		var occupant_id := board.occupant(cell)
		if occupant_id != -1 and occupant_id != arrow_id and not seen.has(occupant_id):
			seen[occupant_id] = true
			unique.append(occupant_id)
		cell += step
	return unique


static func _dir_name(direction: Direction.Value) -> String:
	match direction:
		Direction.Value.UP:
			return "UP"
		Direction.Value.DOWN:
			return "DOWN"
		Direction.Value.LEFT:
			return "LEFT"
		_:
			return "RIGHT"
