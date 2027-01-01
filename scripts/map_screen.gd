class_name MapScreen
extends Control
## The map between battles: pick a path, rest, open chests, and make wishes.
##
## The map is a board wider than the screen. It follows the wizard, and dragging it (or the
## mouse wheel) shows what lies ahead.

const STRIP := 34
## How far apart the stops are along the way, and how fast the wizard walks, in pixels a second.
const STEP := 43.0
const WALK := 30.0
## One hop of the wizard's piece, in pixels along the path.
const HOP := 9.0
const EVENTS := "res://data/events.json"
const CAMP_HEAL := 26
const CAMP_MANA := 20
const LEGEND := [["battle", "Battle"], ["elite", "Elite"], ["event", "Event"], ["camp", "Rest"], ["shop", "Shop"], ["loot", "Loot"]]
## The tree that bars the hidden grove, for each way a wish can deal with it. Some leave a
## little something: gold, health, or a potion.
const CLEARED := {
	"burn": {"say": "The tree burns to embers. Something glints in the ashes: +12 gold.", "gold": 12},
	"chop": {"say": "The tree comes crashing down. You warm yourself at its wood: +10 HP.", "hp": 10},
	"break": {"say": "The old tree cracks, groans, and falls aside."},
	"wake": {"say": "The tree opens its eyes and steps aside. It leaves you a gift.", "gift": true},
	"fly": {"say": "You drift over the branches, light as a leaf."},
}
## What the spring in a grove does.
const SPRING_MAX := 8
const SPRING_HEAL := 20

## Only for looking ahead, from the end of a battle. Back emits this.
signal looked

var looking := false
var busy := false
var orb := WishOrb.new()
var wish_box: WishBox
var choice_box := ChoiceBox.new()
## The place the wizard is at, while there's one to see.
var scene: EventScene

var _book := WishBook.new()
var _board := Control.new()
## The dots the wizard passes turn gold while they walk.
var _steps := Node2D.new()
var _trod: PackedVector2Array = []
var _trod_to := 0
var _scroll := 0.0
var _wide := 0.0
var _walking := false
## How far the finger has moved the board since it came down, to tell a drag from a tap.
var _dragged := 0.0
var _tour: Tween
var _ground := MapGround.new()
var _stops: Array[MapStop] = []
## The trees still standing in front of groves, by the grove's id.
var _trees := {}
var _flies := Control.new()
var _marker := Sprite2D.new()
var _message := PanelContainer.new()
var _words := Label.new()
var _strip := PanelContainer.new()
var _title := PanelContainer.new()
var _gear := GearButton.new()
var _pause := PauseMenu.new("map")
var _book_button := BookButton.new()
var _morrow := Morrow.new()
var _tip := TipNote.new(func(size_: Vector2) -> Vector2: return Vector2(_view.x / 2, _view.y - STRIP - ScreenScale.safe_margin().y - size_.y - 6))
var _boss_name := Label.new()
var _hp := StatBar.new("HP", Color("d64444"))
var _mana := StatBar.new("MP", Color("4c88dc"))
var _gold := Label.new()
var _charms := CharmRow.new()
var _fade: Tween
var _log := BattleLog.new()
var _curves := {}
var _view := Vector2.ZERO


