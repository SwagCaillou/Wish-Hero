class_name MapGround
extends Node2D
## Paints the forest around the paths. It's drawn once, whenever the map changes.

const TREES := 11
const CELL := 4

static var _kept := {}

var _size := Vector2.ZERO
var _floor := 0.0
var _trails: Array = []
var _spots: Array = []
var _boss := Vector2.ZERO
var _river := 0.0
var _keep_clear: Array = []
var _trees: Array = []
var _flora: Array = []
var _blocked := PackedInt32Array()
var _cols := 0
var _rows := 0
var _time := 0.0
var _flies: Array = []


## board: how big the map is. trails: [points, walked]. spots: where the stops are.
## river_x: where the river runs. keep_clear: rectangles the forest must not cover.
func paint(board: Vector2, floor_y: float, trails: Array, spots: Array, boss: Vector2, river_x: float, keep_clear: Array, map_seed: int) -> void:
	_size = board
	_river = river_x
	_floor = floor_y
	_trails = trails
	_spots = spots
	_boss = boss
	_keep_clear = keep_clear
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	_plan_space()
	_plant(rng)
	queue_redraw()


## Pictures for the map. They're kept, because a picture that's only drawn, not
## stored anywhere, turns white once it's let go.
static func texture(picture: String) -> Texture2D:
	if not _kept.has(picture):
		var path := "res://assets/private/map/%s.png" % picture
		_kept[picture] = load(path if ResourceLoader.exists(path) else "res://assets/map/%s.png" % picture)
	return _kept[picture]


func river(y: float) -> float:
	return _river + sin(y * 0.045 + 0.6) * 9 + sin(y * 0.11) * 3


## Marks the ground that has to stay open, then sums it so any rectangle can be
## checked in one step.
func _plan_space() -> void:
	_cols = ceili(_size.x / CELL) + 24
	_rows = ceili(_floor / CELL) + 24
	var open := PackedByteArray()
	open.resize(_cols * _rows)
	var mark := func(area: Rect2) -> void:
		for y in range(maxi(int(area.position.y / CELL) + 12, 0), mini(int(area.end.y / CELL) + 13, _rows)):
			for x in range(maxi(int(area.position.x / CELL) + 12, 0), mini(int(area.end.x / CELL) + 13, _cols)):
				open[y * _cols + x] = 1
	for trail: Array in _trails:
		for i in range(0, trail[0].size(), 4):
			mark.call(Rect2(trail[0][i] - Vector2(5, 5), Vector2(10, 10)))
	for spot: Vector2 in _spots:
		mark.call(Rect2(spot - Vector2(16, 17), Vector2(32, 34)))
	for area: Rect2 in _keep_clear:
		mark.call(area)
	_blocked = PackedInt32Array()
	_blocked.resize((_cols + 1) * (_rows + 1))
	for y in _rows:
		var row := 0
		for x in _cols:
			row += open[y * _cols + x]
			_blocked[(y + 1) * (_cols + 1) + x + 1] = _blocked[y * (_cols + 1) + x + 1] + row


func _is_free(area: Rect2) -> bool:
	var x0 := clampi(int(area.position.x / CELL) + 12, 0, _cols)
	var y0 := clampi(int(area.position.y / CELL) + 12, 0, _rows)
	var x1 := clampi(int(area.end.x / CELL) + 13, 0, _cols)
	var y1 := clampi(int(area.end.y / CELL) + 13, 0, _rows)
	var w := _cols + 1
	return _blocked[y1 * w + x1] - _blocked[y0 * w + x1] - _blocked[y1 * w + x0] + _blocked[y0 * w + x0] == 0


