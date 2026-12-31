class_name Fighter
extends Node2D
## Anyone standing in a battle: the hero or an enemy. The node sits at their feet.

## Loaded for good, because a picture that's only drawn turns white once it's let go.
const STATUS := {
	"burn": preload("res://assets/ui/status_burn.png"), "poison": preload("res://assets/ui/status_poison.png"),
	"stun": preload("res://assets/ui/status_stun.png"), "shield": preload("res://assets/ui/status_shield.png"),
	"wet": preload("res://assets/ui/status_wet.png"), "chill": preload("res://assets/ui/status_chill.png"),
	"guard": preload("res://assets/ui/status_guard.png"), "web": preload("res://assets/ui/status_web.png"),
	"hex": preload("res://assets/ui/status_hex.png"), "power": preload("res://assets/ui/status_power.png"),
}
const PLANS := {
	"attack": preload("res://assets/ui/plan_attack.png"), "slam": preload("res://assets/ui/plan_slam.png"), "guard": preload("res://assets/ui/plan_guard.png"),
	"trick": preload("res://assets/ui/plan_trick.png"), "unknown": preload("res://assets/ui/plan_unknown.png"),
}
## For the wizard: the same flash, and the color of his robes.
const ROBES := preload("res://assets/shaders/robes.gdshader")
const FLASH := "shader_type canvas_item; uniform float flash = 0.0; void fragment() { COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash); }"

var id := ""
var title := ""
var max_hp := 1
var hp := 1
var damage := 0
var weak: Array = []
var resist: Array = []
## Damage the shield still stops.
var block := 0:
	set(value):
		block = value
		queue_redraw()
## How many more turns each of these lasts.
var burn := 0:
	set(value):
		burn = value
		queue_redraw()
var poison := 0:
	set(value):
		poison = value
		queue_redraw()
## Left by water and ice. They do nothing alone, but see Roster.COMBOS.
var wet := 0:
	set(value):
		wet = value
		queue_redraw()
var chill := 0:
	set(value):
		chill = value
		queue_redraw()
## Bracing for the next blows.
var guarding := false:
	set(value):
		guarding = value
		queue_redraw()
## How often a combo has frozen them in this battle. Each time it gets harder.
var frozen := 0
var stunned := false:
	set(value):
		stunned = value
		queue_redraw()
## What an enemy will do next, from Roster.MOVES, and whether the player gets to see it.
var plan := "":
	set(value):
		plan = value
		queue_redraw()
var plan_hidden := false
## Its shield is up already: guarding happens before the player acts, see Battle._raise_guards.
var on_guard := false
## The moves it made last, newest first.
var past: Array[String] = []
## Rage from a rally: each adds a little to every blow.
var power := 0:
	set(value):
		power = value
		queue_redraw()
## On the wizard: a weaker staff, and costlier spells.
var web := 0:
	set(value):
		web = value
		queue_redraw()
## What vines squeeze out of them every turn while they're tangled up.
var grip := 0
var hex := 0:
	set(value):
		hex = value
		queue_redraw()
var data := {}
## Where they stand when nothing is happening.
var home := Vector2.ZERO
var is_hero := false
## In the air, and how sure they are to dodge what comes, up to 1. 0 on the ground.
var aloft := 0.0:
	set(value):
		aloft = value
		queue_redraw()
## Hides the health bar and symbols, for a boss's entrance.
var bare := false:
	set(value):
		bare = value
		queue_redraw()
var targeted := false:
	set(value):
		targeted = value
		queue_redraw()
## Busy attacking. The health bar and the symbols stay out of the way until they're home.
var is_away := false:
	set(value):
		is_away = value
		queue_redraw()
## Half of how tall they are: the middle of the body, for effects and numbers.
var body_height := 30.0
var sprite := AnimatedSprite2D.new()
## Draws the status symbols, in front of the body.
var _badges := Node2D.new()
## Where a blow has thrown the picture, and the move that brings it back.
var _thrown := Vector2.ZERO
var _throw: Tween
var _turned := false
## Health as it was a moment ago, sinking towards what's left.
var _seen_hp := 0.0


## `data` keys: title, hp, damage, weak, resist, art (folder), cell, feet, height, anims, private.
func setup(fighter_id: String, info: Dictionary) -> void:
	id = fighter_id
	data = info
	# Art that can't be shared publicly takes over wherever it's there.
	if info.has("private") and ResourceLoader.exists(info["private"]["art"] + "/idle.png"):
		data = info.merged(info["private"], true)
	title = data["title"]
	max_hp = data["hp"]
	hp = max_hp
	damage = data.get("damage", 0)
	weak = data.get("weak", [])
	resist = data.get("resist", [])
	body_height = data["height"] * 0.5

	var cell: Vector2 = data["cell"]
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim: String in data["anims"]:
		var speed: float = data["anims"][anim]
		var sheet: Texture2D = load("%s/%s.png" % [data["art"], anim])
		frames.add_animation(anim)
		frames.set_animation_speed(anim, speed if anim == "idle" else speed / Battle.PACE)
		frames.set_animation_loop(anim, anim in ["idle", "walk"])
		for i in int(sheet.get_width() / cell.x):
			var region := AtlasTexture.new()
			region.atlas = sheet
			region.region = Rect2(Vector2(i * cell.x, 0), cell)
			frames.add_frame(anim, region)
	sprite.sprite_frames = frames
	sprite.centered = false
	sprite.offset = -Vector2(data["feet"])
	var material_ := ShaderMaterial.new()
	if is_hero:
		material_.shader = ROBES
	else:
		material_.shader = Shader.new()
		material_.shader.code = FLASH
	sprite.material = material_
	dress()
	sprite.self_modulate = Color(data.get("tint", "ffffff"))
	add_child(sprite)
	add_child(_badges)
	_badges.draw.connect(_draw_statuses)
	draw.connect(_badges.queue_redraw)
	sprite.play("idle")
	sprite.animation_finished.connect(_on_animation_finished)


