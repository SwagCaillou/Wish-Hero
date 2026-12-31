class_name WishLight
extends Node2D
## The light around a wish: streaks that run into the staff, shafts that rise from the
## ground, and splashes when it bursts. It's drawn small, at the game's own pixel size,
## and added on top of the picture, so it glows but stays pixel art.

var tone := Color.WHITE
## How strongly light is being drawn in, from 0 to 1.
var pull := 0.0
var gather_at := Vector2.ZERO
var ground := Vector2.ZERO
## For legendary wishes: rays that turn slowly around a spot, and gold that rains all over.
var rays := 0.0
var rays_at := Vector2.ZERO
var rain := 0.0

var _paper := Node2D.new()
var _screen := SubViewport.new()
var _core := 0.0
var _time := 0.0
var _streaks: Array = []
var _shafts: Array = []
var _drops: Array = []
var _splashes: Array = []
var _owed := 0.0
var _gold: Array = []
var _gold_owed := 0.0
var _rng := RandomNumberGenerator.new()


func _init(color: Color) -> void:
	tone = _bold(color)
	z_index = 24
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_screen.disable_3d = true
	_screen.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(_screen)
	var night := ColorRect.new()
	night.color = Color.BLACK
	night.size = Vector2(1200, 700)
	_screen.add_child(night)
	_screen.add_child(_paper)
	_paper.draw.connect(_paint)
	var seen := Sprite2D.new()
	seen.centered = false
	seen.texture = _screen.get_texture()
	seen.material = CanvasItemMaterial.new()
	seen.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_child(seen)


## Light needs a stronger color than paint, or it turns muddy as it dims.
func _bold(color: Color) -> Color:
	if color.s < 0.2:
		return Color.from_hsv(0.0, 0.0, 0.86)  # Gray stays gray.
	return Color.from_hsv(color.h, minf(1.0, color.s * 1.45 + 0.04), 1.0)


func _ready() -> void:
	_screen.size = Vector2i(get_viewport_rect().size) + Vector2i(2, 2)


## A burst of light. `spikes` reach out this far; `drops` fly off and fall.
func splash(at: Vector2, reach: float, drops: int, aim := Vector2.ZERO, color := Color.TRANSPARENT) -> void:
	var shade := tone if color == Color.TRANSPARENT else _bold(color)
	var spikes := []
	var count := 22
	for i in count:
		var way := (i + _rng.randf_range(-0.3, 0.3)) * TAU / count
		var length := reach * (_rng.randf_range(0.85, 1.25) if i % 2 == 0 else _rng.randf_range(0.4, 0.65))
		if aim != Vector2.ZERO:
			length *= 0.35 + 0.95 * pow(maxf(Vector2.from_angle(way).dot(aim), 0.0), 2.0)
		spikes.append([way, length, _rng.randf_range(0.07, 0.13)])
	_splashes.append({"at": at, "age": 0.0, "spikes": spikes, "reach": reach, "tone": shade})
	for i in drops:
		var way := Vector2.from_angle(_rng.randf() * TAU) if aim == Vector2.ZERO else aim.rotated(_rng.randf_range(-0.7, 0.7))
		_drops.append({"tone": shade, "at": at + way * reach * 0.25, "going": way * _rng.randf_range(50, 210) * (reach / 70.0) + Vector2(0, -36), "size": _rng.randf_range(1.0, 5.6), "age": 0.0, "life": _rng.randf_range(0.45, 1.0)})


