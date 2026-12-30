class_name WishArt
extends RefCounted
## The wish book with sparkles around it. The wish buttons in battle and on the
## map both draw it.

## Where the sparkles sit around the book, and how far their points reach.
const SPARKLES := [[Vector2(13, -9), 4], [Vector2(-13, 5), 3], [Vector2(-11, -8), 2], [Vector2(11, 7), 2], [Vector2(4, -12), 1], [Vector2(-5, 11), 1]]
const GOLD := Color("ffd85a")
const LIGHT := Color("fffbe6")

static var _on: Texture2D
static var _off: Texture2D
## Soft lights are slow to paint, so each is painted once.
static var _lights := {}


## Draws the book with its middle at a spot. While a wish is ready it floats a
## little and the sparkles come and go.
static func draw(on: CanvasItem, middle: Vector2, ready_now: bool, time: float) -> void:
	if _on == null:
		_on = load("res://assets/ui/wish_book.png")
		_off = load("res://assets/ui/wish_book_off.png")
	var book := _on if ready_now else _off
	var at := (middle - book.get_size() / 2).round()
	if ready_now:
		at.y += roundf(sin(time * 2.4))
	on.draw_texture(book, at)
	if not ready_now:
		return
	for i in SPARKLES.size():
		sparkle(on, middle + SPARKLES[i][0], SPARKLES[i][1], 0.5 + 0.5 * sin(time * 2.6 + i * 2.1))


## A soft light, unlit until its modulate says so. It's drawn at the game's own pixel size, in
## many fine steps, so it neither blurs nor breaks into rings.
static func soft_light(tone: Color, reach: int) -> Sprite2D:
	var lit := Sprite2D.new()
	lit.modulate.a = 0.0
	lit.material = CanvasItemMaterial.new()
	lit.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var known := "%s %d" % [tone.to_html(), reach]
	if _lights.has(known):
		lit.texture = _lights[known]
		return lit
	# Only the top left quarter is worked out; the others are the same, turned over.
	var picture := Image.create(reach, reach, false, Image.FORMAT_RGBA8)
	# A wide light needs finer steps, or its edge shows.
	var steps := 14.0 if reach <= 90 else 40.0
	for y in reach:
		for x in reach:
			var far := Vector2(x - reach + 0.5, y - reach + 0.5).length() / reach
			if far < 1.0:
				var light := pow(1.0 - far, 2.4)
				# A fine checker between steps hides the edges.
				light = floorf(light * steps + (0.5 if (x + y) % 2 == 0 else 0.0)) / steps
				picture.set_pixel(x, y, Color(tone.lerp(Color.WHITE, clampf(light * 1.3 - 0.45, 0.0, 0.8)), light))
	var whole := Image.create(reach * 2, reach * 2, false, Image.FORMAT_RGBA8)
	for turn in 4:
		whole.blit_rect(picture, Rect2i(0, 0, reach, reach), [Vector2i.ZERO, Vector2i(reach, 0), Vector2i(reach, reach), Vector2i(0, reach)][turn])
		if turn % 2 == 0:
			picture.flip_x()
		else:
			picture.flip_y()
	lit.texture = ImageTexture.create_from_image(whole)
	_lights[known] = lit.texture
	return lit


## A star with four points that grows and fades with `strength` (0 to 1).
static func sparkle(on: CanvasItem, at: Vector2, points: int, strength: float) -> void:
	if strength < 0.12:
		return
	at = at.round()
	var reach := ceili(points * strength)
	for step in range(1, reach + 1):
		var color := Color(GOLD.lerp(LIGHT, 1.0 - step / float(points + 1)), strength * (1.15 - 0.75 * step / float(points + 1)))
		for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			on.draw_rect(Rect2(at + way * step, Vector2.ONE), color)
	if points > 2:
		for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			on.draw_rect(Rect2(at + way, Vector2.ONE), Color(GOLD, strength * 0.8))
	on.draw_rect(Rect2(at, Vector2.ONE), Color(LIGHT, minf(1.0, strength * 1.4)))
