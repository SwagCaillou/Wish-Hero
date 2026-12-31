class_name WishShow
extends Node
## Everything you see and hear when a wish is granted: the wizard's build-up, then
## the wish arriving in its own way (swung, shot, thrown, dropped, summoned...).
## It never changes anyone's health. battle.gd passes in `hit`, which this calls
## for each enemy at the moment the wish strikes them.

const CONJURED := preload("res://assets/shaders/conjured.gdshader")
const SUMMONS := "res://data/summons.json"
## Weapon art from a pack that can't be shared; assets/wishes has stand-ins.
const PICTURES := ["res://assets/private/wishes/", "res://assets/wishes/"]
## The frame of the wizard's wishing where the staff is highest.
const STAFF_UP := 6
## The word's colors, from dark to light.
## Gray for common and weakened wishes, blue for rare, purple for epic, gold for legendary.
const WORD_COLORS := [
	[Color("565c6c"), Color("aab0be"), Color("eef0f4")], [Color("565c6c"), Color("aab0be"), Color("eef0f4")],
	[Color("1f56b8"), Color("4ca4ff"), Color("e4f5ff")], [Color("6a2cb4"), Color("b46cff"), Color("faeaff")],
	[Color("c25a16"), Color("ffc62e"), Color("fffbd2")],
]
const WORD_SIZES := [0.6, 0.8, 1.0, 1.15, 1.3]
const GOLD := Color("ffe07a")
const NIGHT := Color(0.03, 0.02, 0.12)

const TYPE_GLOW := {
	"fire": "ff9a4a", "ice": "8fe0ff", "water": "6cb0ff", "lightning": "ffe868", "nature": "a4e86a", "earth": "e0b070",
	"wind": "c8f8e8", "holy": "fff0a0", "shadow": "b070ff", "poison": "a8f050", "arcane": "c08cff", "sharp": "b8d8ff",
	"heavy": "ffc890", "loud": "ffb0e0", "shiny": "ffe068",
}

## How long something takes to fall from the sky, so it can be seen coming.
const FALL_TIME := 0.8
## Effects that come from above: the picture of the thing itself, and where it starts from.
const FALLS := {"meteor-strike": [5, Vector2(165, -200)], "holy-sword-fall": [2, Vector2(0, -150)]}
## Creatures strike this much slower than they were drawn.
const ATTACK_PACE := 0.75

var _stage: Node2D
var _shade := ColorRect.new()
var _flash := ColorRect.new()
var _summons: Dictionary
## The usual speed of the game, for when a blow has frozen it.
var _usual := Engine.time_scale
var _freezes := 0
var _hover: Tween


func setup(stage: Node2D, backdrop: Node2D) -> void:
	_stage = stage
	_summons = JSON.parse_string(FileAccess.get_file_as_string(SUMMONS))
	for cover: ColorRect in [_shade, _flash]:
		cover.position = Vector2(-400, -400)
		cover.size = Vector2(2400, 1600)
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(cover)
	_shade.color = Color(NIGHT, 0.0)
	_stage.move_child(_shade, backdrop.get_index() + 1)
	_flash.color = Color(1, 1, 1, 0)
	_flash.z_index = 40
	# Added on top, so a flash brightens the picture instead of washing it out.
	_flash.material = CanvasItemMaterial.new()
	_flash.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD


