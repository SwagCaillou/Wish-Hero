class_name WareCard
extends Button
## A card for one thing you can win or buy: picture, name, what it does, and a price
## if it has one.

const GOLD := "res://assets/wares/gold.png"

var ware: Dictionary


func _init(which: Dictionary, width: float) -> void:
	ware = which
	focus_mode = FOCUS_NONE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.custom_minimum_size.y = 19
	top.add_child(_picture(Wares.icon(ware)))
	if Wares.label(ware) != "":
		top.add_child(_words(Wares.label(ware), "dcd0f4"))
	column.add_child(top)
	column.add_child(_words(FitText.lines(Wares.title(ware), width - 12), "ffd83c"))
	var about := _words(Wares.say(ware), "ffffff")
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = width - 12
	about.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(about)
	if ware.get("sold", false):
		column.add_child(_words("Sold", "dcd0f4"))
		disabled = true
	elif ware.has("price"):
		var cost := HBoxContainer.new()
		cost.alignment = BoxContainer.ALIGNMENT_CENTER
		cost.add_theme_constant_override("separation", 2)
		cost.add_child(_picture(load(GOLD)))
		cost.add_child(_words(str(ware["price"]), "ffd83c" if Run.gold >= ware["price"] else "ff7a6a"))
		column.add_child(cost)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	margin.add_child(column)
	add_child(margin)
	# The words decide how tall the card is.
	margin.minimum_size_changed.connect(func() -> void: custom_minimum_size = Vector2(width, margin.get_minimum_size().y))
	custom_minimum_size.x = width
	# Taps go to the card, not to what's drawn on it.
	for part: Control in find_children("*", "Control", true, false):
		part.mouse_filter = MOUSE_FILTER_IGNORE


func _picture(texture: Texture2D) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	return picture


func _words(text: String, color: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(color))
	return label