func _ready() -> void:
	if not looking and not Run.active and not Run.load_run():
		Run.start()
	wish_box = WishBox.new(_book)
	_board.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_board)
	_board.add_child(_ground)
	_steps.draw.connect(_draw_steps)
	_board.add_child(_steps)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.add_theme_color_override("font_color", Color("c4b49a"))
	_board.add_child(_boss_name)
	for stop: Dictionary in Run.stops:
		var button := MapStop.new(stop)
		button.pressed.connect(_on_stop_pressed.bind(button))
		_stops.append(button)
		_board.add_child(button)
	for stop: Dictionary in Run.stops:
		if stop.get("barred", false):
			_grow_tree(stop["id"])
	_flies.mouse_filter = MOUSE_FILTER_IGNORE
	_flies.draw.connect(func() -> void: _ground.fireflies(_flies))
	_marker.texture = MapGround.texture("hero")
	_marker.material = ShaderMaterial.new()
	_marker.material.shader = Fighter.ROBES
	Sanctum.dye(_marker.material)
	_board.add_child(_flies)
	_board.add_child(_marker)
	_build_strip()
	add_child(orb)
	orb.pressed.connect(_on_orb_pressed)
	_message.add_child(_words)
	_message.mouse_filter = MOUSE_FILTER_IGNORE
	_message.hide()
	var tip := SymbolTip.new(func() -> Array: return [] if wish_box.visible or choice_box.visible else _charms.symbols())
	# The wizard's piece is never hidden by the world's name, only by things to read.
	_marker.z_index = 1
	_gear.pressed.connect(func() -> void: _pause.open())
	_book_button.pressed.connect(func() -> void: _morrow.open())
	add_child(_morrow)
	for part: Control in [_message, _gear, _book_button, _tip, wish_box, choice_box, tip, _pause]:
		part.z_index = 2
		add_child(part)
	wish_box.wished.connect(wish)
	wish_box.misunderstood.connect(func(text: String) -> void: _log.note("- Unknown wish on the map: %s" % text))
	get_window().size_changed.connect(_layout)
	_layout()
	_scroll_to(_marker.position.x - _view.x * 0.4)
	refresh()
	if looking:
		_only_look()
		return
	Curtain.open(self)
	Sounds.music("map")
	if Run.walked.size() == 1:
		Sounds.play("discover")
	if Run.news != "":
		say(Run.news)
		Run.news = ""
	Run.save_run()
	if Run.toured < Run.world:
		await _show_world()
	if not Run.path_asked:
		await _choose_path()
	_tip.offer("map")
	if choices().any(func(id: int) -> bool: return Run.stops[id]["kind"] == "elite"):
		_tip.offer("elite")


## Takes away everything that does something, and puts a way back in its place.
func _only_look() -> void:
	busy = true
	for part: Control in [orb, _gear, _book_button, _message]:
		part.hide()
	var back := Button.new()
	back.text = "Back"
	back.theme_type_variation = &"GoldButton"
	back.focus_mode = FOCUS_NONE
	back.custom_minimum_size = Vector2(76, 28)
	add_child(back)
	back.position = (orb.position + Vector2(orb.size.x - 82, 6)).round()
	back.pressed.connect(func() -> void:
		Sounds.play("tap")
		looked.emit())


## A new world starts with its boss, then the map runs back to where the wizard stands. A tap
## skips it.
func _show_world() -> void:
	busy = true
	_scroll_to(_wide)
	var title := WorldTitle.new(Run.world)
	title.z_index = 3
	add_child(title)
	await title.play()
	_tour = create_tween()
	_tour.tween_interval(0.9)
	_tour.tween_method(_scroll_to, _wide - _view.x, 0.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _tour.finished
	Run.toured = Run.world
	Run.save_run()
	busy = false


## Moves the board so this spot is at the left edge, as far as it goes.
func _scroll_to(x: float) -> void:
	_scroll = clampf(x, 0.0, maxf(_wide - _view.x, 0.0))
	_board.position.x = -roundf(_scroll)


## Once some wish paths are unlocked, a run starts with a choice between them.
func _choose_path() -> void:
	var cards := Run.path_choices().map(func(id: String) -> Dictionary: return {"kind": "path", "id": id})
	if cards.is_empty():
		Run.choose_path("")
		return
	busy = true
	var picked: int = await choice_box.ask("Choose your wish path", _path_hint(), ["Go without one"], cards)
	Run.choose_path(cards[picked]["id"] if picked < cards.size() else "")
	refresh()
	if Run.wish_path != "":
		Sounds.play("discover")
		say("You walk the Path of %s." % Roster.PATHS[Run.wish_path]["title"])
	busy = false


## Tells how many paths the player has opened, and how to open the closest of the others.
func _path_hint() -> String:
	var locked := Roster.PATHS.keys().filter(func(id: String) -> bool: return id not in Progress.open_paths())
	if locked.is_empty():
		return "You've unlocked them all. Each helps you a little."
	var far := func(id: String) -> float: return Progress.path_progress(id)[0] / float(Progress.path_progress(id)[1])
	locked.sort_custom(func(a: String, b: String) -> bool: return far.call(a) > far.call(b))
	var next: Dictionary = Roster.PATHS[locked[0]]
	var all := Roster.PATHS.size()
	var how: String = next["how"]
	return "You've unlocked %d of %d. Each helps you a little.\nNext: %s. You have %d." % [all - locked.size(), all, how[0].to_lower() + how.substr(1), Progress.path_progress(locked[0])[0]]


func _process(delta: float) -> void:
	_flies.queue_redraw()
	if _walking:
		# The board keeps up with the wizard, a little behind them.
		_scroll_to(lerpf(_scroll, _marker.position.x - _view.x * 0.4, 1.0 - exp(-delta * 4.0)))
	else:
		_marker.offset.y = roundf(sin(Time.get_ticks_msec() / 260.0) * 1.4)


## Shows a message for long enough to read it. A tap anywhere sends it away sooner.
func say(text: String) -> void:
	if _fade:
		_fade.kill()
	_words.text = FitText.lines(text, get_viewport_rect().size.x - 40)
	_message.modulate.a = 1.0
	_message.visible = text != ""
	_message.reset_size()
	_message.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, 24)
	if text == "":
		return
	_log.note("- On the map: " + text)
	_fade = create_tween()
	_fade.tween_interval(maxf(3.0, 1.5 + text.length() * 0.05))
	_fade.tween_property(_message, "modulate:a", 0.0, 0.4)
	_fade.tween_callback(_message.hide)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if _message.visible:
			say("")
		_dragged = 0.0
		if _tour and _tour.is_running():
			_tour.custom_step(20.0)
	if (busy and not looking) or wish_box.visible or choice_box.visible or _pause.visible:
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_dragged += absf(event.relative.x)
		if _dragged > 6.0:
			_scroll_to(_scroll - event.relative.x)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll_to(_scroll + (45.0 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -45.0))


