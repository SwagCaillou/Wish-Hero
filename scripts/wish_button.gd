class_name WishButton
extends Button
## The button that opens the wish box: a spellbook that floats and sparkles when a wish
## is ready. It only shines at full power; before that it's dimmer and says so.

var _time := 0.0
var _full := true


func _init(full := true) -> void:
	_full = full
	theme_type_variation = &"GoldButton" if full else &""
	alignment = HORIZONTAL_ALIGNMENT_CENTER
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	if not disabled:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var ready_now := not disabled
	var pulse := 0.5 + 0.5 * sin(_time * 4.0) if ready_now else 0.0
	var middle := Vector2(roundf(size.x / 2), roundf(size.y / 2) - 5)
	if ready_now and _full:
		for ring in 3:
			var glow := Color(WishArt.GOLD, (0.5 - ring * 0.15) * (0.45 + pulse * 0.55))
			draw_rect(Rect2(Vector2.ZERO, size).grow(ring + 1), glow, false, 1.0)
		# Light behind the book.
		for ring in 4:
			draw_circle(middle, 15.0 - ring * 3, Color(WishArt.LIGHT, 0.10 + pulse * 0.07))
	WishArt.draw(self, middle, ready_now, _time)
	var font := get_theme_default_font()
	var words := "Full power" if _full and ready_now else ("Weak wish" if ready_now else "Wish")
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	draw_string(font, Vector2(roundf((size.x - width) / 2), middle.y + 18), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("29140a") if ready_now and _full else Color("f0dcae") if ready_now else Color("9e94b2"))
