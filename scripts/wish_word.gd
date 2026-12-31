class_name WishWord
extends Node2D
## WISH! in the air above the wizard, in the color of how rare the wish is, with the rarity
## over it for the blink of an eye, in tiny letters. A legendary one glitters and has light running through it.

const PICTURE := preload("res://assets/ui/wish_word.png")
const LOOK := preload("res://assets/shaders/wish_word.gdshader")
const WIDTHS := [17, 4, 11, 11, 5]
const CELL := Vector2(24, 24)
const GAP := 2
const RANKS := ["Weakened", "Common", "Rare", "Epic", "Legendary"]
## The letters of the ranks, smaller than the game's own font can go.
const TINY := {
	"A": ["010", "101", "111", "101", "101"], "C": ["011", "100", "100", "100", "011"], "D": ["110", "101", "101", "101", "110"], "E": ["111", "100", "110", "100", "111"],
	"G": ["011", "100", "101", "101", "011"], "I": ["1", "1", "1", "1", "1"], "K": ["101", "101", "110", "101", "101"], "L": ["100", "100", "100", "100", "111"],
	"M": ["10001", "11011", "10101", "10001", "10001"], "N": ["1001", "1101", "1011", "1001", "1001"], "O": ["111", "101", "101", "101", "111"], "P": ["110", "101", "110", "100", "100"],
	"R": ["110", "101", "110", "101", "101"], "W": ["10001", "10001", "10101", "11011", "10001"], "Y": ["101", "101", "010", "010", "010"],
}
## The top of the tiny letters, and the air between them.
const RANK_AT := -18
const RANK_GAP := 2
## How long they stay before they fade.
const BLIP := 0.26

var _rank := 0
var _colors: Array
## How much of the tiny letters can be seen.
var _told := 0.0
var _letters: Array[Sprite2D] = []
var _spots: Array[Vector2] = []
var _time := 0.0
var _resting := false
var _tone := Color.WHITE
var _sparkles := Node2D.new()


func _init(colors: Array, rank: int) -> void:
	z_index = 30
	_rank = rank
	_colors = colors
	var wide: int = WIDTHS.reduce(func(sum: int, n: int) -> int: return sum + n, 0) + GAP * 4
	var x := -wide / 2.0
	for i in 5:
		var letter := Sprite2D.new()
		letter.texture = AtlasTexture.new()
		letter.texture.atlas = PICTURE
		letter.texture.region = Rect2(Vector2(i * CELL.x, 0), CELL)
		letter.material = ShaderMaterial.new()
		letter.material.shader = LOOK
		letter.material.set_shader_parameter("flash", 0.0)
		for n in 3:
			letter.material.set_shader_parameter(["low", "mid", "high"][n], colors[n])
		letter.hide()
		_spots.append(Vector2(roundf(x + WIDTHS[i] / 2.0), 0))
		x += WIDTHS[i] + GAP
		_letters.append(letter)
		add_child(letter)
	_sparkles.draw.connect(_draw_sparkles)
	add_child(_sparkles)


func _process(delta: float) -> void:
	if not _resting:
		return
	# A slow wave, in whole pixels.
	_time += delta
	_sparkles.queue_redraw()
	for i in 5:
		_letters[i].position.y = _spots[i].y + roundf(sin(_time * 5.0 - i * 0.7) * 1.1)
		if _rank == 4:
			_letters[i].material.set_shader_parameter("flash", 0.8 * pow(maxf(sin(_time * 7.0 - i * 0.75), 0.0), 10.0))


func _draw_sparkles() -> void:
	_draw_rank()
	if _resting and _rank == 4:
		for i in 16:
			var way := i * TAU / 16 + 0.2
			WishArt.sparkle(_sparkles, Vector2(cos(way) * (46 + i % 3 * 7), sin(way) * (24 + i % 4 * 4) - 4), 3 + i % 3, sin(_time * 7.0 + i * 2.4))
	if _resting:
		for i in 7:
			WishArt.sparkle(_sparkles, Vector2(-33 + i * 11, [-10, 9, -12, 11, -10, 11, -9][i]), 2 + i % 2, sin(_time * 5.5 + i * 2.3))


## How wide the rarity is.
static func rank_width(rank: int) -> int:
	var wide := -RANK_GAP
	for letter: String in RANKS[rank].to_upper():
		wide += TINY[letter][0].length() + RANK_GAP
	return wide


func _draw_rank() -> void:
	if _told <= 0.0:
		return
	var left := -floori(rank_width(_rank) / 2.0)
	var ink: Color = (_colors[1] as Color).lerp(_colors[2], 0.7)
	# A dark edge first, so they can be read in front of all that light.
	for pass_ in 2:
		var x := left
		for letter: String in RANKS[_rank].to_upper():
			var rows: Array = TINY[letter]
			for y in rows.size():
				for dot in rows[y].length():
					if rows[y][dot] == "1":
						var spot := Vector2(x + dot, RANK_AT + y)
						_sparkles.draw_rect(Rect2(spot - Vector2.ONE, Vector2(3, 3)) if pass_ == 0 else Rect2(spot, Vector2.ONE), Color(RuneArt.INK, _told) if pass_ == 0 else Color(ink, _told))
			x += rows[0].length() + RANK_GAP


## The whole word is there at once and lands with a jolt.
func slam() -> void:
	for i in 5:
		_letters[i].position = _spots[i]
		_letters[i].show()
		create_tween().tween_property(_letters[i].material, "shader_parameter/flash", 0.0, 0.25).from(1.0)
	scale = Vector2.ONE * 1.5
	var land := create_tween()
	land.tween_property(self, "scale", Vector2.ONE, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await land.finished
	_resting = true
	var tell := create_tween()
	tell.tween_property(self, "_told", 1.0, 0.04)
	tell.tween_property(self, "_told", 0.0, 0.14).set_delay(BLIP)


## The letters turn to light and rush into the staff.
func rush_into(staff: Vector2, seconds: float) -> void:
	_resting = false
	_told = 0.0
	_sparkles.queue_redraw()
	for i in 5:
		var letter := _letters[i]
		var rush := create_tween().set_parallel()
		rush.tween_property(letter.material, "shader_parameter/flash", 1.0, 0.08)
		rush.tween_property(letter, "position", staff - position, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN).set_delay((4 - i) * 0.018)
		rush.tween_property(letter, "scale", Vector2.ONE * 0.12, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN).set_delay((4 - i) * 0.018)
	await get_tree().create_timer(seconds + 0.08).timeout
	queue_free()
