class_name MoveCard
extends Button
## One spell or item in the battle menu: its picture, its name, what it costs, and what it
## does. The words decide how tall it is.

var ware: Dictionary


## Without a ware it's an empty place, to show there's room for more.
func _init(which: Dictionary, cost := "", affordable := true) -> void:
	ware = which
	focus_mode = FOCUS_NONE
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	disabled = ware.is_empty() or not affordable
	if ware.is_empty():
		text = "Empty"
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	var picture := TextureRect.new()
	picture.texture = Wares.icon(ware)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	picture.custom_minimum_size.x = 18
	picture.modulate.a = 1.0 if affordable else 0.45
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 1)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := HBoxContainer.new()
	var title := _label(Wares.title(ware), "ffd83c" if affordable else "a89cc0")
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	if cost != "":
		top.add_child(_label(cost, "9cd0fa" if affordable else "ff7a6a"))
	words.add_child(top)
	var about := _label(Wares.does(ware), "ffffff" if affordable else "a89cc0")
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(about)
	row.add_child(picture)
	row.add_child(words)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side: Array in [["left", 5], ["right", 7], ["top", 4], ["bottom", 6]]:
		margin.add_theme_constant_override("margin_" + side[0], side[1])
	margin.add_child(row)
	add_child(margin)
	margin.minimum_size_changed.connect(func() -> void: custom_minimum_size.y = margin.get_minimum_size().y)
	# Taps go to the card, not to what's drawn on it.
	for part: Control in find_children("*", "Control", true, false):
		part.mouse_filter = MOUSE_FILTER_IGNORE


func _label(words: String, color: String) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_color_override("font_color", Color(color))
	return label