func _process(delta: float) -> void:
	_time += delta
	_core = move_toward(_core, pull, delta * (3.0 if pull > _core else 9.0))
	_owed += delta * pull * 250.0
	while _owed >= 1.0:
		_owed -= 1.0
		var way := _rng.randf() * TAU
		_streaks.append({"way": way, "far": _rng.randf_range(60, 150), "speed": _rng.randf_range(90, 190), "long": _rng.randf_range(6, 20)})
		if _rng.randf() < 0.3:
			_shafts.append({"x": ground.x + _rng.randf_range(-34, 34), "wide": _rng.randi_range(1, 4), "tall": _rng.randf_range(26, 128) * (0.4 + pull * 0.6), "age": 0.0, "life": _rng.randf_range(0.3, 0.55)})
	for streak: Dictionary in _streaks:
		streak["speed"] += delta * 420.0
		streak["far"] -= streak["speed"] * delta
		streak["way"] += delta * 0.8
	_streaks = _streaks.filter(func(streak: Dictionary) -> bool: return streak["far"] > 5.0)
	for drop: Dictionary in _drops:
		drop["age"] += delta
		drop["going"] += Vector2(0, 260) * delta
		drop["going"] *= 1.0 - delta * 1.6
		drop["at"] += drop["going"] * delta
	_drops = _drops.filter(func(drop: Dictionary) -> bool: return drop["age"] < drop["life"])
	_gold_owed += delta * rain * 95.0
	while _gold_owed >= 1.0:
		_gold_owed -= 1.0
		_gold.append({"at": Vector2(_rng.randf() * _screen.size.x, _rng.randf_range(-20, _screen.size.y * 0.7)), "fall": _rng.randf_range(16, 52), "turn": _rng.randf() * TAU, "big": _rng.randf() < 0.22, "age": 0.0, "life": _rng.randf_range(0.7, 1.7)})
	for lit: Dictionary in _shafts + _splashes + _gold:
		lit["age"] += delta
	_gold = _gold.filter(func(flake: Dictionary) -> bool: return flake["age"] < flake["life"])
	_shafts = _shafts.filter(func(shaft: Dictionary) -> bool: return shaft["age"] < shaft["life"])
	_splashes = _splashes.filter(func(burst: Dictionary) -> bool: return burst["age"] < 0.6)
	_paper.queue_redraw()


func _paint() -> void:
	if rays > 0.02:
		_paint_rays()
	for flake: Dictionary in _gold:
		var part: float = flake["age"] / flake["life"]
		var spot: Vector2 = (flake["at"] + Vector2(sin(flake["turn"] + _time * 2.0) * 5.0, flake["fall"] * flake["age"])).round()
		# It catches the light as it turns.
		var shine := sin(part * PI) * (0.35 + 0.65 * absf(sin(flake["turn"] + _time * 6.0)))
		_paper.draw_rect(Rect2(spot, Vector2.ONE), _dim(Color.WHITE, shine))
		if flake["big"]:
			for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_paper.draw_rect(Rect2(spot + way, Vector2.ONE), _dim(tone.lerp(Color("ffd860"), 0.7), shine * 0.85))
				_paper.draw_rect(Rect2(spot + way * 2, Vector2.ONE), _dim(tone.lerp(Color("ffc030"), 0.7), shine * 0.4))
	if _core > 0.02:
		# The ground glows where the shafts rise, and the staff fills up with light.
		for i in 6:
			_paper.draw_set_transform(ground, 0.0, Vector2(1.0, 0.24))
			_paper.draw_circle(Vector2.ZERO, (46.0 - i * 7.0) * (0.7 + _core * 0.4), _dim(tone, _core * (0.10 + i * 0.07)))
		_paper.draw_set_transform(Vector2.ZERO)
		_glow(gather_at, 9.0 + 17.0 * _core + sin(_time * 34.0) * 1.6 * _core, _core, tone)
	for shaft: Dictionary in _shafts:
		var part: float = shaft["age"] / shaft["life"]
		var tall: float = shaft["tall"] * (1.0 - pow(1.0 - part, 3.0))
		var glow := sin(part * PI)
		for i in 5:
			_paper.draw_rect(Rect2(roundf(shaft["x"]), roundf(ground.y - tall * (1.0 - i * 0.2)), shaft["wide"], ceilf(tall * 0.2) + 1), _dim(tone, glow * (0.10 + i * 0.17)))
	for streak: Dictionary in _streaks:
		var way := Vector2.from_angle(streak["way"])
		var near: float = clampf(1.0 - streak["far"] / 110.0, 0.0, 1.0)
		var from: Vector2 = gather_at + way * streak["far"]
		_paper.draw_line(from.round(), (from + way * streak["long"] * (0.5 + near)).round(), _dim(tone.lerp(Color.WHITE, near * 0.75), 0.3 + near * 0.7), 2.0 if near > 0.45 else 1.0)
	for burst: Dictionary in _splashes:
		_paint_splash(burst)
	for drop: Dictionary in _drops:
		var shade: Color = drop["tone"]
		var left: float = 1.0 - drop["age"] / drop["life"]
		var size: float = drop["size"] * (0.35 + left * 0.65)
		_paper.draw_circle(drop["at"].round(), size + 1.0, _dim(shade, 0.55 * left))
		_paper.draw_circle(drop["at"].round(), size * 0.6, _dim(shade.lerp(Color.WHITE, 0.75), minf(1.0, left * 1.6)))


