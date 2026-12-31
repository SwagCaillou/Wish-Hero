class_name Opening
extends CanvasLayer
## How it all begins: six painted pictures with a line or two under each, shown once before the
## very first run. A tap goes on to the next, and Skip leaves. The settings on the title screen
## show it again.
##
## The pictures are the player's view of assets/opening/page_1.jpg to page_6.jpg. They and the
## words under them are made by plan/opening-2026-12-31/wide/for-game.ps1.

const FOLDER := "res://assets/opening/"
const PAGES := 6
const WRITING := preload("res://assets/shaders/opening_writing.gdshader")
const LIGHT := preload("res://assets/shaders/opening_light.gdshader")
const GLOW := preload("res://assets/shaders/opening_glow.gdshader")
## Where each letter in the book ends, from the middle of its line, in the picture's own pixels.
const ENDS := [-41.3, -28.9, -6.8, 4.8, 16.7, 29.3, 42.6, 56.0, -34.4, -21.5, -6.2, 4.5, 4.5, 34.9, 46.2]
## Seconds for each of those letters, and before the first one.
const LETTER := 0.24
const BEFORE_WRITING := 1.7
## Taps this soon after a picture comes up are meant for the one before.
const TOO_SOON := 0.45
## How far a picture comes closer, and in how many seconds.
const CLOSER := 1.06
const SLOWLY := 16.0
## The words are drawn for a screen this tall.
const WORDS_FOR := 1400.0

var page := 0

var _root := Control.new()
## Comes closer to the picture. Controls only ever stand on whole pixels, so a picture that grows
## by itself would jerk.
var _camera := Node2D.new()
var _picture := TextureRect.new()
## The picture before, while it melts into the last one.
var _before_camera := Node2D.new()
var _before := TextureRect.new()
var _rain := Rain.new()
var _shade := TextureRect.new()
var _words := TextureRect.new()
## The light that comes out of the torn book, between the last two pictures.
var _glow := ColorRect.new()
## Night over the picture and the words. Everything fades by it.
var _night := ColorRect.new()
var _hint := Label.new()
var _skip := Button.new()
var _on := false
var _skipped := false
var _age := 0.0


func _init() -> void:
	# In front of the curtain, which stays closed behind it.
	layer = 95
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.clip_contents = true
	_root.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			go_on())
	add_child(_root)
	var black := ColorRect.new()
	black.color = Color.BLACK
	_root.add_child(black)
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_before.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_words.stretch_mode = TextureRect.STRETCH_SCALE
	for part: TextureRect in [_picture, _before, _shade, _words]:
		part.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		# These are paintings and smooth letters, not pixel art.
		part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shade.texture = GradientTexture2D.new()
	_shade.texture.fill_to = Vector2(0, 1)
	_shade.texture.width = 4
	_shade.texture.gradient = Gradient.new()
	_shade.texture.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	_shade.texture.gradient.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0.01, 0.42), Color(0, 0, 0.01, 0.86)])
	_night.color = Color.BLACK
	_root.add_child(_camera)
	_camera.add_child(_picture)
	_root.add_child(_before_camera)
	_before_camera.add_child(_before)
	_before_camera.hide()
	_glow.material = ShaderMaterial.new()
	_glow.material.shader = GLOW
	_glow.hide()
	for part: Control in [_rain, _shade, _words, _glow, _night]:
		_root.add_child(part)
	for part: Control in [black, _rain, _glow, _night]:
		part.set_anchors_preset(Control.PRESET_FULL_RECT)
	for part: Control in [black, _picture, _before, _rain, _shade, _words, _glow, _night]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.text = "Tap to go on"
	_hint.modulate.a = 0.0
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_color_override("font_color", Color("b8a8d8"))
	_root.add_child(_hint)
	_skip.text = "Skip"
	_skip.flat = true
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.custom_minimum_size = Vector2(52, 30)
	_skip.modulate = Color(1, 1, 1, 0.55)
	_skip.pressed.connect(func() -> void:
		_skipped = true
		_on = true)
	_root.add_child(_skip)


func _ready() -> void:
	_root.resized.connect(_lay_out)
	_lay_out()


## Shows all of it. The screen is black when it's over.
func play(from := 1) -> void:
	Sounds.music("opening")
	for number in range(from, PAGES + 1):
		await _turn_to(number)
		if _skipped:
			break


func _come_closer(much: float) -> void:
	_camera.scale = Vector2.ONE * much
	_camera.position = _root.size * Vector2(0.5, 0.55) * (1.0 - much)


## What a tap does.
func go_on() -> void:
	if _age > TOO_SOON:
		_on = true


func _process(delta: float) -> void:
	_age += delta
	# Only for those who wait: nobody has to be told twice.
	var waits := _age - 7.0 if page > 1 else _age - 4.0
	_hint.modulate.a = clampf(waits, 0.0, 1.0) * (0.55 + 0.25 * sin(_age * 2.4)) * (1.0 - _night.color.a)


