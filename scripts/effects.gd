class_name Effects
extends RefCounted
## Plays the spell effects in assets/effects.

## Everything plays this much slower than it was drawn, so there is time to see it.
const PACE := 0.7

static var _info := {}


## How far an effect reaches to the right of the point where it plays.
static func reach(id: String) -> float:
	var info := _about(id)
	return float(info["w"]) - float(info["px"])


## How long an effect takes until it lands: until its brightest moment.
static func moment(id: String) -> float:
	var info := _about(id)
	return float(info["hit"]) * float(info["ms"]) / 1000.0 / PACE


## Whether an effect grows from the ground. The others are centered on a body.
static func stands(id: String) -> bool:
	var info := _about(id)
	return float(info["py"]) >= float(info["h"]) * 0.65


static func _about(id: String) -> Dictionary:
	if _info.is_empty():
		_info = JSON.parse_string(FileAccess.get_file_as_string("res://assets/effects/effects.json"))
	return _info[id]


## Plays an effect once at a position and removes it. Looping ones run for
## `seconds`. Returns the sprite so callers can move it.
static func play(parent: Node, id: String, at: Vector2, size := 1.0, seconds := 0.0) -> AnimatedSprite2D:
	var info := _about(id)
	var sheet: Texture2D = load("res://assets/effects/%s.png" % id)
	var cell := Vector2(info["w"], info["h"])
	var frames := SpriteFrames.new()
	frames.set_animation_speed("default", 1000.0 / float(info["ms"]))
	frames.set_animation_loop("default", info["loop"])
	for i in int(info["frames"]):
		var region := AtlasTexture.new()
		region.atlas = sheet
		region.region = Rect2(Vector2(i % int(info["cols"]), i / int(info["cols"])) * cell, cell)
		frames.add_frame("default", region)

	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.centered = false
	var pivot := Vector2(info["px"], info["py"])
	sprite.offset = -(pivot if pivot != Vector2.ZERO else cell / 2)
	sprite.position = at
	sprite.scale = Vector2.ONE * size
	sprite.z_index = 20
	parent.add_child(sprite)
	sprite.play()
	if not info["loop"]:
		sprite.speed_scale = PACE
	if info["loop"]:
		sprite.create_tween().tween_callback(sprite.queue_free).set_delay(maxf(seconds, 0.9))
	else:
		sprite.animation_finished.connect(sprite.queue_free)
	return sprite
