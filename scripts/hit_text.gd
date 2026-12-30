class_name HitText
extends Node2D
## The numbers and words over whoever is hit, healed or changed in a battle. They rise, stay
## long enough to read, and fade.
##
## What appears at the same moment makes one column: the name of a combo, then the number,
## then the words. It's over their head as long as there's room. Someone as tall as Old
## Bramble has none, so there it slides down in front of them. It always stays under the
## messages and the buttons, inside the edges of the screen, and off other text.

## Where something goes in its column.
enum { TITLE, NUMBER, WORDS }

const RISE := 20.0
const RISING := 1.1
const FADING := 0.35
const GAP := 2.0
## Room over the head for the stars that circle someone stunned.
const OVER_HEAD := 12.0
## How fast it makes way when the messages need more lines, in pixels per second.
const MAKING_WAY := 150.0
## More than this over one of them can't be read anyway, so the oldest go.
const MOST := 10
const EDGE := Color("140c1c")
const SIDES: Array[Vector2] = [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1)]

## Answers how far down the messages and buttons reach between a left and a right side.
var roof := func(_left: float, _right: float) -> float: return 0.0
## Everything there is to read right now: {"who", "words", "color", "size", "place", "born",
## "age", "box"}. The box is where it ends up.
var texts: Array[Dictionary] = []


func _init() -> void:
	z_index = 30


func add(who: Fighter, words: String, color: Color, size := 10, place := NUMBER) -> void:
	# Two blows in a row that set it alight say so once.
	if place == WORDS and texts.any(func(text: Dictionary) -> bool: return text["who"] == who and text["words"] == words and text["age"] < RISING):
		return
	var theirs := texts.filter(func(text: Dictionary) -> bool: return text["who"] == who)
	if theirs.size() >= MOST:
		texts.erase(theirs.reduce(func(oldest: Dictionary, text: Dictionary) -> Dictionary: return text if text["age"] > oldest["age"] else oldest))
	texts.append({"who": who, "words": words, "color": color, "size": size, "place": place, "born": Engine.get_process_frames(), "age": 0.0, "box": Rect2(Vector2.ZERO, Vector2(FitText.width(words, size), size * 0.9))})
	_line_up(who)
	queue_redraw()


## Where a text is at this moment, on its way up.
func room(text: Dictionary) -> Rect2:
	var left := 1.0 - minf(text["age"] / RISING, 1.0)
	return Rect2(text["box"].position + Vector2(0, roundf(RISE * left * left * left)), text["box"].size)


## Finds a place for everything that just appeared over someone.
func _line_up(who: Fighter) -> void:
	var now := Engine.get_process_frames()
	var is_new := func(text: Dictionary) -> bool: return text["who"] == who and text["born"] == now
	var others := texts.filter(func(text: Dictionary) -> bool: return not is_new.call(text))
	var column: Array[Dictionary] = []
	for place: int in [TITLE, NUMBER, WORDS]:
		column.append_array(texts.filter(func(text: Dictionary) -> bool: return is_new.call(text) and text["place"] == place))
	var y := who.position.y + who.sprite.position.y - who.body_height * 2 - OVER_HEAD
	for text in column:
		y -= text["box"].size.y + GAP
	var left: float = ScreenScale.safe_margin().x + 3
	var right := get_viewport_rect().size.x - left
	for text in column:
		var box: Rect2 = text["box"]
		box.position.x = roundf(clampf(who.position.x - box.size.x / 2, left, right - box.size.x))
		box.position.y = ceilf(maxf(y, roof.call(box.position.x, box.end.x) + GAP))
		text["box"] = _settle(box, text["place"], others, left, right)
		y = text["box"].end.y + GAP


## The nearest free place, going down past whatever can still be read there. A number may also
## stand next to another one, which tells two quick blows apart.
func _settle(box: Rect2, place: int, others: Array, left: float, right: float) -> Rect2:
	var in_the_way := func(spot: Rect2) -> Array: return others.filter(func(other: Dictionary) -> bool: return spot.grow(1).intersects(other["box"]))
	var found: Array = in_the_way.call(box)
	while not found.is_empty():
		var other: Rect2 = found[0]["box"]
		if place == NUMBER and found[0]["place"] == NUMBER:
			for x: float in [other.end.x + 3, other.position.x - box.size.x - 3]:
				var beside := Rect2(Vector2(x, other.position.y), box.size)
				if x >= left and x + box.size.x <= right and in_the_way.call(beside).is_empty():
					return beside
		box.position.y = other.end.y + GAP
		found = in_the_way.call(box)
	return box


func _process(delta: float) -> void:
	if texts.is_empty():
		return
	for text in texts:
		text["age"] += delta
	texts = texts.filter(func(text: Dictionary) -> bool: return text["age"] < RISING + FADING)
	# More messages may have come in. From the top down, everything makes way for them.
	texts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["box"].position.y < b["box"].position.y)
	for i in texts.size():
		var box: Rect2 = texts[i]["box"]
		var y: float = roof.call(box.position.x, box.end.x) + GAP
		for above in texts.slice(0, i):
			if above["box"].position.x < box.end.x and above["box"].end.x > box.position.x:
				y = maxf(y, above["box"].end.y + GAP)
		if box.position.y < y:
			# At once if it has only just appeared.
			texts[i]["box"].position.y = y if texts[i]["age"] < 0.1 else minf(y, box.position.y + ceilf(MAKING_WAY * delta))
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.get_project_theme().default_font
	for text in texts:
		var size: int = text["size"]
		var seen := 1.0 - clampf((text["age"] - RISING) / FADING, 0.0, 1.0)
		var at := room(text).position + Vector2(0, size * 0.7)
		# A dark edge, so it can be read in front of anything. It's drawn many times over
		# itself, so each time has to be fainter to fade along with the rest.
		for side in SIDES:
			draw_string(font, at + side * (1 if size <= 10 else 2), text["words"], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(EDGE, 1.0 - pow(1.0 - seen, 0.3)))
		draw_string(font, at, text["words"], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(text["color"], seen))
