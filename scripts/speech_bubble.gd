class_name SpeechBubble
extends Control
## What an enemy says out loud, over its head. There's no box: pale words hang in dark smoke
## and glow in the color of its eyes. They burn in letter by letter, and all of it drifts away
## by itself. Who says what is in data/voices.json, picked by voices.gd; battle.gd decides when.

## Pirata One, free to use: see pirata_one_license.txt.
const FONT := preload("res://assets/ui/pirata_one.ttf")
const SMOKE := preload("res://assets/shaders/voice_smoke.gdshader")
## The widest a line gets, how big the letters are and how far apart the lines, in game pixels.
const WIDTH := 142.0
const LETTERS := 15.5
const STEP := 16.0
## Added between words, because these letters stand close.
const WORD_GAP := 1.1
## The same for the name above them, and the space between its letters.
const NAME := 8.0
const NAME_GAP := 0.4
const NAME_ROOM := 10.5
## Letters appear this fast, per second, and take this long to cool down.
const PACE := 42.0
const COOLS := 0.45
const OPENS := 0.3
const WORDS := Color("f7edf2")
## How much further the smoke reaches than the words.
const REACH := Vector2(1.85, 2.4)

## Answers how far down the messages and buttons reach between a left and a right side.
var roof := func(_left: float, _right: float) -> float: return 0.0
## Answers how far to the right the menu's words reach.
var free_from := func() -> float: return 0.0
## Everything it says.
var said := ""

static var _spot: GradientTexture2D

var _foe: Fighter
var _name := ""
var _tone: Color
var _smoke := ColorRect.new()
var _age := 0.0
var _lasts := 0.0
var _at := Vector2.ZERO
## How many screen pixels make a game pixel, and every letter in screen pixels: [letter,
## where, how wide, how many came before it].
var _zoom := 0.0
var _letters: Array = []
var _name_letters: Array = []
var _lines: PackedStringArray = []


## who and tone take the place of the enemy's name and the color of its eyes.
func _init(foe: Fighter, words: String, who := "", tone := Color.TRANSPARENT) -> void:
	_foe = foe
	said = words
	_name = who if who != "" else foe.title
	_tone = tone if tone.a > 0.0 else Color(foe.data.get("voice", foe.data.get("eye_light", "a868ff")))
	mouse_filter = MOUSE_FILTER_IGNORE
	# Smooth letters, not pixel art.
	texture_filter = TEXTURE_FILTER_LINEAR
	_smoke.mouse_filter = MOUSE_FILTER_IGNORE
	_smoke.show_behind_parent = true
	_smoke.material = ShaderMaterial.new()
	_smoke.material.shader = SMOKE
	_smoke.material.set_shader_parameter("tone", _tone)
	_smoke.material.set_shader_parameter("start", randf() * 40.0)
	_smoke.material.set_shader_parameter("there", 0.0)
	# What a freed one says hangs in thinner smoke.
	_smoke.material.set_shader_parameter("thick", 0.90 if who == "" else 0.72)
	add_child(_smoke)
	_lasts = OPENS + words.length() / PACE + 1.6 + words.length() * 0.03
	_at = foe.home
	if _spot == null:
		_spot = GradientTexture2D.new()
		_spot.fill = GradientTexture2D.FILL_RADIAL
		_spot.fill_from = Vector2(0.5, 0.5)
		_spot.fill_to = Vector2(1.0, 0.5)
		_spot.gradient = Gradient.new()
		_spot.gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		_spot.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.52), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])


func _ready() -> void:
	_set_words()


## Puts every letter in its place. Again if the window changes, because letters are as sharp as
## the screen.
func _set_words() -> void:
	_zoom = get_window().content_scale_factor
	var tall := _size(LETTERS)
	_lines = _wrap(WIDTH * _zoom, tall)
	# As even as they can be with just as many lines.
	var narrower := WIDTH - 4.0
	while narrower > 40.0:
		var closer := _wrap(narrower * _zoom, tall)
		if closer.size() > _lines.size():
			break
		_lines = closer
		narrower -= 4.0
	# A new sentence starts a new line if that takes no more of them.
	var sentences := said.replace(". ", ".\n").replace("? ", "?\n").replace("! ", "!\n").split("\n")
	if sentences.size() <= _lines.size() and Array(sentences).all(func(line: String) -> bool: return _line_width(line, tall) <= WIDTH * 1.12 * _zoom):
		_lines = sentences
	var wide := 0.0
	for line in _lines:
		wide = maxf(wide, _line_width(line, tall))
	var name_wide := _name_width() + (_name.length() - 1) * NAME_GAP * _zoom
	size = Vector2(ceilf(maxf(wide, name_wide) / _zoom) + 8.0, NAME_ROOM + _lines.size() * STEP + 2.0)
	_letters.clear()
	var count := 0
	for row in _lines.size():
		var x := (size.x * _zoom - _line_width(_lines[row], tall)) / 2.0
		for i in _lines[row].length():
			var before := _line_width(_lines[row].left(i), tall)
			# They're a little unsteady, like a voice.
			var shake := Vector2(0, sin(count * 2.3 + said.length()) * 0.10 * _zoom)
			_letters.append([_lines[row][i], Vector2(x + before, (NAME_ROOM + STEP * row + LETTERS * 0.74) * _zoom) + shake, _width(_lines[row][i], tall), count])
			count += 1
	_name_letters.clear()
	var at := (size.x * _zoom - name_wide) / 2.0
	for i in _name.length():
		var letter := _name[i]
		_name_letters.append([letter, Vector2(at, NAME * 0.78 * _zoom)])
		at += _width(letter, _size(NAME)) + NAME_GAP * _zoom
	_smoke.size = ((size + Vector2(12, 14)) * REACH).round()
	_smoke.position = ((size - _smoke.size) / 2.0).round()
	_smoke.material.set_shader_parameter("room", _smoke.size)
	_smoke.material.set_shader_parameter("words", size + Vector2(34, 27))


