class_name WishButton
extends Button
## The button that opens the wish box: a glowing star that pulses when a wish is
## ready, so it catches the eye without any explanation.

const STAR := [
	"......w......", "......w......", ".....www.....", ".....wyw.....", "....wwyww....", "wwwwyyyyywwww", "..wwyyyyyww..",
	"...wyyyyyw...", "...wyyyyyw...", "..wwyywyyww..", "..wyww.wwyw..", ".www.....www.", ".w.........w.",
]
const LIGHT := Color("fffbe0")
const GOLD := Color("ffd83c")

var _time := 0.0


func _init() -> void:
	theme_type_variation = &"GoldButton"
	alignment = HORIZONTAL_ALIGNMENT_CENTER
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	if not disabled:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var ready_now := not disabled
	var pulse := 0.5 + 0.5 * sin(_time * 4.0) if ready_now else 0.0
	if ready_now:
		for ring in 3:
			var glow := Color(GOLD, (0.5 - ring * 0.15) * (0.45 + pulse * 0.55))
			draw_rect(Rect2(Vector2.ZERO, size).grow(ring + 1), glow, false, 1.0)
	var middle := Vector2(roundf(size.x / 2), roundf(size.y / 2) - 7)
	if ready_now:
		for ray in 8:
			var way := Vector2.from_angle(ray * PI / 4 + _time * 0.6)
			draw_rect(Rect2((middle + way * (10 + pulse * 3)).round(), Vector2.ONE * (2 if ray % 2 == 0 else 1)), Color(LIGHT, 0.4 + pulse * 0.6))
	for y in STAR.size():
		for x in STAR[y].length():
			var mark: String = STAR[y][x]
			if mark == ".":
				continue
			var spot := middle + Vector2(x - 6, y - 6)
			draw_rect(Rect2(spot + Vector2.ONE, Vector2.ONE), Color(0.3, 0.12, 0.02, 0.6))
	for y in STAR.size():
		for x in STAR[y].length():
			var mark: String = STAR[y][x]
			if mark != ".":
				var color := LIGHT if mark == "w" else GOLD.lerp(LIGHT, pulse * 0.7)
				draw_rect(Rect2(middle + Vector2(x - 6, y - 6), Vector2.ONE), color if ready_now else Color("6a6278"))
	var font := get_theme_default_font()
	var width := font.get_string_size("Wish", HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	draw_string(font, Vector2(roundf((size.x - width) / 2), middle.y + 18), "Wish", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("29140a") if ready_now else Color("9e94b2"))