class_name Fighter
extends Node2D
## Anyone standing in a battle: the hero or an enemy. The node sits at their feet.

const FLASH := "shader_type canvas_item; uniform float flash = 0.0; void fragment() { COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash); }"

var id := ""
var title := ""
var max_hp := 1
var hp := 1
var damage := 0
var weak: Array = []
var resist: Array = []
var block := 0
var burn := 0
var poison := 0
var stunned := false
## True for the turn before a slam, so the player can react.
var winding_up := false:
	set(value):
		winding_up = value
		queue_redraw()
var turns := 0
var data := {}
## Where they stand when nothing is happening.
var home := Vector2.ZERO
var is_hero := false
var targeted := false:
	set(value):
		targeted = value
		queue_redraw()
## Rough middle of the body, for effects and numbers.
var body_height := 30.0
var sprite := AnimatedSprite2D.new()


## `data` keys: title, hp, damage, weak, resist, art (folder), cell, feet, height, anims.
func setup(fighter_id: String, info: Dictionary) -> void:
	id = fighter_id
	data = info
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
		frames.set_animation_speed(anim, speed)
		frames.set_animation_loop(anim, anim == "idle")
		for i in int(sheet.get_width() / cell.x):
			var region := AtlasTexture.new()
			region.atlas = sheet
			region.region = Rect2(Vector2(i * cell.x, 0), cell)
			frames.add_frame(anim, region)
	sprite.sprite_frames = frames
	sprite.centered = false
	sprite.offset = -Vector2(data["feet"])
	var material_ := ShaderMaterial.new()
	material_.shader = Shader.new()
	material_.shader.code = FLASH
	sprite.material = material_
	sprite.self_modulate = Color(data.get("tint", "ffffff"))
	add_child(sprite)
	sprite.play("idle")
	sprite.animation_finished.connect(_on_animation_finished)


func alive() -> bool:
	return hp > 0


func middle() -> Vector2:
	return position + Vector2(0, -body_height)


func act(anim: String) -> void:
	sprite.play(anim)


## Takes damage after shields and returns how much got through.
func take_hit(amount: int) -> int:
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


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, body_height * 0.85, Color(0, 0, 0, 0.28))
	draw_set_transform(Vector2.ZERO)
	if is_hero or not alive():
		return
	draw_rect(Rect2(-19, 8, 38, 5), Color("0f0c18"))
	draw_rect(Rect2(-18, 9, 36, 3), Color("3a2030"))
	draw_rect(Rect2(-18, 9, 36.0 * hp / max_hp, 3), Color("d64444"))
	var x := 22.0
	for status in [[burn, "ff9c34"], [poison, "9cc454"], [int(stunned), "ffd83c"]]:
		if status[0] > 0:
			draw_rect(Rect2(x - 1, 8, 5, 5), Color("0f0c18"))
			draw_rect(Rect2(x, 9, 3, 3), Color(status[1]))
			x += 6
	var top := -body_height * 2 - 12
	if winding_up:
		draw_rect(Rect2(11, top - 5, 6, 13), Color("1a0e1c"))
		draw_rect(Rect2(13, top - 4, 2, 7), Color("ff6a4c"))
		draw_rect(Rect2(13, top + 5, 2, 2), Color("ff6a4c"))
	if targeted:
		draw_colored_polygon(PackedVector2Array([Vector2(-6, top - 1), Vector2(6, top - 1), Vector2(0, top + 7)]), Color("1a0e1c"))
		draw_colored_polygon(PackedVector2Array([Vector2(-4, top), Vector2(4, top), Vector2(0, top + 5)]), Color("ffd83c"))