## Which stops the player can walk to right now.
func choices() -> Array:
	return Run.ways()


func refresh() -> void:
	var reachable := {}
	var front: Array = [Run.at]
	while not front.is_empty():
		var id: int = front.pop_back()
		if not reachable.has(id):
			reachable[id] = true
			front.append_array(Run.stops[id]["next"])
	for button in _stops:
		var id: int = button.stop["id"]
		if id in Run.walked:
			button.state = "past" if id != Run.at else "ahead"
		elif id in Run.here()["next"]:
			button.state = "next"
		else:
			button.state = "ahead" if reachable.has(id) else "lost"
	for id: int in _trees:
		_trees[id].modulate = Color(0.5, 0.56, 0.62) if _stops[id].state == "lost" else Color.WHITE
	_hp.show_value(Run.hp, Run.max_hp())
	_mana.show_value(Run.mana, Run.max_mana())
	_gold.text = str(Run.gold)
	_charms.with_perks = true
	_charms.refresh()
	orb.charge = Run.charge
	orb.is_ready = Run.charge >= Battle.WISH_READY
	wish_box.charge = Run.charge


func _on_stop_pressed(button: MapStop) -> void:
	if busy or button.state != "next" or _dragged > 6.0:
		return
	if button.stop.get("barred", false):
		_touch_tree(button.stop["id"])
		return
	await travel(button.stop["id"])


func _grow_tree(id: int) -> void:
	var tree := TextureButton.new()
	tree.texture_normal = MapGround.texture("ancient")
	# Only the tree itself can be touched, not what shows beside its trunk.
	tree.texture_click_mask = BitMap.new()
	tree.texture_click_mask.create_from_image_alpha(tree.texture_normal.get_image())
	tree.focus_mode = FOCUS_NONE
	tree.pressed.connect(_touch_tree.bind(id))
	_trees[id] = tree
	_board.add_child(tree)


## It stirs. Nothing here says what might move it.
func _touch_tree(id: int) -> void:
	if busy or _dragged > 6.0:
		return
	Sounds.play("creak")
	say("An old tree bars the path.")
	_shudder(_trees[id])


func travel(id: int) -> void:
	busy = true
	say("")
	var ways := choices().map(func(way: int) -> String: return Run.stops[way]["kind"])
	_log.note("- Walks to: %s. Could go to: %s. HP %d, MP %d, gold %d." % [Run.stops[id]["kind"], ", ".join(ways), Run.hp, Run.mana, Run.gold])
	Sounds.play("page")
	await _walk(Run.at, id)
	Run.walk_to(id)
	refresh()
	if not Run.here()["group"].is_empty():
		# Saved again once it's won. Closing the game mid-battle puts you back before it.
		if Run.live:
			await Curtain.close(self)
		Run.begin_fight(Run.here())
		return
	await _arrive(Run.here())
	Run.save_run()
	refresh()
	busy = false


