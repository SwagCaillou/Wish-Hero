class_name SpeechBubble
extends Control
## What an enemy says out loud, over its head, or beside it when it's too tall. It goes away
## by itself. Who says what is in data/voices.json; battle.gd decides when.

const WIDTH := 126.0
const PAPER := Color("f6f0e2")
const INK := Color("1c1220")
## Letters appear this fast, per second.
const PACE := 42.0

var _foe: Fighter
var _words := Label.new()
var _age := 0.0
var _lasts := 0.0
## Which side the tail is on: under the bubble, or at its right.
var _beside := false
## How far to the left of them it ends then: clear of the symbol next to the head.
var _apart := 40.0
var _at := Vector2.ZERO


func _init(foe: Fighter, words: String) -> void:
	_foe = foe
	mouse_filter = MOUSE_FILTER_IGNORE
	_words.text = FitText.lines(words, WIDTH)
	_words.add_theme_color_override("font_color", INK)
	_words.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.visible_characters = 0
	_words.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_words)
	_lasts = words.length() / PACE + 1.6 + words.length() * 0.03
	_beside = foe.body_height * 2 > 90
	if foe.data.has("hint"):
		_apart = maxf(_apart, 8.0 - foe.hint_spot().x)
	_at = foe.home


func _ready() -> void:
	# Measured from the words themselves, because the label only counts the letters it shows.
	size = Vector2(ceilf(FitText.width(_words.text)) + 14, _words.text.count("\n") * 12 + 21)
	_words.position = Vector2(7, 3)
	_words.size = size - Vector2(14, 9)


func _process(delta: float) -> void:
	_age += delta
	_words.visible_characters = int(_age * PACE)
	modulate.a = clampf((_lasts - _age) / 0.3, 0.0, 1.0)
	if _age > _lasts:
		queue_free()
		return
	if is_instance_valid(_foe) and _foe.is_inside_tree() and _foe.alive():
		_at = _foe.get_global_transform_with_canvas() * Vector2.ZERO
	var view := get_viewport_rect().size
	var edge: float = ScreenScale.safe_margin().x + 3
	var tall := _foe.body_height * 2 if is_instance_valid(_foe) else 60.0
	var spot := _at + (Vector2(-size.x - _apart, -tall * 0.78) if _beside else Vector2(-size.x / 2 - 8, -tall - size.y - 22))
	position = Vector2(clampf(spot.x, edge, view.x - edge - size.x), maxf(spot.y, 44)).round()
	queue_redraw()


func _draw() -> void:
	# A box with its corners cut off, and a tail towards whoever speaks.
	var box := Rect2(Vector2.ZERO, size)
	for layer: Array in [[box.grow(1), INK], [box, PAPER]]:
		draw_rect(Rect2(layer[0].position + Vector2(2, 0), layer[0].size - Vector2(4, 0)), layer[1])
		draw_rect(Rect2(layer[0].position + Vector2(0, 2), layer[0].size - Vector2(0, 4)), layer[1])
		draw_rect(Rect2(layer[0].position + Vector2(1, 1), layer[0].size - Vector2(2, 2)), layer[1])
	for step in 5:
		var long := 5 - step
		if _beside:
			draw_rect(Rect2(size.x + step, roundf(size.y * 0.45) - long / 2 - 1, 1, long + 2), INK)
			draw_rect(Rect2(size.x + step - 1, roundf(size.y * 0.45) - long / 2, 1, long), PAPER)
		else:
			var x := roundf(clampf(_at.x - position.x - 6, 10, size.x - 12))
			draw_rect(Rect2(x - 1, size.y + step, long + 2, 1), INK)
			draw_rect(Rect2(x, size.y + step - 1, long, 1), PAPER)
