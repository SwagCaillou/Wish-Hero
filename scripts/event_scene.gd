class_name EventScene
extends Control
## A place the wizard comes to on the way: a campfire, the merchant's cart, a shrine in the
## woods. It fills the screen, with the words and the choices underneath.
##
##   var scene := EventScene.new("camp", "A quiet campfire")
##   add_child(scene)
##   var picked: int = await scene.ask("How will you spend the night?", ["Rest", "Study"])
##
## The things in it are drawn by plan/art-tools/scenery.cs.

signal picked(index: int)

const ART := "res://assets/scenes/"
const SUMMONS := "res://data/summons.json"
## How dark the forest is around each place.
const NIGHT := {
	"camp": Color(0.30, 0.33, 0.52), "shop": Color(0.36, 0.38, 0.54), "loot": Color(0.42, 0.48, 0.56), "spring": Color(0.36, 0.52, 0.56),
	"traveler": Color(0.40, 0.45, 0.60), "ring": Color(0.33, 0.32, 0.54), "cache": Color(0.44, 0.50, 0.52), "stone": Color(0.36, 0.41, 0.56),
	"lights": Color(0.22, 0.28, 0.46), "shrine": Color(0.32, 0.26, 0.40), "bridge": Color(0.27, 0.33, 0.48), "nest": Color(0.52, 0.60, 0.58), "mirror": Color(0.34, 0.42, 0.58),
	"grove_charm": Color(0.60, 0.62, 0.50), "grove_spring": Color(0.56, 0.64, 0.54), "grove_altar": Color(0.60, 0.60, 0.52), "grove_rune": Color(0.56, 0.60, 0.56),
}

var place := ""

var _title := ""
var _stage := Node2D.new()
var _panel := PanelContainer.new()
var _text := Label.new()
var _buttons := HBoxContainer.new()
var _bars := VBoxContainer.new()
var _hp := StatBar.new("HP", Color("d64444"))
var _mana := StatBar.new("MP", Color("4c88dc"))
var _wish := StatBar.new("WISH", Color("e0a024"))
var _log := BattleLog.new()
var _hero := Fighter.new()
## Lights that never stand quite still: [sprite, how bright, how fast, how much it flickers].
var _lights: Array = []
## Things that drift: [node, where it belongs, how far, how fast].
var _drifters: Array = []
var _pulses: Array[CanvasItem] = []
var _chest: Sprite2D
var _time := randf() * 10.0
var _view := Vector2.ZERO
## Where the ground is, and the middle of what's to see.
var _ground := 0.0
var _middle := 0.0


func _init(where: String, title: String) -> void:
	place = where
	_title = title
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func _ready() -> void:
	_view = get_viewport_rect().size
	var margin: Vector2 = ScreenScale.safe_margin()
	_ground = _view.y - margin.y - 98
	_middle = roundf(_view.x / 2)
	add_child(_stage)
	_draw_forest()
	_hero.is_hero = true
	_hero.setup("hero", Roster.HERO)
	_hero.position = Vector2(_middle - 72, _ground + 4)
	_hero.modulate = Color(0.86, 0.88, 0.98)
	_stage.add_child(_hero)
	match place:
		"camp":
			_camp()
		"shop":
			_merchant()
		"loot":
			_loot()
		"spring":
			_spring()
		"traveler":
			_traveler()
		"ring":
			_ring()
		"cache":
			_cache()
		"stone":
			_stone()
		"lights":
			_wisps()
		"shrine":
			_shrine()
		"bridge":
			_bridge()
		"nest":
			_nest()
		"mirror":
			_mirror()
		"grove_charm", "grove_spring", "grove_altar", "grove_rune":
			_grove(place.trim_prefix("grove_"))
	_build_panel(margin)


func _process(delta: float) -> void:
	_time += delta
	for light: Array in _lights:
		light[0].modulate.a = light[1] * (1.0 - light[3] * (0.5 + 0.25 * sin(_time * light[2]) + 0.25 * sin(_time * light[2] * 1.7 + 1.0)))
	for drifter: Array in _drifters:
		drifter[0].position = (drifter[1] + Vector2(sin(_time * drifter[3] + drifter[1].x), cos(_time * drifter[3] * 1.3 + drifter[1].x) * 0.6) * drifter[2]).round()
	for thing in _pulses:
		thing.modulate.a = 0.55 + 0.45 * sin(_time * 1.8)


