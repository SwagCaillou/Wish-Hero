class_name WorldTitle
extends Control
## The name of a world when the wizard gets there. Night lies over the map, mist drifts by, and
## thorny letters come out of the dark. A tap sends it away sooner.
##
## Each world has a picture of its name, assets/ui/world_1.png and so on, made by
## plan/art-tools/worldtitle.cs.

const LOOK := preload("res://assets/shaders/world_title.gdshader")
const LEAVES := [Color("6d8a3a"), Color("8c7a34"), Color("a0612c"), Color("4c6634")]

var _world := 1
var _cover := ColorRect.new()
var _letters := Sprite2D.new()
var _number := Label.new()
var _light: Sprite2D
var _mist: Array[Node2D] = []
var _leaves: Array = []
var _hurried := false
## How much of everything but the darkness can be seen.
var _seen := 0.0


func _init(world: int) -> void:
	_world = world
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_cover.color = Color(0.012, 0.024, 0.028, 0.93)
	_cover.set_anchors_preset(PRESET_FULL_RECT)
	_cover.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_cover)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_hurried = true


func play() -> void:
	var view := get_viewport_rect().size
	var middle := (view * Vector2(0.5, 0.47)).round()
	for i in ceili(view.x / 160.0) + 2:
		for side: int in [1, -1]:
			# Doubled upside down, so neither edge of the mist is hard.
			var bank := Effects.play(self, "fog-bank", Vector2(i * 160.0, middle.y + 26 + (-26 if side == 1 else 26)), 1.0, 30.0)
			bank.scale.y = side
			bank.modulate = Color(0.5, 0.68, 0.58, 0.0)
			bank.z_index = 0
			_mist.append(bank)
	_light = WishArt.soft_light(Color("9aa858"), 120)
	_light.position = middle
	_light.scale = Vector2(1.7, 0.75)
	add_child(_light)
	for i in 26:
		_leaves.append({"at": Vector2(randf() * view.x, randf_range(-60, view.y)), "speed": randf_range(9, 20), "sway": randf() * TAU, "tone": LEAVES.pick_random(), "size": Vector2(2, 1 + randi() % 2)})
	_letters.texture = load("res://assets/ui/world_%d.png" % _world)
	_letters.position = middle
	_letters.material = ShaderMaterial.new()
	_letters.material.shader = LOOK
	_letters.material.set_shader_parameter("shown", 0.0)
	_letters.material.set_shader_parameter("glint", -1.0)
	add_child(_letters)
	_number.text = "W O R L D   %d" % _world
	_number.add_theme_color_override("font_color", Color("9aa884"))
	add_child(_number)
	_number.position = Vector2(roundf(middle.x - FitText.width(_number.text) / 2), middle.y - 58)
	_number.modulate.a = 0.0

	Sounds.play("wind", -9.0, 0.7)
	_change(self, "_seen", 1.0, 1.2)
	await _wait(0.45)
	Sounds.play("boom", -6.0, 0.55)
	Sounds.play("creak", -10.0, 0.6)
	_change(_letters.material, "shader_parameter/shown", 1.0, 1.2)
	_change(_number, "modulate:a", 1.0, 1.4)
	await _wait(1.15)
	_change(_letters.material, "shader_parameter/glint", 1.6, 0.9).from(-0.4)
	await _wait(1.75)
	var seconds := 0.25 if _hurried else 0.55
	_change(_letters.material, "shader_parameter/shown", 0.0, seconds)
	_change(_number, "modulate:a", 0.0, seconds)
	_change(self, "_seen", 0.0, seconds)
	await _change(_cover, "color:a", 0.0, seconds * 1.6).finished
	queue_free()


func _process(delta: float) -> void:
	for i in _mist.size():
		if is_instance_valid(_mist[i]):
			_mist[i].position.x -= delta * 7.0
			_mist[i].modulate.a = _seen * 0.42
	if _light:
		_light.modulate.a = _seen * 0.3
	for leaf: Dictionary in _leaves:
		leaf["sway"] += delta * 1.6
		leaf["at"] += Vector2(-6 + sin(leaf["sway"]) * 14, leaf["speed"]) * delta
	queue_redraw()


## Leaves, falling through the dark. They're drawn on the cover, behind the letters.
func _draw() -> void:
	if not _cover.draw.is_connected(_draw_leaves):
		_cover.draw.connect(_draw_leaves)
	_cover.queue_redraw()


func _draw_leaves() -> void:
	for leaf: Dictionary in _leaves:
		_cover.draw_rect(Rect2(leaf["at"].round(), leaf["size"]), Color(leaf["tone"], 0.75 * _seen))


func _change(thing: Object, what: NodePath, to: Variant, seconds: float) -> PropertyTweener:
	return create_tween().tween_property(thing, what, to, seconds)


func _wait(seconds: float) -> void:
	while seconds > 0.0 and not _hurried and is_inside_tree():
		await get_tree().process_frame
		seconds -= get_process_delta_time()
