class_name WishWord
extends Node2D
## WISH! in the air above the wizard, in the color of how rare the wish is.

const PICTURE := preload("res://assets/ui/wish_word.png")
const LOOK := preload("res://assets/shaders/wish_word.gdshader")
const WIDTHS := [17, 4, 11, 11, 5]
const CELL := Vector2(24, 24)
const GAP := 2

var _letters: Array[Sprite2D] = []
var _spots: Array[Vector2] = []
var _time := 0.0
var _resting := false
var _tone := Color.WHITE
var _sparkles := Node2D.new()


func _init(colors: Array) -> void:
	z_index = 30
	var wide: int = WIDTHS.reduce(func(sum: int, n: int) -> int: return sum + n, 0) + GAP * 4
	var x := -wide / 2.0
	for i in 5:
		var letter := Sprite2D.new()
		letter.texture = AtlasTexture.new()
		letter.texture.atlas = PICTURE
		letter.texture.region = Rect2(Vector2(i * CELL.x, 0), CELL)
		letter.material = ShaderMaterial.new()
		letter.material.shader = LOOK
		letter.material.set_shader_parameter("flash", 0.0)
		for n in 3:
			letter.material.set_shader_parameter(["low", "mid", "high"][n], colors[n])
		letter.hide()
		_spots.append(Vector2(roundf(x + WIDTHS[i] / 2.0), 0))
		x += WIDTHS[i] + GAP
		_letters.append(letter)
		add_child(letter)
	_sparkles.draw.connect(_draw_sparkles)
	add_child(_sparkles)


func _process(delta: float) -> void:
	if not _resting:
		return
	# A slow wave, in whole pixels.
	_time += delta
	_sparkles.queue_redraw()
	for i in 5:
		_letters[i].position.y = _spots[i].y + roundf(sin(_time * 5.0 - i * 0.7) * 1.1)


func _draw_sparkles() -> void:
	if _resting:
		for i in 7:
			WishArt.sparkle(_sparkles, Vector2(-33 + i * 11, [-10, 9, -12, 11, -10, 11, -9][i]), 2 + i % 2, sin(_time * 5.5 + i * 2.3))


## The whole word is there at once and lands with a jolt.
func slam() -> void:
	for i in 5:
		_letters[i].position = _spots[i]
		_letters[i].show()
		create_tween().tween_property(_letters[i].material, "shader_parameter/flash", 0.0, 0.25).from(1.0)
	scale = Vector2.ONE * 1.5
	var land := create_tween()
	land.tween_property(self, "scale", Vector2.ONE, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await land.finished
	_resting = true

## The letters turn to light and rush into the staff.
func rush_into(staff: Vector2, seconds: float) -> void:
	_resting = false
	for i in 5:
		var letter := _letters[i]
		var rush := create_tween().set_parallel()
		rush.tween_property(letter.material, "shader_parameter/flash", 1.0, 0.08)
		rush.tween_property(letter, "position", staff - position, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN).set_delay((4 - i) * 0.018)
		rush.tween_property(letter, "scale", Vector2.ONE * 0.12, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN).set_delay((4 - i) * 0.018)
	await get_tree().create_timer(seconds + 0.08).timeout
	queue_free()