## Shows some words and waits for one of the choices.
func ask(text: String, choices: Array) -> int:
	_text.text = FitText.lines(text, _panel.size.x - 40)
	for old in _buttons.get_children():
		_buttons.remove_child(old)
		old.queue_free()
	for i in choices.size():
		var button := Button.new()
		button.text = choices[i]
		button.theme_type_variation = &"GoldButton"
		button.focus_mode = FOCUS_NONE
		button.custom_minimum_size = Vector2(maxf(112 if choices.size() < 4 else 92, FitText.width(choices[i]) + 22), 27)
		button.pressed.connect(func() -> void:
			Sounds.play("tap")
			picked.emit(i))
		_buttons.add_child(button)
	_show_numbers()
	var asked := Time.get_ticks_msec()
	var choice: int = await picked
	for button: Button in _buttons.get_children():
		button.disabled = true
	_log.note("- %s: %s Could pick: %s. Picked after %.0f s: %s" % [_title, text, "; ".join(choices), (Time.get_ticks_msec() - asked) / 1000.0, choices[choice]])
	return choice


## Whether it's waiting for a choice right now.
func is_asking() -> bool:
	return _buttons.get_child_count() > 0 and not _buttons.get_child(0).disabled


## What a choice does to the wizard, for everyone to see. gains can have hp, mana and charge.
func react(gains: Dictionary) -> void:
	_show_numbers()
	if gains.get("hp", 0) > 0:
		Effects.play(_stage, "holy-heal", _hero.position)
	elif gains.get("hp", 0) < 0:
		_hero.act("hurt")
		_hero.jolt(Vector2(-6, 0))
	if gains.get("mana", 0) > 0:
		Effects.play(_stage, "mana-pickup", _hero.middle())
	if gains.get("charge", 0.0) > 0.0:
		Effects.play(_stage, "magic-motes", _hero.middle() + Vector2(0, -14), 1.0, 1.6)
		Sounds.play("arcane")
	if _chest and gains.get("opened", false):
		_chest.texture = load(ART + "chest_open.png")
		_chest.offset.y = -_chest.texture.get_height() / 2.0
		Effects.play(_stage, "chest-open", _chest.position + Vector2(0, -16))
		Sounds.play("treasure")


func _show_numbers() -> void:
	_hp.show_value(Run.hp, Run.max_hp())
	_mana.show_value(Run.mana, Run.max_mana())
	_wish.show_value(Run.charge, 1.0, "FULL" if Run.charge >= 1.0 else "%d%%" % int(Run.charge * 100))


func _build_panel(margin: Vector2) -> void:
	var heading := Label.new()
	heading.text = _title
	heading.add_theme_font_size_override("font_size", 20)
	heading.add_theme_color_override("font_color", Color("ffd83c"))
	heading.add_theme_constant_override("shadow_offset_x", 2)
	heading.add_theme_constant_override("shadow_offset_y", 2)
	add_child(heading)
	heading.position = Vector2(roundf(_middle - FitText.width(_title, 20) / 2), 7)
	_bars.add_theme_constant_override("separation", 1)
	for bar: StatBar in [_hp, _mana, _wish]:
		bar.custom_minimum_size = Vector2(80, 12)
		_bars.add_child(bar)
	add_child(_bars)
	_bars.position = Vector2(margin.x + 6, 6)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.size_flags_vertical = SIZE_EXPAND_FILL
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 6)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	column.add_child(_text)
	column.add_child(_buttons)
	_panel.add_child(column)
	add_child(_panel)
	_panel.position = Vector2(margin.x + 4, _view.y - margin.y - 82)
	_panel.size = Vector2(_view.x - margin.x * 2 - 8, 78)
	_show_numbers()


# --- The places ---

func _draw_forest() -> void:
	var forest := _picture(Battle.PRIVATE_BACKDROP if ResourceLoader.exists(Battle.PRIVATE_BACKDROP) else "res://assets/backgrounds/forest.png")
	forest.centered = false
	forest.position = Vector2(floorf((_view.x - forest.texture.get_width()) / 2), _ground - 214)
	forest.modulate = NIGHT.get(place, Color(0.4, 0.45, 0.6))
	# What's below the picture is under the panel.
	var below := ColorRect.new()
	below.color = Color("0c1618")
	below.position = Vector2(0, _ground + 60)
	below.size = Vector2(_view.x, 120)
	_stage.add_child(below)
	_stage.move_child(below, 0)


func _camp() -> void:
	var fire := Vector2(_middle + 22, _ground + 6)
	_put("log", Vector2(_middle + 88, _ground + 5), Color(0.72, 0.6, 0.6))
	_effect("campfire", fire, 1.0)
	_effect("rising-embers", fire + Vector2(0, -34), 1.0)
	_light(fire + Vector2(0, -14), Color("ff9a3c"), 120, 0.75, 11.0, 0.35)
	_light(fire + Vector2(0, -14), Color("ffd080"), 40, 0.7, 14.0, 0.4)
	_hero.modulate = Color(1.0, 0.86, 0.74)
	_hero.position.x = _middle - 52


