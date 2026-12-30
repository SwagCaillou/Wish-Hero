class_name BigWords
extends Node2D
## Big letters in the style of WISH!, for moments such as a boss's name. The letters are made
## by plan/art-tools/bigletters.cs.

const PICTURE := preload("res://assets/ui/big_letters.png")
const LOOK := preload("res://assets/shaders/wish_word.gdshader")
## How wide each letter is, from A to Z.
const WIDTHS := [12, 11, 11, 11, 10, 10, 11, 11, 4, 9, 11, 9, 15, 12, 12, 11, 13, 11, 11, 11, 11, 12, 17, 12, 12, 10]
const CELL := 24
const GAP := 2
const SPACE := 7

## How wide all of it is.
var wide := 0

var _letters: Array[Sprite2D] = []


## colors: from dark to light, like the word WISH!.
func _init(text: String, colors: Array) -> void:
	z_index = 35
	text = text.to_upper()
	wide = width(text)
	var x := -wide / 2.0
	for i in text.length():
		var n := text.unicode_at(i) - 65
		if n < 0 or n >= WIDTHS.size():
			x += SPACE
			continue
		var letter := Sprite2D.new()
		letter.texture = AtlasTexture.new()
		letter.texture.atlas = PICTURE
		letter.texture.region = Rect2(n * CELL, 0, CELL, CELL)
		letter.material = ShaderMaterial.new()
		letter.material.shader = LOOK
		letter.material.set_shader_parameter("flash", 0.0)
		for tone in 3:
			letter.material.set_shader_parameter(["low", "mid", "high"][tone], colors[tone])
		# Each letter is in the middle of its cell.
		letter.position = Vector2(floorf(x) + CELL / 2.0 - floorf((CELL - WIDTHS[n]) / 2.0), 0)
		x += WIDTHS[n] + GAP
		_letters.append(letter)
		add_child(letter)
	hide()


static func width(text: String) -> int:
	var total := -GAP
	for i in text.length():
		var n := text.to_upper().unicode_at(i) - 65
		total += SPACE if n < 0 or n >= WIDTHS.size() else int(WIDTHS[n]) + GAP
	return total


## All of it is there at once, and lands with a jolt.
func slam() -> void:
	show()
	for letter in _letters:
		create_tween().tween_property(letter.material, "shader_parameter/flash", 0.0, 0.3).from(1.0)
	scale = Vector2.ONE * 1.5
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## The letters go out one after another, from the first to the last.
func leave() -> void:
	for i in _letters.size():
		create_tween().tween_property(_letters[i], "modulate:a", 0.0, 0.16).set_delay(i * 0.025)
	create_tween().tween_callback(queue_free).set_delay(_letters.size() * 0.025 + 0.2)
