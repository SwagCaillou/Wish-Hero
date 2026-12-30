class_name BattleHud
extends CanvasLayer
## Everything on top of the battle: bars, the menu and messages.
## It only shows things and reports taps; battle.gd makes the decisions.
##
## Spells and items open a bigger menu with a card for each, and the battle moves up to make
## room. Anything meant for one enemy asks who it's for afterwards.

## action is "attack", "defend", "spell" or "item"; index picks the spell or item.
signal chosen(action: String, index: int)
## The player would rather pick something else than a target.
signal went_back
## Another menu is open now: "main", "spells", "items" or "target".
signal opened(which: String)
## The menu is this much taller than usual now.
signal grew(by: float)

const HEIGHT := 50

var wish_box: WishBox
var choice_box := ChoiceBox.new()
var menu := HBoxContainer.new()
## The cards of the bigger menu.
var cards := GridContainer.new()
var pause_menu := PauseMenu.new("battle")
## Tips for new players, right under the messages.
var tip := TipNote.new(func(_size: Vector2) -> Vector2: return Vector2(_root.size.x / 2, _message_box.position.y + (_message_box.size.y + 5 if _message_box.visible else 0.0)))

var _root := Control.new()
var _bottom := PanelContainer.new()
var _list := HBoxContainer.new()
var _prompt := HBoxContainer.new()
var _question := Label.new()
var _tags: Array[FoeTag] = []
var _hp := StatBar.new("HP", Color("d64444"))
var _mana := StatBar.new("MP", Color("4c88dc"))
var _wish := StatBar.new("WISH", Color("e0a024"))
## What is happening, one line under another. Only what the wizard and the enemies do: what's
## known about an enemy is over its head, see FoeTag.
var _message := VBoxContainer.new()
var _message_box := PanelContainer.new()
var story_panel: StoryPanel
var story_button := StoryButton.new()
var gear := GearButton.new()
var peek := PeekButton.new()
var _charms := CharmRow.new()
var _state := {}
var _skip := false
## Which menu is open: "main", "spells", "items" or "target".
var _open := "main"
## Returns the symbols beside everyone in the battle, for SymbolTip.
var _fighter_symbols: Callable


func setup(book: WishBook, find_symbols: Callable, story: BattleStory) -> void:
	_fighter_symbols = find_symbols
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 1)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	for bar: StatBar in [_hp, _mana, _wish]:
		bar.custom_minimum_size.x = 92
		stats.add_child(bar)
	menu.add_theme_constant_override("separation", 2)
	cards.columns = 2
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["h_separation", "v_separation"]:
		cards.add_theme_constant_override(side, 2)
	_list.add_theme_constant_override("separation", 3)
	_list.add_child(cards)
	_list.add_child(_back_button(func() -> void: show_menu()))
	_question.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_question.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt.add_child(_question)
	_prompt.add_child(_back_button(func() -> void: went_back.emit()))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(stats)
	for part: Control in [menu, _list, _prompt]:
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(part)
	_bottom.add_child(row)
	_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_bottom)

	_message.add_theme_constant_override("separation", 0)
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message_box.add_child(_message)
	_message_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_message_box)
	_charms.refresh()
	_root.add_child(_charms)
	story_panel = StoryPanel.new(story)
	story_button.pressed.connect(func() -> void:
		Sounds.play("tap")
		story_panel.toggle())
	story_panel.visibility_changed.connect(_place_message)
	_root.add_child(story_panel)
	# Above the panel, so the same button closes it.
	for button: Button in [gear, peek, story_button]:
		button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_root.add_child(button)
	gear.pressed.connect(func() -> void: pause_menu.open())
	_root.add_child(tip)
	wish_box = WishBox.new(book)
	_root.add_child(wish_box)
	_root.add_child(choice_box)
	_root.add_child(SymbolTip.new(_symbols))
	_root.add_child(pause_menu)
	get_window().size_changed.connect(_fit)
	_fit()


func set_state(state: Dictionary) -> void:
	_state = state
	_hp.show_value(state["hp"], state["max_hp"], "%d/%d +%d" % [state["hp"], state["max_hp"], state["block"]] if state["block"] > 0 else "")
	_mana.show_value(state["mana"], state["max_mana"])
	var charge: float = state["charge"]
	_wish.notch = state["wish_ready"]
	_wish.color = Color("ffc53a") if charge >= 1.0 else Color("b5802a")
	wish_box.charge = charge
	_wish.show_value(charge, 1.0, "FULL" if charge >= 1.0 else ("WEAK" if charge >= state["wish_ready"] else "%d%%" % int(charge * 100)))