func _merchant() -> void:
	var cart := Vector2(_middle + 78, _ground + 6)
	_put("cart", cart, Color(0.86, 0.8, 0.82))
	# What's for sale lies on the counter.
	var wares := ["potion", "tea", "smoke", "oak", "star", "crown"]
	for i in wares.size():
		var ware := _picture(Wares.ICONS + wares[i] + ".png")
		ware.position = (cart + Vector2(-40 + i * 16, -44)).round()
		ware.scale = Vector2.ONE * 0.8
		ware.modulate = Color(0.9, 0.86, 0.86)
	_actor("alchemist", cart + Vector2(-86, 1), Color(0.95, 0.9, 0.92), true)
	_light(cart + Vector2(59, -61), Color("ffb84c"), 90, 0.75, 5.0, 0.18)
	_light(cart + Vector2(-6, -52), Color("ffb84c"), 60, 0.4, 5.0, 0.18)
	_hero.position.x = _middle - 92


func _loot() -> void:
	var spot := Vector2(_middle + 56, _ground + 6)
	_put("log", spot + Vector2(52, -5), Color(0.66, 0.68, 0.7))
	_chest = _put("chest", spot, Color(0.92, 0.9, 0.88))
	_light(spot + Vector2(0, -14), Color("ffd060"), 60, 0.35, 2.4, 0.4)
	_effect("treasure-glint", spot + Vector2(15, -24), 1.0)


func _spring() -> void:
	var spot := Vector2(_middle + 54, _ground - 6)
	_put("mushroom_2", spot + Vector2(-52, 1), Color(0.7, 0.85, 0.9))
	_put("mushroom_1", spot + Vector2(56, 3), Color(0.7, 0.85, 0.9))
	_effect("healing-spring", spot, 1.0)
	_effect("lotus-bloom", spot + Vector2(24, 4), 1.0, true)
	_light(spot + Vector2(0, -8), Color("5cf0d0"), 90, 0.6, 1.6, 0.35)
	_effect("fireflies", spot + Vector2(-20, -50), 1.0)


func _traveler() -> void:
	var spot := Vector2(_middle + 56, _ground + 4)
	# Without his legs, and behind the log, he sits on it.
	_actor("mage", spot + Vector2(0, -6), Color(0.7, 0.74, 0.86), true, 26)
	_put("log", spot + Vector2(0, 4), Color(0.72, 0.74, 0.82))
	_light(spot + Vector2(0, -40), Color("8fa8e0"), 60, 0.3, 1.2, 0.3)
	_mist(0.42)


func _ring() -> void:
	var spot := Vector2(_middle + 58, _ground - 12)
	for i in 11:
		var way := i * TAU / 11 + 0.3
		var at := spot + Vector2(cos(way) * 56, sin(way) * 15)
		var cap := _put(["mushroom_1", "mushroom_2", "mushroom_3"][i % 3], at + Vector2(0, 8), Color(0.86, 0.84, 1.0).darkened(0.18 - sin(way) * 0.18))
		cap.z_index = 1 if sin(way) > 0 else 0
	_light(spot + Vector2(0, -10), Color("b08cff"), 90, 0.6, 1.5, 0.35)
	for i in 2:
		_effect("fairy-motes", spot + Vector2(-20 + i * 36, -26 - i * 14), 1.0)
	_effect("magic-motes", spot + Vector2(0, -16), 1.0)


func _cache() -> void:
	var spot := Vector2(_middle + 52, _ground + 8)
	_put("log", spot + Vector2(34, -5), Color(0.7, 0.72, 0.72))
	_put("satchel", spot, Color(0.95, 0.92, 0.9))
	_put("mushroom_2", spot + Vector2(-28, 1), Color(0.75, 0.75, 0.8))
	_light(spot + Vector2(0, -12), Color("ffcf8a"), 60, 0.3, 1.4, 0.3)


func _stone() -> void:
	var spot := Vector2(_middle + 58, _ground + 9)
	_put("stone", spot, Color(0.82, 0.88, 0.98))
	var runes := _put("stone_runes", spot, Color.WHITE)
	runes.material = CanvasItemMaterial.new()
	runes.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_pulses.append(runes)
	_light(spot + Vector2(0, -48), Color("ffd880"), 60, 0.4, 1.8, 0.7)
	_effect("prayer-motes", spot + Vector2(4, -50), 1.0)
	_mist(0.3)


