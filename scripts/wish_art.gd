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