func _arrive(stop: Dictionary) -> void:
	match stop["kind"]:
		"camp":
			await _enter("camp", "A quiet campfire")
			Sounds.play("campfire")
			var rest := CAMP_HEAL + int(Run.charm("camp"))
			var picked: int = await scene.ask("The fire crackles. How will you spend the night?", ["Rest: +%d HP" % rest, "Study: +%d MP" % CAMP_MANA])
			if picked == 0:
				Run.heal(rest)
				Sounds.play("heal")
				scene.react({"hp": 1})
			else:
				Run.gain_mana(CAMP_MANA)
				Sounds.play("arcane")
				scene.react({"mana": 1})
			await _wait(1.3)
			await _go_on()
		"loot":
			await _enter("loot", "A hidden chest")
			var ware := Wares.any_item()
			if await scene.ask("Half buried in the leaves, and not locked.", ["Open it", "Leave it"]) == 0:
				scene.react({"opened": true})
				if await scene.ask("Inside, wrapped in cloth: %s.\n%s" % [Wares.title(ware), Wares.does(ware)], ["Take it", "Leave it"]) == 0:
					await _receive(ware)
			await _go_on()
		"event":
			await _play_event()
		"shop":
			await _enter("shop", "The wandering merchant")
			Sounds.play("coin")
			if await scene.ask("A lantern sways above a cart of strange wares. \"Come closer, wizard. Looking is free.\"", ["See the wares", "Walk on"]) == 0:
				await _visit_shop()
			await _go_on()
		"grove":
			await _visit_grove(stop)


## Comes to a place that has a scene of its own.
func _enter(place: String, title: String) -> void:
	var curtain := await Curtain.close(self, 0.25)
	scene = EventScene.new(place, title)
	scene.z_index = 2
	add_child(scene)
	# What can be bought or swapped still goes on top.
	move_child(choice_box, -1)
	curtain.queue_free()
	Curtain.open(self, 0.45)


## Leaves it again.
func _go_on() -> void:
	var curtain := await Curtain.close(self, 0.25)
	scene.queue_free()
	scene = null
	refresh()
	curtain.queue_free()
	Curtain.open(self, 0.35)


