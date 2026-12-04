class_name PackSolver
extends RefCounted

class Result:
	extends RefCounted
	var solved: bool = false
	var order: Array[int] = []
	var states_checked: int = 0
	var max_depth: int = 0


static func solve(board: BoardModel) -> Result:
	var result := Result.new()
	var ids := board.arrow_ids()
	var total := ids.size()
	var indegree := {}
	var dependents := {}
	for arrow_id in ids:
		indegree[arrow_id] = 0
		dependents[arrow_id] = []
	for arrow_id in ids:
		for blocker_id in _blocker_ids(board, arrow_id):
			indegree[arrow_id] = int(indegree[arrow_id]) + 1
			var waiting: Array = dependents[blocker_id]
			waiting.append(arrow_id)
	var free := {}
	for arrow_id in ids:
		if int(indegree[arrow_id]) == 0:
			free[arrow_id] = true
	var removed := 0
	var searching := true
	while searching:
		result.states_checked += 1
		if removed > result.max_depth:
			result.max_depth = removed
		if removed == total:
			result.solved = true
			searching = false
			continue
		var pick := -1
		for arrow_id in ids:
			if free.has(arrow_id):
				pick = arrow_id
				break
		if pick == -1:
			searching = false
			continue
		free.erase(pick)
		result.order.append(pick)
		var waiting: Array = dependents[pick]
		for dependent_key in waiting:
			var dependent_id := int(dependent_key)
			indegree[dependent_id] = int(indegree[dependent_id]) - 1
			if int(indegree[dependent_id]) == 0:
				free[dependent_id] = true
		removed += 1
	return result


static func replay(board: BoardModel, order: Array[int]) -> bool:
	var snapshot := board.clone()
	if order.size() != snapshot.arrow_ids().size():
		return false
	for arrow_id in order:
		var outcome := ArrowValidator.evaluate(snapshot, arrow_id)
		if outcome.kind != RemovalResult.Kind.CLEAR:
			return false
		snapshot.remove_arrow(arrow_id)
	return snapshot.is_empty()


static func _blocker_ids(board: BoardModel, arrow_id: int) -> Array[int]:
	var blockers: Array[int] = []
	var arrow: ArrowModel = board.arrows[arrow_id]
	var step := Direction.vector(arrow.direction)
	var cell := arrow.head() + step
	var seen := {}
	while board.contains(cell):
		var occupant_id := board.occupant(cell)
		if occupant_id != -1 and occupant_id != arrow_id and not seen.has(occupant_id):
			var occupant: ArrowModel = board.arrows[occupant_id]
			if occupant.state == ArrowModel.State.IDLE:
				seen[occupant_id] = true
				blockers.append(occupant_id)
		cell += step
	return blockers
