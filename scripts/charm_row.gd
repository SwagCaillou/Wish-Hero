class_name CharmRow
extends HBoxContainer
## The charms found this run, as small pictures. Tapping one tells what it does.

signal tapped(about: String)


func _init() -> void:
	add_theme_constant_override("separation", 0)
	mouse_filter = MOUSE_FILTER_IGNORE


func refresh() -> void:
	for id in Run.charms.slice(get_child_count()):
		var ware := {"kind": "charm", "id": id}
		var button := TextureButton.new()
		button.focus_mode = FOCUS_NONE
		button.texture_normal = Wares.icon(ware)
		button.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
		button.custom_minimum_size = Vector2(24, 22)
		button.pressed.connect(func() -> void:
			Sounds.play("tap")
			tapped.emit("%s: %s" % [Wares.title(ware), Wares.say(ware)]))
		add_child(button)
