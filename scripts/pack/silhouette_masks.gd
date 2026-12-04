class_name SilhouetteMasks
extends RefCounted


static func all() -> Array:
	return [
		_level(1, "Star", 7, "very_easy", "01_star.svg", [
			"..#.#..",
			".#####.",
			"###.###",
			"#######",
			"###.###",
			".#####.",
			"..#.#..",
		]),
		_level(2, "Favorite", 7, "very_easy", "02_favorite.svg", [
			".......",
			".##.##.",
			"#######",
			"#######",
			".#####.",
			"..###..",
			"...#...",
		]),
		_level(3, "Home", 7, "easy", "03_home.svg", [
			"...#...",
			"..###..",
			".#####.",
			"#######",
			"###.###",
			"###.###",
			"#######",
		]),
		_level(4, "Bolt", 8, "easy", "04_bolt.svg", [
			"....##..",
			"...##...",
			"..##....",
			".######.",
			"...##...",
			"..##....",
			".##.....",
			"##......",
		]),
		_level(5, "Pets", 8, "easy", "05_pets.svg", [
			"##.##.##",
			"##.##.##",
			".######.",
			".######.",
			"..####..",
			"..####..",
			"...##...",
			"........",
		]),
		_level(6, "Lightbulb", 8, "easy", "06_lightbulb.svg", [
			"..####..",
			".######.",
			".######.",
			"..####..",
			"...##...",
			"..####..",
			"...##...",
			"..####..",
		]),
		_level(7, "Rocket", 9, "medium", "07_rocket.svg", [
			"....#....",
			"...###...",
			"..#####..",
			"..#####..",
			"..##.##..",
			"..#####..",
			".#######.",
			".##...##.",
			"##.....##",
		]),
		_level(8, "Coffee", 9, "medium", "08_coffee.svg", [
			".........",
			".########",
			".######.#",
			".######.#",
			".########",
			".#######.",
			".######..",
			"..####...",
			".........",
		]),
		_level(9, "Music Note", 9, "medium", "09_music_note.svg", [
			"...######",
			"....##...",
			"....##...",
			"....##...",
			".#####...",
			".######..",
			".######..",
			"..####...",
			".........",
		]),
		_level(10, "Diamond", 9, "medium", "10_diamond.svg", [
			"....#....",
			"...###...",
			"..#####..",
			".#######.",
			"#########",
			".#######.",
			"..#####..",
			"...###...",
			"....#....",
		]),
		_level(11, "Shopping Cart", 10, "medium", "11_shopping_cart.svg", [
			".####.....",
			"..##......",
			"..#######.",
			"..#######.",
			"..#######.",
			"..##..##..",
			"..##..##..",
			"..........",
			"..........",
			"..........",
		]),
		_level(12, "Umbrella", 10, "medium", "12_umbrella.svg", [
			"....##....",
			"..######..",
			"##########",
			"##########",
			"....##....",
			"....##....",
			"....##....",
			"....##....",
			"...##.....",
			"..###.....",
		]),
		_level(13, "Basketball", 10, "medium", "13_basketball.svg", [
			"..........",
			"...####...",
			"..######..",
			".########.",
			".########.",
			".########.",
			".########.",
			"..######..",
			"...####...",
			"..........",
		]),
		_level(14, "Pizza", 10, "medium", "14_pizza.svg", [
			"#.........",
			"##........",
			"###.......",
			"####......",
			"#####.....",
			"######....",
			"#######...",
			"########..",
			"#########.",
			"##########",
		]),
		_level(15, "Android", 10, "medium", "15_android.svg", [
			"....#.#...",
			"...#####..",
			"..#######.",
			".#########",
			".##.##.##.",
			".#########",
			"..#######.",
			"..##...##.",
			"..##...##.",
			"..........",
		]),
		_level(16, "Flight", 11, "hard", "16_flight.svg", [
			".....##....",
			".....##....",
			"....###....",
			"###########",
			"###########",
			"....###....",
			"....###....",
			"...#####...",
			"....###....",
			".....##....",
			".....##....",
		]),
		_level(17, "Gift", 11, "hard", "17_gift.svg", [
			"....#.#....",
			"...##.##...",
			"....###....",
			"..#######..",
			".#########.",
			".#########.",
			".#########.",
			".#########.",
			"..#######..",
			"...........",
			"...........",
		]),
		_level(18, "Car", 11, "hard", "18_car.svg", [
			"...........",
			"...........",
			"...#####...",
			".##########",
			"###########",
			"###########",
			"..##...##..",
			"..##...##..",
			"...........",
			"...........",
			"...........",
		]),
		_level(19, "Puzzle", 11, "hard", "19_puzzle.svg", [
			"....###....",
			".#########.",
			".#########.",
			"....######.",
			"....######.",
			".#########.",
			".#########.",
			"....###....",
			"...........",
			"...........",
			"...........",
		]),
		_level(20, "Castle", 11, "very_hard", "20_castle.svg", [
			".#.#.#.#.#.",
			"###########",
			".#.#.#.#.#.",
			".#########.",
			".####.####.",
			".#########.",
			".#########.",
			"...........",
			"...........",
			"...........",
			"...........",
		]),
	]


static func mask_of(entry: Dictionary) -> PackedByteArray:
	var grid_size: int = int(entry["size"])
	var rows: Array = entry["rows"]
	var mask := PackedByteArray()
	mask.resize(grid_size * grid_size)
	mask.fill(0)
	for y in grid_size:
		var row := str(rows[y])
		for x in grid_size:
			if row[x] == "#":
				mask[y * grid_size + x] = 1
	return mask


static func shape_error() -> String:
	for entry in all():
		var grid_size: int = int(entry["size"])
		var rows: Array = entry["rows"]
		if rows.size() != grid_size:
			return "%s has %d rows" % [str(entry["name"]), rows.size()]
		for row in rows:
			if str(row).length() != grid_size:
				return "%s has a row of length %d" % [str(entry["name"]), str(row).length()]
		var mask := mask_of(entry)
		if not SvgMask.cells_connected(mask, grid_size):
			return "%s is disconnected" % str(entry["name"])
	return ""


static func _level(
	level_id: int,
	level_name: String,
	grid_size: int,
	difficulty: String,
	file_name: String,
	rows: Array
) -> Dictionary:
	return {
		"level_id": level_id,
		"name": level_name,
		"size": grid_size,
		"difficulty": difficulty,
		"file": file_name,
		"rows": rows,
	}