func _plant(rng: RandomNumberGenerator) -> void:
	_trees.clear()
	_flora.clear()
	var living: Array[Texture2D] = []
	for i in TREES:
		living.append(texture("tree_%d" % (i + 1)))
	living.append(texture("bush_1"))
	living.append(texture("bush_2"))
	var dead: Array[Texture2D] = []
	for i in 4:
		dead.append(texture("dead_%d" % (i + 1)))
	var taken := {}
	for row in range(2, int(_floor / 4) + 5):
		for column in range(-1, int(_size.x / 6) + 2):
			var foot := Vector2(column * 6 + rng.randi_range(-3, 3), row * 4 + rng.randi_range(0, 3))
			if taken.has(Vector2i(foot / 7)):
				continue
			var gloomy := ((foot - _boss - Vector2(4, -6)) / Vector2(74, 92)).length() < 1.0
			if gloomy and rng.randf() > 0.5:
				continue
			var kinds := dead if gloomy else living
			var pick := rng.randi_range(0, 3)
			while pick < kinds.size():
				var tree := kinds[pick]
				var area := Rect2(foot - Vector2(tree.get_width() / 2.0, tree.get_height()), tree.get_size())
				if absf(foot.x - river(foot.y)) > tree.get_width() / 2.0 + 5 and _is_free(area.grow(1)):
					_trees.append([tree, area.position.round()])
					taken[Vector2i(foot / 7)] = true
					break
				pick += 1 if pick >= 6 else 2
	for i in int(_size.x / 3.0):
		var at := Vector2(rng.randf() * _size.x, 26 + rng.randf() * (_floor - 34))
		if absf(at.x - river(at.y)) > 13 and _is_free(Rect2(at - Vector2(2, 2), Vector2(4, 4))):
			_flora.append([texture("flora_%d" % [1, 1, 1, 5, 5, 2, 3, 4][rng.randi() % 8]), at.round()])
	_flies.clear()
	for i in int(_size.x / 20.0):
		_flies.append([Vector2(rng.randf() * _size.x, 20 + rng.randf() * (_floor - 30)), rng.randf() * TAU])


func _draw() -> void:
	var ground := texture("ground")
	draw_texture(ground, Vector2(roundf(_river - ground.get_width() / 2.0), 0))
	var light := texture("light")
	for trail: Array in _trails:
		for i in range(0, trail[0].size(), 22):
			draw_texture(light, (trail[0][i] - light.get_size() / 2).round())
	for spot: Vector2 in _spots:
		draw_texture(light, (spot - light.get_size() / 2).round())
	var gloom := texture("gloom")
	draw_texture(gloom, (_boss + Vector2(4, 0) - gloom.get_size() / 2).round())
	var plank := texture("plank")
	for walked: bool in [false, true]:
		var dirt := texture("dirt_walked" if walked else "dirt")
		for trail: Array in _trails:
			if trail[1] != walked:
				continue
			for point: Vector2 in trail[0]:
				if absf(point.x - river(point.y)) < 9:
					draw_texture(plank, (point - Vector2(1, 4)).round())
				else:
					draw_texture(dirt, (point - Vector2(3, 3)).round())
	for trail: Array in _trails:
		var ink := Color("ffd860") if trail[1] else Color("c8be90")
		for i in range(2, trail[0].size(), 7):
			for step in 3:
				if i + step < trail[0].size():
					draw_rect(Rect2(trail[0][i + step].round(), Vector2(2, 2)), ink)
	for plant: Array in _flora:
		draw_texture(plant[0], plant[1])
	for tree: Array in _trees:
		var size_: Vector2 = tree[0].get_size()
		draw_rect(Rect2(tree[1] + Vector2(size_.x * 0.12, size_.y - 2), Vector2(size_.x * 0.8, 3)), Color(0.03, 0.08, 0.1, 0.5))
		draw_texture(tree[0], tree[1])


func fireflies(on: CanvasItem) -> void:
	for fly: Array in _flies:
		var glow := sin(_time * 1.7 + fly[1])
		if glow > 0.0:
			var at: Vector2 = (fly[0] + Vector2(sin(_time * 0.5 + fly[1]) * 5, cos(_time * 0.7 + fly[1] * 2) * 4)).round()
			on.draw_rect(Rect2(at - Vector2.ONE, Vector2(3, 3)), Color(0.91, 0.85, 0.38, glow * 0.35))
			on.draw_rect(Rect2(at, Vector2.ONE), Color(1, 0.98, 0.75, glow))


func _process(delta: float) -> void:
	_time += delta