## What's behind the tree. The map decided long ago what it is, and closing the game changes
## nothing about it.
func _visit_grove(stop: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Run.map_seed + int(stop["id"]) * 101
	var prize: String = stop["prize"]
	var charms := Wares.choices("charm")
	var spells := Run.spells.filter(func(i: int) -> bool: return i not in Run.sharpened)
	var wishes := _best_wishes()
	if (prize == "charm" and charms.size() < 3) or (prize == "rune" and spells.is_empty()) or (prize == "altar" and wishes.is_empty()):
		prize = "spring"  # Nobody comes here for nothing.
	await _enter("grove_" + prize, "The hidden grove")
	Sounds.play("discover")
	var told := ""
	match prize:
		"charm":
			await scene.ask("The old tree kept a chest among its roots. One thing in it may leave with you.", ["Open it"])
			scene.react({"opened": true})
			await _wait(1.4)
			var three := range(3).map(func(_i: int) -> Dictionary: return {"kind": "charm", "id": charms.pop_at(rng.randi() % charms.size())})
			var picked: int = await choice_box.ask("The hidden grove", "Choose one charm. It stays with you for the whole run.", ["Take nothing"], three)
			told = Wares.give(three[picked]) if picked < three.size() else "You close the lid again."
		"spring":
			await scene.ask("Water rises here that has never seen the sun. It smells of summer.", ["Drink"])
			Run.extra_hp += SPRING_MAX
			Run.hp += SPRING_MAX
			told = "Its strength stays with you.\n+%d maximum HP,  +%d HP" % [SPRING_MAX, SPRING_MAX + Run.heal(SPRING_HEAL)]
			Sounds.play("heal")
			scene.react({"hp": 1})
		"altar":
			var picked: int = await scene.ask("This altar remembers every wish ever made. One of yours can be made again.", wishes.map(func(id: String) -> String: return id.capitalize()))
			Run.used_wishes.erase(wishes[picked])
			Run.charge = 1.0
			told = "\"%s\" is yours to wish for once more.\nWish bar: full" % wishes[picked].capitalize()
			scene.react({"charge": 1.0})
		"rune":
			var picked: int = await scene.ask("Runes burn on a standing stone. They sharpen one of your spells for the rest of the run.", spells.map(func(i: int) -> String: return Roster.SPELLS[i]["title"]))
			Run.sharpened.append(spells[picked])
			told = "%s grows stronger.\n%s" % [Roster.SPELLS[spells[picked]]["title"], Wares.does({"kind": "spell", "id": spells[picked]})]
			Sounds.play("arcane")
			scene.react({"mana": 1})
	refresh()
	await scene.ask(told, ["Continue"])
	await _go_on()


## The three strongest wishes the player has already made this run.
func _best_wishes() -> Array:
	# One of them is a secret, and the game never says its name.
	var best := Run.used_wishes.filter(func(id: String) -> bool: return _book.wishes.has(id) and not _book.wishes[id].has("deed"))
	var worth := func(id: String) -> float: return float(_book.wishes[id]["rank"]) * 1000.0 + float(_book.wishes[id]["hits"][1])
	best.sort_custom(func(a: String, b: String) -> bool: return worth.call(a) > worth.call(b))
	return best.slice(0, 3)


func _visit_shop() -> void:
	var shop := Shop.new()
	var words := "Take your time. The road isn't going anywhere."
	while true:
		refresh()
		var picked: int = await choice_box.ask("The wandering merchant", words, [["New wares", shop.reroll_price()], "Leave"], shop.wares, true)
		var before := Run.gold
		if picked < shop.wares.size():
			words = shop.refusal(picked)
			if words == "":
				var left_behind: Variant = await choice_box.make_room(shop.wares[picked])
				words = "You keep what you have." if left_behind == null else shop.buy(picked, left_behind)
		elif picked == shop.wares.size():
			words = "The merchant pulls back another cloth." if shop.reroll() else "You can't afford that."
		else:
			return
		Sounds.play("coin" if Run.gold < before else "refuse")


## Gives an item, unless the bag is full and the player would rather keep what's in
## it. Returns whether they took it.
func _receive(ware: Dictionary) -> bool:
	var left_behind: Variant = await choice_box.make_room(ware)
	if left_behind != null:
		Wares.give(ware, left_behind)
	return left_behind != null


func _play_event() -> void:
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string(EVENTS))
	var fresh := all.filter(func(event: Dictionary) -> bool: return event["id"] not in Run.seen_events)
	var event: Dictionary = (fresh if not fresh.is_empty() else all).pick_random()
	Run.seen_events.append(event["id"])
	await _enter(event["id"], event["title"])
	var picked: int = await scene.ask(event["text"], event["choices"].map(func(choice: Dictionary) -> String: return choice["label"]))
	var choice: Dictionary = event["choices"][picked]
	var gains: Array[String] = []
	if choice.has("hp"):
		var change := Run.heal(int(choice["hp"]))
		gains.append("%+d HP" % change)
		Sounds.play("heal" if change >= 0 else "hurt")
	if choice.has("mana"):
		Run.gain_mana(int(choice["mana"]))
		gains.append("%+d MP" % int(choice["mana"]))
	if choice.has("charge"):
		Run.charge = minf(Run.charge + float(choice["charge"]), 1.0)
		gains.append("Wish +%d%%" % int(float(choice["charge"]) * 100))
	if choice.has("item"):
		var ware := {"kind": "item", "id": int(choice["item"])} if int(choice["item"]) >= 0 else Wares.any_item()
		if await _receive(ware):
			gains.append("+1 " + Wares.title(ware))
	refresh()
	scene.react(choice)
	await scene.ask(choice["say"] + ("\n" + ",  ".join(gains) if not gains.is_empty() else ""), ["Continue"])
	await _go_on()


func _on_orb_pressed() -> void:
	if busy:
		return
	if orb.is_ready:
		say("")
		wish_box.open()
	else:
		Sounds.play("refuse")
		say("Your wish isn't ready yet. Battles bring it closer.")


