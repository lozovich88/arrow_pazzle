extends RefCounted


func run() -> int:
	preload("res://scripts/services/locale_catalog.gd").register()
	var failed := 0
	failed += _expect("WHEN locale is english EXPECT play label", _english())
	failed += _expect("WHEN locale is russian EXPECT play label", _russian())
	TranslationServer.set_locale("en")
	return failed


func _english() -> bool:
	TranslationServer.set_locale("en")
	var expected := "Play"
	var actual := tr("Play")
	return actual == expected


func _russian() -> bool:
	TranslationServer.set_locale("ru")
	var expected := "Играть"
	var actual := tr("Play")
	return actual == expected


func _expect(test_name: String, passed: bool) -> int:
	if passed:
		print("PASS %s" % test_name)
		return 0
	push_error("FAIL %s" % test_name)
	return 1
