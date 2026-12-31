class_name RuneArt
extends RefCounted
## Paints the gold medallions, the ribbons and the lights of the magic circle in battle, in
## the game's own pixels. Every picture is painted once and kept.

const INK := Color("120a1c")
const GOLD := Color("ffd45a")
const BRASS := Color("a8803c")
## Gold from its darkest side to where the light falls.
const METAL := [Color("5c3410"), Color("8e5a1a"), Color("c88a2c"), Color("f0c04c"), Color("fff0b0")]
## The part of the wish bar that's still empty, from dark to light.
const HOLLOW := [Color("1c1230"), Color("241839"), Color("2e2046"), Color("3a2a56"), Color("4c3a6c")]
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## Ribbons: the color beside the medallion, the color far from it, and the lines along them.
const RIBBONS := {
	"plain": [Color(0.09, 0.05, 0.16, 0.93), Color(0.14, 0.08, 0.24, 0.0), BRASS],
	"lit": [Color(0.30, 0.16, 0.50, 0.96), Color(0.42, 0.20, 0.62, 0.0), GOLD],
	"wish": [Color(0.35, 0.16, 0.66, 0.97), Color(0.45, 0.20, 0.75, 0.0), GOLD],
	"dim": [Color(0.08, 0.06, 0.12, 0.86), Color(0.10, 0.08, 0.16, 0.0), Color("5c5064")],
}
## What fills the medallions of the four commands and of the spells, by the name of their picture.
const FILLS := {
	"attack": Color("7a2420"), "defend": Color("1e3c70"), "spells": Color("4a2288"), "item": Color("1f5034"), "wish": Color("3c1c78"), "back": Color("3a2468"),
	"fire": Color("7a2a1a"), "frost": Color("1c4a70"), "storm": Color("3a3878"), "rune": Color("4a2288"), "thorns": Color("1f5034"), "venom": Color("4a5a1c"),
	"sunray": Color("8a5a1c"), "echo": Color("4a3a70"), "ward": Color("1f3c6c"), "splash": Color("1c4a8a"), "gust": Color("245a54"), "boulder": Color("5a3c24"),
}

static var _kept := {}


## A round medallion with a rim of gold. strength: below 1 for what can't be used now.
static func medal(on: CanvasItem, at: Vector2, reach: int, fill: Color, strength := 1.0) -> void:
	var corner := at.round() - Vector2.ONE * (reach + 4)
	if strength < 1.0:
		fill = fill.lerp(Color("2a2434"), 1.0 - strength)
	on.draw_texture(_part("disc", reach), corner, fill.darkened(0.45))
	on.draw_texture(_part("light", reach), corner, fill.lightened(0.28 * strength))
	on.draw_texture(_part("rim", reach), corner, Color.WHITE.lerp(Color("6a6078"), 1.0 - strength))


## A soft light, white: draw it in the color it should have.
static func glow(wide: int, tall: int) -> Texture2D:
	var known := "glow %d %d" % [wide, tall]
	if not _kept.has(known):
		var quarter := Image.create_empty(wide, tall, false, Image.FORMAT_RGBA8)
		for y in tall:
			for x in wide:
				var far := Vector2((wide - x - 0.5) / wide, (tall - y - 0.5) / tall).length()
				if far < 1.0:
					# A fine checker between the steps hides their edges.
					quarter.set_pixel(x, y, Color(1, 1, 1, floorf(pow(1.0 - far, 1.5) * 16.0 + (0.5 if (x + y) % 2 == 0 else 0.0)) / 16.0))
		var whole := Image.create_empty(wide * 2, tall * 2, false, Image.FORMAT_RGBA8)
		for turn in 4:
			whole.blit_rect(quarter, Rect2i(0, 0, wide, tall), [Vector2i.ZERO, Vector2i(wide, 0), Vector2i(wide, tall), Vector2i(0, tall)][turn])
			if turn % 2 == 0:
				quarter.flip_x()
			else:
				quarter.flip_y()
		_kept[known] = ImageTexture.create_from_image(whole)
	return _kept[known]


## The ribbon beside a medallion, with a line of gold above and below it. It fades out to the
## right in few tones with a fine pattern between them, the way pixel art fades.
static func ribbon(kind: String, wide: int, tall: int) -> Texture2D:
	var known := "%s %d %d" % [kind, wide, tall]
	if not _kept.has(known):
		var from: Color = RIBBONS[kind][0]
		var to: Color = RIBBONS[kind][1]
		var line: Color = RIBBONS[kind][2]
		var whole := Image.create_empty(wide, tall + 2, false, Image.FORMAT_RGBA8)
		# The pattern repeats every four rows, so only four have to be worked out.
		var strip := Image.create_empty(wide, 4, false, Image.FORMAT_RGBA8)
		for y in 4:
			for x in wide:
				strip.set_pixel(x, y, from.lerp(to, _tone(pow(x / float(wide), 1.5), 10, x, y)))
		for y in range(0, tall, 4):
			whole.blit_rect(strip, Rect2i(0, 0, wide, mini(4, tall - y)), Vector2i(0, y + 1))
		for x in wide:
			var left := 1.0 - x / float(wide)
			for y in 3:
				whole.set_pixel(x, 1 + y, whole.get_pixel(x, 1 + y).lightened(0.10 * left))
				whole.set_pixel(x, tall - y, whole.get_pixel(x, tall - y).darkened(0.14))
			for y: int in [0, tall + 1]:
				whole.set_pixel(x, y, Color(line, left))
		_kept[known] = ImageTexture.create_from_image(whole)
	return _kept[known]


