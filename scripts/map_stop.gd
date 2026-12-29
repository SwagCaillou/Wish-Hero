class_name MapStop
extends BaseButton
## One stop on the map. The states are "next" (glowing, you can go there), "past",
## "lost" (no longer reachable) and "ahead".

const TOUCH := 38.0
const BOSS_TOUCH := 54.0

var stop: Dictionary
var state := "ahead":
	set(value):
		state = value
		queue_redraw()

var _time := randf() * TAU


func _init(which: Dictionary) -> void:
	stop = which
	size = Vector2.ONE * (BOSS_TOUCH if stop["kind"] == "boss" else TOUCH)
	focus_mode = FOCUS_NONE


func _process(delta: float) -> void:
	_time += delta
	if state == "next" or stop["kind"] == "camp":
		queue_redraw()


func _draw() -> void:
	var middle := size / 2
	var kind: String = stop["kind"]
	if kind == "blocked":
		# Nothing here says what might move it.
		var tree := MapGround.texture("ancient")
		draw_texture(tree, (middle + Vector2(-tree.get_width() / 2.0, 11 - tree.get_height())).round())
		return
	if kind == "start":
		return
	var faded := state in ["past", "lost"]
	if kind == "camp" and not faded:
		var warm := MapGround.texture("warm")
		draw_texture(warm, (middle - warm.get_size() / 2).round(), Color(1, 1, 1, 0.6 + sin(_time * 5.0) * 0.2 + sin(_time * 8.3) * 0.1))
	if state == "next":
		var ring := MapGround.texture("ring")
		var grow: float = {"mini": 1.5, "boss": 1.95}.get(kind, 1.0)
		draw_texture_rect(ring, Rect2((middle - ring.get_size() * grow / 2).round(), ring.get_size() * grow), false, Color(1, 1, 1, 0.65 + sin(_time * 4.0) * 0.35))
	if kind == "boss":
		var face := MapGround.texture("boss_" + stop["group"][0])
		draw_texture(face, (middle - face.get_size() / 2).round())
	elif kind != "clear":
		var disc := MapGround.texture("stop_%s%s" % [kind, "_dim" if faded else ""])
		draw_texture(disc, (middle - disc.get_size() / 2).round())
	if state == "past":
		var check := MapGround.texture("check")
		draw_texture(check, (middle - check.get_size() / 2).round())
