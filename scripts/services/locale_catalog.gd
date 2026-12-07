extends Node

const LEVEL_NAMES: Array[String] = [
	"Star",
	"Heart",
	"Home",
	"Bolt",
	"Paw",
	"Lamp",
	"Rocket",
	"Coffee",
	"Note",
	"Diamond",
	"Cart",
	"Umbrella",
	"Ball",
	"Pizza",
	"Robot",
	"Plane",
	"Gift",
	"Car",
	"Puzzle",
	"Castle",
]

var _russian: Dictionary = {
	"Play": "Играть",
	"Continue": "Продолжить",
	"Levels": "Уровни",
	"Generator": "Генератор",
	"Sound": "Звук",
	"Vibration": "Вибро",
	"%s off": "%s выкл",
	"Menu": "Меню",
	"Back": "Назад",
	"Clear the arrows until the board is empty": "Снимай стрелки, пока поле не опустеет",
	"Level %d": "Уровень %d",
	"Board cleared": "Поле очищено",
	"Level %d complete": "Уровень %d пройден",
	"All levels complete": "Все уровни пройдены",
	"Next": "Дальше",
	"Hint": "Подсказка",
	"Life": "Жизнь",
	"Out of lives": "Жизни закончились",
	"Retry": "Ещё раз",
	"Ads unavailable": "Реклама недоступна",
	"Test ad\n%s": "Тестовая реклама\n%s",
	"Reward": "Награда",
	"Close": "Закрыть",
	"Restore a life": "Восстановление жизни",
	"Extra attempt": "Дополнительная попытка",
	"Between levels": "Между уровнями",
	"Level file was not found": "Файл уровня не найден",
	"Star": "Звезда",
	"Heart": "Сердце",
	"Home": "Дом",
	"Bolt": "Молния",
	"Paw": "Лапа",
	"Lamp": "Лампа",
	"Rocket": "Ракета",
	"Coffee": "Кофе",
	"Note": "Нота",
	"Diamond": "Бриллиант",
	"Cart": "Тележка",
	"Umbrella": "Зонт",
	"Ball": "Мяч",
	"Pizza": "Пицца",
	"Robot": "Робот",
	"Plane": "Самолёт",
	"Gift": "Подарок",
	"Car": "Машина",
	"Puzzle": "Пазл",
	"Castle": "Замок",
	"Level generator": "Генератор уровней",
	"The board appears after you build": "Поле появится после сборки",
	"Custom": "Свой рисунок",
	"Shape": "Фигура",
	"Name": "Название",
	"Number": "Номер",
	"Difficulty": "Сложность",
	"Very easy": "Очень легко",
	"Easy": "Легко",
	"Medium": "Средне",
	"Hard": "Сложно",
	"Very hard": "Очень сложно",
	"Cells": "Клетки",
	"Board": "Поле",
	"Profile from number": "Профиль по номеру",
	"Length from": "Длина от",
	"Length to": "Длина до",
	"Bends": "Изгибы",
	"Straight segment": "Прямой кусок",
	"Openings from": "Входы от",
	"Openings to": "Входы до",
	"Allow short arrows": "Разрешить короткие стрелки",
	"Draw": "Рисовать",
	"Erase": "Стирать",
	"Clear": "Очистить",
	"Fill": "Залить",
	"Invert": "Наоборот",
	"Build": "Собрать",
	"Save": "Сохранить",
	"Play level": "В игру",
	"Step": "Ход",
	"Reset": "Сброс",
	"Building%s": "Сборка%s",
	"Building…": "Сборка…",
	"Draw a shape and press Build.": "Нарисуйте фигуру и нажмите «Собрать».",
	"At least two cells are required.": "Нужно хотя бы две клетки.",
	"Silhouette cells must share sides.": "Клетки силуэта должны соприкасаться сторонами.",
	"Could not start the build.": "Не удалось запустить сборку.",
	"Could not build the level": "Не удалось собрать уровень",
	"The silhouette changed. Build again to save the new shape.": "Силуэт изменился. Соберите ещё раз, чтобы записать новую фигуру.",
	"Removed %d of %d. The silhouette is on the left, the arrows are on the right.": "Снято %d из %d. Слева силуэт, справа стрелки.",
	"Build a level first.": "Сначала соберите уровень.",
	"Could not write %s": "Не удалось записать %s",
	"Saved %s": "Сохранено %s",
	"Cells %d": "Клеток %d",
	"Building the level.": "Собираю уровень.",
	"Board %d · arrows %d · average %.1f · max %d\nOpenings %d · chain %d · solutions %s\n%s": "Поле %d · стрелок %d · средняя %.1f · макс %d\nВходы %d · цепочка %d · решения %s\n%s",
	"Silhouette %s fell apart": "Силуэт %s распался на части",
	"Could not place arrows for %s": "Не удалось собрать стрелки для %s",
	"An arrow did not fit on %s": "Стрелка не легла на поле %s",
	"Independent solver rejected %s": "Независимый решатель отклонил %s",
	"Recorded solution does not clear %s": "Записанное решение не очищает %s",
	"Too many short arrows in %s (%s)": "Слишком много коротких стрелок в %s (%s)",
	"Missing file %s": "Нет файла %s",
	"Level %d, %s. Removed %d of %d. Silhouette on the left, board on the right.": "Уровень %d, %s. Снято %d из %d. Слева силуэт, справа поле и зависимости.",
}


static var _registered: bool = false


func _init() -> void:
	register()
	TranslationServer.set_locale(stored_language())


static func register() -> void:
	if _registered:
		return
	_registered = true
	var catalog := new()
	var russian := Translation.new()
	russian.locale = "ru"
	for key in catalog._russian:
		russian.add_message(str(key), str(catalog._russian[key]))
	catalog.free()
	TranslationServer.add_translation(russian)


func language() -> String:
	if TranslationServer.get_locale().begins_with("ru"):
		return "ru"
	return "en"


func stored_language() -> String:
	var config := ConfigFile.new()
	if config.load(SaveManager.SAVE_PATH) != OK:
		return "en"
	var value := str(config.get_value("settings", "locale", "en"))
	if value.begins_with("ru"):
		return "ru"
	return "en"


func set_language(code: String) -> void:
	var locale := "ru" if code.begins_with("ru") else "en"
	TranslationServer.set_locale(locale)
	var config := ConfigFile.new()
	config.load(SaveManager.SAVE_PATH)
	config.set_value("settings", "locale", locale)
	config.save(SaveManager.SAVE_PATH)


func level_name(index: int) -> String:
	if index < 0 or index >= LEVEL_NAMES.size():
		return ""
	return tr(LEVEL_NAMES[index])
