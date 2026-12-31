class_name BattleHud
extends CanvasLayer
## Everything on top of the battle: bars, the menu and messages.
## It only shows things and reports taps; battle.gd makes the decisions.
##
## The menu is on the magic circle around the wizard, see RuneRing. Spells and items take the
## same places. Anything meant for one enemy asks who it's for afterwards.

## action is "attack", "defend", "spell" or "item"; index picks the spell or item.
signal chosen(action: String, index: int)
## The player would rather pick something else than a target.
signal went_back
## Another menu is open now: "main", "spells", "items" or "target".
signal opened(which: String)

const COMMAND_ICONS := {
	"attack": preload("res://assets/ui/plan_attack.png"), "spells": preload("res://assets/ui/plan_trick.png"),
	"item": preload("res://assets/wares/potion.png"), "defend": preload("res://assets/ui/plan_guard.png"),
}

var wish_box: WishBox
var choice_box := ChoiceBox.new()
var ring := RuneRing.new()
var pause_menu := PauseMenu.new("battle")
## Tips for new players, right under the messages and clear of the menu's words.
var tip := TipNote.new(func(room: Vector2) -> Vector2: return Vector2(maxf(_root.size.x / 2, ring.words_end() + 6 + room.x / 2), _message_box.position.y + (_message_box.size.y + 5 if _message_box.visible else 0.0)))
## Answers how far to the right the menu's words can go before they're in someone's way.
var free_until := func() -> float: return 300.0

var _root := Control.new()
var _tags: Array[FoeTag] = []
## Health and mana, at the wizard's feet.
var _feet := Control.new()
var _hp := FootBar.new(Color("e04a48"), Color("8a1c2c"), Vector2(72, 11))
var _mana := FootBar.new(Color("4c98f0"), Color("1c3c98"), Vector2(64, 9))
## What is happening, one line under another. Only what the wizard and the enemies do: what's
## known about an enemy is over its head, see FoeTag.
var _message := VBoxContainer.new()
var _message_box := PanelContainer.new()
var story_panel: StoryPanel
var story_button := StoryButton.new()
var gear := GearButton.new()
var peek := PeekButton.new()
var book_button := BookButton.new()
## The Wizard Book, open at whoever is being fought.
var morrow := Morrow.new()
var _charms := CharmRow.new()
var _state := {}
var _skip := false
## Which menu is open: "main", "spells", "items" or "target".
var _open := "main"
## The menu is folded up while anyone acts.
var _is_folded := true
## Some of the spells or items need two lines for what they do.
var _is_tall := false
## The place on the circle that was used last. It glows.
var _last_place := 0
## How far each menu is turned in this battle. The first spell and the first item begin in the
## middle, with the way back right above them.
var _turns := {"spells": 2, "items": 2}
## The wish bar as the menu last showed it.
var _seen_charge := 0.0
## Returns the symbols beside everyone in the battle, for SymbolTip.
var _fighter_symbols: Callable


func setup(book: WishBook, find_symbols: Callable, story: BattleStory) -> void:
	_fighter_symbols = find_symbols
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_feet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mana.position = Vector2(4, 13)
	_feet.add_child(_hp)
	_feet.add_child(_mana)
	_root.add_child(_feet)
	_root.add_child(ring)
	ring.blocked = func() -> bool: return _is_folded or wish_box.visible or choice_box.visible or story_panel.visible or pause_menu.visible or morrow.visible
	ring.turned.connect(func(places: int) -> void: _turns[_open] = places)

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
	story_panel.visibility_changed.connect(func() -> void:
		ring.visible = not story_panel.visible
		_place_message())
	_root.add_child(story_panel)
	# Above the panel, so the same button closes it.
	for button: Button in [gear, peek, story_button, book_button]:
		button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_root.add_child(button)
	gear.pressed.connect(func() -> void: pause_menu.open())
	book_button.pressed.connect(func() -> void: morrow.open(-1, Run.fight[0]))
	add_child(morrow)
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
	_hp.show_value(state["hp"], state["max_hp"], state["block"])
	_mana.show_value(state["mana"], state["max_mana"])
	wish_box.charge = state["charge"]


