class_name BattleHud
extends CanvasLayer
## Everything on top of the battle: bars, buttons and messages.
## It only shows things and reports taps; battle.gd makes the decisions.

## action is "attack", "spell" or "item"; index picks the spell or item.
signal chosen(action: String, index: int)

const HEIGHT := 50

var wish_box: WishBox
var choice_box := ChoiceBox.new()
var menu := HBoxContainer.new()

var _root := Control.new()
var _bottom := PanelContainer.new()
var _hp := StatBar.new("HP", Color("d64444"))
var _mana := StatBar.new("MP", Color("4c88dc"))
var _wish := StatBar.new("WISH", Color("e0a024"))
var _message := Label.new()
var _message_box := PanelContainer.new()
var _sound := SoundButton.new()
var _charms := CharmRow.new()
var _state := {}


func setup(book: WishBook) -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 1)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	for bar: StatBar in [_hp, _mana, _wish]:
		bar.custom_minimum_size.x = 92
		stats.add_child(bar)
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_theme_constant_override("separation", 2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(stats)
	row.add_child(menu)
	_bottom.add_child(row)
	_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_bottom)

	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_box.add_child(_message)
	_message_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_message_box)
	_sound.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_sound.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_sound)
	_charms.tapped.connect(say)
	_charms.refresh()
	_root.add_child(_charms)
	wish_box = WishBox.new(book)
	_root.add_child(wish_box)
	_root.add_child(choice_box)
	get_window().size_changed.connect(_fit)
	_fit()


func set_state(state: Dictionary) -> void:
	_state = state
	_hp.show_value(state["hp"], state["max_hp"], "%d/%d +%d" % [state["hp"], state["max_hp"], state["block"]] if state["block"] > 0 else "")
	_mana.show_value(state["mana"], state["max_mana"])
	var charge: float = state["charge"]
	_wish.notch = state["wish_ready"]
	_wish.show_value(charge, 1.0, "FULL" if charge >= 1.0 else ("READY" if charge >= state["wish_ready"] else "%d%%" % int(charge * 100)))


func say(text: String) -> void:
	_message.text = text
	_message_box.visible = text != ""
	_message_box.reset_size()
	_message_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 5)


func show_menu(which := "main") -> void:
	for button in menu.get_children():
		menu.remove_child(button)
		button.queue_free()
	match which:
		"main":
			_add_button("Attack", func() -> void: chosen.emit("attack", 0))
			_add_button("Spells", show_menu.bind("spells"))
			_add_button("Items\n%d/%d" % [_carried().size(), Run.MAX_ITEMS], show_menu.bind("items"), not _carried().is_empty())
			_add_button("", wish_box.open, _state["charge"] >= _state["wish_ready"], WishButton.new())
		"spells":
			for i: int in _state["spells"]:
				var cost: int = _state["spells"][i]
				_add_button("%s\n%d MP" % [Roster.SPELLS[i]["title"], cost], func() -> void: chosen.emit("spell", i), _state["mana"] >= cost)
			for i in Run.MAX_SPELLS - _state["spells"].size():
				_add_button("Empty", show_menu, false)
			_add_button("Back", show_menu)
		"items":
			for i in _carried():
				_add_button(Roster.ITEMS[i]["title"], func() -> void: chosen.emit("item", i))
			for i in Run.MAX_ITEMS - _carried().size():
				_add_button("Empty", show_menu, false)
			_add_button("Back", show_menu)
	if which != "main":
		menu.get_child(-1).size_flags_stretch_ratio = 0.6


## Every single item in the bag, one after another.
func _carried() -> Array:
	var all := []
	for i in Roster.ITEMS.size():
		for n: int in _state["items"][i]:
			all.append(i)
	return all


func hide_menu() -> void:
	for button: Button in menu.get_children():
		button.disabled = true


func _add_button(text: String, action: Callable, enabled := true, button := Button.new()) -> void:
	button.text = text
	button.disabled = not enabled
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.pressed.connect(func() -> void: Sounds.play("tap"))
	button.pressed.connect(action)
	menu.add_child(button)


func _fit() -> void:
	var margin: Vector2 = ScreenScale.safe_margin()
	_bottom.offset_left = margin.x + 2
	_bottom.offset_right = -margin.x - 2
	_bottom.offset_bottom = -margin.y - 1
	_bottom.offset_top = -margin.y - 1 - HEIGHT
	_sound.offset_right = -margin.x - 6
	_sound.offset_top = 5
	_charms.position = Vector2(margin.x + 6, 5)
