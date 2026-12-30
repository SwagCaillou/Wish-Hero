class_name TipNote
extends PanelContainer
## A short note the first time something new comes up. One at a time, gone after a while or
## with a tap, and never shown again.
##
## Tips never give away what players should find out themselves: combos, what clears a blocked
## path, or which enemy fears what.

const TIPS := {
	"map": "Tap a glowing stop to walk there. Drag the map to look ahead.",
	"elite": "Skulls are hard fights, but they pay better.",
	"weakness": "Every enemy fears something. The way it looks is a hint.",
	"hint": "The symbol over an enemy hints at what it does next.",
	"slam": "A big blow is coming. Defend to take only half of it.",
	"mana": "Low on mana? Your staff and defending bring some back.",
	"weak_wish": "You can wish now, but a full bar makes a wish far stronger.",
	"full_wish": "Your bar is full. A wish made now has all its power.",
}
const WIDTH := 176.0

## Returns where the middle of the note's upper edge belongs, given its size.
var place: Callable

var _words := Label.new()
var _fade: Tween
var _shown_at := 0


func _init(where: Callable) -> void:
	place = where
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("ecdcb0")
	paper.border_color = Color("5a3a1e")
	paper.set_border_width_all(1)
	paper.shadow_color = Color(0.05, 0.03, 0.08, 0.55)
	paper.shadow_size = 2
	paper.anti_aliasing = false
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		paper.set_content_margin(side, 7)
	paper.content_margin_top = 4
	paper.content_margin_bottom = 5
	add_theme_stylebox_override("panel", paper)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	var title := Label.new()
	title.text = "Tip"
	for label: Array in [[title, "a03a20"], [_words, "38240f"]]:
		label[0].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label[0].add_theme_color_override("font_color", Color(label[1]))
		label[0].add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
		column.add_child(label[0])
	add_child(column)


## Shows a tip, unless it has been shown before or another one is still there. Then it can
## come back another time.
func offer(tip: String) -> void:
	if visible or not Progress.first_time(tip):
		return
	_words.text = FitText.lines(TIPS[tip], WIDTH)
	reset_size()
	show()
	_shown_at = Time.get_ticks_msec()
	Sounds.play("page", -4.0)
	modulate.a = 0.0
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 1.0, 0.25)
	_fade.tween_interval(4.0 + TIPS[tip].length() * 0.06)
	_fade.tween_callback(leave)


func leave() -> void:
	if not visible:
		return
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 0.0, 0.25)
	_fade.tween_callback(hide)


func _input(event: InputEvent) -> void:
	if visible and event is InputEventMouseButton and event.pressed and Time.get_ticks_msec() - _shown_at > 700:
		leave()


func _process(_delta: float) -> void:
	if visible:
		var spot: Vector2 = place.call(size)
		var edge: float = ScreenScale.safe_margin().x + 3
		position = Vector2(clampf(spot.x - size.x / 2, edge, get_viewport_rect().size.x - edge - size.x), spot.y).round()
