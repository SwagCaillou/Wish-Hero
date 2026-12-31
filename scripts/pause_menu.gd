class_name PauseMenu
extends Control
## Everything stands still while this is open. Music and sounds, screen shake, and the ways out
## of a run. The gear in the corner opens it.

## The player wants to see how the story begins once more.
signal opening_asked

## Where it is: "title", "map" or "battle".
var _where := ""
var _panel := PanelContainer.new()
var _column := VBoxContainer.new()


func _init(where: String) -> void:
	_where = where
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_preset(PRESET_FULL_RECT)
	hide()
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.02, 0.1, 0.66)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dim)
	_column.add_theme_constant_override("separation", 6)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	margin.add_child(_column)
	_panel.add_child(margin)
	_panel.grow_horizontal = GROW_DIRECTION_BOTH
	_panel.grow_vertical = GROW_DIRECTION_BOTH
	add_child(_panel)


func open() -> void:
	get_tree().paused = true
	Sounds.play("tap")
	_show_settings()
	show()


func close() -> void:
	get_tree().paused = false
	hide()


func _show_settings() -> void:
	_clear("Settings" if _where == "title" else "Paused")
	var music := VolumeDial.new("Music", Progress.music_volume)
	music.changed.connect(func(amount: float) -> void: Progress.set_music(amount))
	var sounds := VolumeDial.new("Sounds", Progress.sound_volume)
	sounds.changed.connect(func(amount: float) -> void:
		Progress.set_sounds(amount)
		Sounds.play("hit"))
	for dial: VolumeDial in [music, sounds]:
		dial.size_flags_horizontal = SIZE_SHRINK_CENTER
		_column.add_child(dial)
	var shake := _button("Screen shake: %s" % ("on" if Progress.shake_on else "off"), func() -> void:
		Progress.set_shake(not Progress.shake_on)
		_show_settings())
	shake.size_flags_horizontal = SIZE_SHRINK_CENTER
	_column.add_child(shake)
	if _where == "title":
		if Progress.seen_opening:
			var story := _button("Watch the opening", func() -> void:
				close()
				opening_asked.emit())
			story.size_flags_horizontal = SIZE_SHRINK_CENTER
			_column.add_child(story)
		_add_row([_button("Done", close, true)])
		return
	_add_row([
		_button("Keep playing", close, true),
		_button("To the title", _ask_to_leave),
		_button("Give up", _ask_to_give_up),
	])


func _ask_to_leave() -> void:
	if _where == "map":
		_leave()
		return
	_ask("Leave the battle?", "Your run is saved. You'll be back on the map, just before this battle.", "To the title", _leave)


func _ask_to_give_up() -> void:
	_ask("Give up this run?", "It ends here. Your discoveries are kept, everything you carry is lost.", "Give up", func() -> void:
		get_tree().paused = false
		Run.give_up())


func _leave() -> void:
	await Curtain.close(self)
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _ask(title: String, words: String, yes: String, action: Callable) -> void:
	_clear(title)
	var label := Label.new()
	label.text = FitText.lines(words, 250)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(label)
	_add_row([_button(yes, action), _button("Keep playing", close, true)])


func _clear(title: String) -> void:
	for old in _column.get_children():
		_column.remove_child(old)
		old.queue_free()
	var heading := Label.new()
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 20)
	heading.add_theme_color_override("font_color", Color("ffd83c"))
	_column.add_child(heading)
	_center.call_deferred()


## In the middle, however much there is to show.
func _center() -> void:
	_panel.reset_size()
	_panel.set_anchors_and_offsets_preset(PRESET_CENTER)


func _add_row(buttons: Array) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	for button: Button in buttons:
		row.add_child(button)
	_column.add_child(row)


func _button(words: String, action: Callable, gold := false) -> Button:
	var button := Button.new()
	button.text = words
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(92, 26)
	if gold:
		button.theme_type_variation = &"GoldButton"
	button.pressed.connect(func() -> void:
		Sounds.play("tap")
		action.call())
	return button