## Slides in after a boss's entrance, which has the screen to itself.
func arrive() -> void:
	show()
	var rest := _bottom.position.y
	create_tween().tween_property(_bottom, "position:y", rest, 0.35).from(rest + HEIGHT + 6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## One message above the battle, or none.
func say(text: String) -> void:
	tell([] if text == "" else [[text, Color.WHITE]])


## What is happening, as [words, color] for each line. It stays until something else does.
func tell(lines: Array) -> void:
	for old in _message.get_children():
		_message.remove_child(old)
		old.queue_free()
	for line: Array in lines:
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text = FitText.lines(line[0], _message_room())
		label.add_theme_color_override("font_color", line[1])
		_message.add_child(label)
	_place_message()


## Someone in the battle speaks.
func speak(foe: Fighter, line: String) -> void:
	var bubble := SpeechBubble.new(foe, line)
	_root.add_child(bubble)
	_root.move_child(bubble, 0)


## Everything written above the battle right now.
func words() -> String:
	return "\n".join(_message.get_children().map(func(label: Label) -> String: return label.text))


## How far down the messages, the buttons and the charms reach between a left and a right side.
## The numbers over someone tall stay under them.
func roof(left: float, right: float) -> float:
	var lowest := 0.0
	for part: Control in [_message_box, gear, peek, story_button, _charms]:
		var room := part.get_global_rect()
		if part.is_visible_in_tree() and room.position.x < right and room.end.x > left:
			lowest = maxf(lowest, room.end.y)
	return lowest


func _place_message() -> void:
	_message_box.visible = _message.get_child_count() > 0 and not story_panel.visible and _open == "main"
	_message_box.reset_size()
	_message_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 5)


