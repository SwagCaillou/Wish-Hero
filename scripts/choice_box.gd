class_name ChoiceBox
extends Control
## A panel in the middle of the screen with one or more buttons, and cards above
## them when there are wares to show.
## Use it like this: var picked: int = await box.ask("Title", "Text", ["Yes", "No"])
## Cards count first: with 3 wares, 0 to 2 are the cards and 3 is the first button.

signal picked(index: int)

const CARD_WIDTH := 104

var cards := HBoxContainer.new()
var buttons := HBoxContainer.new()

var _panel := PanelContainer.new()
var _title := Label.new()
var _text := Label.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	hide()
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.02, 0.1, 0.55)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dim)
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", Color("ffd83c"))
	_text.custom_minimum_size.x = 250
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for row: HBoxContainer in [cards, buttons]:
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6 if row == buttons else 3)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	for part: Control in [_title, _text, cards, buttons]:
		column.add_child(part)
	for label: Label in [_title, _text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.add_child(column)
	_panel.add_child(margin)
	_panel.grow_horizontal = GROW_DIRECTION_BOTH
	_panel.grow_vertical = GROW_DIRECTION_BOTH
	add_child(_panel)


func ask(title: String, text: String, choices: Array, wares: Array = []) -> int:
	_title.text = title
	_text.text = text
	for row: HBoxContainer in [cards, buttons]:
		for old in row.get_children():
			row.remove_child(old)
			old.queue_free()
	# Many cards have to share the width between the phone's rounded corners.
	var room: float = get_viewport_rect().size.x - ScreenScale.safe_margin().x * 2 - 34
	for i in wares.size():
		var card := WareCard.new(wares[i], minf(CARD_WIDTH, floorf(room / wares.size()) - 3))
		card.pressed.connect(_pick.bind(i))
		cards.add_child(card)
	cards.visible = not wares.is_empty()
	buttons.visible = not choices.is_empty()
	for i in choices.size():
		var button := Button.new()
		button.text = choices[i]
		button.theme_type_variation = &"GoldButton"
		button.custom_minimum_size = Vector2(104, 28)
		button.focus_mode = FOCUS_NONE
		button.pressed.connect(_pick.bind(wares.size() + i))
		buttons.add_child(button)
	show()
	_panel.reset_size()
	_panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	return await picked


## Asks what to leave behind when there's no room for a ware. Returns that, or {}
## when there's room, or null when the player would rather keep everything.
func make_room(ware: Dictionary) -> Variant:
	var held := Wares.in_the_way(ware)
	if held.is_empty():
		return {}
	var picked: int
	if ware["kind"] == "spell":
		picked = await ask("You know %d spells" % held.size(), "That's all you can hold. Which one will you let go of to learn %s?" % Wares.title(ware), ["Keep them all"], held)
	else:
		picked = await ask("Your bag is full", "It holds %d items. What will you leave behind for the %s?" % [Run.MAX_ITEMS, Wares.title(ware)], ["Keep them all"], held)
	return held[picked] if picked < held.size() else null


func _pick(index: int) -> void:
	hide()
	Sounds.play("tap")
	picked.emit(index)
