class_name FootBar
extends Control
## Health or mana at the wizard's feet, like the bars of the enemies: the number is in the
## middle, and what was just lost stays pale for a moment.

const RIM := Color("120a18")
const PALE := Color("f0c8a0")

var _light: Color
var _dark: Color
var _value := 0.0
var _most := 1.0
## A shield, which stops blows before they get to the health.
var _extra := 0
## What the bar shows on its way there, and the pale part behind it.
var _shown := -1.0
var _pale := 0.0


func _init(light: Color, dark: Color, room: Vector2) -> void:
	_light = light
	_dark = dark
	size = room
	mouse_filter = MOUSE_FILTER_IGNORE


func show_value(value: float, most: float, extra := 0) -> void:
	_value = value
	_most = most
	_extra = extra
	if _shown < 0.0:
		_shown = value / most
	queue_redraw()


func text() -> String:
	return "%d/%d" % [_value, _most] + (" +%d" % _extra if _extra > 0 else "")


func _process(delta: float) -> void:
	var goal := _value / _most
	if _shown == goal and _pale <= goal:
		return
	if _shown > goal:
		_pale = maxf(_pale, _shown)
		_shown = goal
	_shown = minf(_shown + delta * 1.4, goal)
	_pale = _pale - delta * 0.6
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(1, 0, size.x - 2, size.y), RIM)
	draw_rect(Rect2(0, 1, size.x, size.y - 2), RIM)
	var inside := Rect2(1, 1, size.x - 2, size.y - 2)
	draw_rect(inside, Color("2c1c30"))
	if _pale > _shown:
		draw_rect(Rect2(1, 1, roundf(inside.size.x * minf(_pale, 1.0)), inside.size.y), PALE)
	var full := ceilf(inside.size.x * clampf(_shown, 0.0, 1.0))
	for y in int(inside.size.y):
		var ink := _light.lightened(0.35) if y == 0 else _light.lerp(_dark, roundf(y / (inside.size.y - 1.0) * 5.0) / 5.0)
		draw_rect(Rect2(1, 1 + y, full, 1), ink)
	if full > 1.0 and full < inside.size.x:
		draw_rect(Rect2(full, 1, 1, inside.size.y), Color("fff0d0"))
	var number := "%d/%d" % [_value, _most]
	var x := roundf((size.x - FitText.width(text())) / 2.0)
	var y := roundf(size.y / 2.0) + 3
	RuneArt.say(self, number, Vector2(x, y), Color.WHITE)
	if _extra > 0:
		RuneArt.say(self, "+%d" % _extra, Vector2(x + FitText.width(number + " "), y), Color("9cdcff"))