## The battle gets darker towards the menu, so it's easy to read. Lay it out below itself.
static func shade(wide: int) -> Texture2D:
	var known := "shade %d" % wide
	if not _kept.has(known):
		var strip := Image.create_empty(wide, 4, false, Image.FORMAT_RGBA8)
		for y in 4:
			for x in wide:
				strip.set_pixel(x, y, Color(0.03, 0.02, 0.08, _tone(pow(1.0 - x / float(wide), 1.2), 10, x, y)))
		_kept[known] = ImageTexture.create_from_image(strip)
	return _kept[known]


## The picture of a spell without its square frame and ground, because the medallion has both.
static func symbol(name: String) -> Texture2D:
	var known := "symbol " + name
	if not _kept.has(known):
		var from: Image = (load("res://assets/wares/%s.png" % name) as Texture2D).get_image()
		if from.is_compressed():
			from.decompress()
		from.convert(Image.FORMAT_RGBA8)
		var wide := from.get_width() - 4
		var tall := from.get_height() - 4
		var ground := {}
		for y in tall:
			ground[from.get_pixel(2, y + 2)] = true
			ground[from.get_pixel(wide + 1, y + 2)] = true
		var bare := Image.create_empty(wide, tall, false, Image.FORMAT_RGBA8)
		for y in tall:
			for x in wide:
				var ink := from.get_pixel(x + 2, y + 2)
				if not ground.has(ink):
					bare.set_pixel(x, y, ink)
		_kept[known] = ImageTexture.create_from_image(bare)
	return _kept[known]


## Every pixel of the wish bar around a medallion, as [spot, how far around it is from 0 at
## the top to 1, its color when it's full, its color when it's empty].
static func bar_around(reach: int) -> Array:
	var known := "bar %d" % reach
	if not _kept.has(known):
		var spots := []
		for y in range(-reach - 1, reach + 2):
			for x in range(-reach - 1, reach + 2):
				var far := sqrt(x * x + y * y)
				if far <= reach - 0.6 and far > reach - 3.6:
					var lit := clampi(int((0.5 + (-x * 0.55 - y * 0.8) / float(reach) * 0.55) * 5.0), 0, 4)
					spots.append([Vector2i(x + reach + 4, y + reach + 4), fposmod(atan2(x, -y), TAU) / TAU, METAL[mini(lit + 1, 4)], HOLLOW[lit]])
		_kept[known] = spots
	return _kept[known]


## Words with a dark edge, so they can be read in front of anything. side: 0 when they start
## at this spot, 1 when it's their middle, 2 when they end there.
static func say(on: CanvasItem, words: String, at: Vector2, ink: Color, seen := 1.0, side := 0, size := 10) -> void:
	var font := ThemeDB.get_project_theme().default_font
	at.x = roundf(at.x - FitText.width(words, size) * side / 2.0)
	for edge: Vector2 in HitText.SIDES:
		on.draw_string(font, at + edge, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(INK, 0.85 * seen * seen))
	on.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(ink, ink.a * seen))


static func _tone(t: float, levels: int, x: int, y: int) -> float:
	return clampf(roundf(t * levels + (BAYER[(y & 3) * 4 + (x & 3)] / 16.0 - 0.47) * 0.9) / levels, 0.0, 1.0)


## The three layers of a medallion: "disc" (all of its face), "light" (where light falls on
## the face) and "rim" (the gold, its dark edges and its shadow).
static func _part(layer: String, reach: int) -> Texture2D:
	var known := "%s %d" % [layer, reach]
	if not _kept.has(known):
		var picture := Image.create_empty(reach * 2 + 9, reach * 2 + 9, false, Image.FORMAT_RGBA8)
		for y in range(-reach - 4, reach + 5):
			for x in range(-reach - 4, reach + 5):
				var far := sqrt(x * x + y * y)
				var ink := Color.TRANSPARENT
				if far <= reach - 3.6:
					match layer:
						"disc":
							ink = Color.WHITE
						"light":
							ink = Color(1, 1, 1, 1.0 - _tone(clampf(0.5 + (x * 0.5 + y * 0.9) / float(reach) * 0.6, 0.0, 1.0), 5, x + 64, y + 64))
				elif layer == "rim":
					if far > reach + 1.4:
						if sqrt((x - 1) * (x - 1) + (y - 2) * (y - 2)) <= reach + 1.4:
							ink = Color(0.03, 0.01, 0.06, 0.6)
					elif far > reach + 0.4:
						ink = Color("150b1c")
					elif far > reach - 2.6:
						ink = METAL[clampi(int((0.5 + (-x * 0.55 - y * 0.8) / float(reach) * 0.55) * 5.0), 0, 4)]
					else:
						ink = Color("1c0e22")
				picture.set_pixel(x + reach + 4, y + reach + 4, ink)
		_kept[known] = ImageTexture.create_from_image(picture)
	return _kept[known]
