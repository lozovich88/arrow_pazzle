class_name LevelSolver
extends RefCounted

class Solution:
	extends RefCounted
	var solved: bool = false
	var order: Array[int] = []
	var stuck_ids: Array[int] = []


static func solve(board: BoardModel) -> Solution:
	var ids: Array[int] = []
	for arrow_id in board.arrow_ids():
		var arrow: ArrowModel = board.arrows[arrow_id]
		if arrow.state != ArrowModel.State.IDLE:
			continue
		ids.append(arrow_id)
	var indegree: Dictionary = {}
	var dependents: Dictionary = {}
	for arrow_id in ids:
		indegree[arrow_id] = 0
		dependents[arrow_id] = Array()
	for arrow_id in ids:
		var arrow: ArrowModel = board.arrows[arrow_id]
		var step := Direction.vector(arrow.direction)
		var cell := arrow.head() + step
		var blockers: Dictionary = {}
		while board.contains(cell):
			var occupant_id := board.occupant(cell)
			if occupant_id == -1 or occupant_id == arrow_id or not indegree.has(occupant_id):
				cell += step
				continue
			var occupant: ArrowModel = board.arrows[occupant_id]
			if occupant.state == ArrowModel.State.IDLE:
				blockers[occupant_id] = true
			cell += step
		for blocker_key in blockers.keys():
			var blocker_id := int(blocker_key)
			indegree[arrow_id] = int(indegree[arrow_id]) + 1
			var waiting: Array = dependents[blocker_id]
			waiting.append(arrow_id)
	var queue: Array[int] = []
	for arrow_id in ids:
		if int(indegree[arrow_id]) == 0:
			queue.append(arrow_id)
	var order: Array[int] = []
	var cursor := 0
	while cursor < queue.size():
		var current := queue[cursor]
		cursor += 1
		order.append(current)
		var waiting: Array = dependents[current]
		for dependent_key in waiting:
			var dependent_id := int(dependent_key)
			indegree[dependent_id] = int(indegree[dependent_id]) - 1
			if int(indegree[dependent_id]) == 0:
				queue.append(dependent_id)
	var solution := Solution.new()
	solution.order = order
	solution.solved = order.size() == ids.size()
	if not solution.solved:
		var placed: Dictionary = {}
		for placed_id in order:
			placed[placed_id] = true
		for arrow_id in ids:
			if not placed.has(arrow_id):
				solution.stuck_ids.append(arrow_id)
	return solution


static func replay(board: BoardModel, order: Array[int]) -> bool:
	var snapshot := board.clone()
	if order.size() != snapshot.arrow_ids().size():
		return false
	for arrow_id in order:
		var result := ArrowValidator.evaluate(snapshot, arrow_id)
		if result.kind != RemovalResult.Kind.CLEAR:
			return false
		snapshot.remove_arrow(arrow_id)
	return snapshot.is_empty()
