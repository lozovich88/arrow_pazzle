class_name RemovalResult
extends RefCounted

enum Kind { CLEAR, BLOCKED, IGNORED }

var kind: Kind = Kind.IGNORED
var blocker_id: int = -1
var cell: Vector2i = Vector2i.ZERO


static func clear() -> RemovalResult:
	var result := RemovalResult.new()
	result.kind = Kind.CLEAR
	return result


static func blocked(blocking_arrow_id: int, blocked_cell: Vector2i) -> RemovalResult:
	var result := RemovalResult.new()
	result.kind = Kind.BLOCKED
	result.blocker_id = blocking_arrow_id
	result.cell = blocked_cell
	return result


static func ignored() -> RemovalResult:
	return RemovalResult.new()
