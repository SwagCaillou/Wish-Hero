class_name MapStop
extends BaseButton
## One stop on the map. The states are "next" (glowing, you can go there), "past",
## "lost" (no longer reachable) and "ahead".

const TOUCH := 38.0
const BOSS_TOUCH := 46.0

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
	if state == "next" or stop["kind"] in ["camp", "grove"]:
		queue_redraw()


func _draw() -> void:
	var middle := size / 2
	var kind: String = stop["kind"]
	if kind == "start":
		return
	var faded := state in ["past", "lost"]
	if kind == "camp" and not faded:
		var warm := MapGround.texture("warm")
		draw_texture(warm, (middle - warm.get_size() / 2).round(), Color(1, 1, 1, 0.6 + sin(_time * 5.0) * 0.2 + sin(_time * 8.3) * 0.1))
	if kind == "grove" and not faded:
		var glow := MapGround.texture("warm")
		for twice in 2:
			draw_texture(glow, (middle - glow.get_size() / 2).round(), Color(1.0, 1.0, 0.7, 0.85 + sin(_time * 1.6) * 0.15))
	if state == "next" and not stop.get("barred", false):
		var ring := MapGround.texture("ring")
		var grow := 1.5 if kind in ["mini", "boss"] else 1.0
		draw_texture_rect(ring, Rect2((middle - ring.get_size() * grow / 2).round(), ring.get_size() * grow), false, Color(1, 1, 1, 0.65 + sin(_time * 4.0) * 0.35))
	if kind == "boss":
		var face := MapGround.texture("boss_" + stop["group"][0])
		draw_texture(face, (middle - face.get_size() / 2).round())
	elif kind != "clear":
		var disc := MapGround.texture("stop_%s%s" % [kind, "_dim" if faded else ""])
		draw_texture(disc, (middle - disc.get_size() / 2).round())
	if kind == "grove" and not faded:
		for i in 3:
			WishArt.sparkle(self, middle + [Vector2(9, -10), Vector2(13, 5), Vector2(-3, -14)][i], 2 + i % 2, sin(_time * 2.2 + i * 2.1))
	if state == "past":
		var check := MapGround.texture("check")
		draw_texture(check, (middle - check.get_size() / 2).round())
