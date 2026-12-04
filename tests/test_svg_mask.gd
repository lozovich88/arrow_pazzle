extends RefCounted


func run() -> int:
	var failed := 0
	failed += _expect("WHEN svg repeats the mask EXPECT the same cells", _rect_roundtrip())
	failed += _expect("WHEN polygon fills the view EXPECT full grid", _polygon_square())
	failed += _expect("WHEN circle sits in the center EXPECT corners empty", _circle_center())
	failed += _expect("WHEN path draws a bar EXPECT occupied row", _path_bar())
	failed += _expect("WHEN silhouettes are authored EXPECT connected shapes", _shapes())
	return failed


func _rect_roundtrip() -> bool:
	var rows: Array = ["#.#", "###", "#.#"]
	var svg := SvgMask.svg_from_rows(rows, 3)
	var mask := SvgMask.rasterize(svg, 3)
	var expected := PackedByteArray([1, 0, 1, 1, 1, 1, 1, 0, 1])
	return mask == expected and SvgMask.cells_connected(mask, 3)


func _polygon_square() -> bool:
	var svg := "<svg viewBox=\"0 0 10 10\"><polygon points=\"0,0 10,0 10,10 0,10\"/></svg>"
	var mask := SvgMask.rasterize(svg, 2)
	return mask == PackedByteArray([1, 1, 1, 1])


func _circle_center() -> bool:
	var svg := "<svg viewBox=\"0 0 10 10\"><circle cx=\"5\" cy=\"5\" r=\"1.2\"/></svg>"
	var mask := SvgMask.rasterize(svg, 5)
	return mask[2 * 5 + 2] == 1 and mask[0] == 0 and mask[4] == 0 and mask[20] == 0 and mask[24] == 0


func _path_bar() -> bool:
	var svg := "<svg viewBox=\"0 0 4 2\"><path d=\"M0 0 H4 V1 H0 Z\"/></svg>"
	var mask := SvgMask.rasterize(svg, 2)
	return mask[0] == 1 and mask[1] == 1 and mask[2] == 0 and mask[3] == 0


func _shapes() -> bool:
	var error := SilhouetteMasks.shape_error()
	if not error.is_empty():
		push_error(error)
		return false
	return SilhouetteMasks.all().size() == 20


func _expect(test_name: String, passed: bool) -> int:
	if passed:
		print("PASS %s" % test_name)
		return 0
	push_error("FAIL %s" % test_name)
	return 1
