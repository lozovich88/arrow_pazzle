extends Control

const COLORS: Array[Color] = [
	Color("49225B"),
	Color("6E3482"),
	Color("A56ABD"),
	Color("E7DBEF"),
	Color("F5EBFA"),
]

var _pieces: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func play() -> void:
	_pieces.clear()
	var bounds := size
	if bounds.x < 1.0 or bounds.y < 1.0:
		bounds = get_viewport_rect().size
	var origin := Vector2(bounds.x * 0.5, bounds.y * 0.46)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for _index in 40:
		_pieces.append({
			"position": origin,
			"velocity": Vector2(rng.randf_range(-680.0, 680.0), rng.randf_range(-760.0, 40.0)),
			"spin": rng.randf_range(-9.0, 9.0),
			"angle": rng.randf_range(0.0, TAU),
			"length": rng.randf_range(10.0, 18.0),
			"color": COLORS[rng.randi() % COLORS.size()],
			"life": rng.randf_range(0.95, 1.45),
			"age": 0.0,
		})
	set_process(true)
	queue_redraw()


func stop() -> void:
	_pieces.clear()
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	var alive := false
	for piece in _pieces:
		var age := float(piece["age"]) + delta
		piece["age"] = age
		if age < float(piece["life"]):
			alive = true
		var velocity: Vector2 = piece["velocity"]
		velocity += Vector2(0.0, 1100.0) * delta
		piece["velocity"] = velocity
		var position: Vector2 = piece["position"]
		position += velocity * delta
		piece["position"] = position
		piece["angle"] = float(piece["angle"]) + float(piece["spin"]) * delta
	if not alive:
		stop()
		return
	queue_redraw()


func _draw() -> void:
	for piece in _pieces:
		var life := float(piece["life"])
		var age := float(piece["age"])
		if age >= life:
			continue
		var color: Color = piece["color"]
		var fade := 1.0 - clampf(age / life, 0.0, 1.0)
		color.a = fade
		var length := float(piece["length"])
		draw_set_transform(piece["position"], piece["angle"])
		draw_rect(Rect2(-length * 0.5, -length * 0.16, length, length * 0.34), color)
	draw_set_transform(Vector2.ZERO, 0.0)
