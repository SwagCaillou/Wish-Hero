class_name WishOrb
extends BaseButton
## The big star on the map. Its ring fills with the wish bar, and it glows once
## there's enough for a wish.

const RADIUS := 19.0
const SEGMENTS := 60

var charge := 0.0:
	set(value):
		charge = value
		queue_redraw()
var is_ready := false

var _time := 0.0


func _init() -> void:
	size = Vector2(56, 60)
	focus_mode = FOCUS_NONE


func _process(delta: float) -> void:
	_time += delta
	if is_ready:
		queue_redraw()


func _draw() -> void:
	var middle := Vector2(size.x / 2, 26)
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	if is_ready:
		var glow := MapGround.texture("orb_glow")
		draw_texture(glow, (middle - glow.get_size() / 2).round(), Color(1, 1, 1, 0.55 + pulse * 0.45))
	var orb := MapGround.texture("orb_on" if is_ready else "orb_off")
	draw_texture(orb, (middle - orb.get_size() / 2).round())
	for i in SEGMENTS:
		var way := Vector2.from_angle(i * TAU / SEGMENTS - PI / 2)
		var lit := i < roundi(charge * SEGMENTS)
		draw_rect(Rect2((middle + way * RADIUS - Vector2.ONE).round(), Vector2(3, 3)), Color("ffcf48") if lit else Color("33284a"))
		if lit:
			draw_rect(Rect2((middle + way * (RADIUS + 1)).round(), Vector2.ONE), Color("fff2a8"))
	if is_ready:
		for i in 5:
			var twinkle := sin(_time * 3.0 + i * 1.9)
			if twinkle > 0.2:
				var at := (middle + Vector2.from_angle(i * 1.26 + 0.4) * (27 + i % 2 * 4)).round()
				draw_rect(Rect2(at - Vector2(1, 0), Vector2(3, 1)), Color(1, 0.95, 0.6, twinkle))
				draw_rect(Rect2(at - Vector2(0, 1), Vector2(1, 3)), Color(1, 1, 1, twinkle))
	var font := get_theme_default_font()
	var width := font.get_string_size("Wish", HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var left := roundf(middle.x - width / 2)
	draw_rect(Rect2(left - 4, middle.y + 22, width + 8, 11), Color("140c1c"))
	draw_string(font, Vector2(left, middle.y + 31), "Wish", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("ffe27a") if is_ready else Color("9a90ae"))
