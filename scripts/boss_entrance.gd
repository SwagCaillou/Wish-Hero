class_name BossEntrance
extends Node
## How a boss arrives. The map's music stops and night falls over the forest. A black shape
## comes, its eyes light up, and nothing happens for a moment. Then it roars, the light shows
## what it is, its name slams down and its music starts. A tap skips ahead.
##
## Roster.ENEMIES says how each boss does it. entrance: "wake" (it was part of the forest all
## along), "drop" (from the trees above) or "walk" (heavy steps). eyes: where its eyes can be in
## its pictures. eye_spot: their middle while it stands still. eye_light: their color. roar_frame: the picture of its attack it holds while
## it roars. name_colors: from dark to light.

const SHAPE := preload("res://assets/shaders/boss_entrance.gdshader")
const NIGHT := 0.8
const MOONLIGHT := Color("6f86dc")

var _stage: Node2D
var _show: WishShow
var _hero: Fighter
var _boss: Fighter
var _look := ShaderMaterial.new()
var _fog: Array[Node2D] = []
var _moon: Sprite2D
var _eyes: Sprite2D
var _moves: Array[Tween] = []
var _hurried := false


func _init(stage: Node2D, show: WishShow) -> void:
	_stage = stage
	_show = show


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not _hurried:
		_hurried = true
		for move in _moves:
			if move.is_valid():
				move.custom_step(20.0)


