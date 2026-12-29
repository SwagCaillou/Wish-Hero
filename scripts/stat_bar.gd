class_name StatBar
extends Control
## A small labelled bar for health, mana or wish power.

var label := ""
var color := Color.WHITE
var value := 0.0
var max_value := 1.0
## Text on the right. Empty means "value/max".
var note := ""
## Draws a notch here (0 to 1), such as where a wish becomes possible.
var notch := 0.0

var _shown := 0.0


func _init(bar_label: String, bar_color: Color) -> void:
	label = bar_label
	color = bar_color
	custom_minimum_size = Vector2(118, 12)
	mouse_filter = MOUSE_FILTER_IGNORE


func show_value(new_value: float, new_max: float, new_note := "") -> void:
	value = new_value
	max_value = new_max
	note = new_note
	create_tween().tween_method(_slide, _shown, value / max_value, 0.25)


func _slide(amount: float) -> void:
	_shown = amount
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("0f0a16"))
	var inside := Rect2(1, 1, size.x - 2, size.y - 2)
	draw_rect(inside, color.darkened(0.72))
	var fill := Rect2(inside.position, Vector2(roundf(inside.size.x * clampf(_shown, 0, 1)), inside.size.y))
	draw_rect(fill, color)
	draw_rect(Rect2(fill.position, Vector2(fill.size.x, 2)), color.lightened(0.35))
	if notch > 0.0:
		draw_rect(Rect2(roundf(size.x * notch), 1, 1, size.y - 2), Color("0f0a16"))
	var font := get_theme_default_font()
	var text := note if note != "" else "%d/%d" % [value, max_value]
	for offset in [Vector2.ONE, Vector2.ZERO]:
		var ink := Color("1a0e1c") if offset == Vector2.ONE else Color.WHITE
		draw_string(font, Vector2(4, 9) + offset, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ink)
		draw_string(font, Vector2(0, 9) + offset, text, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 4, 10, ink)
