class_name BossCard
extends Node2D
## The title card of a boss: a slanted band sweeps across the screen, with a close look at
## whoever it is, and the name in bright letters. The words are pictures, made by
## plan/art-tools/names.ps1; the middle of each lies on the slope of the band.

const NAME := "res://assets/ui/name_%s.png"
const LINE := "res://assets/ui/line_%s.png"
const GLINT := preload("res://assets/ui/glint.png")
const LOOK := preload("res://assets/shaders/bright_name.gdshader")
const TONES := {"treant": Color("a8d84a"), "widow": Color("a884ff"), "warchief": Color("ff4a34")}
const DEEP := {"treant": Color("1f3a16"), "widow": Color("281a4c"), "warchief": Color("4a1014")}
## From the eyes to the middle of the face, in the boss's own pixels.
const FACES := {"treant": Vector2(-2, 4), "widow": Vector2(-2, -3), "warchief": Vector2(8, 1)}
const INK := Color("08070e")
const SLOPE := 0.055
const HALF := 41.0
const LEAN := 18.0
## The pictures of the words are five times finer than the game's pixels.
const FINE := 0.2
## How wide the letters are at most, and how much of the screen they may take.
const WIDE := 264.0
const ROOM := 0.53
const CLOSE := 2.0

var tone: Color

var _view: Vector2
var _middle: Vector2
var _face_x := 0.0
var _name_x := 0.0
var _band := Node2D.new()
var _twin := AnimatedSprite2D.new()
var _veil := Node2D.new()
var _edges := Node2D.new()
var _name := Sprite2D.new()
var _line := Sprite2D.new()
var _sparks: Array[Sprite2D] = []
var _winds: Array = []
var _deep: Color
var _face_home := Vector2.ZERO
var _tween: Tween
## How far the band has swept in from the right, how far it's open, and how dark the rest is.
var _swept := 0.0
var _open := 1.0
var _dark := 0.0


func _init(boss: Fighter, view: Vector2) -> void:
	z_index = 36
	_view = view
	_middle = Vector2(view.x / 2, roundf(view.y * 0.47))
	tone = TONES.get(boss.id, Color(boss.data["eye_light"]))
	_deep = DEEP.get(boss.id, tone.darkened(0.75))
	var fit := minf(1.0, view.x * ROOM / WIDE)
	var left := maxf(30.0, ScreenScale.safe_margin().x + 6.0)
	_name_x = left + WIDE / 2 * fit
	_face_x = maxf(view.x * 0.8, left + WIDE * fit + 62.0)

	_band.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_band.draw.connect(_draw_band)
	add_child(_band)
	var glow := WishArt.soft_light(_deep.lerp(tone, 0.25), 120)
	glow.position = _on_slope(_face_x)
	glow.modulate.a = 0.9
	_band.add_child(glow)
	_twin.sprite_frames = boss.sprite.sprite_frames
	_twin.centered = false
	_twin.offset = -Vector2(boss.data["feet"])
	_twin.scale = Vector2.ONE * CLOSE
	_twin.modulate = Color(1.12, 1.12, 1.12)
	_face_home = _on_slope(_face_x) - (Vector2(boss.data["eye_spot"]) - Vector2(boss.data["feet"]) + FACES.get(boss.id, Vector2.ZERO)) * CLOSE
	_twin.play("idle")
	_band.add_child(_twin)
	_veil.draw.connect(_draw_veil)
	_band.add_child(_veil)
	_edges.draw.connect(_draw_edges)
	add_child(_edges)
	for i in 2:
		var spark := Sprite2D.new()
		spark.texture = GLINT
		spark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		spark.material = CanvasItemMaterial.new()
		spark.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		spark.scale = Vector2.ONE * FINE * 0.8
		spark.rotation = -atan(SLOPE)
		spark.modulate = Color(tone.lerp(Color.WHITE, 0.5), 0.0)
		add_child(spark)
		_sparks.append(spark)
	for each: Array in [[_name, NAME], [_line, LINE]]:
		var words: Sprite2D = each[0]
		words.texture = load(each[1] % boss.id)
		words.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		words.scale = Vector2.ONE * FINE * fit
		words.position = _on_slope(_name_x)
		words.modulate.a = 0.0
		add_child(words)
	_name.material = ShaderMaterial.new()
	_name.material.shader = LOOK
	_name.material.set_shader_parameter("flash", 0.0)
	_name.material.set_shader_parameter("glint", -1.0)
	for i in 11:
		_winds.append({"x": randf() * view.x, "up": randf_range(-0.9, 0.9), "long": randf_range(40, 130), "speed": randf_range(260, 620), "bright": randf_range(0.05, 0.16)})