## foes: the boss, then whoever came along.
func play(hero: Fighter, foes: Array[Fighter]) -> void:
	_hero = hero
	_boss = foes[0]
	var helpers := foes.slice(1)
	var real := _boss.sprite.material
	for foe in foes:
		foe.bare = true
	for helper: Fighter in helpers:
		helper.hide()
	_turn_dark()

	_show.darken(NIGHT, 0.7)
	_move(_hero, "modulate", Color(0.66, 0.7, 0.9), 0.7)
	_roll_in_fog()
	if _boss.data.get("entrance", "walk") == "wake":
		# One of the trees, it seems, once it's dark enough.
		_boss.modulate.a = 0.0
		_move(_boss, "modulate:a", 1.0, 0.8).set_delay(0.5)
	await _wait(1.15)
	match _boss.data.get("entrance", "walk"):
		"wake":
			await _wake()
		"drop":
			await _drop()
		_:
			await _walk()
	await _roar()

	var words := BigWords.new(_boss.title, _boss.data["name_colors"].map(func(color: String) -> Color: return Color(color)))
	var view := _stage.get_viewport_rect().size
	words.position = Vector2(maxf(view.x * 0.37, words.wide / 2.0 + 12 + ScreenScale.safe_margin().x), 60).round()
	_stage.add_child(words)
	words.slam()
	_sound("boom", -7.0, 0.8)
	_sound("heavy", -7.0)
	_show.blink(0.16, Color(_boss.data["eye_light"]))
	_show.shake(5.0)
	await _wait(0.35)
	if _boss.sprite.animation == "attack":
		_boss.sprite.play()
	await _wait(0.75)
	for helper: Fighter in helpers:
		helper.position.x = helper.home.x + 200
		helper.show()
		_sound(helper.data["sound"], -4.0)
		_move(helper, "position", helper.home, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _wait(0.85)

	words.leave()
	_show.calm()
	_move(_hero, "modulate", Color.WHITE, 0.3)
	_move(_hero, "position", _hero.home, 0.3)
	for light: Sprite2D in [_moon, _eyes]:
		_move(light, "modulate:a", 0.0, 0.3)
	await _wait(0.35)
	# Everyone exactly where the battle needs them, however it went.
	for move in _moves:
		move.kill()
	_boss.sprite.material = real
	_boss.sprite.position = Vector2.ZERO
	_boss.modulate = Color.WHITE
	_hero.modulate = Color.WHITE
	_hero.position = _hero.home
	for foe in foes:
		foe.bare = false
		foe.position = foe.home
		foe.show()
	for extra: Node2D in _fog + [_moon, _eyes]:
		if is_instance_valid(extra):
			extra.queue_free()


## Makes the boss a black shape, with cold light behind it so it stands out from the trees.
func _turn_dark() -> void:
	var eyes: Rect2 = _boss.data["eyes"]
	var feet: Vector2 = _boss.data["feet"]
	_look.shader = SHAPE
	_look.set_shader_parameter("dark", 1.0)
	_look.set_shader_parameter("glow", 0.0)
	_look.set_shader_parameter("eyes", Vector4(eyes.position.x, eyes.position.y, eyes.size.x, eyes.size.y))
	_look.set_shader_parameter("feet", feet)
	_boss.sprite.material = _look
	if _boss.data.get("entrance", "walk") != "wake":
		_boss.hide()
	_moon = WishArt.soft_light(MOONLIGHT, 150)
	_moon.position = _boss.home + Vector2(-6, -_boss.body_height)
	_stage.add_child(_moon)
	_show.behind(_moon)
	_eyes = WishArt.soft_light(Color(_boss.data["eye_light"]), 28)
	_eyes.position = _boss.home + _boss.data["eye_spot"] - feet
	_eyes.z_index = 26
	_stage.add_child(_eyes)


## Banks of fog along the ground. Each is doubled upside down, so neither edge is hard.
func _roll_in_fog() -> void:
	var view := _stage.get_viewport_rect().size
	for i in ceili(view.x / 160.0) + 2:
		for side: int in [1, -1]:
			var bank := Effects.play(_stage, "fog-bank", Vector2(i * 160.0, _boss.home.y - 6 + (-26 if side == 1 else 26)), 1.0, 20.0)
			bank.scale.y = side
			bank.modulate = Color(0.55, 0.62, 0.95, 0.0)
			_show.behind(bank)
			_fog.append(bank)
			_move(bank, "modulate:a", 0.75, 1.2)
			_move(bank, "position:x", bank.position.x - 26, 9.0)


## It stood there all along. Its eyes open, and its roots tear the ground up.
func _wake() -> void:
	_move(_moon, "modulate:a", 0.8, 0.8)
	_sound("creak", -7.0, 0.7)
	_show.shake(1.2)
	await _wait(0.8)
	await _open_eyes()
	_sound("creak", -2.0, 0.85)
	_sound("earth", -4.0, 0.8)
	for side: int in [-1, 1]:
		Effects.play(_stage, "thorn-wall", _boss.home + Vector2(side * 66, 6))
	for beat in 3:
		_show.shake(2.0 + beat)
		await _wait(0.16)


## Something hisses above. Then it falls out of the trees.
func _drop() -> void:
	_sound(_boss.data["sound"], -5.0, 0.6)
	await _wait(0.75)
	_boss.sprite.position.y = -_boss.home.y - 60
	_boss.show()
	await _move(_boss.sprite, "position:y", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).finished
	_move(_moon, "modulate:a", 1.0, 0.25)
	# So light for her size: torn leaves, and eight legs finding the ground.
	_sound("landing", 0.0, 0.7)
	_sound("rustle", -3.0, 0.85)
	_sound("skitter", 1.0, 0.9)
	_break_ground(5.0, [-70, 0, 62])
	_push_hero(8)
	await _wait(0.6)
	await _open_eyes()


## Three heavy steps, each closer than the last.
func _walk() -> void:
	_boss.position.x = _boss.home.x + 186
	_boss.show()
	var ahead := _moon.position.x - _boss.home.x
	_moon.position.x = _boss.position.x + ahead
	for step in 3:
		var to := _boss.home.x + 124 - step * 62
		_move(_moon, "modulate:a", [0.4, 0.7, 1.0][step], 0.4)
		_move(_moon, "position:x", to + ahead, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await _move(_boss, "position:x", to, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).finished
		_thud(2.5 + step * 1.7, [0])
		await _wait(0.36)
	await _open_eyes()


## Two eyes in the dark. One long look.
func _open_eyes() -> void:
	_sound("shadow", -8.0, 0.6)
	_move(_look, "shader_parameter/glow", 1.0, 0.1)
	_move(_eyes, "modulate:a", 0.6, 0.1)
	await _wait(0.75)


func _roar() -> void:
	_boss.act("attack")
	var pose: int = _boss.data.get("roar_frame", 2)
	while _boss.sprite.animation == "attack" and _boss.sprite.frame < pose and not _hurried:
		await get_tree().process_frame
	_boss.sprite.pause()
	Sounds.play("roar", -2.0, 0.72)
	Sounds.play(_boss.data["sound"], -5.0, 0.75)
	Sounds.music("boss")
	_sound("boom", -8.0, 0.7)
	_move(_look, "shader_parameter/dark", 0.0, 0.14)
	_move(_moon, "modulate:a", 0.0, 0.5)
	_move(_eyes, "modulate:a", 0.0, 0.9)
	_show.darken(0.5, 0.3)
	var tone := Color(_boss.data["eye_light"])
	_look.set_shader_parameter("flash", 0.85)
	_move(_look, "shader_parameter/flash", 0.0, 0.22)
	_show.blink(0.3, tone)
	_stage.add_child(Gust.new(_eyes.position + Vector2(-4, 10), tone, _stage.get_viewport_rect().size))
	for bank in _fog:
		_move(bank, "position:x", bank.position.x - 170, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_move(bank, "modulate:a", 0.0, 0.6)
	_push_hero(16)
	_show.shake(10.0)
	await _wait(0.24)
	_show.shake(7.0)
	await _wait(0.24)


## A heavy landing or step. spots: where the ground breaks, left and right of the boss.
func _thud(strength: float, spots: Array) -> void:
	var volume := linear_to_db(minf(strength / 9.0, 1.0)) - 4.0
	_sound("heavy", volume, 0.75)
	_sound("boom", volume - 3.0, 0.65)
	_break_ground(strength, spots)


func _break_ground(strength: float, spots: Array) -> void:
	for spot: int in spots:
		if not _hurried:
			Effects.play(_stage, "ground-slam", Vector2(_boss.position.x + spot, _boss.home.y + 2)).modulate = Color(0.62, 0.66, 0.92)
	_show.shake(strength)


func _push_hero(far: float) -> void:
	_move(_hero, "position:x", _hero.home.x - far, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _sound(sound: String, volume_db := 0.0, pitch := 0.0) -> void:
	if not _hurried:
		Sounds.play(sound, volume_db, pitch)


## Changes something over time. Once the player has tapped, it's done at once.
func _move(thing: Object, what: NodePath, to: Variant, seconds: float) -> PropertyTweener:
	var tween := create_tween()
	_moves.append(tween)
	return tween.tween_property(thing, what, to, 0.01 if _hurried else seconds)


func _wait(seconds: float) -> void:
	while seconds > 0.0 and not _hurried and is_inside_tree():
		await get_tree().process_frame
		seconds -= get_process_delta_time()


## What a roar does to the forest: thin rings of sound, wind, and leaves torn loose. All of it
## is drawn in the game's own pixels.
class Gust extends Node2D:
	const LEAVES := [Color("7fa04a"), Color("a3b85c"), Color("c09a54"), Color("8f6a3c"), Color("5f7f3c")]
	const LASTS := 1.7
	var _from: Vector2
	var _tone: Color
	var _leaves: Array = []
	var _winds: Array = []
	var _age := 0.0

	func _init(from: Vector2, tone: Color, view: Vector2) -> void:
		z_index = 22
		_from = from
		_tone = tone.lerp(Color.WHITE, 0.72)
		for i in 90:
			var start := Vector2(randf_range(from.x - 90, view.x + 50), randf_range(-10, view.y - 60))
			_leaves.append({"at": start, "going": Vector2(randf_range(-520, -230), randf_range(-70, 70)), "tone": LEAVES.pick_random(), "size": Vector2([2, 2, 3][randi() % 3], [1, 2][randi() % 2]), "life": randf_range(0.7, LASTS), "sway": randf() * TAU})
		for i in 26:
			_winds.append({"at": Vector2(from.x + randf_range(-60, 160), randf_range(14, view.y - 62)), "speed": randf_range(700, 1150), "long": randf_range(16, 54), "wait": randf_range(0.0, 0.4)})

	func _process(delta: float) -> void:
		_age += delta
		for leaf: Dictionary in _leaves:
			leaf["going"] *= 1.0 - delta * 1.1
			leaf["going"].y += delta * 70.0
			leaf["at"] += leaf["going"] * delta + Vector2(0, sin(_age * 9.0 + leaf["sway"]) * 0.7)
		for wind: Dictionary in _winds:
			if _age > wind["wait"]:
				wind["at"].x -= wind["speed"] * delta
		if _age > LASTS:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		for i in 3:
			var part := (_age - i * 0.11) / 0.55
			if part > 0.0 and part < 1.0:
				_ring(14.0 + 210.0 * (1.0 - pow(1.0 - part, 2.0)), Color(_tone, 0.75 * pow(1.0 - part, 1.4)))
		for wind: Dictionary in _winds:
			if _age > wind["wait"] and _age < wind["wait"] + 0.6:
				draw_rect(Rect2(wind["at"].round(), Vector2(roundf(wind["long"]), 1)), Color(1, 1, 1, 0.34 * (1.0 - (_age - wind["wait"]) / 0.6)))
		for leaf: Dictionary in _leaves:
			if _age < leaf["life"]:
				draw_rect(Rect2(leaf["at"].round(), leaf["size"]), Color(leaf["tone"], minf(1.0, (leaf["life"] - _age) * 3.0)))

	## A circle one pixel thick, a little flat, as if it ran along the ground too.
	func _ring(reach: float, color: Color) -> void:
		var last := Vector2.INF
		for i in int(reach * 5.0):
			var way := i * TAU / int(reach * 5.0)
			var spot := (_from + Vector2(cos(way), sin(way) * 0.82) * reach).round()
			if spot != last:
				draw_rect(Rect2(spot, Vector2.ONE), color)
				last = spot