## Puts on the robes chosen in the Sanctum.
func dress() -> void:
	if is_hero:
		Sanctum.dye(sprite.material)


func alive() -> bool:
	return hp > 0


func middle() -> Vector2:
	return position + sprite.position + Vector2(0, -body_height)


## Where the stars of a stun circle. On someone with a crown of leaves that's lower than the
## very top.
func brow() -> float:
	return float(data.get("crown", 0.0)) - body_height * 2


## Where the hint at the next move goes: over the head, or beside it on someone tall, whose
## head reaches the buttons.
func hint_spot() -> Vector2:
	return data.get("hint", Vector2(-21, -body_height * 2 - 15))


func act(anim: String) -> void:
	sprite.play(anim)


## Holds one picture of a move, such as a club raised high.
func pose(anim: String, frame: int) -> void:
	sprite.play(anim)
	sprite.frame = frame
	sprite.pause()


func has_move(anim: String) -> bool:
	return sprite.sprite_frames.has_animation(anim)


## How the battle's story tells one of their moves, after their name.
func does(move: String) -> String:
	return data.get("does", {}).get(move, Roster.MOVES[move]["does"])


## Turns to look the other way, on the spot where they stand.
func turn(around: bool) -> void:
	_turned = around
	sprite.flip_h = around
	_seat()


## A blow throws them this way and they come back. Up as well, when it's a big one.
func jolt(away: Vector2, seconds := 0.34) -> void:
	if _throw:
		_throw.kill()
	_throw = create_tween()
	if away.y < 0.0:
		# Up in an arc, and down with a little bounce.
		_throw.tween_method(func(part: float) -> void: _fling(Vector2(away.x * minf(part * 2.0, 1.0), away.y * 4.0 * part * (1.0 - part))), 0.0, 1.0, seconds * 1.5)
		_throw.tween_method(func(part: float) -> void: _fling(Vector2(away.x, away.y * 0.6 * part * (1.0 - part))), 0.0, 1.0, seconds * 0.5)
	else:
		_throw.tween_method(func(part: float) -> void: _fling(away * part), 0.0, 1.0, seconds * 0.2)
	_throw.tween_method(func(part: float) -> void: _fling(Vector2(away.x * part, 0)), 1.0, 0.0, seconds * 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _fling(to: Vector2) -> void:
	_thrown = to.round()
	_seat()


## Puts the picture where the feet are, whichever way it looks.
func _seat() -> void:
	var feet: Vector2 = data["feet"]
	sprite.offset = Vector2(feet.x - data["cell"].x if _turned else -feet.x, -feet.y) + _thrown


## Takes damage after shields and returns how much got through.
func take_hit(amount: int) -> int:
	_seen_hp = maxf(_seen_hp, hp)
	var blocked := mini(block, amount)
	block -= blocked
	var dealt := mini(amount - blocked, hp)
	hp -= dealt
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void: sprite.material.set_shader_parameter("flash", v), 0.9, 0.0, 0.25)
	if hp <= 0:
		targeted = false
		sprite.play("defeat" if is_hero else "death")
		if not is_hero:
			create_tween().tween_property(self, "modulate:a", 0.0, 0.5).set_delay(0.9)
	elif dealt > 0:
		sprite.play("hurt" if is_hero else "hit")
	queue_redraw()
	return dealt


func heal(amount: int) -> int:
	var healed := mini(amount, max_hp - hp)
	hp += healed
	queue_redraw()
	return healed


func _on_animation_finished() -> void:
	if alive():
		sprite.play("idle")


## What's affecting them, as [symbol, number]: the turns left, or for a shield the damage
## it still stops.
func statuses() -> Array:
	return [["burn", burn], ["poison", poison], ["wet", wet], ["chill", chill], ["stun", int(stunned)], ["web", web], ["hex", hex], ["power", power], ["guard", int(guarding)], ["shield", block]].filter(func(status: Array) -> bool: return status[1] > 0)


func _draw() -> void:
	if aloft > 0.0 and not is_hero:
		return  # An enemy that has leapt out of sight.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.28))
	# Smaller and fainter under someone who has left the ground.
	draw_circle(Vector2.ZERO, body_height * (0.85 if aloft <= 0.0 else 0.5), Color(0, 0, 0, 0.28 if aloft <= 0.0 else 0.16))
	draw_set_transform(Vector2.ZERO)
	if is_hero or bare or is_away or not alive():
		return
	_draw_health()


