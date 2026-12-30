class_name Trail
extends Node
## Fading copies of something fast, left behind it so the eye can follow. Add it to the
## picture it should follow; it stops when that picture goes.

const EVERY := 0.028
const LASTS := 0.32

static var _glow: CanvasItemMaterial

var _stage: Node2D
var _tone: Color
var _strength: float
## The copies lie right above this, or right behind the thing itself.
var _above: Node
var _since := 0.0
var _last := Vector2.INF


func _init(stage: Node2D, tone: Color, strength := 0.45, above: Node = null) -> void:
	_stage = stage
	_tone = tone
	_strength = strength
	_above = above
	if _glow == null:
		_glow = CanvasItemMaterial.new()
		_glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD


func _process(delta: float) -> void:
	var thing: Node2D = get_parent()
	_since += delta
	if _since < EVERY or not thing.is_visible_in_tree() or thing.global_position.distance_to(_last) < 2.0:
		return
	_since = 0.0
	_last = thing.global_position
	var ghost := Sprite2D.new()
	ghost.texture = thing.sprite_frames.get_frame_texture(thing.animation, thing.frame) if thing is AnimatedSprite2D else thing.texture
	ghost.centered = thing.centered
	ghost.offset = thing.offset
	ghost.flip_h = thing.flip_h
	ghost.flip_v = thing.flip_v
	ghost.modulate = Color(_tone, _strength)
	ghost.material = _glow
	_stage.add_child(ghost)
	ghost.global_transform = thing.global_transform
	if _above:
		_stage.move_child(ghost, _above.get_index() + 1)
	else:
		ghost.z_index = thing.z_index - 1
	var fade := ghost.create_tween()
	fade.tween_property(ghost, "modulate:a", 0.0, LASTS)
	fade.tween_callback(ghost.queue_free)