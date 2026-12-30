extends Node
## Zooms the game by a whole number so every art pixel is the same size, and
## fills the whole screen. The game area is at least 234 pixels tall (usually
## 234 to 280) and its width depends on the phone, so anchor UI to the edges.
## Godot's own integer scaling adds black bars instead.

const MIN_HEIGHT := 234

## The margins of a phone, to try them out on a computer.
var pretend := Vector2.ZERO


func _ready() -> void:
	get_window().size_changed.connect(_apply)
	_apply()


## Space to leave empty around the edges for the phone's camera cutout and
## home bar, in game pixels: x is the wider side margin, y is the bottom.
func safe_margin() -> Vector2:
	if not OS.has_feature("mobile"):
		return pretend
	var window := get_window()
	var safe := DisplayServer.get_display_safe_area()
	var right := window.size.x - safe.end.x
	var bottom := window.size.y - safe.end.y
	return (Vector2(maxi(safe.position.x, right), maxi(bottom, 0)) / window.content_scale_factor).ceil()


func _apply() -> void:
	var window := get_window()
	var zoom := maxi(1, floori(window.size.y / float(MIN_HEIGHT)))
	if window.content_scale_factor != zoom:
		window.content_scale_factor = zoom