## An enemy's health bar at its feet, with the numbers on it. What a blow just took stays
## pale for a moment.
func _draw_health() -> void:
	var wide := _bar_width()
	var bar := Rect2(-wide / 2.0, 5, wide, 9)
	draw_rect(bar, Color("0f0c18"))
	var room := Rect2(bar.position + Vector2.ONE, bar.size - Vector2(2, 2))
	draw_rect(room, Color("3a1a26"))
	draw_rect(Rect2(room.position, Vector2(roundf(room.size.x * clampf(_seen_hp / max_hp, 0.0, 1.0)), room.size.y)), Color("f0c8a0"))
	var left := Vector2(ceilf(room.size.x * hp / max_hp), room.size.y)
	draw_rect(Rect2(room.position, left), Color("c83c3c"))
	draw_rect(Rect2(room.position, Vector2(left.x, 1)), Color("ec7c6c"))
	var font := ThemeDB.get_project_theme().default_font
	var words := "%d/%d" % [hp, max_hp]
	var at := Vector2(-roundf(FitText.width(words) / 2.0), bar.position.y + 8)
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_string(font, at + side, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("2a0e18"))
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)


## Wide enough for the numbers at full health, so it never changes size.
func _bar_width() -> int:
	return maxi(38, ceili(FitText.width("%d/%d" % [max_hp, max_hp]) / 2.0) * 2 + 6)


## Where every symbol goes, as [picture, spot, name, number]. An enemy's statuses are beside
## its health bar, two in a row and then upwards. The wizard's are behind him, one over another.
func _placed() -> Array:
	var placed := []
	if bare or is_away or (aloft > 0.0 and not is_hero):
		return placed
	var found := statuses() if alive() else []
	var at := Vector2.ZERO
	for i in found.size():
		if is_hero:
			at = Vector2(-44, -13 - i * 13)
		elif i % 2 == 0:
			at = Vector2(_bar_width() / 2 + 3, 5 - i / 2 * 12)
		var symbol: Texture2D = STATUS[found[i][0]]
		placed.append([symbol, at - Vector2(0, symbol.get_height() - 11), found[i][0], found[i][1]])
		at.x += symbol.get_width() + 10
	if plan != "" and alive() and not stunned:
		var hint: String = "unknown" if plan_hidden else Roster.MOVES[plan]["plan"]
		placed.append([PLANS[hint], hint_spot(), "plan_" + hint, 0])
	return placed


## For SymbolTip: the area of each symbol on the screen, and what to say about it.
func symbols() -> Array:
	return _placed().map(func(symbol: Array) -> Array:
		var room := Vector2(9 if symbol[3] > 0 else 0, 0)
		return [get_global_transform_with_canvas() * Rect2(symbol[1], symbol[0].get_size() + room)] + SymbolTip.about(self, symbol[2], symbol[3]))


func _draw_statuses() -> void:
	for symbol: Array in _placed():
		_badges.draw_texture(symbol[0], symbol[1])
		if symbol[3] > 0:
			_number(str(symbol[3]), symbol[1] + Vector2(symbol[0].get_width() + 1, symbol[0].get_height() - 2))
	if stunned and alive():
		_draw_daze()

## A ring of stars circling the head for as long as they can't act.
func _draw_daze() -> void:
	var wide := clampf(body_height * 0.6, 14.0, 26.0)
	var middle := Vector2(0, brow() + 2)
	var spot := func(turn: float) -> Vector2: return (middle + Vector2(cos(turn) * wide, sin(turn) * wide * 0.32)).round()
	for shade: Array in [[Vector2(3, 3), "140c1c"], [Vector2.ONE, "ffc03c"]]:
		for i in 64:
			_badges.draw_rect(Rect2(spot.call(i * TAU / 64) - (shade[0] / 2).floor(), shade[0]), Color(shade[1]))
	for i in 3:
		var turn := Time.get_ticks_msec() / 450.0 + i * TAU / 3
		var star: Vector2 = spot.call(turn)
		for rim: int in [1, 0]:
			var ink := Color("140c1c") if rim == 1 else Color("fff0a0")
			# From the tips inwards: long and thin, then short and thick.
			for part: Vector2 in [Vector2(4, 0), Vector2(0, 4), Vector2(2, 1), Vector2(1, 2)]:
				var reach := part + Vector2(rim, rim)
				_badges.draw_rect(Rect2(star - reach, reach * 2 + Vector2.ONE), ink)

func _process(delta: float) -> void:
	if stunned:
		_badges.queue_redraw()
	if _seen_hp > hp:
		_seen_hp = maxf(_seen_hp - max_hp * delta * 0.7, hp)
		queue_redraw()


## A small white number with a dark edge, so it can be read on any ground.
func _number(text: String, at: Vector2) -> void:
	var font := ThemeDB.get_project_theme().default_font
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2.ONE]:
		_badges.draw_string(font, at + side, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("140c1c"))
	_badges.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
