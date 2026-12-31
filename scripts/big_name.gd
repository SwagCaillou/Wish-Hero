class_name BigName
extends Node2D
## VICTORY in golden letters, in front of a magic circle that lights up first. Or the name of
## a boss once it has fallen: it hangs there for a moment and breaks to pieces. The pictures
## are made by plan/art-tools/names.ps1, five times finer than the game's pixels.

const LOOK := preload("res://assets/shaders/bright_name.gdshader")
const PICTURE := "res://assets/ui/name_%s.png"
const CIRCLE := preload("res://assets/ui/big_circle.png")
const GLINT := preload("res://assets/ui/glint.png")
const FINE := 0.2
## How long the circle has to itself before the letters land.
const LEAD := 0.24
## The middle of the circle, a little higher than the letters.
const CIRCLE_AT := Vector2(0, -7)
const DUST := 44
## How big the pieces are that a name breaks into.
const PIECE := 11.0

var _letters := Sprite2D.new()
var _light: Sprite2D
var _ring: Sprite2D
var _glint: Sprite2D
var _tone: Color
var _dust: Array = []
var _seen := 0.0
var _tween: Tween
## What's left of it once it has broken, and how far that has fallen.
var _pieces: Array = []
var _fallen := 0.0


func _init(id: String, tone: Color) -> void:
	z_index = 35
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tone = tone
	_letters.texture = load(PICTURE % id)
	_letters.scale = Vector2.ONE * FINE
	_letters.material = ShaderMaterial.new()
	_letters.material.shader = LOOK
	_letters.material.set_shader_parameter("flash", 0.0)
	_letters.material.set_shader_parameter("glint", -1.0)
	_light = WishArt.soft_light(tone, 120)
	_light.scale = Vector2(1.6, 0.8)
	add_child(_light)
	if id == "victory":
		_ring = _glow(CIRCLE, CIRCLE_AT)
		_glint = _glow(GLINT, Vector2(100, -21))
	add_child(_letters)
	if _glint:
		move_child(_glint, -1)
		var wide := _letters.texture.get_width() * FINE
		for i in DUST:
			_dust.append({"at": Vector2(randf_range(-wide * 0.5, wide * 0.5), randf_range(-56, 56)), "size": 0.35 + randf() * randf() * 1.3, "speed": randf_range(6, 20), "sway": randf() * TAU})
	hide()


func _glow(picture: Texture2D, at: Vector2) -> Sprite2D:
	var light := Sprite2D.new()
	light.texture = picture
	light.position = at
	light.scale = Vector2.ONE * FINE
	light.material = CanvasItemMaterial.new()
	light.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	light.modulate = Color(_tone.lerp(Color.WHITE, 0.2), 0.0)
	add_child(light)
	return light


## All of it is there at once, and lands with a jolt. VICTORY waits for its circle: LEAD.
func slam() -> void:
	show()
	var wait := LEAD if _ring else 0.0
	_letters.modulate.a = 0.0
	_tween = create_tween().set_parallel()
	if _ring:
		_tween.tween_property(_ring, "modulate:a", 0.95, 0.2)
		_tween.tween_property(_ring, "modulate:a", 0.82, 0.7).set_delay(0.4)
		_tween.tween_property(_ring, "scale", Vector2.ONE * FINE, 0.42).from(Vector2.ONE * FINE * 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_ring, "rotation", 0.0, 0.5).from(-1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_ring, "rotation", 0.5, 6.0).set_delay(0.5)
		_tween.tween_property(_glint, "modulate:a", 1.0, 0.06).set_delay(wait + 0.1)
		_tween.tween_property(_glint, "scale", Vector2.ONE * FINE, 0.3).from(Vector2(FINE * 2.6, FINE * 1.7)).set_delay(wait + 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_glint, "modulate:a", 0.5, 0.8).set_delay(wait + 0.4)
	_tween.tween_property(_letters, "modulate:a", 1.0, 0.05).set_delay(wait)
	_tween.tween_property(_letters, "scale", Vector2.ONE * FINE, 0.12).from(Vector2.ONE * FINE * 1.5).set_delay(wait).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_letters.material, "shader_parameter/flash", 0.0, 0.45).from(1.0).set_delay(wait + 0.08)
	_tween.tween_property(_letters.material, "shader_parameter/glint", 1.5, 1.0).from(-0.4).set_delay(wait + 0.55)
	_tween.tween_property(_light, "modulate:a", 0.85, 0.08).set_delay(wait)
	_tween.tween_property(_light, "modulate:a", 0.34, 0.6).set_delay(wait + 0.1)
	_tween.tween_property(self, "_seen", 1.0, 0.2).set_delay(wait)


