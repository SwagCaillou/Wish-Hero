class_name WishInput
extends LineEdit
## The wish box. Words the magic understands take on a color as you type, and the rest
## of the word it expects appears faintly after the cursor.

## The player tapped the faint word.
signal ghost_tapped

const COLORS := {
	# Describing words, then wishes from common to legendary.
	"known": Color("8fe0b0"),
	"rank1": Color("c4cad6"),
	"rank2": Color("5cb4ff"),
	"rank3": Color("c98aff"),
	"rank4": Color("ffcf48"),
	"used": Color("8a84a0"),
	"not_here": Color("ff8a7a"),
}
const GHOST := Color("4a80b8")
const SIZE := 10

var _marks: Array = []
var _ghost := ""


func _ready() -> void:
	# The box draws its own colored text, so the built-in text is see-through.
	for state in ["font_color", "font_selected_color", "font_uneditable_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)


## marks: [start, length, state] for each stretch of text with a color.
func show_marks(marks: Array, ghost: String) -> void:
	_marks = marks
	_ghost = ghost
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if _ghost != "" and event is InputEventMouseButton and event.pressed and event.position.x > _start().x + _width(text) + 2:
		ghost_tapped.emit()
		accept_event()


func _draw() -> void:
	if text == "":
		return
	var font := get_theme_font("font")
	var at := _start()
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color.WHITE)
	for mark: Array in _marks:
		var word := text.substr(mark[0], mark[1])
		var x := at.x + _width(text.left(mark[0]))
		# Cover the white letters exactly, since the pixel font has hard edges.
		draw_string(font, Vector2(x, at.y), word, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, COLORS[mark[2]])
		if mark[2] in ["used", "not_here"]:
			draw_rect(Rect2(x, at.y - 3, _width(word) - 1, 1), COLORS[mark[2]])
	if _ghost != "":
		draw_string(font, at + Vector2(_width(text), 0), _ghost, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, GHOST)


func _start() -> Vector2:
	var box := get_theme_stylebox("normal")
	var font := get_theme_font("font")
	var room := size.y - box.get_minimum_size().y
	return Vector2(box.get_offset().x, box.get_offset().y + roundf((room - font.get_height(SIZE)) / 2) + font.get_ascent(SIZE))


func _width(part: String) -> float:
	return get_theme_font("font").get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