func open() -> void:
	var home := _name.position
	var size := _name.scale
	_tween = create_tween().set_parallel()
	_tween.tween_property(self, "_swept", 1.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "_dark", 0.6, 0.2)
	# The face comes from the right and never quite stops; the name does the same the other way.
	_tween.tween_property(_twin, "position", _face_home, 0.34).from(_face_home + _along(96)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_twin, "position", _face_home + _along(-9), 2.4).set_delay(0.34)
	_tween.tween_property(_name, "modulate:a", 1.0, 0.08).set_delay(0.14)
	_tween.tween_property(_name, "position", home, 0.2).from(home + _along(-46)).set_delay(0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_name, "position", home + _along(5), 2.4).set_delay(0.34)
	_tween.tween_property(_name, "scale", size, 0.2).from(size * 1.14).set_delay(0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_name.material, "shader_parameter/flash", 0.0, 0.45).from(1.0).set_delay(0.2)
	_tween.tween_property(_name.material, "shader_parameter/glint", 1.4, 0.9).from(-0.3).set_delay(0.75)
	_tween.tween_property(_line, "modulate:a", 1.0, 0.3).set_delay(0.46)
	_tween.tween_property(_line, "position", home + _along(5), 2.4).set_delay(0.34)
	for i in 2:
		var ends := [-60.0, _view.x + 60.0] if i == 0 else [_view.x + 60.0, -60.0]
		var up: float = [-HALF + 3.4, HALF - 3.4][i]
		_tween.tween_property(_sparks[i], "modulate:a", 0.9, 0.05).set_delay(0.22)
		_tween.tween_property(_sparks[i], "position", _on_slope(ends[1]) + Vector2(0, up), 0.8).from(_on_slope(ends[0]) + Vector2(0, up)).set_delay(0.22).set_trans(Tween.TRANS_SINE)


## The band closes to a line of light, and is gone.
func leave() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(_name, "modulate:a", 0.0, 0.1)
	_tween.tween_property(_line, "modulate:a", 0.0, 0.08)
	_tween.tween_property(self, "_open", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(self, "_dark", 0.0, 0.25)
	_tween.tween_property(_edges, "modulate:a", 0.0, 0.1).set_delay(0.16)
	_tween.chain().tween_callback(queue_free)


func _process(delta: float) -> void:
	for wind: Dictionary in _winds:
		wind["x"] -= wind["speed"] * delta
		if wind["x"] < -wind["long"]:
			wind["x"] = _view.x + wind["long"]
	for part: CanvasItem in [self, _band, _veil, _edges]:
		part.queue_redraw()


## The point of the band's middle line above x.
func _on_slope(x: float) -> Vector2:
	return Vector2(x, _middle.y - (x - _middle.x) * SLOPE)


func _along(far: float) -> Vector2:
	return Vector2(far, -far * SLOPE)


func _left() -> float:
	return lerpf(_view.x + 40.0, -40.0, _swept)


## A piece of the band from one x to another, changing color on the way.
func _piece(on: CanvasItem, from: float, to: float, a: Color, b: Color) -> void:
	# The end that sweeps in is cut at an angle.
	var lean := 0.0 if from > _left() else LEAN
	from = maxf(from, _left())
	if to <= from + lean or HALF * _open < 0.5:
		return
	var half := Vector2(0, HALF * _open)
	on.draw_polygon([_on_slope(from + lean) - half, _on_slope(to) - half, _on_slope(to) + half, _on_slope(from - lean) + half], [a, b, b, a])


func _draw() -> void:
	draw_rect(Rect2(-60, -60, _view.x + 120, _view.y + 120), Color(INK, _dark))


func _draw_band() -> void:
	var from := _face_x - 130
	_piece(_band, -40, from, INK, INK)
	_piece(_band, from, _view.x + 40, INK, INK.lerp(_deep, 0.9))


## Hides where the close look begins, and carries the wind.
func _draw_veil() -> void:
	_piece(_veil, -40, _face_x - 106, INK, INK)
	_piece(_veil, _face_x - 106, _face_x - 56, INK, Color(INK, 0.0))
	for wind: Dictionary in _winds:
		var at := _on_slope(wind["x"]) + Vector2(0, wind["up"] * HALF * _open)
		_veil.draw_line(at, at + _along(wind["long"]), Color(tone, wind["bright"]), 1.0, true)


func _draw_edges() -> void:
	var bright := tone.lerp(Color.WHITE, 0.4)
	for side: int in [-1, 1]:
		var inner := Vector2(0, side * (HALF - 0.8) * _open)
		var outer := Vector2(0, side * (HALF + 2.6) * _open)
		var lean := -LEAN * side
		_edges.draw_line(_on_slope(_left() + lean) + inner, _on_slope(_view.x + 40) + inner, bright, 1.8, true)
		_edges.draw_line(_on_slope(_left() + lean) + outer, _on_slope(_view.x + 40) + outer, Color(tone, 0.85), 0.9, true)