## A wish made on the map. It can heal the wizard, or change what stands in the way.
func wish(text: String) -> void:
	if busy or not orb.is_ready:
		return
	var idea := _book.read(text, Run.used_wishes, Run.described)
	_log.note("- Wishes on the map: %s" % text)
	if not idea["ok"]:
		return
	var tree := _tree_ahead()
	var answer := RunMap.clear_way(idea) if tree >= 0 and idea["kind"] != "backfire" else ""
	if answer == "" and idea["kind"] not in ["heal", "mana", "backfire"]:
		Sounds.play("refuse")
		say("The forest waits. Nothing happens, and your wish stays with you.")
		return
	busy = true
	var full := Battle.wish_fullness(Run.charge)
	Run.charge = 0.0
	Run.used_wishes.append(idea["id"])
	Run.described.append_array(idea["describes"])
	Progress.discover_wish(idea["id"])
	refresh()
	say(idea["title"])
	Sounds.play("charge", 0.0, 1.0)
	Effects.play(_board, "magic-circle", _marker.position + Vector2(0, 14))
	await _wait(0.7)
	Sounds.play("release")
	if answer != "":
		await _clear_tree(tree, answer, idea)
	elif idea["kind"] == "heal":
		Sounds.play("heal")
		Effects.play(_board, "holy-heal", _marker.position + Vector2(0, 14))
		say("You feel better: +%d HP" % Run.heal(roundi(Battle.roll(idea, "heal", full)[0])))
	elif idea["kind"] == "mana":
		var before := Run.mana
		Run.gain_mana(roundi(Battle.roll(idea, "mana", full)[0]))
		Effects.play(_board, "mana-pickup", _marker.position)
		say("Magic flows back into you: +%d MP" % (Run.mana - before))
	else:
		Effects.play(_board, "void-implosion", _marker.position)
		say("Too greedy! The wish turns on you: %d HP" % Run.heal(-12))
	await _wait(0.5)
	Run.save_run()
	refresh()
	busy = false
	if answer == "fly":
		await _wait(1.0)
		await travel(tree)


func _tree_ahead() -> int:
	for id: int in Run.here()["next"]:
		if Run.stops[id].get("barred", false):
			return id
	return -1


func _clear_tree(id: int, answer: String, idea: Dictionary) -> void:
	var tree: TextureButton = _trees[id]
	var foot := tree.position + Vector2(tree.size.x / 2, tree.size.y - 4)
	Sounds.play(idea["types"][0] if not idea["types"].is_empty() else "arcane")
	for effect: String in [idea["effect"], idea["impact"]]:
		if effect != "":
			Effects.play(_board, effect, foot if Effects.stands(effect) else foot - Vector2(0, 24), 0.8, 1.0)
	await _wait(0.6)
	Run.stops[id]["barred"] = false
	# Whoever flies over it leaves it standing.
	if answer != "fly":
		_trees.erase(id)
		_take_away(tree, answer, foot)
		await _wait(1.0)
	say(CLEARED[answer]["say"])
	Run.gold += CLEARED[answer].get("gold", 0)
	Run.heal(CLEARED[answer].get("hp", 0))
	refresh()
	if CLEARED[answer].get("gift", false):
		await _receive({"kind": "item", "id": 0})
		refresh()