func _wisps() -> void:
	for i in 5:
		var at := Vector2(_middle + [-8, 38, 74, 112, 148][i], _ground + [-46, -20, -62, -34, -72][i])
		var far: float = [0.8, 1.0, 0.75, 1.0, 0.7][i]
		var wisp := Effects.play(_stage, "ghost-wisp", at, 1.0, 600.0)
		wisp.z_index = 0
		wisp.modulate = Color(far, far, 1.0, far)
		_drifters.append([wisp, at, 9.0, 0.7 + i * 0.13])
		var glow := _light(at, Color("6cb8ff"), 60, 0.55 * far, 2.0 + i * 0.3, 0.35)
		_drifters.append([glow, at, 9.0, 0.7 + i * 0.13])
	_hero.modulate = Color(0.66, 0.78, 1.0)
	_mist(0.35)


func _shrine() -> void:
	var spot := Vector2(_middle + 58, _ground + 9)
	_put("statue", spot, Color(0.80, 0.76, 0.86))
	_light(spot + Vector2(0, -42), Color("e04a5c"), 60, 0.6, 1.7, 0.45)
	_light(spot + Vector2(0, -30), Color("8a3cc0"), 90, 0.35, 1.1, 0.3)
	_effect("rising-embers", spot + Vector2(0, -64), 1.0)
	_mist(0.3)


func _bridge() -> void:
	var spot := Vector2(_middle + 88, _ground + 15)
	# Black water and blacker shadow under the arch, and somebody in it.
	var dark := ColorRect.new()
	dark.color = Color("05090d")
	dark.position = spot + Vector2(-54, -46)
	dark.size = Vector2(108, 48)
	_stage.add_child(dark)
	var water := _put("pond", spot + Vector2(0, 14), Color(0.7, 0.8, 0.9))
	water.scale = Vector2(0.62, 0.5)
	_stage.add_child(Eyes.new(spot + Vector2(-6, -22)))
	_light(spot + Vector2(-2, -21), Color("ffc93c"), 34, 0.45, 1.3, 0.3)
	_put("bridge", spot, Color(0.62, 0.68, 0.8))
	_hero.position = Vector2(_middle - 104, _ground + 6)
	_mist(0.4)


func _nest() -> void:
	var spot := Vector2(_middle + 44, _ground + 10)
	_put("nest", spot, Color(0.96, 0.95, 0.92))
	_put("mushroom_1", spot + Vector2(58, -2), Color(0.85, 0.85, 0.85))
	_light(spot + Vector2(0, -12), Color("fff0b0"), 60, 0.42, 1.5, 0.3)
	_effect("treasure-glint", spot + Vector2(15, -16), 1.0)
	_effect("pollen-drift", spot + Vector2(-26, -50), 1.0)


## The wizard looks into still water, and somebody looks back.
func _mirror() -> void:
	_hero.position = Vector2(_middle, _ground - 22)
	var water := _put("pond", Vector2(_middle, _ground + 25), Color(0.95, 1.0, 1.05))
	water.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var twin := Fighter.new()
	twin.is_hero = true
	twin.setup("hero", Roster.HERO)
	twin.bare = true
	twin.scale = Vector2(1, -0.62)
	twin.position = Vector2(0, -25)
	twin.modulate = Color(0.55, 0.78, 1.0, 0.72)
	water.add_child(twin)
	_put("pond_edge", Vector2(_middle, _ground + 34), Color(0.75, 0.85, 0.85))
	_light(Vector2(_middle, _ground + 2), Color("7cc4ff"), 90, 0.4, 1.3, 0.3)
	_effect("fireflies", Vector2(_middle + 70, _ground - 40), 1.0)


