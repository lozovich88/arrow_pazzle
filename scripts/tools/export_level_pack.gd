extends SceneTree


func _initialize() -> void:
	var failed := 0
	_prepare("res://resources/silhouettes")
	_prepare("res://resources/levels")
	_prepare("res://previews")
	var report := PackedStringArray()
	report.append("# Отчёт по набору уровней")
	report.append("")
	report.append("Поля 35–55 собраны ломаными стрелками по силуэтам. Каждое решение найдено LevelSolver и прогнано через ArrowValidator до пустого поля. «Решения» равно 1, только если на каждом шаге был ровно один доступный ход. Иначе указана нижняя оценка числа развилок.")
	report.append("")
	report.append("| ID | Фигура | Поле | Стрелки | Средняя | Макс | Входы | Цепочка | Блокируют | Критические | Решения | Состояния | Направления | Проверка |")
	report.append("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
	for entry in SilhouetteMasks.all():
		var level_id: int = int(entry["level_id"])
		var source_size: int = int(entry["size"])
		var svg := SvgMask.svg_from_rows(entry["rows"], source_size)
		var svg_path := "res://resources/silhouettes/%s" % str(entry["file"])
		_write_text(svg_path, svg)
		var started := Time.get_ticks_msec()
		var result: Dictionary = LevelGenerator.generate(entry)
		if result.has("error"):
			push_error(str(result["error"]))
			failed += 1
			report.append("| %d | %s | — | — | — | — | — | — | — | — | — | — | — | ошибка |" % [level_id, str(entry["name"])])
			continue
		var level_path := "res://resources/levels/level_%03d.json" % level_id
		_write_text(level_path, str(result["json"]))
		var level := LevelData.from_json_text(str(result["json"]))
		var title := "%d %s" % [level_id, str(entry["name"])]
		var image := LevelPreview.render(level.board, level.solution, title, 0)
		var preview_path := ProjectSettings.globalize_path("res://previews/level_%03d.png" % level_id)
		if image.save_png(preview_path) != OK:
			push_error("Не удалось записать превью %d" % level_id)
			failed += 1
		var strip := LevelPreview.render_strip(level.board, level.solution, title)
		var strip_path := ProjectSettings.globalize_path("res://previews/solution_%03d.png" % level_id)
		if strip.save_png(strip_path) != OK:
			push_error("Не удалось записать кадры решения %d" % level_id)
			failed += 1
		var passed := "пройден" if bool(result["verified"]) else "ошибка"
		report.append(
			"| %d | %s | %d | %d | %.2f | %d | %d | %d | %d | %d | %s | %d | %s | %s |"
			% [
				level_id,
				str(entry["name"]),
				int(result["grid"]),
				int(result["arrows"]),
				float(result["avg_length"]),
				int(result["max_length"]),
				int(result["openings"]),
				int(result["chain"]),
				int(result["blocking"]),
				int(result["critical"]),
				str(result["solutions"]),
				int(result["states"]),
				str(result["directions"]),
				passed,
			]
		)
		var elapsed := Time.get_ticks_msec() - started
		print(
			"LEVEL %d %s grid=%d arrows=%d avg=%.2f max=%d open=%d chain=%d states=%d %s %dms"
			% [
				level_id,
				str(entry["name"]),
				int(result["grid"]),
				int(result["arrows"]),
				float(result["avg_length"]),
				int(result["max_length"]),
				int(result["openings"]),
				int(result["chain"]),
				int(result["states"]),
				passed,
				elapsed,
			]
		)
	_write_text("res://resources/levels/REPORT.md", "\n".join(report))
	if failed == 0:
		print("PACK EXPORTED")
	else:
		push_error("PACK EXPORT FAILED: %d" % failed)
	quit(failed)


func _prepare(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))


func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Не удалось записать %s" % path)
		return
	file.store_string(text)
	file.close()