## The tree burns, falls away from the wizard, breaks down, or steps off the path.
func _take_away(tree: TextureButton, answer: String, foot: Vector2) -> void:
	tree.disabled = true
	tree.pivot_offset = Vector2(tree.size.x / 2, tree.size.y - 4)
	var going := create_tween()
	match answer:
		"burn":
			Effects.play(_board, "rising-embers", foot - Vector2(0, 24))
			going.tween_property(tree, "modulate", Color(0.12, 0.05, 0.04), 0.5)
		"chop":
			Sounds.play("creak")
			going.tween_property(tree, "rotation_degrees", 86.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			going.tween_callback(Sounds.play.bind("heavy"))
		"wake":
			Effects.play(_board, "leaf-storm", foot - Vector2(0, 20))
			going.tween_property(tree, "position", tree.position + Vector2(0, -24), 1.0).set_trans(Tween.TRANS_SINE)
		_:
			Effects.play(_board, "death-poof", foot - Vector2(0, 20))
			going.tween_property(tree, "scale:y", 0.2, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if answer != "wake":
		going.tween_property(tree, "modulate:a", 0.0, 0.5)
		going.tween_callback(tree.queue_free)


func _shudder(tree: TextureButton) -> void:
	var tween := create_tween()
	for x in [2, -2, 1, 0]:
		tween.tween_property(tree, "position", _tree_spot(tree) + Vector2(x, 0), 0.05)


## The wizard's piece hops along the path, and the dots it passes turn gold.
func _walk(from: int, to: int) -> void:
	_trod = _curves[Vector2i(from, to)]
	_trod_to = 0
	_walking = true
	var last := _trod.size() - 1
	var start := _marker.position
	# Whole hops, so it lands right on the stop.
	var hops := maxi(roundi(last / HOP), 1)
	var hop := [-1]
	var tween := create_tween()
	tween.tween_method(func(amount: float) -> void:
		var at := clampi(roundi(amount), 0, last)
		var part := amount / last
		# It comes down off the stop, and up onto the next one.
		var lift := lerpf(14.0, 20.0, maxf(0.0, part * 5.0 - 4.0))
		var spot := _trod[at] - Vector2(0, lift + absf(sin(part * hops * PI)) * 5.0)
		_marker.position = start.lerp(spot, minf(part * 6.0, 1.0)).round()
		_marker.offset.y = 0.0
		if int(part * hops) > hop[0]:
			hop[0] = int(part * hops)
			Sounds.play("tap", -14.0, 0.55 + 0.1 * (hop[0] % 2))
		_trod_to = at
		_steps.queue_redraw(), 0.0, float(last), maxf(last / WALK, 1.0))
	await tween.finished
	_walking = false


## The way walked so far, in the same gold as the paths behind the wizard.
func _draw_steps() -> void:
	var dirt := MapGround.texture("dirt_walked")
	for i in range(0, _trod_to, 2):
		if absf(_trod[i].x - _ground.river(_trod[i].y)) >= 9.0:
			_steps.draw_texture(dirt, (_trod[i] - Vector2(3, 3)).round())
	for i in range(2, _trod_to, 7):
		for step in 3:
			if i + step < _trod_to:
				_steps.draw_rect(Rect2(_trod[i + step].round(), Vector2(2, 2)), Color("ffd860"))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _build_strip() -> void:
	_strip.set_anchors_preset(PRESET_BOTTOM_WIDE)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var bars := VBoxContainer.new()
	bars.add_theme_constant_override("separation", 1)
	bars.alignment = BoxContainer.ALIGNMENT_CENTER
	for bar: StatBar in [_hp, _mana]:
		bar.custom_minimum_size = Vector2(60, 12)
		bars.add_child(bar)
	row.add_child(bars)
	var coin := TextureRect.new()
	coin.texture = load(WareCard.GOLD)
	coin.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(coin)
	_gold.add_theme_color_override("font_color", Color("ffd83c"))
	row.add_child(_gold)
	for entry: Array in LEGEND:
		var icon := TextureRect.new()
		icon.texture = MapGround.texture("icon_" + entry[0])
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		var label := Label.new()
		label.text = entry[1]
		row.add_child(icon)
		row.add_child(label)
	_strip.add_child(row)
	add_child(_strip)
	var name_label := Label.new()
	name_label.text = "World %d  %s" % [Run.world, Roster.WORLDS[Run.world - 1]]
	name_label.add_theme_color_override("font_color", Color("ffd83c"))
	_title.add_child(name_label)
	add_child(_title)
	add_child(_charms)


## Where a stop stands on this screen. The mini boss guards the river in the middle.
func _spot(stop: Dictionary) -> Vector2:
	var margin: Vector2 = ScreenScale.safe_margin()
	var floor_y := _view.y - STRIP - margin.y
	var left := margin.x + 18
	var boss_x := _wide - margin.x - 36
	var col: int = stop["col"]
	if stop["kind"] == "boss":
		return Vector2(boss_x, floor_y * 0.5).round()
	var x := lerpf(left, boss_x, col / float(Run.length()))
	# The last column leaves room for the wish button.
	var lowest := floor_y - (20 if col < Run.length() - 1 else 54)
	var y := lerpf(38, lowest, stop["lane"] / float(RunMap.LANES - 1))
	if stop["kind"] not in ["start", "mini"]:
		x += sin(stop["id"] * 12.9) * 3
		y += sin(stop["id"] * 7.7 + 1.0) * 5
	if stop["kind"] == "grove":
		x += 9  # Behind the tree.
	return Vector2(x, y).round()


## Where the top left of a tree goes: its foot is on the path to the grove. In runs from
## before the groves there can be several, and it's right in front.
func _tree_spot(tree: TextureButton) -> Vector2:
	var id: int = _trees.find_key(tree)
	var from := RunMap.came_from(Run.stops, id)
	var foot := _spot(Run.stops[id]) + Vector2(-16, 12)
	if from.size() == 1:
		var path: PackedVector2Array = _curves[Vector2i(from[0]["id"], id)]
		foot = path[int(path.size() * 0.4)] + Vector2(0, 5)
	return (foot - Vector2(tree.texture_normal.get_width() / 2.0, tree.texture_normal.get_height() - 4)).round()


func _curve(from: Dictionary, to: Dictionary) -> PackedVector2Array:
	var a := _spot(from)
	var b := _spot(to)
	var reach := Vector2((b.x - a.x) * 0.42, 0)
	var bend := Vector2(0, sin(from["id"] * 5.1 + to["id"] * 3.3) * 8)
	var points := PackedVector2Array()
	var steps := int(a.distance_to(b))
	for i in steps + 1:
		points.append(a.bezier_interpolate(a + reach + bend, b - reach - bend, b, i / float(steps)))
	return points


func _layout() -> void:
	_view = get_viewport_rect().size
	var margin: Vector2 = ScreenScale.safe_margin()
	var floor_y := _view.y - STRIP - margin.y
	_wide = maxf(_view.x, roundf(margin.x * 2 + 54 + Run.length() * STEP))
	_board.size = Vector2(_wide, _view.y)
	var river_x := 0.0
	_curves.clear()
	var trails := []
	var spots := []
	var boss := Vector2.ZERO
	for button in _stops:
		var spot := _spot(button.stop)
		button.position = (spot - button.size / 2).round()
		spots.append(spot)
		if button.stop["kind"] == "boss":
			boss = spot
		elif button.stop["kind"] == "mini":
			river_x = spot.x + 34  # The mini boss guards the crossing.
		for id: int in button.stop["next"]:
			var points := _curve(button.stop, Run.stops[id])
			_curves[Vector2i(button.stop["id"], id)] = points
			var step := Run.walked.find(button.stop["id"])
			trails.append([points, step >= 0 and step + 1 < Run.walked.size() and Run.walked[step + 1] == id])
	orb.position = Vector2(_view.x - margin.x - 64, floor_y - 40).round()
	# No forest right around the ancient trees, so they stand out.
	var clearings: Array = []
	for tree: TextureButton in _trees.values():
		tree.position = _tree_spot(tree)
		var area := Rect2(tree.position, tree.texture_normal.get_size())
		clearings.append(area.grow(-2))
		# In runs from before the groves it can stand over another stop. Then it's behind them.
		if _stops.any(func(button: MapStop) -> bool: return button.stop["kind"] != "grove" and area.has_point(button.position + button.size / 2)):
			_board.move_child(tree, _stops[0].get_index())
	_ground.paint(Vector2(_wide, _view.y), floor_y, trails, spots, boss, river_x, [Rect2(0, 0, 148 + margin.x, 24), Rect2(orb.position + Vector2(_wide - _view.x, 0), orb.size), Rect2(boss - Vector2(42, 24), Vector2(84, 70))] + clearings, Run.stops.size() * 31 + int(Run.stops[1]["lane"]) * 7 + 5)
	_flies.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_strip.offset_top = -STRIP - margin.y
	_strip.offset_bottom = -margin.y
	_strip.offset_left = margin.x + 2
	_strip.offset_right = -margin.x - 2
	_title.position = Vector2(margin.x + 6, 4)
	_charms.position = Vector2(margin.x + 12 + _title.get_combined_minimum_size().x, 3)
	_gear.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_gear.position = Vector2(_view.x - margin.x - 32, 5)
	_book_button.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_book_button.position = _gear.position - Vector2(29, 0)
	_marker.position = _spot(Run.here()) - (Vector2(0, 20) if Run.at != 0 else Vector2.ZERO)
	# Kept clear of the last campfires, and on the screen.
	_boss_name.text = FitText.lines(Roster.ENEMIES[Run.boss()]["title"], minf(26, _wide - boss.x - 2) * 2)
	_boss_name.reset_size()
	_boss_name.position = Vector2(boss.x - _boss_name.size.x / 2, boss.y + 20).round()
	_scroll_to(_scroll)