## Comes in after a boss's entrance, which has the screen to itself.
func arrive() -> void:
	show()
	var rest := _feet.position.y
	create_tween().tween_property(_feet, "position:y", rest, 0.35).from(rest + 50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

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


## Someone in the battle speaks. who and tone: for someone other than they seem.
func speak(foe: Fighter, line: String, who := "", tone := Color.TRANSPARENT) -> void:
	var bubble := SpeechBubble.new(foe, line, who, tone)
	bubble.roof = roof
	bubble.free_from = func() -> float: return ring.words_end() + 8
	_root.add_child(bubble)
	# In front of the ribbons, which fade out there, and behind everything else.
	_root.move_child(bubble, ring.get_index() + 1)


## Everything written above the battle right now.
func words() -> String:
	return "\n".join(_message.get_children().map(func(label: Label) -> String: return label.text))


## How far down the messages, the buttons and the charms reach between a left and a right side.
## The numbers over someone tall stay under them.
func roof(left: float, right: float) -> float:
	var lowest := 0.0
	for part: Control in [_message_box, gear, peek, story_button, book_button, _charms]:
		var room := part.get_global_rect()
		if part.is_visible_in_tree() and room.position.x < right and room.end.x > left:
			lowest = maxf(lowest, room.end.y)
	return lowest


func _place_message() -> void:
	_message_box.visible = _message.get_child_count() > 0 and not story_panel.visible and _open == "main"
	var told := _message.get_children()
	for label: Label in told:
		label.show()
	_message_box.reset_size()
	# While the menu is there, the newest lines are above it. The rest is in the battle log.
	while not _is_folded and told.size() > 1 and _message_box.size.y + 5 > ring.top() + 10:
		told.pop_front().hide()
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
	return maxf(minf(middle - _charms.position.x - _charms.get_combined_minimum_size().x, book_button.get_global_rect().position.x - middle) * 2 - 18, 160)


func _symbols() -> Array:
	return [] if wish_box.visible or choice_box.visible or story_panel.visible or pause_menu.visible or morrow.visible else _charms.symbols() + _fighter_symbols.call()


## Puts a menu on the circle: "main", "spells" or "items". For "target" see ask_target.
func show_menu(which := "main") -> void:
	var is_new_turn := _is_folded
	_is_folded = false
	_change_to(which)
	var buttons: Array[RuneButton] = []
	var lit := -1
	match which:
		"main":
			buttons = _commands()
			lit = _last_place
		"spells":
			var known: Array = _state["spells"].keys()
			_is_tall = range(known.size()).any(func(i: int) -> bool: return FitText.width(Wares.does({"kind": "spell", "id": known[i]})) > _words_room(RuneRing.PLACES / 2, false))
			for i in Run.MAX_SPELLS:
				buttons.append(_ware({"kind": "spell", "id": known[i]}, i) if i < known.size() else _empty(i))
			buttons.append(_back(RuneRing.PLACES - 1, show_menu))
		"items":
			var carried := _carried()
			_is_tall = range(carried.size()).any(func(i: int) -> bool: return FitText.width(Wares.does({"kind": "item", "id": carried[i]})) > _words_room(RuneRing.PLACES / 2, false))
			for i in Run.MAX_ITEMS:
				buttons.append(_ware({"kind": "item", "id": carried[i]}, i) if i < carried.size() else _empty(i))
			buttons.append(_back(RuneRing.PLACES - 1, show_menu))
	ring.lay(buttons, is_new_turn, lit, _seen_charge, _turns.get(which, 0))
	_seen_charge = _state["charge"]
	_place_message()
	opened.emit(which)

func open_menu() -> String:
	return _open


## Asks who something is for: only that stays on the circle, with a way back. The answer is a
## tap on an enemy, which battle.gd notices. action, index: as in chosen, or "wish".
func ask_target(what: String, action: String, index := 0) -> void:
	_is_folded = false
	_change_to("target")
	var picked: RuneButton
	# It stays where it was, however the wheel was turned.
	var turn: int = _turns.get("spells" if action == "spell" else "main", 0)
	match action:
		"attack":
			picked = _command("Attack", "", "attack", 0)
		"spell":
			picked = _ware({"kind": "spell", "id": index}, _state["spells"].keys().find(index))
			picked.cost = ""
		_:
			picked = RuneButton.new({"look": "wish", "fill": RuneArt.FILLS["wish"], "place": 2, "charge": _state["charge"], "notch": _state["wish_ready"]})
	picked.place = posmod(picked.place + turn, RuneRing.PLACES)
	picked.title = FitText.lines(what, (_words_room(picked.place, true) - 8) / (1.6 if picked.place == RuneRing.PLACES / 2 and picked.look == "plain" else 1.0))
	picked.about = "Who is it for?"
	picked.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The way back is in the middle, like everywhere else, unless the wish is there.
	var buttons: Array[RuneButton] = [picked, _back(3 if picked.place == 2 else 2, went_back.emit)]
	ring.lay(buttons, false, picked.place, _state["charge"])
	_place_message()
	opened.emit("target")

## Names over the enemies' heads, with what's known about each. Empty to take them away.
func show_tags(foes: Array, known: Callable) -> void:
	for tag in _tags:
		if is_instance_valid(tag):
			tag.queue_free()
	_tags.clear()
	# Whatever is being said makes room for the names.
	for part in _root.get_children():
		if part is SpeechBubble:
			part.visible = foes.is_empty() or _open == "main"
	for foe: Fighter in foes:
		var tag := FoeTag.new(foe, known.call(foe))
		_tags.append(tag)
		if _open == "main":
			tag.roof = roof  # Only here are there buttons above it.
		tag.beside = foes.filter(func(other: Fighter) -> bool: return other.home.x > foe.home.x and other.data.has("hint")).pop_front()
		_root.add_child(tag)
		_root.move_child(tag, 0)


## Names go where the buttons in the corner are, over the enemies' heads.
func _change_to(which: String) -> void:
	_open = which
	for button: Button in [gear, story_button, peek, book_button]:
		button.visible = which == "main" and (button != peek or Progress.DEVELOPER)
	# The book is for the wizard's own turn.
	book_button.disabled = _is_folded


func _commands() -> Array[RuneButton]:
	var charge: float = _state["charge"]
	var full := "Full power" if charge >= 1.0 else ("Weak, %d%% full" % int(charge * 100) if charge >= _state["wish_ready"] else "%d%% full" % int(charge * 100))
	if _state.get("cursed", false) and charge < 1.0:
		full = "Cursed, %d%% full" % int(charge * 100)
	var carried := _carried().size()
	var buttons: Array[RuneButton] = [
		_command("Attack", "%s, +%d MP" % [_state["attack"], Battle.ATTACK_MANA], "attack", 0),
		_command("Spells", "%d known" % _state["spells"].size(), "spells", 1),
		RuneButton.new({"look": "wish", "title": "Wish", "about": full, "fill": RuneArt.FILLS["wish"], "place": 2, "charge": charge, "notch": _state["wish_ready"], "disabled": charge < _state["wish_ready"]}),
		_command("Items", "%d of %d" % [carried, Run.MAX_ITEMS], "item", 3),
		_command("Defend", "Take 50%% less, +%d MP" % Battle.GUARD_MANA, "defend", 4),
	]
	buttons[3].disabled = carried == 0
	for each: Array in [[0, chosen.emit.bind("attack", 0)], [1, show_menu.bind("spells")], [2, wish_box.open], [3, show_menu.bind("items")], [4, chosen.emit.bind("defend", 0)]]:
		_on_tap(buttons[each[0]], func() -> void:
			_last_place = each[0]
			each[1].call())
	return buttons


func _command(title: String, about: String, what: String, place: int) -> RuneButton:
	return RuneButton.new({"title": title, "about": about, "place": place, "fill": RuneArt.FILLS[what], "icon": COMMAND_ICONS[what]})


## A spell or an item, in the nth place. Its words fit in the middle of the wheel, where
## there's the least room.
func _ware(ware: Dictionary, n: int) -> RuneButton:
	var button := RuneButton.new({"title": Wares.title(ware), "about": FitText.lines(Wares.does(ware), _words_room(RuneRing.PLACES / 2, _is_tall)), "place": n})
	if ware["kind"] == "spell":
		var picture: String = Roster.SPELLS[ware["id"]]["icon"]
		var price: int = _state["spells"][ware["id"]]
		button.icon = RuneArt.symbol(picture)
		button.fill = RuneArt.FILLS[picture]
		button.cost = "%d MP" % price
		button.disabled = _state["mana"] < price
	else:
		button.icon = Wares.icon(ware)
		button.fill = RuneArt.FILLS["item"]
	_on_tap(button, chosen.emit.bind(ware["kind"], ware["id"]))
	return button


## Room for one more spell or item.
func _empty(n: int) -> RuneButton:
	return RuneButton.new({"look": "empty", "title": "Empty", "place": n, "fill": RuneArt.FILLS["back"], "disabled": true})


func _back(place: int, action: Callable) -> RuneButton:
	var button := RuneButton.new({"look": "back", "title": "Back", "place": place, "fill": RuneArt.FILLS["back"]})
	_on_tap(button, action)
	return button


func _on_tap(button: RuneButton, action: Callable) -> void:
	button.pressed.connect(func() -> void:
		if ring.was_dragged():
			return
		Sounds.play("tap")
		action.call())


## How wide words beside a place can be. What doesn't fit goes on two lines.
func _words_room(place: int, is_tall: bool) -> float:
	var from := RuneRing.words_from(_root.get_viewport_rect().size, place, is_tall)
	return maxf(free_until.call() - from, 90.0)

## Every single item in the bag, one after another.
func _carried() -> Array:
	var all := []
	for i in Roster.ITEMS.size():
		for n: int in _state["items"][i]:
			all.append(i)
	return all


## Folds the menu up while anyone acts.
func hide_menu() -> void:
	story_panel.hide()
	_is_folded = true
	ring.fold()
	_change_to("main")
	_place_message()
	opened.emit("main")

func _fit() -> void:
	var margin: Vector2 = ScreenScale.safe_margin()
	_feet.position = RuneRing.middle(_root.get_viewport_rect().size) + Vector2(-42, 69)
	_feet.position.x = maxf(_feet.position.x, margin.x + 2)
	ring.settle()
	var right: float = -margin.x - 6
	for button: Button in [gear, story_button, book_button]:
		button.offset_right = right
		button.offset_top = 5
		right -= 29
	# The developer's eye is under them, so messages have as much room as they will for players.
	peek.offset_right = -margin.x - 6
	peek.offset_top = 30
	_charms.position = Vector2(margin.x + 6, 5)