func _turn_to(number: int) -> void:
	page = number
	_age = 0.0
	_on = false
	if _glow.visible:
		_before.texture = _picture.texture
		_before_camera.transform = _camera.transform
		_before_camera.modulate.a = 1.0
		_before_camera.show()
	_picture.texture = load(FOLDER + "page_%d.jpg" % number)
	_picture.material = null
	_words.texture = load(FOLDER + "words_%d.png" % number)
	_words.modulate.a = 0.0
	_rain.visible = number == 5 or _glow.visible
	_rain.modulate.a = 1.0
	var mine := create_tween().set_parallel()
	mine.tween_method(_come_closer, 1.0, CLOSER, SLOWLY).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _glow.visible:
		# The two pictures melt into each other in it, and there he stands.
		for part: CanvasItem in [_before_camera, _rain]:
			mine.tween_property(part, "modulate:a", 0.0, 1.8).set_trans(Tween.TRANS_SINE)
		mine.tween_property(_glow.material, "shader_parameter/book", Vector2(0.488, 0.74), 1.8).set_trans(Tween.TRANS_SINE)
		mine.tween_property(_glow.material, "shader_parameter/power", 0.0, 3.0).set_delay(0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		mine.tween_property(_words, "modulate:a", 1.0, 1.4).set_delay(2.6)
	else:
		mine.tween_property(_night, "color:a", 0.0, 1.5).set_trans(Tween.TRANS_SINE)
		mine.tween_property(_words, "modulate:a", 1.0, 1.1).set_delay(1.0)
	match number:
		3:
			_write(mine)
		6:
			_picture.material = ShaderMaterial.new()
			_picture.material.shader = LIGHT
	_lay_out()
	while not _on and is_inside_tree():
		await get_tree().process_frame
	mine.kill()
	if number == 5 and not _skipped:
		await _light_up()
		if not _skipped:
			return
	var out := create_tween()
	out.tween_property(_night, "color:a", 1.0, 0.25 if _skipped else 0.65).set_trans(Tween.TRANS_SINE)
	await out.finished


## Her words burn into the empty page, letter by letter.
func _write(on: Tween) -> void:
	var look := ShaderMaterial.new()
	look.shader = WRITING
	look.set_shader_parameter("empty_page", load(FOLDER + "page_3_blank.jpg"))
	look.set_shader_parameter("ends", PackedFloat32Array(ENDS))
	look.set_shader_parameter("written", 0.0)
	_picture.material = look
	on.tween_property(look, "shader_parameter/written", float(ENDS.size()), ENDS.size() * LETTER).set_delay(BEFORE_WRITING)


## Light breaks out of the torn book and climbs into the sky.
func _light_up() -> void:
	var look: ShaderMaterial = _glow.material
	look.set_shader_parameter("power", 0.0)
	look.set_shader_parameter("climbs", 0.0)
	look.set_shader_parameter("book", Vector2(0.525, 0.53))
	_glow.show()
	var light := create_tween().set_parallel()
	light.tween_property(_words, "modulate:a", 0.0, 0.6)
	light.tween_property(look, "shader_parameter/power", 1.0, 1.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	light.tween_property(look, "shader_parameter/climbs", 1.0, 1.5).set_delay(0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await light.finished


func _lay_out() -> void:
	var view := _root.size
	var margin: Vector2 = ScreenScale.safe_margin()
	_picture.size = view
	_before.size = view
	_shade.position = Vector2(0, view.y * 0.66)
	_shade.size = Vector2(view.x, view.y - _shade.position.y)
	if _words.texture:
		var wide := _words.texture.get_size() * minf(view.y / WORDS_FOR, (view.x - margin.x * 2 - 12) / _words.texture.get_width())
		_words.size = wide
		_words.position = Vector2((view.x - wide.x) / 2, view.y - wide.y - maxf(view.y * 0.028, margin.y - 4))
	_hint.reset_size()
	_hint.position = Vector2(view.x - margin.x - 10 - FitText.width(_hint.text), 12)
	_skip.position = Vector2(margin.x + 4, 2)


## Rain between the player and the picture, thin and quick.
class Rain extends Control:
	const DROPS := 90
	const LEANS := 0.07

	var _drops: Array[Vector4] = []


	func _process(delta: float) -> void:
		if not visible:
			return
		while _drops.size() < DROPS:
			_drops.append(_new_drop(randf()))
		for i in _drops.size():
			var drop := _drops[i]
			# x and y are parts of the screen, z how close it is, w how long its line is.
			drop.y += delta * (0.9 + drop.z * 1.1)
			_drops[i] = drop if drop.y < 1.1 else _new_drop(-0.15)
		queue_redraw()


	func _new_drop(y: float) -> Vector4:
		var near := randf()
		return Vector4(randf_range(-0.05, 1.05), y, near, 0.03 + near * 0.06)


	func _draw() -> void:
		for drop in _drops:
			var from := Vector2(drop.x - drop.y * LEANS * size.y / size.x, drop.y) * size
			var to := from + Vector2(-LEANS, 1.0) * drop.w * size.y
			draw_line(from, to, Color(0.72, 0.78, 1.0, 0.10 + drop.z * 0.20), 0.2 + drop.z * 0.25, true)
