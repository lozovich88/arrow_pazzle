extends RefCounted


func run() -> int:
	var failed := 0
	failed += _expect("WHEN pack is loaded EXPECT twenty solvable levels", _all_levels())
	return failed


func _all_levels() -> bool:
	var entries := SilhouetteMasks.all()
	if entries.size() != 20:
		return false
	for entry in entries:
		var level_id: int = int(entry["level_id"])
		var level_path := "res://resources/levels/level_%03d.json" % level_id
		var svg_path := "res://resources/silhouettes/%s" % str(entry["file"])
		var preview_path := "res://previews/level_%03d.png" % level_id
		if not FileAccess.file_exists(level_path) or not FileAccess.file_exists(svg_path):
			push_error("missing pack file %d" % level_id)
			return false
		if not FileAccess.file_exists(preview_path):
			push_error("missing preview %d" % level_id)
			return false
		var svg := FileAccess.get_file_as_string(svg_path)
		var level_text := FileAccess.get_file_as_string(level_path)
		var errors := PackValidator.validate(level_text, svg)
		if not errors.is_empty():
			push_error("%s: %s" % [str(entry["name"]), "\n".join(errors)])
			return false
		var again: Dictionary = LevelGenerator.generate(entry)
		if again.has("error"):
			push_error(str(again["error"]))
			return false
		if str(again["json"]) != level_text.strip_edges():
			push_error("%s drifted from the generator" % str(entry["name"]))
			return false
	return true


func _expect(test_name: String, passed: bool) -> int:
	if passed:
		print("PASS %s" % test_name)
		return 0
	push_error("FAIL %s" % test_name)
	return 1
