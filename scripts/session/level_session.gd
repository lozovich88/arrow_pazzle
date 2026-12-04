class_name LevelSession
extends RefCounted

signal removal_accepted(arrow_id: int)
signal removal_blocked(arrow_id: int, blocker_id: int, cell: Vector2i)
signal removal_ignored(arrow_id: int)
signal arrow_committed(arrow_id: int)
signal lives_changed(lives: int)
signal level_cleared
signal level_failed

var board: BoardModel
var lives: int = 0
var max_lives: int = 0
var _resolving_error: bool = false
var _failed: bool = false
var _cleared: bool = false


func setup(level_board: BoardModel, starting_lives: int = 3) -> void:
	board = level_board
	lives = starting_lives
	max_lives = starting_lives
	_resolving_error = false
	_failed = false
	_cleared = false


func accepts_input() -> bool:
	return not _failed and not _cleared and not _resolving_error


func can_hint() -> bool:
	return not _failed and not _cleared


func is_failed() -> bool:
	return _failed


func is_cleared() -> bool:
	return _cleared


func can_top_up_life() -> bool:
	return not _failed and not _cleared and lives > 0 and lives < max_lives


func restore_progress(saved_lives: int, failed: bool, cleared: bool) -> void:
	lives = clampi(saved_lives, 0, max_lives)
	_failed = failed or lives <= 0
	_cleared = cleared
	_resolving_error = false


func restore_life() -> bool:
	if _cleared or lives >= max_lives:
		return false
	lives += 1
	_failed = false
	_resolving_error = false
	lives_changed.emit(lives)
	return true


func try_remove(arrow_id: int) -> void:
	if not accepts_input():
		return
	var result := ArrowValidator.evaluate(board, arrow_id)
	if result.kind == RemovalResult.Kind.IGNORED:
		removal_ignored.emit(arrow_id)
		return
	if result.kind == RemovalResult.Kind.BLOCKED:
		var arrow: ArrowModel = board.arrows[arrow_id]
		if not arrow.life_spent:
			arrow.life_spent = true
			lives -= 1
			lives_changed.emit(lives)
		_resolving_error = true
		removal_blocked.emit(arrow_id, result.blocker_id, result.cell)
		return
	board.release_cells(arrow_id)
	removal_accepted.emit(arrow_id)


func finish_error_feedback() -> void:
	if not _resolving_error:
		return
	_resolving_error = false
	if _cleared:
		return
	if lives <= 0:
		_failed = true
		level_failed.emit()


func commit_remove(arrow_id: int) -> void:
	if _failed or not board.arrows.has(arrow_id):
		return
	var arrow: ArrowModel = board.arrows[arrow_id]
	if arrow.state != ArrowModel.State.LEAVING:
		return
	board.remove_arrow(arrow_id)
	arrow_committed.emit(arrow_id)
	if board.is_empty():
		_cleared = true
		level_cleared.emit()