## A deed for the ages. It stays long enough to read, or until a tap.
func celebrate(deed: String) -> void:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	for line: Array in [["Achievement", Color("ffd83c"), 10], [FitText.lines(Roster.DEEDS[deed]["title"], _root.size.x - 80, 20), Color.WHITE, 20], [Roster.DEEDS[deed]["say"], Color("9cd0fa"), 10]]:
		var label := Label.new()
		label.text = line[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", line[1])
		label.add_theme_font_size_override("font_size", line[2])
		column.add_child(label)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.add_child(column)
	card.add_child(margin)
	_root.add_child(card)
	card.reset_size()
	var rest := ((_root.size - card.size) / 2 - Vector2(0, 24)).round()
	card.position = Vector2(rest.x, -card.size.y)
	Sounds.play("discover")
	Sounds.play("shiny")
	create_tween().tween_property(card, "position:y", rest.y, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_skip = false
	var time := 0.0
	while time < 3.6 and not (_skip and time > 0.5) and is_inside_tree():
		await get_tree().process_frame
		time += get_process_delta_time()
	var leave := create_tween()
	leave.tween_property(card, "modulate:a", 0.0, 0.3)
	await leave.finished
	card.queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_skip = true


## How wide a message can be between the charms and the buttons in the corners.
func _message_room() -> float:
	var middle := _root.get_viewport_rect().size.x / 2
	return maxf(minf(middle - _charms.position.x - _charms.get_combined_minimum_size().x, story_button.get_global_rect().position.x - middle) * 2 - 18, 160)


func _symbols() -> Array:
	return [] if wish_box.visible or choice_box.visible or story_panel.visible or pause_menu.visible else _charms.symbols() + _fighter_symbols.call()


func show_menu(which := "main") -> void:
	_open = which
	menu.visible = which == "main"
	_list.visible = which in ["spells", "items"]
	_prompt.visible = which == "target"
	# Names go where these are, over the enemies' heads.
	for button: Button in [gear, story_button, peek]:
		button.visible = which == "main" and (button != peek or Progress.DEVELOPER)
	match which:
		"main":
			_fill_main()
		"spells":
			var known: Array = _state["spells"].keys()
			_fill_cards(known.map(func(i: int) -> Control:
				var cost: int = _state["spells"][i]
				return _card({"kind": "spell", "id": i}, "%d MP" % cost, _state["mana"] >= cost, "spell", i)), Run.MAX_SPELLS)
		"items":
			_fill_cards(_carried().map(func(i: int) -> Control: return _card({"kind": "item", "id": i}, "", true, "item", i)), 2)
	_place_message()
	opened.emit(which)
	# The words decide how tall the cards are, which takes a moment to work out.
	for frame in 2:
		if is_inside_tree():
			await get_tree().process_frame
	if _open == which and is_inside_tree():
		grew.emit(maxf(_bottom.size.y - HEIGHT, 0.0))


func open_menu() -> String:
	return _open


## Asks who something is for. The answer is a tap on an enemy, which battle.gd notices.
func ask_target(what: String) -> void:
	_question.text = "%s\nWho is it for?" % what
	show_menu("target")


## Names over the enemies' heads, with what's known about each. Empty to take them away.
func show_tags(foes: Array, known: Callable) -> void:
	for tag in _tags:
		if is_instance_valid(tag):
			tag.queue_free()
	_tags.clear()
	# Whatever is being said makes room for the names.
	for part in _root.get_children():
		if part is SpeechBubble:
			part.visible = foes.is_empty()
	for foe: Fighter in foes:
		var tag := FoeTag.new(foe, known.call(foe))
		_tags.append(tag)
		tag.beside = foes.filter(func(other: Fighter) -> bool: return other.home.x > foe.home.x and other.data.has("hint")).pop_front()
		_root.add_child(tag)
		_root.move_child(tag, 0)


func _fill_main() -> void:
	for button in menu.get_children():
		menu.remove_child(button)
		button.queue_free()
	_add_button(MainButton.new("Attack", [_state["attack"], "+%d MP" % Battle.ATTACK_MANA]), func() -> void: chosen.emit("attack", 0))
	_add_button(MainButton.new("Defend", ["Half damage", "+%d MP" % Battle.GUARD_MANA]), func() -> void: chosen.emit("defend", 0))
	_add_button(MainButton.new("Spells", ["%d known" % _state["spells"].size()]), show_menu.bind("spells"))
	_add_button(MainButton.new("Items", ["%d of %d" % [_carried().size(), Run.MAX_ITEMS]]), show_menu.bind("items"), not _carried().is_empty())
	_add_button(WishButton.new(_state["charge"] >= 1.0), wish_box.open, _state["charge"] >= _state["wish_ready"])


## Fills the bigger menu, two cards next to each other, up to this many places.
func _fill_cards(filled: Array, places: int) -> void:
	for old in cards.get_children():
		cards.remove_child(old)
		old.queue_free()
	for card: Control in filled:
		cards.add_child(card)
	while cards.get_child_count() % 2 == 1 or cards.get_child_count() < 2:
		cards.add_child(MoveCard.new({}) if cards.get_child_count() < places else Control.new())
	_list.modulate.a = 0.0
	create_tween().tween_property(_list, "modulate:a", 1.0, 0.16)


func _card(ware: Dictionary, cost: String, affordable: bool, action: String, index: int) -> MoveCard:
	var card := MoveCard.new(ware, cost, affordable)
	card.pressed.connect(func() -> void:
		Sounds.play("tap")
		chosen.emit(action, index))
	return card


## Every single item in the bag, one after another.
func _carried() -> Array:
	var all := []
	for i in Roster.ITEMS.size():
		for n: int in _state["items"][i]:
			all.append(i)
	return all


func hide_menu() -> void:
	story_panel.hide()
	show_menu()
	for button: Button in menu.get_children():
		button.disabled = true


func _add_button(button: Button, action: Callable, enabled := true) -> void:
	button.disabled = not enabled
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.pressed.connect(func() -> void: Sounds.play("tap"))
	button.pressed.connect(action)
	menu.add_child(button)


func _back_button(action: Callable) -> Button:
	var button := Button.new()
	button.text = "Back"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.x = 44
	button.pressed.connect(func() -> void:
		Sounds.play("tap")
		action.call())
	return button


func _fit() -> void:
	var margin: Vector2 = ScreenScale.safe_margin()
	_bottom.offset_left = margin.x + 2
	_bottom.offset_right = -margin.x - 2
	_bottom.offset_bottom = -margin.y - 1
	_bottom.offset_top = -margin.y - 1 - HEIGHT
	var right: float = -margin.x - 6
	for button: Button in [gear, peek, story_button]:
		if button.visible:
			button.offset_right = right
			button.offset_top = 5
			right -= 29
	_charms.position = Vector2(margin.x + 6, 5)