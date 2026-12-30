class_name VolumeDial
extends Control
## A row of little bars, from quiet to loud. Tap one or drag along them; left of the first
## one is off.

signal changed(amount: float)

const BARS := 10
const FIRST := 72.0
const STEP := 11.0

var label := ""
## From 0 to 1.
var amount := 1.0


func _init(what: String, now: float) -> void:
	label = what
	amount = now
	custom_minimum_size = Vector2(FIRST + BARS * STEP + 30, 22)


func _gui_input(event: InputEvent) -> void:
	var touches: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT)
	if touches:
		var wanted := clampi(ceili((event.position.x - FIRST) / STEP), 0, BARS) / float(BARS)
		if not is_equal_approx(wanted, amount):
			amount = wanted
			queue_redraw()
			changed.emit(amount)


func _draw() -> void:
	var font := get_theme_default_font()
	draw_string(font, Vector2(2, 15), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	var lit := roundi(amount * BARS)
	for i in BARS:
		var tall := 5 + i
		draw_rect(Rect2(FIRST + i * STEP, 18 - tall, 8, tall), Color("ffd83c") if i < lit else Color("4a3a68"))
	draw_string(font, Vector2(FIRST + BARS * STEP + 4, 15), "Off" if lit == 0 else str(lit), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("a898c8"))