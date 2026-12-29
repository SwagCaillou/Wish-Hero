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
const GOLD := Color("ffe07a")
const NIGHT := Color(0.03, 0.02, 0.12)

const TYPE_GLOW := {
	"fire": "ff9a4a", "ice": "8fe0ff", "water": "6cb0ff", "lightning": "ffe868", "nature": "a4e86a", "earth": "e0b070",
	"wind": "c8f8e8", "holy": "fff0a0", "shadow": "b070ff", "poison": "a8f050", "arcane": "c08cff", "sharp": "b8d8ff",
	"heavy": "ffc890", "loud": "ffb0e0", "shiny": "ffe068",
}

var _stage: Node2D
var _shade := ColorRect.new()
var _flash := ColorRect.new()
var _summons: Dictionary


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


## The world goes dark, power gathers around the wizard, and the staff goes off.
func build_up(hero: Fighter, foes: Array[Fighter], strength: float) -> void:
	Sounds.play("charge", 0.0, 1.0)
	create_tween().tween_property(_shade, "color:a", 0.72, 0.35)
	for foe in foes:
		create_tween().tween_property(foe, "modulate", Color(0.45, 0.42, 0.6), 0.35)
	hero.act("wish")
	_behind(Effects.play(_stage, "magic-circle", hero.position, 1.0))
	var halo := _halo(hero.position + Vector2(8, -38))
	create_tween().tween_property(halo, "modulate:a", 0.55, 0.5)
	create_tween().tween_property(halo, "scale", Vector2.ONE * 3.2, 1.0)
	var motes := _motes(hero.position)
	await _wait(0.5)
	_behind(Effects.play(_stage, "power-up-aura", hero.position, 1.25))
	Effects.play(_stage, "overcharge-aura", hero.position + Vector2(4, 0), 1.2)
	await _wait(0.5)

	motes.emitting = false
	var orb := hero.position + Vector2(54, -62)
	Effects.play(_stage, "super-flash-ring", orb, 1.0 + strength * 0.25)
	Sounds.play("release")
	Sounds.play("boom", -4.0)
	_blink(0.65)
	shake(5)
	create_tween().tween_property(halo, "modulate:a", 0.0, 0.5)
	create_tween().tween_callback(func() -> void:
		halo.queue_free()
		motes.queue_free()).set_delay(1.2)
	for foe in foes:
		create_tween().tween_property(foe, "modulate", Color.WHITE, 0.25)
	create_tween().tween_property(_shade, "color:a", 0.38, 0.3)
	await _wait(0.22)


## A wish the magic can't make: the light gathers, then slips away.
func fizzle(hero: Fighter) -> void:
	Sounds.play("charge", 0.0, 1.1)
	create_tween().tween_property(_shade, "color:a", 0.55, 0.3)
	hero.act("wish")
	await _wait(0.55)
	hero.act("idle")
	Sounds.play("fizzle")
	Effects.play(_stage, "craft-fail-puff", hero.position + Vector2(36, -70))
	calm()


## Lifts the darkness again.
func calm() -> void:
	create_tween().tween_property(_shade, "color:a", 0.0, 0.4)


func deliver(idea: Dictionary, hero: Fighter, foes: Array[Fighter], hit: Callable) -> void:
	if idea["on_hero"] != "":
		Effects.play(_stage, idea["on_hero"], hero.middle() + Vector2(0, -14), 1.2)
		await _wait(0.35)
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
		_:
			await _cast(idea, foes, hit)


## Wishes that help the wizard.
func gift(idea: Dictionary, hero: Fighter) -> void:
	if idea["actor"] != "" and _can_summon(idea["actor"]):
		var party := await _appear(idea, hero.position + Vector2(74, 2))
		_play(party, "attack")
		await _wait(0.25)
		_vanish(party, 0.8)
	elif idea["picture"] != "" and _picture_path(idea["picture"]) != "":
		var picture := _picture(idea)
		picture.position = hero.position + Vector2(4, -92)
		picture.scale *= 0.9
		await _form(picture, 0.35)
		await _wait(0.2)
		create_tween().tween_property(picture, "position:y", hero.position.y - 36, 0.25)
		_fade(picture, 0.25)
		await _wait(0.2)
	Sounds.play({"shield": "shield", "mana": "arcane"}.get(idea["kind"], "heal"))
	if idea["effect"] == "campfire":
		Sounds.play("campfire")
	var spot := hero.position if Effects.stands(idea["effect"]) else hero.middle()
	Effects.play(_stage, idea["effect"], spot, 1.15, 1.8)
	await _wait(0.3)


