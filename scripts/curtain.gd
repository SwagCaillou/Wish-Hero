class_name Curtain
extends CanvasLayer
## Fades to black and back between the map and a battle, so nothing cuts from one to the other.

var _cover := ColorRect.new()


func _init(dark: float) -> void:
	layer = 90
	_cover.color = Color(0.02, 0.02, 0.05, dark)
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover)


## Gets dark, and stays dark until the screen changes or the curtain it returns is freed.
static func close(on: Node, seconds := 0.4) -> Curtain:
	var curtain := Curtain.new(0.0)
	on.add_child(curtain)
	var fade := curtain.create_tween()
	fade.tween_property(curtain._cover, "color:a", 1.0, seconds)
	await fade.finished
	return curtain


## Starts dark and lets the light in.
static func open(on: Node, seconds := 0.5) -> void:
	var curtain := Curtain.new(1.0)
	on.add_child(curtain)
	var fade := curtain.create_tween()
	fade.tween_property(curtain._cover, "color:a", 0.0, seconds)
	fade.tween_callback(curtain.queue_free)