## The place behind the ancient tree. Nowhere else in the forest is the light this warm.
func _grove(prize: String) -> void:
	var spot := Vector2(_middle + 56, _ground + 7)
	_light(spot + Vector2(0, -30), Color("ffd87a"), 120, 0.75, 1.3, 0.22)
	match prize:
		"charm":
			_chest = _put("chest", spot, Color(1.0, 0.97, 0.9))
			_effect("treasure-glint", spot + Vector2(15, -24), 1.0)
		"spring":
			_effect("healing-spring", spot + Vector2(-2, -12), 1.0)
			_effect("lotus-bloom", spot + Vector2(24, -8), 1.0, true)
		"altar":
			_put("statue", spot, Color(1.0, 0.95, 0.82))
			_effect("prayer-motes", spot + Vector2(0, -56), 1.0)
		"rune":
			_put("stone", spot, Color(0.98, 0.95, 0.88))
			var runes := _put("stone_runes", spot, Color.WHITE)
			runes.material = CanvasItemMaterial.new()
			runes.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			_pulses.append(runes)
			_effect("magic-motes", spot + Vector2(0, -46), 1.0)
	_put("mushroom_1", spot + Vector2(-40, 1), Color(0.98, 0.95, 0.85))
	_put("mushroom_3", spot + Vector2(50, 2), Color(0.98, 0.95, 0.85))
	_light(spot + Vector2(-78, -66), Color("ffe9a8"), 90, 0.4, 0.8, 0.3)
	_effect("fireflies", spot + Vector2(-34, -52), 1.0)
	_effect("pollen-drift", spot + Vector2(26, -60), 1.0)
	_hero.modulate = Color(1.0, 0.96, 0.88)


# --- What they're made of ---

func _picture(path: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(path)
	_stage.add_child(sprite)
	return sprite


## One of the drawn things, standing on a spot.
func _put(thing: String, foot: Vector2, tone: Color) -> Sprite2D:
	var sprite := _picture(ART + thing + ".png")
	sprite.offset = Vector2(0, -sprite.texture.get_height() / 2.0)
	sprite.position = foot.round()
	sprite.modulate = tone
	return sprite


## An effect that goes on as long as the scene does. once_grown: stays as it is at its best.
func _effect(effect: String, at: Vector2, size_: float, once_grown := false) -> AnimatedSprite2D:
	var sprite := Effects.play(_stage, effect, at.round(), size_, 600.0)
	sprite.z_index = 0
	if once_grown:
		sprite.animation_finished.disconnect(sprite.queue_free)
		sprite.frame = 7
		sprite.pause()
	return sprite


func _light(at: Vector2, tone: Color, reach: int, strength: float, speed: float, flicker: float) -> Sprite2D:
	var light := WishArt.soft_light(tone, reach)
	light.position = at
	_stage.add_child(light)
	_lights.append([light, strength, speed, flicker])
	return light


## Someone from the list of creatures, standing around. turned: looking to the left. unseen:
## how much of their legs to leave out.
func _actor(actor: String, foot: Vector2, tone: Color, turned: bool, unseen := 0) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SUMMONS))[actor]
	var body := AnimatedSprite2D.new()
	body.sprite_frames = SpriteFrames.new()
	body.sprite_frames.set_animation_speed("default", float(data["idle"]) * 0.8)
	var sheet: Texture2D = load(data["art"] + "/idle.png")
	for i in int(sheet.get_width() / float(data["w"])):
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(i * float(data["w"]), 0, data["w"], float(data["fy"]) - unseen if unseen > 0 else data["h"])
		body.sprite_frames.add_frame("default", frame)
	body.centered = false
	body.flip_h = turned
	body.offset = Vector2(float(data["fx"]) - float(data["w"]) if turned else -float(data["fx"]), unseen - float(data["fy"]))
	body.position = foot.round()
	body.modulate = tone
	_stage.add_child(body)
	body.play()


func _mist(strength: float) -> void:
	for i in ceili(_view.x / 160.0) + 2:
		for side: int in [1, -1]:
			var bank := Effects.play(_stage, "fog-bank", Vector2(i * 160.0 - 40, _ground - 4 + (-26 if side == 1 else 26)), 1.0, 600.0)
			bank.scale.y = side
			bank.z_index = 0
			bank.modulate = Color(0.55, 0.65, 0.85, strength)


## Two yellow eyes that blink now and then.
class Eyes extends Node2D:
	var _wait := 2.0
	var _shut := 0.0

	func _init(at: Vector2) -> void:
		position = at.round()

	func _process(delta: float) -> void:
		_wait -= delta
		_shut -= delta
		if _wait < 0.0:
			_wait = randf_range(1.8, 4.5)
			_shut = 0.14
		queue_redraw()

	func _draw() -> void:
		for side: int in [-1, 1]:
			var middle := Vector2(side * 6, 0)
			if _shut > 0.0:
				draw_rect(Rect2(middle - Vector2(3, 0), Vector2(6, 1)), Color("8a6a1c"))
				continue
			draw_rect(Rect2(middle - Vector2(3, 1), Vector2(6, 3)), Color("ffb42c"))
			draw_rect(Rect2(middle - Vector2(2, 2), Vector2(4, 5)), Color("ffd84c"))
			draw_rect(Rect2(middle - Vector2(0, 2), Vector2(1, 5)), Color("1c1004"))
