class_name MainButton
extends Button
## A big button in the battle menu: what it is, and under that what it does.

var title := ""
var lines: Array = []


func _init(name_: String, about: Array) -> void:
	title = name_
	lines = about
	focus_mode = FOCUS_NONE


func _draw() -> void:
	var font := get_theme_default_font()
	var sunk := 1.0 if button_pressed else 0.0
	# The words sit together in the middle, a little apart from the name.
	var y := roundf((size.y - (10 + lines.size() * 11)) / 2) + 7 + sunk
	_write(font, title, y, Color.WHITE if not disabled else Color("9e94b2"))
	for i in lines.size():
		_write(font, lines[i], y + 12 + i * 11, Color("cbb8f4") if not disabled else Color("7d7490"))


func _write(font: Font, words: String, y: float, ink: Color) -> void:
	var at := Vector2(roundf((size.x - FitText.width(words)) / 2), y)
	draw_string(font, at + Vector2.ONE, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("1a0e2c", 0.7))
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ink)