## Light streams into the raised staff until it can't hold any more. WISH! slams down over
## the wizard's head in a splash of light, then the word itself is pulled into the staff
## and let loose. A weakened wish does the same with less of everything.
func build_up(hero: Fighter, foes: Array[Fighter], idea: Dictionary, full: float) -> void:
	var is_full := full >= 1.0
	var rank: int = idea["rank"] if is_full else 0
	var size: float = WORD_SIZES[rank]
	var types: Array = idea["types"]
	var tone := Color(TYPE_GLOW[types[0]]) if not types.is_empty() else GOLD
	var staff := hero.position + Vector2(26, -74)
	var colors: Array = WORD_COLORS[rank]

	Sounds.play("charge", 0.0, 0.85)
	create_tween().tween_property(_shade, "color:a", 0.5 + size * 0.2, 0.5)
	for foe in foes:
		create_tween().tween_property(foe, "modulate", Color(0.42, 0.4, 0.58), 0.5)
	hero.act("wish")
	hold_staff_up(hero)
	behind(Effects.play(_stage, "magic-circle", hero.position, 1.0))
	var light := WishLight.new(tone)
	light.gather_at = staff
	light.ground = hero.position
	_stage.add_child(light)
	var halo := _halo(staff, light.tone)
	var gather: float = [0.55, 0.9, 1.1, 1.25, 1.45][rank]
	create_tween().tween_property(light, "pull", size * 0.9, gather).from(0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	create_tween().tween_property(halo, "modulate:a", 0.9 * minf(size, 1.0), gather).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	# The ground trembles harder and harder.
	for beat in 3:
		await _wait(gather / 3)
		shake((beat + 1) * 0.8 * size)
	# One held breath.
	light.pull = 0.0
	create_tween().tween_property(halo, "modulate:a", 0.15, 0.08)
	await _wait(0.13)

	var word := WishWord.new(colors, rank)
	word.position = (hero.position + Vector2(8, -102)).max(Vector2(34, 34)).round()
	_stage.add_child(word)
	halo.position = word.position
	create_tween().tween_property(halo, "modulate:a", 0.8 * minf(size, 1.0), 0.06)
	light.splash(word.position, 84.0 * size, int(70 * size), Vector2.ZERO, colors[1])
	Sounds.play("boom", -2.0 if is_full else -9.0, 0.9)
	Sounds.play("heavy", -5.0 if is_full else -11.0)
	blink(0.26 * size, light.tone)
	shake(6.5 * size)
	if rank == 4:
		_make_legendary(light, word.position, colors[1])
	await word.slam()
	await _wait([0.25, 0.45, 0.6, 0.75, 1.5][rank])

	create_tween().tween_property(light, "rays", 0.0, 0.2)
	light.rain = 0.0
	light.pull = 0.9 * size
	create_tween().tween_property(halo, "position", staff, 0.26)
	await word.rush_into(staff, 0.26)
	light.pull = 0.0
	# Straight into the thrust, so the light leaves on the blow.
	hero.sprite.play("wish")
	hero.sprite.frame = STAFF_UP + 2
	light.splash(staff + Vector2(20, 14), 92.0 * size, int(50 * size), Vector2(1, 0.12))
	Sounds.play("release")
	Sounds.play("boom", -5.0)
	blink(0.32 * minf(size, 1.0), light.tone)
	shake(6.0 * size)
	create_tween().tween_property(halo, "modulate:a", 0.0, 0.4)
	create_tween().tween_callback(func() -> void:
		halo.queue_free()
		light.queue_free()).set_delay(1.4)
	for foe in foes:
		create_tween().tween_property(foe, "modulate", Color.WHITE, 0.25)
	create_tween().tween_property(_shade, "color:a", 0.38, 0.3)
	await _wait(0.22)


## What only a legendary wish gets: rays that turn behind the word, one burst after another,
## and gold raining over the whole field.
func _make_legendary(light: WishLight, at: Vector2, gold: Color) -> void:
	light.rays_at = at
	light.rain = 1.0
	create_tween().tween_property(light, "rays", 1.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	Sounds.play("holy", -4.0, 0.9)
	Sounds.play("shiny", -3.0, 0.8)
	for i in 3:
		create_tween().tween_callback(func() -> void:
			light.splash(at + [Vector2(-44, -6), Vector2(50, -14), Vector2(0, -8)][i], [58.0, 66.0, 124.0][i], [22, 26, 54][i], Vector2.ZERO, gold)
			Sounds.play("shiny", -7.0, 1.0 + i * 0.18)
			blink([0.08, 0.1, 0.24][i], gold)).set_delay([0.26, 0.46, 0.74][i])


## Stops the wizard with the staff raised. Playing on brings it down.
func hold_staff_up(hero: Fighter) -> void:
	while hero.sprite.animation == "wish" and hero.sprite.frame < STAFF_UP:
		await hero.sprite.frame_changed
	if hero.sprite.animation == "wish":
		hero.sprite.pause()


## Darkens the forest behind everyone, up to 1.
func darken(amount: float, seconds: float) -> void:
	create_tween().tween_property(_shade, "color:a", amount, seconds)


## Lifts the darkness again.
func calm() -> void:
	create_tween().tween_property(_shade, "color:a", 0.0, 0.4)


func deliver(idea: Dictionary, hero: Fighter, foes: Array[Fighter], hit: Callable) -> void:
	if idea["on_hero"] != "":
		Effects.play(_stage, idea["on_hero"], hero.middle() + Vector2(0, -14), 1.2)
		await _wait(0.5)
	var style: String = idea["style"]
	# Some art is only on the developer's PC. Without it, show the magic alone.
	if style == "summon" and not _can_summon(idea["actor"]):
		style = "cast"
	elif style in ["swing", "throw", "drop"] and _picture_path(idea["picture"]) == "":
		style = "cast"
	match style:
		"swing":
			await _swing(idea, hero, foes, hit)
		"throw":
			await _throw(idea, hero, foes, hit)
		"shoot":
			await _shoot(idea, hero.position + Vector2(52, -40), foes, hit, hero)
		"beam":
			await _beam(idea, foes, hit)
		"drop":
			await _drop(idea, foes, hit)
		"summon":
			await _summon(idea, hero, foes, hit)
		"reckless":
			await _reckless(idea, hero, foes, hit)
		_:
			await _cast(idea, foes, hit)


## Wishes that help the wizard.
func gift(idea: Dictionary, hero: Fighter) -> void:
	if idea["actor"] != "" and _can_summon(idea["actor"]):
		var party := await _appear(idea, hero.position + Vector2(74, 2))
		_play(party, "attack")
		await _wait(0.4)
		_vanish(party, 0.9)
	elif idea["picture"] != "" and _picture_path(idea["picture"]) != "":
		var picture := _picture(idea)
		picture.position = hero.position + Vector2(4, -92)
		picture.scale *= 0.9
		await _form(picture, 0.5)
		await _wait(0.45)
		create_tween().tween_property(picture, "position:y", hero.position.y - 36, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_fade(picture, 0.35, 0.1)
		await _wait(0.4)
	Sounds.play({"shield": "shield", "mana": "arcane"}.get(idea["kind"], "heal"))
	if idea["effect"] == "campfire":
		Sounds.play("campfire")
	var spot := hero.position if Effects.stands(idea["effect"]) else hero.middle()
	Effects.play(_stage, idea["effect"], spot, 1.15, 2.2)
	await _wait(0.5)


## A spell from the wizard's own book: smaller and quicker than a wish.
func spell(info: Dictionary, hero: Fighter, foes: Array[Fighter], hit: Callable) -> void:
	var tone := Color(TYPE_GLOW[info["types"][0]]) if not info["types"].is_empty() else GOLD
	var staff := hero.position + Vector2(36, -58)
	hero.act("cast")
	Effects.play(_stage, "arcane-cast", staff, 0.7).modulate = tone.lerp(Color.WHITE, 0.4)
	glow(staff, tone, 34, 0.7, 0.4)
	if not info.has("flight"):
		for foe in foes:
			glow(foe.middle(), tone, 60, 0.45, 0.5)
	await _wait(0.5)
	if info.has("shield"):
		Sounds.play(info["sound"])
		Effects.play(_stage, info["effect"], hero.middle(), 1.0, 1.6)
		await _wait(0.35)
		hit.call(hero)
		await _wait(0.5)
		return
	if info.has("flight"):
		await fly(info["flight"], hero.position + Vector2(44, -52), foes[0].middle(), 330.0, 1.0, tone)
	Sounds.play(info["sound"])
	for foe in foes:
		strike_effect(info["effect"], foe)
	await _wait(clampf(Effects.moment(info["effect"]), 0.0, 0.8))
	land(foes, hit, 4.0 if foes.size() == 1 else 5.0, tone)
	await _wait(0.65)


## A dash across the field, a blow with the staff for each of `times`, and back.
func staff(hero: Fighter, foe: Fighter, times: int, hit: Callable) -> void:
	var trail := Trail.new(_stage, Color("5c86ff"), 0.3, _shade)
	hero.sprite.add_child(trail)
	Effects.play(_stage, "dash-dust", hero.position)
	await _slide(hero, foe.home + Vector2(-foe.body_height - 14, 1), 0.32)
	for blow in times:
		hero.act("attack")
		Sounds.play("swing")
		await _wait(0.33)
		Effects.play(_stage, "hit-spark", foe.middle())
		Sounds.play("hit")
		land([foe], hit, 3.0)
		await _wait(0.34)
	await _slide(hero, hero.home, 0.36)
	trail.queue_free()


## The wizard leaves the ground on golden wings and hovers there until `come_down`.
func rise(hero: Fighter, height: float) -> void:
	var wings := AnimatedSprite2D.new()
	wings.name = "Wings"
	wings.sprite_frames = _wing_beat()
	wings.position = Vector2(-5, -hero.body_height * 1.25)
	wings.show_behind_parent = true
	wings.play("beat")
	hero.sprite.add_child(wings)
	Sounds.play("holy")
	glow(hero.middle(), GOLD, 60, 0.7, 0.8)
	Effects.play(_stage, "updraft", hero.position, 1.0, 1.0)
	await _wait(0.45)
	Sounds.play("wind")
	Effects.play(_stage, "dash-dust", hero.position)
	var up := create_tween()
	up.tween_property(hero.sprite, "position:y", -height, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await up.finished
	_hover = create_tween().set_loops()
	for sway: float in [3.0, 0.0]:
		_hover.tween_property(hero.sprite, "position:y", -height + sway, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func come_down(hero: Fighter) -> void:
	if _hover:
		_hover.kill()
	var down := create_tween()
	down.tween_property(hero.sprite, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await down.finished
	Effects.play(_stage, "dash-dust", hero.position)
	Sounds.play("hit", -8.0, 0.7)
	var wings := hero.sprite.get_node_or_null("Wings")
	if wings:
		wings.play("fold")
		wings.animation_finished.connect(wings.queue_free)
	await _wait(0.2)


## Plays an effect where it belongs on an enemy.
func strike_effect(effect: String, foe: Fighter, size := 1.0) -> void:
	if effect == "":
		return
	Effects.play(_stage, effect, foe.position if Effects.stands(effect) else foe.middle(), size, 1.4)


func type_sound(types: Array) -> void:
	if not types.is_empty():
		Sounds.play(types[0])


func shake(strength: float) -> void:
	if not Progress.shake_on:
		return
	var tween := create_tween()
	for i in 6:
		tween.tween_property(_stage, "position", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * (1.0 - i / 7.0), 0.035)
	tween.tween_property(_stage, "position", Vector2.ZERO, 0.035)


## The moment something lands on enemies: a flash, a jolt, and time stands still for a blink.
func land(foes: Array, hit: Callable, strength: float, tone := Color.WHITE) -> void:
	shake(strength)
	blink(minf(strength * 0.018, 0.2), tone)
	for foe: Fighter in foes:
		hit.call(foe)
		foe.jolt(Vector2(minf(3.0 + strength, 13.0), 0))
	freeze(0.035 + strength * 0.01)


## Nearly stops time for a moment, so a blow can be felt.
func freeze(seconds: float, speed := 0.05) -> void:
	_freezes += 1
	Engine.time_scale = _usual * speed
	await get_tree().create_timer(seconds / _usual, false, false, true).timeout
	_freezes -= 1
	if _freezes == 0:
		Engine.time_scale = _usual


func _exit_tree() -> void:
	Engine.time_scale = _usual


func _cast(idea: Dictionary, foes: Array[Fighter], hit: Callable) -> void:
	var tone := _tone(idea)
	for foe in foes:
		glow(foe.middle(), tone, 60, 0.6, 0.5)
	await _wait(0.4)
	if FALLS.has(idea["effect"]):
		await _rain(idea, foes, hit)
		return
	type_sound(idea["types"])
	for foe in foes:
		strike_effect(idea["effect"], foe, idea["size"])
	await _wait(clampf(Effects.moment(idea["effect"]), 0.25, 1.1))
	if idea["effect"] in ["big-explosion", "toxic-explosion"]:
		Sounds.play("explosion")
	for foe in foes:
		strike_effect(idea["extra"], foe, idea["size"])
	_land(idea, foes, hit, 5)
	await _wait(0.6)


## Meteors, swords of light and the like, one for each enemy. A wish for many brings some
## that land beside them too.
func _rain(idea: Dictionary, foes: Array[Fighter], hit: Callable) -> void:
	var falls: Array = foes.duplicate()
	if idea["all"]:
		for i in 3:
			falls.insert(randi() % (falls.size() + 1), null)
	for i in falls.size():
		var foe: Fighter = falls[i]
		var spot := foe.position if foe else Vector2(foes[0].home.x + randf_range(-70, 90), foes[0].home.y + randf_range(-10, 8))
		var one := func() -> void:
			await _fall(idea["effect"], spot, idea["size"] * (1.0 if foe else 0.7), _tone(idea))
			if foe:
				type_sound(idea["types"])
				Sounds.play("explosion")
				strike_effect(idea["extra"], foe, idea["size"])
				_land(idea, [foe], hit, 8)
			else:
				Sounds.play("explosion", -12.0)
				shake(2.0)
		one.call()
		if i < falls.size() - 1:
			await _wait(0.24)
	await _wait(FALL_TIME + 0.75)


## One thing coming down from the top of the screen, slow enough to follow. Returns when it
## hits the ground, and leaves the rest of the effect to play out.
func _fall(effect: String, spot: Vector2, size: float, tone: Color) -> void:
	var how: Array = FALLS[effect]
	var shadow := cast_shadow(spot, 26.0 * size)
	create_tween().tween_property(shadow, "scale", Vector2.ONE, FALL_TIME).from(Vector2.ONE * 0.3)
	# From above the top of the screen, however low they stand.
	var thing := Effects.play(_stage, effect, spot + how[1] * maxf(size, (spot.y + 40) / absf(how[1].y)), size)
	thing.frame = how[0]
	thing.pause()
	thing.add_child(Trail.new(_stage, tone, 0.5))
	Sounds.play("wind", -8.0, 0.7)
	var drop := create_tween()
	drop.tween_property(thing, "position", spot, FALL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await drop.finished
	thing.play()
	fade_out(shadow, 0.3)


## A weapon of light that cuts from the wizard to the enemy.
func _swing(idea: Dictionary, hero: Fighter, foes: Array[Fighter], hit: Callable) -> void:
	var weapon := _picture(idea)
	weapon.position = hero.position + Vector2(56, -50)
	weapon.rotation = _upright(idea["picture"]) - 0.5
	Sounds.play("draw" if "sharp" in idea["types"] else "arcane")
	await _form(weapon, 0.5)
	await _wait(0.3)
	weapon.add_child(Trail.new(_stage, _tone(idea), 0.35))
	for foe in foes:
		var above := foe.middle() + Vector2(-foe.body_height - 18, -32)
		var back := _upright(idea["picture"]) - 1.3
		var fly_there := create_tween().set_parallel()
		fly_there.tween_property(weapon, "position", above, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		fly_there.tween_property(weapon, "rotation", back, 0.42)
		await fly_there.finished
		# It draws back before it comes down.
		var raise := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		raise.tween_property(weapon, "rotation", back - 0.5, 0.24)
		raise.tween_property(weapon, "position", above + Vector2(-8, -8), 0.24)
		await raise.finished
		Sounds.play("swing")
		var cut := create_tween().set_parallel()
		cut.tween_property(weapon, "rotation", back + 3.0, 0.2).set_ease(Tween.EASE_IN)
		cut.tween_property(weapon, "position", foe.middle() + Vector2(-8, 4), 0.2)
		await _wait(0.11)
		strike_effect(idea["effect"], foe, idea["size"] * 1.15)
		await _wait(0.09)
		type_sound(idea["types"])
		_land(idea, [foe], hit, 7)
		await _wait(0.45)
	_fade(weapon, 0.45)


## Spears, daggers and the like fly point first.
func _throw(idea: Dictionary, hero: Fighter, foes: Array[Fighter], hit: Callable) -> void:
	for foe in foes:
		var thing := _picture(idea)
		thing.position = hero.position + Vector2(52, -52)
		thing.rotation = _upright(idea["picture"]) + 0.6
		await _form(thing, 0.45)
		await _wait(0.2)
		var to := foe.middle() - Vector2(12, 0)
		var aim := _upright(idea["picture"]) + PI / 2 + (to - thing.position).angle()
		# It pulls back, takes aim, and flies.
		var pull := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		pull.tween_property(thing, "rotation", aim, 0.24)
		pull.tween_property(thing, "position", thing.position - Vector2(12, 0), 0.24)
		await pull.finished
		Sounds.play("swing")
		thing.add_child(Trail.new(_stage, _tone(idea), 0.4))
		var flight := create_tween()
		flight.tween_property(thing, "position", to, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		await flight.finished
		type_sound(idea["types"])
		strike_effect(idea["effect"], foe, idea["size"] * 1.15)
		_land(idea, [foe], hit, 6)
		_fade(thing, 0.4, 0.45)
		await _wait(0.35)


## Bows, guns and bolts of magic: something flies from `from` to each enemy.
func _shoot(idea: Dictionary, from: Vector2, foes: Array[Fighter], hit: Callable, hero: Fighter) -> void:
	var weapon: Sprite2D = null
	var is_gun: bool = idea["muzzle"] != ""
	var tone := _tone(idea)
	if idea["picture"] != "" and _picture_path(idea["picture"]) != "":
		weapon = _picture(idea)
		weapon.position = hero.position + Vector2(62, -38 if idea["picture"] != "cannon" else -22)
		weapon.rotation = _facing_right(idea["picture"])
		await _form(weapon, 0.45)
		await _wait(0.3)
		from = weapon.position + Vector2(20, -2)
	else:
		glow(from, tone, 40, 0.8, 0.45)
		await _wait(0.35)
	for foe in foes:
		for shot in int(idea["shots"]):
			Sounds.play(idea["sound"] if idea["sound"] != "" else ("explosion" if idea["picture"] == "cannon" else ("gun" if is_gun else ("bow" if idea["flight"] == "arrow-flight" else "swing"))))
			if is_gun:
				Effects.play(_stage, idea["muzzle"], from + Vector2(12, 0), 1.3)
				blink(0.18)
			if weapon:
				var rest := weapon.position
				weapon.position.x -= 7
				create_tween().tween_property(weapon, "position", rest, 0.2)
			var to := foe.middle() + Vector2(0, randf_range(-8, 8) if shot > 0 else 0.0)
			# Many shots come quicker, one after another.
			await fly(idea["flight"], from, to, (900.0 if is_gun else 330.0) * (1.0 + 0.25 * (int(idea["shots"]) - 1)), idea["size"], tone)
			if shot < int(idea["shots"]) - 1:
				Effects.play(_stage, "hit-spark", to)
				Sounds.play("sharp", -5.0)
				foe.jolt(Vector2(4, 0), 0.2)
		type_sound(idea["types"])
		strike_effect(idea["effect"], foe, idea["size"])
		_land(idea, [foe], hit, 7 if is_gun else 6)
		await _wait(0.25)
	if weapon:
		_fade(weapon, 0.4, 0.15)
	await _wait(0.2)


## Breath, beams and whips reach across to the enemy.
func _beam(idea: Dictionary, foes: Array[Fighter], hit: Callable) -> void:
	for foe in foes:
		glow(foe.middle(), _tone(idea), 60, 0.5, 0.5)
	await _wait(0.3)
	type_sound(idea["types"])
	for foe in foes:
		var reach := Effects.reach(idea["effect"]) * float(idea["size"])
		Effects.play(_stage, idea["effect"], foe.middle() + Vector2(24 - reach, 0), idea["size"], 1.3)
	await _wait(clampf(Effects.moment(idea["effect"]), 0.45, 0.9))
	_land(idea, foes, hit, 6)
	await _wait(0.45)


## Something heavy forms at the top of the screen, hangs there long enough to be seen, and
## comes down.
func _drop(idea: Dictionary, foes: Array[Fighter], hit: Callable) -> void:
	var falling: Array[Sprite2D] = []
	var shadows: Array[Node2D] = []
	Sounds.play("charge", -8.0, 0.6)
	for foe in foes:
		var thing := _picture(idea)
		thing.position = Vector2(foe.position.x, 32)
		falling.append(thing)
		var shadow := cast_shadow(foe.position, 20.0 * float(idea["size"]))
		create_tween().tween_property(shadow, "scale", Vector2.ONE * 0.6, 1.0).from(Vector2.ZERO)
		shadows.append(shadow)
		_form(thing, 0.55)
	await _wait(0.6)
	for i in falling.size():
		var sway := create_tween().set_trans(Tween.TRANS_SINE)
		var rest := falling[i].rotation
		for turn: float in [0.07, -0.07, 0.05, 0.0]:
			sway.tween_property(falling[i], "rotation", rest + turn, 0.13)
	await _wait(0.52)
	for i in falling.size():
		var one := func() -> void:
			Sounds.play("wind", -5.0, 0.65)
			falling[i].add_child(Trail.new(_stage, _tone(idea), 0.4))
			create_tween().tween_property(shadows[i], "scale", Vector2.ONE, FALL_TIME)
			var ground := foes[i].position.y - 16
			var drop := create_tween()
			drop.tween_property(falling[i], "position:y", ground, FALL_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			await drop.finished
			Sounds.play("heavy")
			Sounds.play("boom", -7.0, 0.8)
			type_sound(idea["types"])
			strike_effect(idea["effect"], foes[i], idea["size"])
			Effects.play(_stage, "crater-impact", foes[i].position + Vector2(0, 3), maxf(1.0, float(idea["size"])))
			_land(idea, [foes[i]], hit, 9)
			# It bounces once and stays a moment.
			var bounce := create_tween()
			bounce.tween_property(falling[i], "position:y", ground - 9, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			bounce.tween_property(falling[i], "position:y", ground, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_fade(falling[i], 0.45, 0.85)
			fade_out(shadows[i], 0.45, 0.85)
		one.call()
		if i < falling.size() - 1:
			await _wait(0.28)
	await _wait(FALL_TIME + 0.8)


func _summon(idea: Dictionary, hero: Fighter, foes: Array[Fighter], hit: Callable) -> void:
	var is_dragon: bool = idea["breath"]
	var party := await _appear(idea, hero.position + Vector2(128 if is_dragon else 84, 4))
	var data: Dictionary = _summons[idea["actor"]]
	var body: AnimatedSprite2D = party.get_child(0)
	var blow := body.sprite_frames.get_frame_count("attack") / body.sprite_frames.get_animation_speed("attack")
	if is_dragon:
		Sounds.play("roar", 2.0)
		_play(party, "attack")
		await _wait(0.42 / ATTACK_PACE)
		Sounds.play("fire" if idea["effect"] in ["fire-breath", "flamethrower"] else str(idea["types"][0]), 2.0)
		# Hold the open jaws while the fire pours out.
		for dragon: AnimatedSprite2D in party.get_children():
			dragon.pause()
		var mouth := party.position + Vector2(data["mx"] - data["fx"], data["my"] - data["fy"]) * _scale_for(idea, data)
		var aim := (foes[0].middle() - mouth).angle()
		var reach := maxf(foes[-1].home.x - mouth.x + 30, 120.0) / Effects.reach(idea["effect"])
		for i in 4:
			var fire := Effects.play(_stage, idea["effect"], mouth, reach)
			fire.scale.y = clampf(reach, 1.0, 1.4) + i * 0.2
			fire.rotation = aim
			if idea["beam_tint"] != "":
				fire.modulate = Color(idea["beam_tint"])
			shake(2.0 + i)
			await _wait(0.2)
		for foe in foes:
			strike_effect(idea["extra"], foe, 1.3)
			strike_effect(idea["impact"], foe)
		type_sound(idea["types"])
		_land(idea, foes, hit, 9)
		await _wait(0.5)
		for dragon: AnimatedSprite2D in party.get_children():
			dragon.play()
		await _wait(0.5)
	elif idea["flight"] != "":
		_play(party, "attack")
		await _wait(blow * 0.5)
		await _shoot(idea, party.position + Vector2(24, -float(data["height"]) * 0.55), foes, hit, hero)
		await _wait(0.3)
	else:
		for foe in foes:
			var near := foe.home + Vector2(-foe.body_height - float(data["height"]) * 0.42, 3)
			Effects.play(_stage, "dash-dust", party.position)
			var dash := create_tween()
			dash.tween_method(_bound.bind(party, party.position, near), 0.0, 1.0, 0.5)
			await dash.finished
			_play(party, "attack")
			await _wait(blow * 0.5)
			type_sound(idea["types"])
			strike_effect(idea["effect"], foe, 1.15)
			_land(idea, [foe], hit, 7)
			await _wait(maxf(blow * 0.5, 0.35))
	_vanish(party, 0.6)
	await _wait(0.2)


## Creatures bound to their enemy instead of sliding there.
func _bound(part: float, party: Node2D, from: Vector2, to: Vector2) -> void:
	party.position = from.lerp(to, part) - Vector2(0, absf(sin(part * PI * 2.0)) * 7.0)


## Someone with no plan at all. He comes running from behind the wizard, straight into
## everyone at once, and it doesn't end well for him either.
func _reckless(idea: Dictionary, hero: Fighter, foes: Array[Fighter], hit: Callable) -> void:
	var data: Dictionary = _summons["knight"]
	var body := AnimatedSprite2D.new()
	body.sprite_frames = _summon_frames(data)
	body.centered = false
	body.offset = -Vector2(data["fx"], data["fy"])
	body.z_index = 6
	body.position = Vector2(-40, hero.home.y + 6)
	_stage.add_child(body)
	var colors: Array = WORD_COLORS[4]
	var yell := BigWords.new("Leeerooooy", colors)
	var view := _stage.get_viewport_rect().size
	yell.position = Vector2(view.x / 2, 66).round()
	_stage.add_child(yell)
	yell.slam()
	Sounds.play("loud", 0.0, 0.8)
	Sounds.play("goblin", -2.0, 0.7)
	shake(5.0)
	await _wait(0.55)
	# He runs faster and faster, sword first, in a cloud of dust.
	body.play("attack")
	body.frame = 1
	body.pause()
	body.add_child(Trail.new(_stage, GOLD, 0.25))
	var last: Fighter = foes[-1]
	var from := body.position
	var to := Vector2((foes[0].home.x + last.home.x) / 2 - 34, hero.home.y + 4)
	var run := create_tween()
	run.tween_method(func(part: float) -> void:
		var x := lerpf(from.x, to.x, part * part)
		if int(x / 34) > int(body.position.x / 34):
			Effects.play(_stage, "dash-dust", Vector2(x - 8, to.y))
			Sounds.play("hit", -14.0, 0.6)
		body.position = Vector2(x, lerpf(from.y, to.y, part) - absf(sin(x / 13.0)) * 6.0), 0.0, 1.0, 1.25)
	await run.finished
	yell.leave()
	Sounds.play("explosion")
	Sounds.play("heavy", 2.0)
	for foe in foes:
		strike_effect(idea["effect"], foe, 1.3)
		strike_effect(idea["extra"], foe)
	Effects.play(_stage, "smoke-bomb", to + Vector2(20, -10), 1.6)
	_land(idea, foes, hit, 13)
	# And down he goes.
	body.offset = Vector2(-data["fx"], -data["fy"] + 8)
	var tumble := create_tween().set_parallel()
	tumble.tween_property(body, "rotation", -PI / 2, 0.45)
	tumble.tween_property(body, "position", to + Vector2(-26, 0), 0.45)
	await tumble.finished
	Sounds.play("hit", -4.0, 0.6)
	Effects.play(_stage, "stun-stars", body.position + Vector2(-data["height"] * 0.9, -10), 0.9, 1.4)
	await _wait(1.0)
	fade_out(body, 0.6)
	await _wait(0.3)


## Calls the hit for each enemy, with everything that goes with a blow.
func _land(idea: Dictionary, foes: Array, hit: Callable, strength: float) -> void:
	land(foes, hit, strength * float(idea["size"]), _tone(idea))

# --- Making things out of magic ---

func _can_summon(actor: String) -> bool:
	return _summons.has(actor) and ResourceLoader.exists(_summons[actor]["art"] + "/idle.png")


## One creature, or three when the wish asked for many. They form out of light.
func _appear(idea: Dictionary, at: Vector2) -> Node2D:
	var party := Node2D.new()
	party.position = at
	party.z_index = 6
	_stage.add_child(party)
	Sounds.play("summon")
	behind(Effects.play(_stage, "portal-summon", at, 1.1))
	await _wait(0.7)
	var data: Dictionary = _summons[idea["actor"]]
	var spots := [Vector2.ZERO]
	if idea["many"]:
		spots = [Vector2(-34, -7), Vector2(-62, 5), Vector2.ZERO] if float(data["height"]) < 120 else [Vector2(-58, -16), Vector2(30, -22), Vector2.ZERO]
	for spot: Vector2 in spots:
		var body := AnimatedSprite2D.new()
		body.sprite_frames = _summon_frames(data)
		body.centered = false
		body.offset = -Vector2(data["fx"], data["fy"])
		body.position = spot
		body.scale = Vector2.ONE * _scale_for(idea, data)
		body.material = _light(idea)
		if idea["tint"] != "":
			body.self_modulate = Color(idea["tint"]).lightened(0.25)
		body.play("idle")
		party.add_child(body)
		_turn_real(body.material, 0.7)
	if idea["actor"] in ["wolf", "bear", "boar", "cougar", "hyena", "demon", "brute"]:
		Sounds.play("growl")
	# A moment to see who came.
	await _wait(0.95)
	return party


## Even a giant dragon has to fit on the screen.
func _scale_for(idea: Dictionary, data: Dictionary) -> float:
	return minf(float(idea["size"]), maxf(1.0, 150.0 / float(data["height"])))


func _play(party: Node2D, anim: String) -> void:
	for body: AnimatedSprite2D in party.get_children():
		body.play(anim)


func _vanish(party: Node2D, seconds: float) -> void:
	for body: AnimatedSprite2D in party.get_children():
		body.play("idle")
		create_tween().tween_property(body.material, "shader_parameter/spirit", 1.0, seconds * 0.6)
	var fade := create_tween()
	fade.tween_property(party, "modulate:a", 0.0, seconds * 0.5).set_delay(seconds * 0.5)
	fade.tween_callback(party.queue_free)


func _summon_frames(data: Dictionary) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim: String in ["idle", "attack"]:
		var sheet: Texture2D = load("%s/%s.png" % [data["art"], anim])
		frames.add_animation(anim)
		frames.set_animation_speed(anim, float(data[anim]) * (1.0 if anim == "idle" else ATTACK_PACE))
		frames.set_animation_loop(anim, anim == "idle")
		for i in int(sheet.get_width() / float(data["w"])):
			var region := AtlasTexture.new()
			region.atlas = sheet
			region.region = Rect2(i * float(data["w"]), 0, data["w"], data["h"])
			frames.add_frame(anim, region)
	return frames


func _picture_path(picture: String) -> String:
	for folder: String in PICTURES:
		if picture != "" and ResourceLoader.exists(folder + picture + ".png"):
			return folder + picture + ".png"
	return ""


func _picture(idea: Dictionary) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(_picture_path(idea["picture"]))
	sprite.scale = Vector2.ONE * float(idea["size"])
	sprite.z_index = 15
	sprite.material = _light(idea)
	if idea["tint"] != "":
		sprite.self_modulate = Color(idea["tint"]).lightened(0.2)
	_stage.add_child(sprite)
	return sprite


func _light(idea: Dictionary) -> ShaderMaterial:
	var light := ShaderMaterial.new()
	light.shader = CONJURED
	var types: Array = idea["types"]
	light.set_shader_parameter("glow", Color(TYPE_GLOW[types[0]]) if not types.is_empty() else GOLD)
	light.set_shader_parameter("spirit", 1.0)
	return light


## The weapons in the pack point up and to the right; my own point up.
func _upright(picture: String) -> float:
	return -PI / 4 if _picture_path(picture).begins_with(PICTURES[0]) else 0.0


func _facing_right(picture: String) -> float:
	return PI / 4 if _picture_path(picture).begins_with(PICTURES[0]) else 0.0


## Fades something in as light, then lets its real colors show.
func _form(sprite: Sprite2D, seconds: float) -> void:
	sprite.modulate.a = 0.0
	var full := sprite.scale
	sprite.scale = full * 1.5
	create_tween().tween_property(sprite, "modulate:a", 1.0, seconds * 0.5)
	create_tween().tween_property(sprite, "scale", full, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_turn_real(sprite.material, seconds * 1.3)
	Effects.play(_stage, "arcane-cast", sprite.position, 1.3).z_index = sprite.z_index - 1
	await _wait(seconds)


func _turn_real(light: ShaderMaterial, seconds: float) -> void:
	create_tween().tween_property(light, "shader_parameter/spirit", 0.12, seconds).from(1.0)


func _fade(sprite: Sprite2D, seconds: float, delay := 0.0) -> void:
	create_tween().tween_property(sprite.material, "shader_parameter/spirit", 1.0, seconds).set_delay(delay)
	var fade := create_tween()
	fade.tween_property(sprite, "modulate:a", 0.0, seconds).set_delay(delay)
	fade.tween_callback(sprite.queue_free)


## Something flies from one spot to another, with a light around it and copies trailing
## behind. It starts slowly, so it can be seen before it's gone.
func fly(effect: String, from: Vector2, to: Vector2, speed: float, size: float, tone: Color) -> void:
	var bolt := Effects.play(_stage, effect, from, size, 6.0)
	bolt.sprite_frames.set_animation_loop("default", true)
	bolt.rotation = (to - from).angle()
	bolt.flip_v = to.x < from.x
	await send(bolt, to, speed, tone)


## The same for a picture that's there already.
func send(bolt: Node2D, to: Vector2, speed: float, tone: Color) -> void:
	bolt.add_child(Trail.new(_stage, tone, 0.35))
	var light := WishArt.soft_light(tone, 40)
	light.modulate.a = 0.55
	bolt.add_child(light)
	var flight := create_tween()
	flight.tween_property(bolt, "position", to, bolt.position.distance_to(to) / speed).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await flight.finished
	bolt.queue_free()


func _slide(who: Fighter, to: Vector2, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(who, "position", to, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await tween.finished


## A light that swells and fades, to show where something is about to happen.
func glow(at: Vector2, tone: Color, reach: int, strength: float, seconds: float) -> void:
	var light := WishArt.soft_light(tone, reach)
	light.position = at
	light.z_index = 18
	_stage.add_child(light)
	var swell := light.create_tween()
	swell.tween_property(light, "modulate:a", strength, seconds)
	swell.tween_property(light, "modulate:a", 0.0, seconds)
	swell.tween_callback(light.queue_free)


## The dark spot under something that's on its way down.
func cast_shadow(at: Vector2, reach: float) -> Node2D:
	var shadow := Node2D.new()
	shadow.position = at
	shadow.draw.connect(func() -> void:
		shadow.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.28))
		shadow.draw_circle(Vector2.ZERO, reach, Color(0, 0, 0, 0.5)))
	_stage.add_child(shadow)
	_stage.move_child(shadow, _shade.get_index() + 1)
	return shadow


func fade_out(thing: CanvasItem, seconds: float, delay := 0.0) -> void:
	var fade := thing.create_tween()
	fade.tween_property(thing, "modulate:a", 0.0, seconds).set_delay(delay)
	fade.tween_callback(thing.queue_free)


## Golden wings that beat slowly, and fold into light when they're done.
func _wing_beat() -> SpriteFrames:
	var sheet: Texture2D = load("res://assets/effects/angelic-wings.png")
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for part: Array in [["beat", [2, 3, 4, 3], 7.0], ["fold", [5, 6, 7, 8, 9, 10, 11], 12.0]]:
		frames.add_animation(part[0])
		frames.set_animation_loop(part[0], part[0] == "beat")
		frames.set_animation_speed(part[0], part[2])
		for i: int in part[1]:
			var region := AtlasTexture.new()
			region.atlas = sheet
			region.region = Rect2((i % (sheet.get_width() / 96)) * 96, i / (sheet.get_width() / 96) * 64, 96, 64)
			frames.add_frame(part[0], region)
	return frames


## The color of a wish's magic.
func _tone(idea: Dictionary) -> Color:
	return Color(TYPE_GLOW[idea["types"][0]]) if not idea["types"].is_empty() else GOLD


## Puts something behind everyone, in front of the darkness.
func behind(effect: Node2D) -> void:
	effect.z_index = 0
	_stage.move_child(effect, _shade.get_index() + 1)


func blink(strength: float, tone := Color.WHITE) -> void:
	_flash.color = Color(tone.lerp(Color.WHITE, 0.25), strength)
	create_tween().tween_property(_flash, "color:a", 0.0, 0.28)


func _halo(at: Vector2, tone: Color) -> Sprite2D:
	var halo := WishArt.soft_light(tone, 90)
	halo.position = at
	_stage.add_child(halo)
	_stage.move_child(halo, _shade.get_index() + 1)
	return halo

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