## Back into the dark it came from.
func leave() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(self, "modulate:a", 0.0, 0.3)
	if _ring:
		_tween.tween_property(_ring, "scale", Vector2.ONE * FINE * 1.25, 0.3)
	_tween.tween_property(self, "_seen", 0.0, 0.3)
	_tween.chain().tween_callback(queue_free)


## Breaks into splinters, and they fall.
func shatter() -> void:
	if _tween:
		_tween.kill()
	var picture := _letters.texture.get_image()
	if picture.is_compressed():
		picture.decompress()
	var size := Vector2(picture.get_size())
	var step := PIECE / FINE
	for y in ceili(size.y / step):
		for x in ceili(size.x / step):
			var corners := [Vector2(x, y), Vector2(x + 1, y), Vector2(x + 1, y + 1), Vector2(x, y + 1)]
			# Cut along one diagonal or the other, so no two neighbors look alike.
			var turn := (x + y) % 2
			for half in 2:
				var cut: Array[Vector2] = []
				for corner: int in ([0, 1, 2] if half == 0 else [0, 2, 3]):
					cut.append((corners[(corner + turn) % 4] * step).min(size))
				var middle := (cut[0] + cut[1] + cut[2]) / 3
				# Pieces cut off by the edge of the picture can have no area left.
				if absf((cut[1] - cut[0]).cross(cut[2] - cut[0])) < 4.0 or not _is_ink(picture, cut + [middle]):
					continue
				var at := (middle - size / 2) * FINE
				_pieces.append({"cut": cut.map(func(spot: Vector2) -> Vector2: return (spot - middle) * FINE), "from": cut.map(func(spot: Vector2) -> Vector2: return spot / size),
					"at": at, "going": Vector2(at.x * randf_range(0.3, 1.2), randf_range(-95, 5)), "waits": randf_range(0.0, 0.14), "angle": 0.0, "spin": randf_range(-7, 7)})
	_letters.hide()
	_fallen = 0.0
	_tween = create_tween().set_parallel()
	_tween.tween_property(_light, "modulate:a", 0.0, 0.5)
	_tween.tween_property(self, "_fallen", 1.0, 0.85)
	_tween.chain().tween_callback(queue_free)


## Whether any of these points lies on a letter, rather than on the glow around it.
func _is_ink(picture: Image, spots: Array) -> bool:
	for i in spots.size():
		for spot: Vector2 in [spots[i], (spots[i] + spots[-1]) / 2]:
			if picture.get_pixelv(Vector2i(spot).clamp(Vector2i.ZERO, picture.get_size() - Vector2i.ONE)).a > 0.8:
				return true
	return false


func _process(delta: float) -> void:
	for piece: Dictionary in _pieces:
		piece["waits"] -= delta
		if piece["waits"] <= 0.0:
			piece["going"].y += delta * 380.0
			piece["at"] += piece["going"] * delta
			piece["angle"] += piece["spin"] * delta
	for mote: Dictionary in _dust:
		mote["sway"] += delta * 2.0
		mote["at"] += Vector2(sin(mote["sway"]) * 7.0, -mote["speed"]) * delta
	queue_redraw()


func _draw() -> void:
	var fade := Color(1, 1, 1, clampf((1.0 - _fallen) * 2.0, 0.0, 1.0))
	for piece: Dictionary in _pieces:
		draw_polygon(piece["cut"].map(func(spot: Vector2) -> Vector2: return piece["at"] + spot.rotated(piece["angle"])), [fade], piece["from"], _letters.texture)
	for mote: Dictionary in _dust:
		var bright: float = _seen * (0.5 + 0.4 * sin(mote["sway"] * 1.7))
		draw_circle(mote["at"], mote["size"] * 2.4, Color(_tone, bright * 0.22), true, -1.0, true)
		draw_circle(mote["at"], mote["size"], Color(_tone.lerp(Color.WHITE, 0.6), bright), true, -1.0, true)