func _size(game_pixels: float) -> int:
	return maxi(roundi(game_pixels * _zoom), 1)


func _width(text: String, tall: int) -> float:
	return FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x


## How long a line is with a little more room between its words.
func _line_width(line: String, tall: int) -> float:
	return _width(line, tall) + line.count(" ") * WORD_GAP * _zoom


## Letter by letter, the way it's drawn.
func _name_width() -> float:
	var wide := 0.0
	for letter in _name:
		wide += _width(letter, _size(NAME))
	return wide


func _wrap(room: float, tall: int) -> PackedStringArray:
	var lines: PackedStringArray = [""]
	for word in said.split(" "):
		var longer := (lines[-1] + " " + word).strip_edges()
		if lines[-1] != "" and _line_width(longer, tall) > room:
			lines.append(word)
		else:
			lines[-1] = longer
	return lines


func _process(delta: float) -> void:
	_age += delta
	if _age > _lasts:
		queue_free()
		return
	if _zoom != get_window().content_scale_factor:
		_set_words()
	var leaves := clampf((_lasts - _age) / 0.5, 0.0, 1.0)
	_smoke.material.set_shader_parameter("there", minf(smoothstep(0.0, OPENS * 1.6, _age), leaves))
	modulate.a = minf(1.0, leaves * 1.4)
	if is_instance_valid(_foe) and _foe.is_inside_tree() and _foe.alive():
		_at = _foe.get_global_transform_with_canvas() * Vector2.ZERO
	var edge: float = ScreenScale.safe_margin().x + 3
	var tall := _foe.body_height * 2 if is_instance_valid(_foe) else 60.0
	var menu: float = free_from.call()
	var x := clampf(_at.x - size.x / 2 - 8, maxf(edge, menu), get_viewport_rect().size.x - edge - size.x)
	# Over someone very tall it stays under the messages.
	var y := maxf(_at.y - tall - size.y - 14, roof.call(x, x + size.x) + 9)
	position = Vector2(x, y).round()
	_smoke.material.set_shader_parameter("left", (menu - position.x - _smoke.position.x - 4.0) / _smoke.size.x if menu > 0.0 else -1.0)
	queue_redraw()


func _draw() -> void:
	var pale := _tone.lerp(Color.WHITE, 0.45)
	var opened := smoothstep(OPENS * 0.4, OPENS * 1.4, _age)
	# In screen pixels from here on, so the letters are sharp.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / _zoom)
	var there := (_age - OPENS) * PACE
	# A soft light behind every line, as far as it's written.
	var row_start := 0
	for row in _lines.size():
		var length := _lines[row].length()
		var written := clampf((there - row_start) / length, 0.0, 1.0)
		var wide := _line_width(_lines[row], _size(LETTERS))
		if written > 0.0:
			var from := Vector2((size.x * _zoom - wide) / 2.0 - 13 * _zoom, (NAME_ROOM + STEP * row - 5.0) * _zoom)
			draw_texture_rect(_spot, Rect2(from, Vector2(wide * written + 26 * _zoom, 21 * _zoom)), false, Color(_tone, 0.34 * written))
		row_start += length
	var tall := _size(LETTERS)
	var shown: Array = _letters.filter(func(letter: Array) -> bool: return letter[3] < there and letter[0] != " ")
	for letter: Array in shown:
		var hot := clampf(1.0 - (there - letter[3]) / (PACE * COOLS), 0.0, 1.0)
		var seen := clampf((there - letter[3]) / (PACE * 0.1), 0.0, 1.0)
		if hot > 0.0:
			var reach := (7.0 + 5.0 * hot) * _zoom
			draw_texture_rect(_spot, Rect2(letter[1] + Vector2(letter[2] / 2.0 - reach, -LETTERS * 0.3 * _zoom - reach), Vector2.ONE * reach * 2.0), false, Color(pale, hot * 0.55))
		for ring: Array in [[2.1, 0.13], [1.2, 0.20], [0.5, 0.34]]:
			draw_char_outline(FONT, letter[1], letter[0], tall, maxi(roundi(ring[0] * 2.0 * _zoom), 1), Color(_tone, ring[1] * seen * (1.0 + hot)), 1.0)
	for letter: Array in shown:
		var hot := clampf(1.0 - (there - letter[3]) / (PACE * COOLS), 0.0, 1.0)
		var seen := clampf((there - letter[3]) / (PACE * 0.1), 0.0, 1.0)
		draw_char(FONT, letter[1], letter[0], tall, Color(WORDS.lerp(pale, hot), seen), 1.0)
	# Whose voice it is, between two thin lines.
	for letter: Array in _name_letters:
		draw_char_outline(FONT, letter[1], letter[0], _size(NAME), maxi(roundi(0.9 * _zoom), 1), Color(_tone, 0.30 * opened), 1.0)
		draw_char(FONT, letter[1], letter[0], _size(NAME), Color(pale, 0.95 * opened), 1.0)
	if not _name_letters.is_empty():
		var y := NAME * 0.50 * _zoom
		var gap := 5.0 * _zoom
		var line := 22.0 * _zoom * opened
		var starts: float = _name_letters[0][1].x - gap
		var ends: float = size.x * _zoom - starts
		draw_polyline_colors([Vector2(starts - line, y), Vector2(starts, y)], [Color(_tone, 0.0), Color(_tone, 0.75 * opened)], 0.3 * _zoom, true)
		draw_polyline_colors([Vector2(ends, y), Vector2(ends + line, y)], [Color(_tone, 0.75 * opened), Color(_tone, 0.0)], 0.3 * _zoom, true)
