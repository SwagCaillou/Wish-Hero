class_name EnemyShow
extends Node
## How enemies attack. Each has a way of its own (`way` in Roster.ENEMIES): slimes leap, wolves
## run and pounce, a tree sends its roots through the ground. Big blows take their time: it gets
## dark, the enemy gathers its strength, and then it comes down hard.
##
## It only shows things. battle.gd passes in `hit`, which this calls whenever a blow lands. It
## returns whether the wizard was there to be hit.

const RED := Color("ff6a4a")
const GREEN := Color("a8f050")

var _stage: Node2D
var _show: WishShow
var _foe: Fighter
var _hero: Fighter
var _move_id := ""
var _hit: Callable
## The wizard is out of reach, so every blow goes past.
var _misses := false
var _is_big := false
## How the enemy gets home: "walk", "scuttle", "leap", "smoke", or "" when it never left.
var _back := ""


func _init(stage: Node2D, show: WishShow) -> void:
	_stage = stage
	_show = show


## Plays a move that hurts, until its last blow has landed.
func blow(foe: Fighter, move: String, hero: Fighter, misses: bool, hit: Callable) -> void:
	_foe = foe
	_hero = hero
	_move_id = move
	_misses = misses
	_hit = hit
	_is_big = move == "slam"
	_back = ""
	foe.z_index = 4
	foe.targeted = false
	foe.is_away = true
	Sounds.play(foe.data["sound"])
	if _is_big:
		await _gather()
	match str(foe.data.get("way", "")):
		"leap":
			await _splat()
		"butt":
			await _mushroom()
		"spear":
			await _spear()
		"daggers":
			await _daggers()
		"vial":
			await _vial()
		"bow":
			await _bow()
		"staff":
			await _fire()
		"club":
			await _club()
		"pounce":
			await _pounce()
		"charge":
			await _charge()
		"spider":
			await _spider()
		"roots":
			await _roots()
		"blades":
			await _blades()
		_:
			await _plain()


## Takes the enemy home, if it can still walk, and lets the light back in.
func leave() -> void:
	if _is_big:
		_show.calm()
		_change(_hero, "modulate", Color.WHITE, 0.4)
	if _foe.alive():
		match _back:
			"walk":
				_foe.turn(true)
				await _go(_foe.home, 0.6)
			"scuttle":
				await _go(_foe.home, 0.55)
			"leap":
				await _shape(Vector2(1.12, 0.85), 0.1)
				_shape(Vector2.ONE, 0.1)
				await _arc(_foe.home, 34.0, 0.45)
				_dust(_foe.position)
			"smoke":
				await _vanish()
				_foe.position = _foe.home
				_foe.turn(false)
				_appear()
		_foe.position = _foe.home
		_foe.act("idle")
	_foe.turn(false)
	_foe.sprite.position = Vector2.ZERO
	_foe.sprite.rotation = 0.0
	_foe.sprite.scale = Vector2.ONE
	_foe.sprite.speed_scale = 1.0
	_foe.z_index = 0
	_foe.is_away = false


## Whether the last blow brought the enemy next to the wizard.
func came_close() -> bool:
	return _back != ""


# --- The ways ---

## Slimes: down, up, and onto the wizard with a splat.
func _splat() -> void:
	await _shape(Vector2(1.3, 0.66), 0.3)
	Sounds.play("slime", -2.0, 1.25)
	_foe.pose("attack", 2)
	_shape(Vector2(0.86, 1.18), 0.12)
	await _arc(_beside(20), 58.0, 0.55)
	_shape(Vector2(1.45, 0.52), 0.07)
	_strike("slime-splat", 4.5, 9.0)
	await _wait(0.2)
	await _shape(Vector2.ONE, 0.28)
	await _wait(0.2)
	_back = "leap"