## Plays an effect where it belongs on an enemy.
func strike_effect(effect: String, foe: Fighter, size := 1.0) -> void:
	if effect == "":
		return
	Effects.play(_stage, effect, foe.position if Effects.stands(effect) else foe.middle(), size, 1.2)


func type_sound(types: Array) -> void:
	if not types.is_empty():
		Sounds.play(types[0])


func shake(strength: float) -> void:
	var tween := create_tween()
	for i in 6:
		tween.tween_property(_stage, "position", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * (1.0 - i / 7.0), 0.035)
	tween.tween_property(_stage, "position", Vector2.ZERO, 0.035)


func _cast(idea: Dictionary, foes: Array[Fighter], hit: Callable) -> void:
	type_sound(idea["types"])
	if idea["effect"] in ["big-explosion", "meteor-strike", "toxic-explosion"]:
		Sounds.play("explosion")
	for foe in foes:
		strike_effect(idea["effect"], foe, idea["size"])
		strike_effect(idea["extra"], foe, idea["size"])
	await _wait(0.7 if idea["effect"] == "meteor-strike" else 0.42)
	_land(idea, foes, hit, 4)


## A weapon of light that cuts from the wizard to the enemy.
func _swing(idea: Dictionary, hero: Fighter, foes: Array[Fighter], hit: Callable) -> void:
	var weapon := _picture(idea)
	weapon.position = hero.position + Vector2(56, -46)
	weapon.rotation = _upright(idea["picture"]) - 0.5
	Sounds.play("draw" if "sharp" in idea["types"] else "arcane")
	await _form(weapon, 0.32)
	for foe in foes:
		var above := foe.middle() + Vector2(-foe.body_height - 16, -26)
		var back := _upright(idea["picture"]) - 1.3
		var fly := create_tween().set_parallel()
		fly.tween_property(weapon, "position", above, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fly.tween_property(weapon, "rotation", back, 0.2)
		await fly.finished
		Sounds.play("swing")
		var cut := create_tween().set_parallel()
		cut.tween_property(weapon, "rotation", back + 3.0, 0.13).set_ease(Tween.EASE_IN)
		cut.tween_property(weapon, "position", foe.middle() + Vector2(-8, 4), 0.13)
		await _wait(0.07)
		strike_effect(idea["effect"], foe, idea["size"] * 1.15)
		await _wait(0.06)
		type_sound(idea["types"])
		_land(idea, [foe], hit, 5)
		await _wait(0.16)
	_fade(weapon, 0.25)


## Spears, daggers and the like fly point first.
func _throw(idea: Dictionary, hero: Fighter, foes: Array[Fighter], hit: Callable) -> void:
	for foe in foes:
		var thing := _picture(idea)
		thing.position = hero.position + Vector2(52, -52)
		thing.rotation = _upright(idea["picture"]) + 0.6
		await _form(thing, 0.28)
		Sounds.play("swing")
		var to := foe.middle() - Vector2(12, 0)
		var aim := (to - thing.position).angle()
		var flight := create_tween().set_parallel()
		flight.tween_property(thing, "rotation", _upright(idea["picture"]) + PI / 2 + aim, 0.08)
		flight.tween_property(thing, "position", to, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		await flight.finished
		type_sound(idea["types"])
		strike_effect(idea["effect"], foe, idea["size"] * 1.15)
		_land(idea, [foe], hit, 4)
		_fade(thing, 0.3)
		await _wait(0.12)


## Bows, guns and bolts of magic: something flies from `from` to each enemy.
func _shoot(idea: Dictionary, from: Vector2, foes: Array[Fighter], hit: Callable, hero: Fighter) -> void:
	var weapon: Sprite2D = null
	var is_gun: bool = idea["muzzle"] != ""
	if idea["picture"] != "" and _picture_path(idea["picture"]) != "":
		weapon = _picture(idea)
		weapon.position = hero.position + Vector2(62, -38 if idea["picture"] != "cannon" else -22)
		weapon.rotation = _facing_right(idea["picture"])
		await _form(weapon, 0.3)
		from = weapon.position + Vector2(20, -2)
	for foe in foes:
		for shot in int(idea["shots"]):
			Sounds.play(idea["sound"] if idea["sound"] != "" else ("explosion" if idea["picture"] == "cannon" else ("gun" if is_gun else ("bow" if idea["flight"] == "arrow-flight" else "swing"))))
			if is_gun:
				Effects.play(_stage, idea["muzzle"], from + Vector2(12, 0), 1.3)
				_blink(0.18)
			if weapon:
				var rest := weapon.position
				weapon.position.x -= 6
				create_tween().tween_property(weapon, "position", rest, 0.12)
			var to := foe.middle() + Vector2(0, randf_range(-8, 8) if shot > 0 else 0.0)
			await _fly(idea["flight"], from, to, 1500.0 if is_gun else 760.0, idea["size"])
			if shot < int(idea["shots"]) - 1:
				Effects.play(_stage, "hit-spark", to)
				Sounds.play("sharp", -5.0)
		type_sound(idea["types"])
		strike_effect(idea["effect"], foe, idea["size"])
		_land(idea, [foe], hit, 6 if is_gun else 4)
	if weapon:
		_fade(weapon, 0.3)


## Breath, beams and whips reach across to the enemy.
func _beam(idea: Dictionary, foes: Array[Fighter], hit: Callable) -> void:
	type_sound(idea["types"])
	for foe in foes:
		var reach := Effects.reach(idea["effect"]) * float(idea["size"])
		Effects.play(_stage, idea["effect"], foe.middle() + Vector2(24 - reach, 0), idea["size"], 0.9)
	await _wait(0.38)
	_land(idea, foes, hit, 4)


func _drop(idea: Dictionary, foes: Array[Fighter], hit: Callable) -> void:
	var falling: Array[Sprite2D] = []
	for foe in foes:
		var thing := _picture(idea)
		thing.position = Vector2(foe.position.x, 26)
		falling.append(thing)
		_form(thing, 0.3)
	await _wait(0.42)
	Sounds.play("swing", -3.0, 0.7)
	for i in falling.size():
		create_tween().tween_property(falling[i], "position:y", foes[i].position.y - 16, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	await _wait(0.2)
	Sounds.play("heavy")
	type_sound(idea["types"])
	for i in falling.size():
		strike_effect(idea["effect"], foes[i], idea["size"])
		_fade(falling[i], 0.35, 0.3)
	_land(idea, foes, hit, 7)


func _summon(idea: Dictionary, hero: Fighter, foes: Array[Fighter], hit: Callable) -> void:
	var is_dragon: bool = idea["breath"]
	var party := await _appear(idea, hero.position + Vector2(128 if is_dragon else 84, 4))
	var data: Dictionary = _summons[idea["actor"]]
	if is_dragon:
		Sounds.play("roar", 2.0)
		_play(party, "attack")
		await _wait(0.42)
		Sounds.play("fire" if idea["effect"] in ["fire-breath", "flamethrower"] else str(idea["types"][0]), 2.0)
		# Hold the open jaws while the fire pours out.
		for body: AnimatedSprite2D in party.get_children():
			body.pause()
		var mouth := party.position + Vector2(data["mx"] - data["fx"], data["my"] - data["fy"]) * _scale_for(idea, data)
		var aim := (foes[0].middle() - mouth).angle()
		var reach := maxf(foes[-1].home.x - mouth.x + 30, 120.0) / Effects.reach(idea["effect"])
		for i in 3:
			var fire := Effects.play(_stage, idea["effect"], mouth, reach)
			fire.scale.y = clampf(reach, 1.0, 1.4) + i * 0.2
			fire.rotation = aim
			if idea["beam_tint"] != "":
				fire.modulate = Color(idea["beam_tint"])
			await _wait(0.13)
		for body: AnimatedSprite2D in party.get_children():
			body.play()
		for foe in foes:
			strike_effect(idea["extra"], foe, 1.3)
			strike_effect(idea["impact"], foe)
		type_sound(idea["types"])
		_land(idea, foes, hit, 8)
		await _wait(0.45)
	elif idea["flight"] != "":
		_play(party, "attack")
		await _wait(0.28)
		await _shoot(idea, party.position + Vector2(24, -float(data["height"]) * 0.55), foes, hit, hero)
		await _wait(0.2)
	else:
		for foe in foes:
			var near := foe.home + Vector2(-foe.body_height - float(data["height"]) * 0.42, 3)
			var dash := create_tween()
			dash.tween_property(party, "position", near, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_play(party, "attack")
			await dash.finished
			await _wait(0.16)
			type_sound(idea["types"])
			strike_effect(idea["effect"], foe, 1.15)
			_land(idea, [foe], hit, 5)
			await _wait(0.3)
	_vanish(party, 0.45)


## Calls the hit for each enemy, with the shake that goes with it.
func _land(idea: Dictionary, foes: Array, hit: Callable, strength: float) -> void:
	shake(strength * float(idea["size"]))
	for foe: Fighter in foes:
		hit.call(foe)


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
	_behind(Effects.play(_stage, "portal-summon", at, 1.1))
	await _wait(0.45)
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
		_turn_real(body.material, 0.5)
	if idea["actor"] in ["wolf", "bear", "boar", "cougar", "hyena", "demon", "brute"]:
		Sounds.play("growl")
	await _wait(0.6)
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
		frames.set_animation_speed(anim, data[anim])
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


func _fly(effect: String, from: Vector2, to: Vector2, speed: float, size: float) -> void:
	var bolt := Effects.play(_stage, effect, from, size, 5.0)
	bolt.sprite_frames.set_animation_loop("default", true)
	bolt.rotation = (to - from).angle()
	var flight := create_tween()
	flight.tween_property(bolt, "position", to, from.distance_to(to) / speed)
	await flight.finished
	bolt.queue_free()


func _behind(effect: AnimatedSprite2D) -> void:
	effect.z_index = 0
	_stage.move_child(effect, _shade.get_index() + 1)


func _blink(strength: float) -> void:
	_flash.color.a = strength
	create_tween().tween_property(_flash, "color:a", 0.0, 0.28)


## A soft light behind the wizard, drawn small and scaled up so it stays pixelated.
func _halo(at: Vector2) -> Sprite2D:
	var shape := GradientTexture2D.new()
	shape.width = 48
	shape.height = 48
	shape.fill = GradientTexture2D.FILL_RADIAL
	shape.fill_from = Vector2(0.5, 0.5)
	shape.fill_to = Vector2(0.5, 0.0)
	shape.gradient = Gradient.new()
	shape.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	shape.gradient.offsets = PackedFloat32Array([0.0, 0.3, 0.55, 0.8, 0.97])
	shape.gradient.colors = PackedColorArray([Color(1, 0.92, 0.62, 0.7), Color(0.86, 0.66, 1, 0.5), Color(0.62, 0.4, 1, 0.32), Color(0.42, 0.28, 0.9, 0.16), Color(0, 0, 0, 0)])
	var halo := Sprite2D.new()
	halo.texture = shape
	halo.position = at
	halo.modulate.a = 0.0
	halo.scale = Vector2.ONE * 1.4
	halo.material = CanvasItemMaterial.new()
	halo.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_stage.add_child(halo)
	_stage.move_child(halo, _shade.get_index() + 1)
	return halo


func _motes(at: Vector2) -> CPUParticles2D:
	var motes := CPUParticles2D.new()
	motes.position = at
	motes.amount = 40
	motes.lifetime = 0.9
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(38, 6)
	motes.direction = Vector2.UP
	motes.spread = 12
	motes.gravity = Vector2(0, -130)
	motes.initial_velocity_min = 20
	motes.initial_velocity_max = 70
	motes.scale_amount_min = 1
	motes.scale_amount_max = 2.4
	motes.color_ramp = Gradient.new()
	motes.color_ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	motes.color_ramp.colors = PackedColorArray([Color("fff2b8"), Color("c9a0ff"), Color(0.5, 0.35, 1, 0)])
	motes.z_index = 18
	_stage.add_child(motes)
	return motes


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
