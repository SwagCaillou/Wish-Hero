class_name StoryPanel
extends Control
## The battle log: everything that has happened in this battle, turn by turn. Drag or use the
## mouse wheel to read back. A tap beside it, or on the scroll button, closes it again.

const WIDTH := 270.0

var _story: BattleStory
var _panel := PanelContainer.new()
var _scroll := ScrollContainer.new()
var _list := VBoxContainer.new()


func _init(story: BattleStory) -> void:
	_story = story
	set_anchors_preset(PRESET_FULL_RECT)
	hide()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	column.add_child(_label("Battle log", Color("ffd83c")))
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 1)
	_scroll.add_child(_list)
	column.add_child(_scroll)
	_panel.add_child(column)
	add_child(_panel)
	gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			Sounds.play("tap")
			hide())
	story.changed.connect(func() -> void:
		if visible:
			_fill())


func toggle() -> void:
	visible = not visible
	if visible:
		_fit()
		_fill()


func _fit() -> void:
	var view := get_viewport_rect().size
	var margin: Vector2 = ScreenScale.safe_margin()
	_panel.position = Vector2(roundf((view.x - WIDTH) / 2), 30)
	_panel.size = Vector2(WIDTH, view.y - margin.y - BattleHud.HEIGHT - 36)


func _fill() -> void:
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	var turn := -1
	for line in _story.lines:
		if line["turn"] != turn:
			turn = line["turn"]
			_list.add_child(_label("Turn %d" % turn if turn > 0 else "Before the first turn", Color("a898c8")))
		_list.add_child(_label(FitText.lines(BattleStory.text(line), WIDTH - 34), line["color"]))
	if _story.lines.is_empty():
		_list.add_child(_label("Nothing has happened yet.", Color("a898c8")))
	# The newest is at the bottom.
	if is_inside_tree():
		await get_tree().process_frame
	_scroll.scroll_vertical = int(_list.size.y)


func _label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label