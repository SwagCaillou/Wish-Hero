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
var _log := BattleLog.new()
## What the wizard has, in the corners, for when they're spending gold.
var _health := VBoxContainer.new()
var _hp := StatBar.new("HP", Color("d64444"))
var _mana := StatBar.new("MP", Color("4c88dc"))
var _purse := Purse.new()
var _column := VBoxContainer.new()
var _heading := VBoxContainer.new()
var _margin := MarginContainer.new()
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
	_heading.size_flags_horizontal = SIZE_EXPAND_FILL
	_heading.add_child(_title)
	_heading.add_child(_text)
	_health.add_theme_constant_override("separation", 1)
	_health.size_flags_vertical = SIZE_SHRINK_CENTER
	for bar: StatBar in [_hp, _mana]:
		bar.custom_minimum_size = Vector2(58, 12)
		_health.add_child(bar)
	var head := HBoxContainer.new()
	for part: Control in [_health, _heading, _purse]:
		head.add_child(part)
	for part: Control in [head, cards, buttons]:
		_column.add_child(part)
	for label: Label in [_title, _text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for side in ["left", "right", "top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, 8)
	_margin.add_child(_column)
	_panel.add_child(_margin)
	_panel.grow_horizontal = GROW_DIRECTION_BOTH
	_panel.grow_vertical = GROW_DIRECTION_BOTH
	add_child(_panel)


## Asks, and returns what was picked. A choice can be [words, price] to show what it costs.
## spending: also shows the wizard's gold, bag, health and mana.
func ask(title: String, text: String, choices: Array, wares: Array = [], spending := false) -> int:
	for part: Control in [_health, _purse]:
		part.visible = spending
	# A shop has a lot to show on a phone, so everything moves closer together.
	_heading.add_theme_constant_override("separation", 2 if spending else 8)
	_column.add_theme_constant_override("separation", 6 if spending else 8)
	for side in ["top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, 5 if spending else 8)
	if spending:
		_hp.show_value(Run.hp, Roster.HERO["hp"])
		_mana.show_value(Run.mana, Run.max_mana())
		_purse.queue_redraw()
	_title.text = FitText.lines(title, get_viewport_rect().size.x - ScreenScale.safe_margin().x * 2 - (170 if spending else 40), 20)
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
		if choices[i] is Array:
			_add_price(button, choices[i][0], choices[i][1])
		else:
			button.text = choices[i]
		button.theme_type_variation = &"GoldButton"
		button.custom_minimum_size = Vector2(104, 28)
		button.focus_mode = FOCUS_NONE
		button.pressed.connect(_pick.bind(wares.size() + i))
		buttons.add_child(button)
	show()
	_panel.reset_size()
	_panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	var asked := Time.get_ticks_msec()
	var choice: int = await picked
	var offered := wares.map(func(ware: Dictionary) -> String: return Wares.title(ware) + (" (%d gold)" % ware["price"] if ware.has("price") else "")) + choices.map(func(option: Variant) -> String: return "%s (%d gold)" % option if option is Array else str(option))
	_log.note("- %s: %s Could pick: %s. Picked after %.0f s: %s" % [title, text, "; ".join(offered), (Time.get_ticks_msec() - asked) / 1000.0, offered[choice]])
	return choice


## Puts words, a coin and a price on a button.
func _add_price(button: Button, words: String, price: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_bottom = -2
	var coin := TextureRect.new()
	coin.texture = load(WareCard.GOLD)
	coin.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	var labels: Array[Label] = [Label.new(), Label.new()]
	labels[0].text = words
	labels[1].text = str(price)
	for label in labels:
		label.add_theme_color_override("font_color", button.get_theme_color("font_color", &"GoldButton"))
		label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	if Run.gold < price:
		labels[1].add_theme_color_override("font_color", Color("a01c1c"))
	for part: Control in [labels[0], coin, labels[1]]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(part)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(row)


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
