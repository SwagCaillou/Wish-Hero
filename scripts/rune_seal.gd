class_name RuneSeal
extends Node2D
## The glowing circle of runes behind the wizard. It's part of the world, so everyone stands in
## front of it. It lights up along its edge when it's the player's turn, and stays faint while
## anyone acts. The picture comes from plan/art-tools/rune_seal.gd.

const PICTURE := preload("res://assets/ui/rune_seal.png")
const LOOK := preload("res://assets/shaders/rune_seal.gdshader")
const DARK := 0.42
## All the way around, and a little past it.
const LIT := 1.15

var _circle := Sprite2D.new()
var _shade := 0.0:
	set(value):
		_shade = value
		queue_redraw()
var _tween: Tween


func _init() -> void:
	_circle.texture = PICTURE
	_circle.material = ShaderMaterial.new()
	_circle.material.shader = LOOK
	_circle.material.set_shader_parameter("front", 0.0)
	_circle.material.set_shader_parameter("faint", 0.0)
	add_child(_circle)


## Turns along with the menu on it.
func spin(places: float) -> void:
	_circle.material.set_shader_parameter("spin", deg_to_rad(places * RuneRing.APART))


func shine(on: bool) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(self, "_shade", DARK if on else 0.0, 0.3)
	var look := _circle.material
	_tween.tween_property(look, "shader_parameter/front", LIT if on else 0.0, 0.45 if on else 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if on:
		_tween.tween_property(look, "shader_parameter/faint", 0.22, 0.45)


func _draw() -> void:
	if _shade > 0.0:
		var view := get_viewport_rect().size
		# On a phone the circle stands further in, so the darkest part is wider there.
		var more := maxf(position.x - 50, 0) + 12
		draw_rect(Rect2(-position.x - 12, -position.y - 12, more, view.y + 24), Color(0.03, 0.02, 0.08, _shade))
		draw_texture_rect(RuneArt.shade(230), Rect2(-position.x - 12 + more, -position.y - 12, 230, view.y + 24), true, Color(1, 1, 1, _shade))