## Long and short rays that turn around the word, brighter near the middle and fine at the tips.
func _paint_rays() -> void:
	var gold := Color("ffc23a")
	for i in 18:
		var way := i * TAU / 18 + _time * 0.32 * (1 if i % 2 == 0 else -1)
		var far := (176.0 if i % 2 == 0 else 104.0) * (0.55 + 0.45 * rays) * (0.86 + 0.14 * sin(_time * 5.0 + i * 1.9))
		var half := 0.13 if i % 2 == 0 else 0.09
		for layer in 7:
			var reach := far * (1.0 - layer * 0.12)
			var wide := half * (1.0 - layer * 0.09)
			var bend := reach * 0.36
			_paper.draw_colored_polygon(PackedVector2Array([rays_at, rays_at + Vector2.from_angle(way - wide) * bend, rays_at + Vector2.from_angle(way) * reach, rays_at + Vector2.from_angle(way + wide) * bend]), _dim(gold.lerp(Color.WHITE, layer * 0.05), rays * (0.07 + layer * 0.075)))


## Spikes of light shoot out, then let go of the middle and thin away.
func _paint_splash(burst: Dictionary) -> void:
	var age: float = burst["age"] / 0.6
	var out := 1.0 - pow(1.0 - minf(age * 2.4, 1.0), 3.0)
	var hollow := pow(clampf((age - 0.16) / 0.84, 0.0, 1.0), 0.6)
	var left := minf(1.0, (1.0 - age) * 1.5)
	var at: Vector2 = burst["at"]
	var shade: Color = burst["tone"]
	for layer: Array in [[1.0, 1.0, _dim(shade, 0.5 * left)], [0.86, 0.62, _dim(shade.lerp(Color.WHITE, 0.35), 0.7 * left)], [0.66, 0.34, _dim(Color.WHITE, left)]]:
		for spike: Array in burst["spikes"]:
			var tip: float = spike[1] * out * layer[0]
			var root: float = tip * hollow
			if tip - root < 1.5:
				continue
			var half: float = spike[2] * layer[1] * (1.0 - hollow * 0.6)
			var base := root + (tip - root) * 0.3
			_paper.draw_colored_polygon(PackedVector2Array([at + Vector2.from_angle(spike[0]) * root, at + Vector2.from_angle(spike[0] - half) * base, at + Vector2.from_angle(spike[0]) * tip, at + Vector2.from_angle(spike[0] + half) * base]), layer[2])
	if age < 0.55:
		_glow(at, burst["reach"] * 0.62 * (1.0 - age / 0.55), 1.0 - age / 0.55, shade)
	if age < 0.5:
		# A soft wave of light, faint at its outer edge so it never looks like a bubble.
		var part := age / 0.5
		for i in 7:
			_paper.draw_arc(at, burst["reach"] * (0.35 + out * 0.8) - i * 3.0, 0, TAU, 72, _dim(shade, (1.0 - part) * (1.0 - part) * [0.07, 0.15, 0.26, 0.34, 0.26, 0.15, 0.07][i]), 3.0)


## Light that's white in the middle and thins out in fine steps.
func _glow(at: Vector2, reach: float, strength: float, shade: Color) -> void:
	for i in 9:
		var part := i / 9.0
		_paper.draw_circle(at, reach * (1.0 - part), _dim(shade.lerp(Color.WHITE, clampf(part * 1.7 - 0.5, 0.0, 1.0)), strength * (0.08 + pow(part, 1.6) * 0.92)))


## On a black ground, dimmer means darker. The weaker parts of a color fade first, so
## orange light sinks to a deep red instead of brown.
func _dim(color: Color, amount: float) -> Color:
	amount = clampf(amount, 0.0, 1.0)
	return Color(color.r * pow(amount, 1.9 - color.r * 0.9), color.g * pow(amount, 1.9 - color.g * 0.9), color.b * pow(amount, 1.9 - color.b * 0.9))