## Mushrooms: two hops and a hard hat. From afar they puff poison, and an old one bursts.
func _mushroom() -> void:
	if _move_id == "venom":
		await _shape(Vector2(1.2, 1.16), 0.45)
		_foe.pose("attack", 2)
		_shape(Vector2(0.9, 0.86), 0.1)
		var mouth := _foe.middle() + Vector2(-16, -4)
		Effects.play(_stage, "spore-burst", mouth, 1.2)
		Sounds.play("wind", -8.0, 1.2)
		var cloud := Effects.play(_stage, "poison-cloud", mouth, 0.5, 4.0)
		var drift := create_tween().set_parallel()
		drift.tween_property(cloud, "position", _aim(), 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		drift.tween_property(cloud, "scale", Vector2.ONE * 1.2, 0.95)
		_shape(Vector2.ONE, 0.3)
		await drift.finished
		_show.fade_out(cloud, 0.7)
		_strike("spore-burst", 2.5, 4.0)
		await _wait(0.45)
		return
	for hop in 2:
		await _shape(Vector2(1.14, 0.84), 0.1)
		_shape(Vector2(0.95, 1.08), 0.1)
		await _arc(_foe.position.lerp(_beside(38), 0.55 if hop == 0 else 1.0), 18.0, 0.32)
		_dust(_foe.position)
		Sounds.play("hit", -14.0, 0.7)
	_back = "leap"
	if _is_big:
		# It swells and swells, and then it bursts.
		_foe.pose("attack", 2)
		Sounds.play("charge", 0.0, 0.8)
		for puff in 4:
			Effects.play(_stage, "spore-burst", _foe.middle() + Vector2(randf_range(-34, 34), randf_range(-26, 6)))
			_show.shake(1.0 + puff)
			await _shape(Vector2.ONE * (1.14 + puff * 0.13), 0.2)
		await _shape(Vector2(0.72, 0.8), 0.09)
		Sounds.play("explosion")
		Sounds.play("poison")
		Effects.play(_stage, "toxic-explosion", _foe.position, 1.7)
		for side: int in [-34, 30]:
			Effects.play(_stage, "spore-burst", _foe.position + Vector2(side, -26), 1.4)
		_strike("", 12.0, 20.0, 24.0)
		await _shape(Vector2.ONE, 0.4)
		await _wait(0.35)
		return
	_foe.pose("attack", 1)
	_tilt(0.24, 0.2)
	await _step(Vector2(9, 0), 0.22)
	_foe.pose("attack", 2)
	_tilt(-0.4, 0.08)
	await _step(Vector2(-24, 0), 0.1)
	_strike("heavy-punch-ring", 4.5, 10.0)
	await _wait(0.3)
	await _tilt(0.0, 0.15)


## A run, and a thrust with the whole body behind it.
func _spear() -> void:
	await _go(_beside(80), 0.6)
	_back = "walk"
	for thrust in _times():
		_foe.pose("attack", 0)
		await _step(Vector2(10, 0), 0.22)
		await _wait(0.1)
		_foe.act("attack")
		_foe.sprite.frame = 1
		Sounds.play("swing")
		await _step(Vector2(-24, 0), 0.09)
		if not _strike("hit-spark", 4.5, 10.0):
			break
		await _wait(0.3)
	await _wait(0.15)


## A spin with both daggers. When it wants to cut twice, it does so from behind.
func _daggers() -> void:
	if _move_id == "double":
		await _vanish()
		await _wait(0.35)
		_foe.position = Vector2(maxf(_hero.home.x - 38, 27), _hero.home.y + 1)
		_foe.turn(true)
		_foe.pose("attack", 0)
		_appear()
		await _wait(0.32)
		_back = "smoke"
	else:
		await _go(_beside(42), 0.55)
		_back = "walk"
	_foe.act("attack")
	for cut in _times():
		await _until(2 if cut == 0 else 5)
		Sounds.play("swing")
		if not _strike("blood-slash", 4.0, 7.0):
			break
	await _until(7)
	await _wait(0.1)


## Poison in a bottle, thrown in a high arc. Up close, the same daggers.
func _vial() -> void:
	if _move_id != "venom":
		await _daggers()
		return
	_foe.pose("attack", 0)
	_tilt(0.16, 0.25)
	await _wait(0.38)
	_foe.pose("attack", 4)
	_tilt(-0.12, 0.1)
	Sounds.play("swing", -2.0, 1.2)
	await _lob("acid-glob-flight", _foe.middle() + Vector2(-16, -16), 74.0, 0.85)
	Sounds.play("splat")
	Effects.play(_stage, "acid-splash", _hero.home, 1.0)
	_strike("poison-cloud", 3.0, 4.0)
	_tilt(0.0, 0.2)
	await _wait(0.4)


## Draws, holds it, and lets go.
func _bow() -> void:
	var tone := RED if _is_big else Color("fff0c0")
	for shot in _times():
		_foe.act("attack")
		await _until(2)
		_foe.sprite.pause()
		var tip := _foe.middle() + Vector2(-30, -6)
		if _is_big:
			_show.glow(tip, RED, 40, 1.0, 0.8)
			Sounds.play("charge", -2.0, 1.1)
			await _wait(0.95)
		else:
			await _wait(0.32)
		_foe.sprite.play()
		Sounds.play("bow")
		if _is_big:
			_show.blink(0.12, RED)
		await _show.fly("arrow-flight", tip, _aim(), 620.0 if _is_big else 430.0, 1.6 if _is_big else 1.0, tone)
		if _is_big:
			Effects.play(_stage, "crit-hit", _hero.middle(), 1.2)
		if not _strike("arrow-impact", 10.0 if _is_big else 3.5, 22.0 if _is_big else 7.0):
			break
		await _wait(0.22)
	await _wait(0.2)


## Green fire from the end of a staff.
func _fire() -> void:
	_foe.pose("cast", 1)
	var flame := _foe.position + Vector2(-6, -68)
	_show.glow(flame, GREEN, 40, 0.9, 0.5)
	Sounds.play("charge", -8.0, 1.3)
	await _wait(0.6)
	_foe.act("cast")
	_foe.sprite.frame = 2
	Sounds.play("fire_small")
	var ball := AnimatedSprite2D.new()
	ball.sprite_frames = SpriteFrames.new()
	ball.sprite_frames.set_animation_speed("default", 10.0)
	var sheet: Texture2D = load(_foe.data["art"] + "/fireball.png")
	for i in sheet.get_width() / 32:
		var picture := AtlasTexture.new()
		picture.atlas = sheet
		picture.region = Rect2(i * 32, 0, 32, 32)
		ball.sprite_frames.add_frame("default", picture)
	ball.z_index = 20
	ball.position = _foe.position + Vector2(-44, -30)
	_stage.add_child(ball)
	ball.play()
	await _show.send(ball, _aim(), 300.0, GREEN)
	Effects.play(_stage, "fireball-impact", _aim()).modulate = GREEN
	_strike("", 4.5, 9.0)
	await _wait(0.4)


## Heavy steps, a club held high, and the ground jumps.
func _club() -> void:
	await _go(_beside(60), 1.0, true)
	_back = "walk"
	_foe.pose("swing", 1)
	if _is_big:
		Sounds.play("ogre", 0.0, 0.7)
		for beat in 4:
			_show.shake(1.0 + beat * 0.8)
			await _wait(0.2)
	else:
		await _wait(0.34)
	_foe.pose("swing", 2)
	Sounds.play("heavy")
	Effects.play(_stage, "ground-slam", _hero.home + Vector2(6, 2), 1.35 if _is_big else 1.0)
	if _is_big:
		Sounds.play("boom", -2.0, 0.7)
		Effects.play(_stage, "fissure", _hero.home + Vector2(4, 4), 1.3)
		for side: int in [-30, 34]:
			Effects.play(_stage, "rock-shatter", _hero.home + Vector2(side, -14))
	_strike("", 13.0 if _is_big else 6.0, 24.0 if _is_big else 12.0, 26.0 if _is_big else 0.0)
	await _wait(0.5 if _is_big else 0.32)
	_foe.pose("swing", 3)
	await _wait(0.25)


## A sprint and a spring. The leader of the pack comes down from much higher.
func _pounce() -> void:
	_back = "leap"
	if _is_big:
		_foe.act("attack")
		Effects.play(_stage, "boss-roar-wave", _foe.middle() + Vector2(-26, -10))
		Sounds.play("roar", 0.0, 1.1)
		_show.shake(4.0)
		await _wait(0.65)
		await _from_above(_beside(4), "attack", 2)
		Effects.play(_stage, "shadow-claw", _hero.middle(), 1.6)
		_strike("dual-claw-rend", 13.0, 22.0, 22.0)
		await _shape(Vector2(1.25, 0.7), 0.06)
		await _shape(Vector2.ONE, 0.3)
		await _wait(0.3)
		return
	await _shape(Vector2(1.08, 0.86), 0.24)
	_shape(Vector2.ONE, 0.1)
	await _go(_beside(110), 0.38)
	_foe.pose("attack", 2)
	_tilt(0.22, 0.1)
	await _arc(_beside(18), 32.0, 0.36)
	_tilt(0.0, 0.08)
	for bite in _times():
		if bite > 0:
			await _arc(_beside(34), 10.0, 0.18)
			await _wait(0.08)
			await _arc(_beside(18), 14.0, 0.18)
		Sounds.play("bite", -3.0)
		if not _strike("dual-claw-rend", 4.5, 9.0):
			break
	await _wait(0.28)


## Paws at the ground, and runs the wizard over.
func _charge() -> void:
	_back = "walk"
	for paw in 3 if _is_big else 2:
		await _step(Vector2(7, 0), 0.13)
		Effects.play(_stage, "dig-dirt-clods", _foe.position + Vector2(-16, 2))
		Sounds.play("earth", -8.0, 1.3)
		await _step(Vector2(-7, 0), 0.13)
		await _wait(0.06)
	if _is_big:
		Effects.play(_stage, "steam-burst", _foe.position + Vector2(-34, -26))
		Sounds.play("growl", 2.0, 0.8)
		await _wait(0.4)
	else:
		await _wait(0.1)
	_foe.sprite.speed_scale = 1.7
	var trail := Trail.new(_stage, RED if _is_big else Color("c8a888"), 0.4)
	_foe.sprite.add_child(trail)
	await _go(_beside(26), 0.36 if _is_big else 0.44, _is_big, true)
	trail.queue_free()
	_foe.sprite.speed_scale = 1.0
	_foe.pose("leap", 3)
	if _is_big:
		Sounds.play("heavy")
		Effects.play(_stage, "knockout-blast", _hero.middle(), 1.2)
		Effects.play(_stage, "ground-slam", _hero.home)
	_strike("counter-hit-burst", 13.0 if _is_big else 5.5, 26.0 if _is_big else 13.0, 34.0 if _is_big else 10.0)
	await _arc(_beside(56), 14.0, 0.3)
	_foe.act("idle")
	await _wait(0.3)


## Spiders: quick legs, long fangs, and silk. The big one comes down on a thread.
func _spider() -> void:
	var is_queen: bool = _foe.data.get("big", false)
	if _move_id in ["web", "venom"]:
		_foe.act("rear")
		await _until(2)
		Sounds.play("hiss", 0.0, 0.9 if is_queen else 1.2)
		await _wait(0.4)
		var mouth := _foe.position + (Vector2(-46, -46) if is_queen else Vector2(-18, -20))
		if _move_id == "web":
			var silk := Silk.new(mouth, _aim(), _hero.body_height, not _misses)
			_stage.add_child(silk)
			Sounds.play("swing", -4.0, 0.7)
			await _wait(0.42)
			_strike("", 2.0, 3.0)
			await _wait(0.6)
		else:
			for glob in 3:
				var one := func() -> void:
					await _lob("acid-glob-flight", mouth, 46.0 + glob * 16, 0.72)
					Effects.play(_stage, "acid-splash", _hero.home + Vector2(glob * 12 - 12, 0), 0.8)
					Sounds.play("splat", -4.0)
				one.call()
				await _wait(0.16)
			await _wait(0.58)
			_strike("poison-cloud", 3.5, 5.0)
			await _wait(0.4)
		return
	if _is_big:
		_foe.act("rear")
		Sounds.play("hiss", 2.0, 0.7)
		await _wait(0.5)
		_back = "scuttle"
		await _from_above(_beside(58), "fall", 0, true)
		Effects.play(_stage, "shadow-spikes", _hero.home + Vector2(0, 2))
		Effects.play(_stage, "ground-slam", _hero.home + Vector2(50, 2), 1.2)
		_foe.act("attack")
		_foe.sprite.frame = 4
		_strike("dual-claw-rend", 13.0, 22.0, 24.0)
		await _wait(0.75)
		return
	_back = "scuttle"
	await _go(_beside(_foe.data.get("reach", 40)), 0.6)
	for bite in _times():
		_foe.act("attack")
		_foe.sprite.frame = 1
		await _until(3)
		Sounds.play("swing", -3.0, 1.1)
		await _step(Vector2(-9, 0), 0.07)
		if not _strike("dual-claw-rend" if is_queen else "hit-spark", 5.0 if is_queen else 3.5, 9.0 if is_queen else 6.0):
			break
		await _wait(0.2)
		await _step(Vector2(9, 0), 0.12)
	await _wait(0.2)


## Too rooted to walk. The arms come down, and something runs through the ground.
func _roots() -> void:
	_foe.act("attack")
	await _until(3)
	_foe.sprite.pause()
	if _is_big:
		Sounds.play("creak", 0.0, 0.7)
		Sounds.play("roar", -3.0, 0.65)
		for gust in 4:
			Effects.play(_stage, "leaf-storm", _foe.position + Vector2(randf_range(-60, 40), -randf_range(60, 120)))
			_show.shake(1.5 + gust)
			await _wait(0.22)
	else:
		Sounds.play("creak", -4.0)
		await _wait(0.3)
	_foe.sprite.play()
	await _until(5)
	Sounds.play("heavy")
	var ground := _foe.home + Vector2(-72, 2)
	Effects.play(_stage, "ground-slam", ground, 1.4 if _is_big else 1.0)
	_show.shake(8.0 if _is_big else 4.0)
	await _wait(0.18)
	var steps := 5
	for i in steps:
		var spot := ground.lerp(_hero.home + Vector2(18, 2), (i + 1) / float(steps))
		if _is_big:
			Effects.play(_stage, "thorn-wall", spot, 0.6 + i * 0.12)
			Effects.play(_stage, "rock-shatter", spot - Vector2(0, 12), 0.8)
		else:
			Effects.play(_stage, "dig-dirt-clods", spot, 1.1)
		Sounds.play("earth", -9.0 + i, 0.9 + i * 0.06)
		_show.shake((2.0 if _is_big else 1.0) + i * 0.5)
		await _wait(0.14)
	if _move_id == "web":
		Effects.play(_stage, "vine-snare", _hero.home if Effects.stands("vine-snare") else _hero.middle(), 1.3)
		Sounds.play("creak", -2.0, 1.2)
		await _wait(0.35)
		_strike("", 3.0, 3.0)
		await _wait(0.5)
		return
	Effects.play(_stage, "thorn-wall", _hero.home + Vector2(0, 4), 1.4 if _is_big else 0.9)
	Sounds.play("earth")
	await _wait(0.3)
	if _is_big:
		Sounds.play("boom", -2.0, 0.7)
		Effects.play(_stage, "earth-spike", _hero.home + Vector2(0, 4), 1.2)
	_strike("hit-spark", 14.0 if _is_big else 6.0, 16.0 if _is_big else 8.0, 36.0 if _is_big else 14.0)
	await _wait(0.7)


## Two blades. His big blow is a leap from the far side of the field.
func _blades() -> void:
	_back = "walk"
	if _is_big:
		_foe.act("attack")
		_foe.sprite.frame = 5
		_foe.sprite.pause()
		Effects.play(_stage, "boss-roar-wave", _foe.middle() + Vector2(-6, -14), 1.2)
		Sounds.play("ogre", 2.0, 0.75)
		_show.shake(5.0)
		await _wait(0.7)
		_foe.pose("leap", 0)
		await _shape(Vector2(1.08, 0.88), 0.22)
		_shape(Vector2.ONE, 0.08)
		_dust(_foe.position)
		Sounds.play("swing", 0.0, 0.6)
		_foe.pose("leap", 2)
		var trail := Trail.new(_stage, RED, 0.35)
		_foe.sprite.add_child(trail)
		var top := _foe.position.lerp(_beside(52), 0.62)
		var up := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		up.tween_property(_foe, "position", top, 0.5)
		up.tween_property(_foe.sprite, "position:y", -46.0, 0.5)
		await up.finished
		# He hangs there with the light on his blades.
		_foe.pose("leap", 3)
		_show.glow(_foe.middle() + Vector2(-34, -16), Color("fff0e0"), 40, 1.0, 0.2)
		Sounds.play("draw", 0.0, 0.9)
		await _wait(0.36)
		_foe.pose("leap", 5)
		var down := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		down.tween_property(_foe, "position", _beside(52), 0.2)
		down.tween_property(_foe.sprite, "position:y", 0.0, 0.2)
		await down.finished
		trail.queue_free()
		_foe.act("attack")
		_foe.sprite.frame = 5
		_foe.sprite.pause()
		Sounds.play("heavy", 2.0)
		Sounds.play("boom", 0.0, 0.7)
		Effects.play(_stage, "ground-slam", _hero.home + Vector2(4, 2), 1.4)
		Effects.play(_stage, "fissure", _hero.home + Vector2(0, 4), 1.4)
		Effects.play(_stage, "heavy-cleave", _hero.middle(), 1.5)
		_strike("x-slash", 15.0, 28.0, 30.0)
		await _wait(0.5)
		_foe.sprite.play()
		await _wait(0.35)
		return
	await _go(_beside(64), 0.62)
	for cut in _times():
		_foe.act("attack")
		_foe.sprite.frame = 1 if cut == 0 else 2
		await _until(3)
		Sounds.play("swing", 1.0, 0.85)
		await _until(4)
		if not _strike("blood-slash" if cut == 0 else "x-slash", 6.0, 12.0):
			break
		await _until(5)
		await _wait(0.12)
	await _wait(0.25)


## Anyone without a way of their own.
func _plain() -> void:
	await _go(_beside(_foe.body_height + 18), 0.6)
	_back = "walk"
	for hit in _times():
		_foe.act("attack")
		await _wait(0.4)
		if not _strike("hit-spark", 4.0, 8.0):
			break
		await _wait(0.2)


# --- What they're made of ---

## The start of a big blow: it gets dark, and the enemy burns with anger.
func _gather() -> void:
	_show.darken(0.58, 0.45)
	_change(_hero, "modulate", Color(0.72, 0.74, 0.92), 0.45)
	_show.glow(_foe.middle(), RED, 90, 0.75, 0.6)
	Sounds.play("charge", -2.0, 0.55)
	# Red light streams into it, the way it does into the wizard's staff.
	var light := WishLight.new(RED)
	light.gather_at = _foe.middle() + Vector2(-6, -8)
	light.ground = _foe.position
	_stage.add_child(light)
	_change(light, "pull", 0.85, 0.7).from(0.15)
	for beat in 3:
		_show.shake(0.8 + beat * 0.8)
		await _wait(0.26)
	light.pull = 0.0
	light.create_tween().tween_callback(light.queue_free).set_delay(1.0)


## The moment a blow lands. effect plays on the wizard. Returns false when there's no point in
## striking again, because the wizard has fallen.
func _strike(effect: String, strength: float, push: float, lift := 0.0) -> bool:
	var was_there: bool = _hit.call()
	_show.shake(strength)
	if was_there:
		if effect != "":
			Effects.play(_stage, effect, _hero.position if Effects.stands(effect) else _hero.middle())
		var way := -1.0 if _foe.position.x >= _hero.position.x else 1.0
		if _hero.guarding:
			Effects.play(_stage, "block-guard", _hero.middle() + Vector2(12, 0), 1.3)
			push *= 0.4
			lift = 0.0
		if strength > 9.0:
			_show.blink(0.16)
		_hero.jolt(Vector2(way * push, -lift), 0.34 if lift < 20.0 else 0.5)
		_show.freeze(0.03 + strength * 0.011)
	return _hero.alive()


## How often this move hits.
func _times() -> int:
	return int(Roster.MOVES[_move_id].get("hits", 1))


## A spot next to the wizard, on the enemy's side.
func _beside(far: float) -> Vector2:
	return _hero.home + Vector2(far, 1)


## Where things thrown or shot at the wizard end up: past them when they aren't there.
func _aim() -> Vector2:
	return Vector2(-60, _hero.home.y - _hero.body_height) if _misses else _hero.middle()


## On foot, with walking pictures if there are any. Others scurry.
func _go(to: Vector2, seconds: float, heavy := false, sudden := false) -> void:
	var from := _foe.position
	var walks := _foe.has_move("walk")
	if walks:
		_foe.act("walk")
	else:
		_foe.act("idle")
	var time := 0.0
	var steps := 0
	var pace := 0.25 if heavy else 0.13
	while time < seconds:
		await get_tree().process_frame
		if not is_inside_tree():
			return  # The player left in the middle of it.
		time = minf(time + get_process_delta_time(), seconds)
		var part := time / seconds
		_foe.position = from.lerp(to, part * part if sudden else part)
		if not walks:
			_foe.sprite.position.y = -absf(sin(time / pace * PI)) * 4.0
			_foe.sprite.rotation = sin(time / pace * PI) * 0.07
		if int(time / pace) > steps:
			steps += 1
			if heavy:
				_show.shake(1.6)
				Sounds.play("heavy", -13.0, 0.8)
			if heavy or sudden or steps % 2 == 1:
				_dust(_foe.position + Vector2(8, 0))
	_foe.sprite.position.y = 0.0
	_foe.sprite.rotation = 0.0


## A leap in an arc.
func _arc(to: Vector2, height: float, seconds: float) -> void:
	var from := _foe.position
	var leap := create_tween()
	leap.tween_method(func(part: float) -> void:
		_foe.position = from.lerp(to, part)
		_foe.sprite.position.y = -height * 4.0 * part * (1.0 - part), 0.0, 1.0, seconds)
	await leap.finished
	_foe.sprite.position.y = 0.0


## Up and out of sight, a shadow over the wizard, and down again.
func _from_above(to: Vector2, anim: String, frame: int, on_thread := false) -> void:
	await _shape(Vector2(1.12, 0.82), 0.16)
	_shape(Vector2.ONE, 0.1)
	_foe.pose(anim, frame)
	Sounds.play("swing", 0.0, 0.6)
	var thread: Thread_ = null
	if on_thread:
		thread = Thread_.new(_foe)
		_stage.add_child(thread)
	var high := _foe.home.y + 70.0
	await _change(_foe.sprite, "position:y", -high, 0.55 if on_thread else 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).finished
	_foe.aloft = 1.0
	_foe.position = to
	var shadow := _show.cast_shadow(_hero.home + Vector2(4, 0), 44.0)
	_change(shadow, "scale", Vector2.ONE, 0.85).from(Vector2.ONE * 0.25)
	await _wait(0.85)
	await _change(_foe.sprite, "position:y", 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).finished
	_foe.aloft = 0.0
	shadow.queue_free()
	if thread:
		# A spider comes down lightly, on all her legs.
		_show.fade_out(thread, 0.4)
		Sounds.play("landing", 2.0, 0.65)
		Sounds.play("rustle", -4.0, 0.9)
		Sounds.play("skitter", 2.0, 0.9)
		return
	Sounds.play("heavy")
	Sounds.play("boom", -3.0, 0.7)


## Something thrown high, which lands on the wizard.
func _lob(effect: String, from: Vector2, height: float, seconds: float) -> void:
	var thing := Effects.play(_stage, effect, from, 1.0, 4.0)
	thing.add_child(Trail.new(_stage, GREEN, 0.3))
	var to := _aim() if not _misses else _hero.home + Vector2(-10, 0)
	var last := [from]
	var flight := create_tween()
	flight.tween_method(func(part: float) -> void:
		thing.position = from.lerp(to, part) - Vector2(0, height * 4.0 * part * (1.0 - part))
		if thing.position.distance_to(last[0]) > 0.5:
			thing.rotation = (thing.position - last[0]).angle()
		last[0] = thing.position, 0.0, 1.0, seconds)
	await flight.finished
	thing.queue_free()


func _vanish() -> void:
	Effects.play(_stage, "smoke-bomb", _foe.position + Vector2(0, -22), 1.1)
	Sounds.play("fizzle", -5.0, 1.3)
	await _wait(0.16)
	_foe.hide()
	await _wait(0.25)


func _appear() -> void:
	_foe.show()
	# Quick to clear, so what comes next can be seen.
	var smoke := Effects.play(_stage, "smoke-bomb", _foe.position + Vector2(0, -22), 0.9)
	smoke.frame = 6
	smoke.speed_scale = 1.8
	Sounds.play("fizzle", -9.0, 1.6)


func _dust(at: Vector2) -> void:
	var puff := Effects.play(_stage, "dash-dust", at)
	puff.scale.x = -1.0


## Squashes and stretches the picture on its feet.
func _shape(to: Vector2, seconds: float) -> void:
	await _change(_foe.sprite, "scale", to, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).finished


func _tilt(to: float, seconds: float) -> void:
	await _change(_foe.sprite, "rotation", to, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).finished


func _step(by: Vector2, seconds: float) -> void:
	await _change(_foe, "position", _foe.position + by, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).finished


## Waits until the attack gets to a picture, or is over.
func _until(frame: int) -> void:
	var anim := _foe.sprite.animation
	while is_inside_tree() and _foe.sprite.is_playing() and _foe.sprite.animation == anim and _foe.sprite.frame < frame:
		await get_tree().process_frame


func _change(thing: Object, what: NodePath, to: Variant, seconds: float) -> PropertyTweener:
	return create_tween().tween_property(thing, what, to, seconds)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


## The thread a big spider climbs and drops on.
class Thread_ extends Node2D:
	var _spider: Fighter

	func _init(spider: Fighter) -> void:
		_spider = spider
		z_index = 3

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var at := _spider.position + _spider.sprite.position + Vector2(20, -_spider.body_height * 1.3)
		if at.y > 0.0:
			draw_rect(Rect2(roundf(at.x), 0, 1, roundf(at.y)), Color(0.93, 0.91, 1.0, 0.75))


## Strands of silk that shoot across, and wrap around whoever they hit.
class Silk extends Node2D:
	const LASTS := 1.5
	const FLIES := 0.42
	var _from: Vector2
	var _strands: Array = []
	var _wraps: Array = []
	var _age := 0.0

	func _init(from: Vector2, to: Vector2, reach: float, sticks: bool) -> void:
		z_index = 21
		_from = from
		for i in 9:
			_strands.append({"to": to + Vector2(randf_range(-9, 9), randf_range(-0.8, 0.8) * reach), "sag": randf_range(-16, 14), "wait": randf_range(0.0, 0.16)})
		if sticks:
			for i in 8:
				_wraps.append([to + Vector2(-13, randf_range(-0.8, 0.85) * reach), to + Vector2(13, randf_range(-0.8, 0.85) * reach), randf_range(3, 7)])

	func _process(delta: float) -> void:
		_age += delta
		if _age > LASTS:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var faint := clampf((LASTS - _age) / 0.4, 0.0, 1.0)
		for strand: Dictionary in _strands:
			var part := clampf((_age - strand["wait"]) / (FLIES - 0.16), 0.0, 1.0)
			# Once it has landed, the end near the spider lets go.
			var gone := clampf((_age - FLIES - 0.25) / 0.4, 0.0, 1.0)
			_curve(_from, strand["to"], strand["sag"], gone, part, Color(0.94, 0.92, 1.0, 0.85 * faint))
		if _age > FLIES:
			for wrap: Array in _wraps:
				_curve(wrap[0], wrap[1], wrap[2], 0.0, 1.0, Color(0.94, 0.92, 1.0, 0.9 * faint))

	## A hanging line in whole pixels, from one part of its length to another.
	func _curve(from: Vector2, to: Vector2, sag: float, start: float, end: float, color: Color) -> void:
		var length := int(from.distance_to(to))
		var last := Vector2.INF
		for i in range(int(length * start), int(length * end)):
			var part := i / float(length)
			var spot := (from.lerp(to, part) + Vector2(0, sag * 4.0 * part * (1.0 - part))).round()
			if spot != last:
				draw_rect(Rect2(spot, Vector2.ONE), color)
				last = spot