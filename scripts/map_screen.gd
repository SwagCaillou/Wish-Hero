class_name MapScreen
extends Control
## The map between battles: pick a path, rest, open chests, and make wishes.

const STRIP := 34
const EVENTS := "res://data/events.json"
const CAMP_HEAL := 26
const CAMP_MANA := 20
const LEGEND := [["battle", "Battle"], ["elite", "Elite"], ["event", "Event"], ["camp", "Rest"], ["shop", "Shop"], ["loot", "Loot"]]
## What clearing a tree in each way leads to: the new kind of stop, and the words.
const CLEARED := {
	"burn": ["loot", "The tree burns to embers. Something glints in the ashes."],
	"chop": ["camp", "The tree comes crashing down. Plenty of firewood."],
	"break": ["clear", "The old tree cracks, groans, and falls aside."],
	"wake": ["clear", "The tree opens its eyes and steps aside. It leaves you a gift."],
	"fly": ["clear", "You drift over the branches, light as a leaf."],
}

var busy := false
var orb := WishOrb.new()
var wish_box: WishBox
var choice_box := ChoiceBox.new()

var _book := WishBook.new()
var _ground := MapGround.new()
var _stops: Array[MapStop] = []
var _flies := Control.new()
var _marker := Sprite2D.new()
var _message := PanelContainer.new()
var _words := Label.new()
var _strip := PanelContainer.new()
var _title := PanelContainer.new()
var _sound := SoundButton.new()
var _hp := StatBar.new("HP", Color("d64444"))
var _mana := StatBar.new("MP", Color("4c88dc"))
var _gold := Label.new()
var _charms := CharmRow.new()
var _curves := {}
var _view := Vector2.ZERO


func _ready() -> void:
	if not Run.active and not Run.load_run():
		Run.start()
	wish_box = WishBox.new(_book)
	add_child(_ground)
	for stop: Dictionary in Run.stops:
		var button := MapStop.new(stop)
		button.pressed.connect(_on_stop_pressed.bind(button))
		_stops.append(button)
		add_child(button)
	_flies.mouse_filter = MOUSE_FILTER_IGNORE
	_flies.draw.connect(func() -> void: _ground.fireflies(_flies))
	_marker.texture = MapGround.texture("hero")
	add_child(_flies)
	_build_strip()
	add_child(_marker)
	add_child(orb)
	orb.pressed.connect(_on_orb_pressed)
	_message.add_child(_words)
	_message.mouse_filter = MOUSE_FILTER_IGNORE
	_message.hide()
	for part: Control in [_message, _sound, wish_box, choice_box]:
		add_child(part)
	wish_box.wished.connect(wish)
	get_window().size_changed.connect(_layout)
	_layout()
	refresh()
	Sounds.music("map")
	if Run.walked.size() == 1:
		Sounds.play("discover")
	if Run.news != "":
		say(Run.news)
		Run.news = ""
	Run.save_run()


func _process(_delta: float) -> void:
	_flies.queue_redraw()
	_marker.offset.y = roundf(sin(Time.get_ticks_msec() / 260.0) * 1.4)


func say(text: String) -> void:
	_words.text = text
	_message.visible = text != ""
	_message.reset_size()
	_message.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, 24)


## Which stops the player can walk to right now.
func choices() -> Array:
	return Run.here()["next"].filter(func(id: int) -> bool: return Run.stops[id]["kind"] != "blocked")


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
	_hp.show_value(Run.hp, Roster.HERO["hp"])
	_mana.show_value(Run.mana, Run.MAX_MANA)
	_gold.text = str(Run.gold)
	_charms.refresh()
	orb.charge = Run.charge
	orb.is_ready = Run.charge >= Battle.WISH_READY


func _on_stop_pressed(button: MapStop) -> void:
	if busy or button.state != "next":
		return
	if button.stop["kind"] == "blocked":
		Sounds.play("creak")
		say("An ancient tree fills the path.")
		_shudder(button)
		return
	await travel(button.stop["id"])


func travel(id: int) -> void:
	busy = true
	say("")
	Sounds.play("page")
	await _walk(Run.at, id)
	Run.walk_to(id)
	refresh()
	if not Run.here()["group"].is_empty():
		# Saved again once it's won. Closing the game mid-battle puts you back before it.
		Run.begin_fight(Run.here())
		return
	await _arrive(Run.here())
	Run.save_run()
	refresh()
	busy = false


func _arrive(stop: Dictionary) -> void:
	match stop["kind"]:
		"camp":
			Sounds.play("campfire")
			var picked: int = await choice_box.ask("A quiet campfire", "The fire crackles. How will you spend the night?", ["Rest: +%d HP" % CAMP_HEAL, "Study: +%d MP" % CAMP_MANA])
			if picked == 0:
				Run.heal(CAMP_HEAL)
				Sounds.play("heal")
			else:
				Run.gain_mana(CAMP_MANA)
				Sounds.play("arcane")
		"loot":
			Sounds.play("treasure")
			var ware := Wares.any_item()
			if await choice_box.ask("A hidden chest", "Inside, wrapped in cloth: %s." % Wares.title(ware), ["Take it", "Leave it"]) == 0:
				await _receive(ware)
		"event":
			await _play_event()
		"shop":
			await _visit_shop()


func _visit_shop() -> void:
	var shop := Shop.new()
	var words := "A lantern sways above a cart of strange wares."
	Sounds.play("coin")
	while true:
		refresh()
		var picked: int = await choice_box.ask("The wandering merchant", "%s\nYou have %d gold." % [words, Run.gold], ["New wares: %d" % shop.reroll_price(), "Leave"], shop.wares)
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
	var picked: int = await choice_box.ask(event["title"], event["text"], event["choices"].map(func(choice: Dictionary) -> String: return choice["label"]))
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
	await choice_box.ask(event["title"], choice["say"] + ("\n" + ",  ".join(gains) if not gains.is_empty() else ""), ["Continue"])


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
	var idea := _book.read(text, Run.used_wishes)
	if not idea["ok"]:
		if idea["reason"] == "unknown":
			Progress.note_unknown(text)
			Run.charge -= Battle.FIZZLE_COST
			Sounds.play("fizzle")
			say("The magic slips through your fingers.")
			refresh()
		return
	var tree := _tree_ahead()
	var answer := RunMap.clear_way(idea) if tree >= 0 and idea["kind"] != "backfire" else ""
	if answer == "" and idea["kind"] not in ["heal", "mana", "backfire"]:
		Sounds.play("refuse")
		say("The forest waits. Nothing happens, and your wish stays with you.")
		return
	busy = true
	var strength := remap(Run.charge, Battle.WISH_READY, 1.0, 0.7, 1.0) * float(idea["power"])
	Run.charge = 0.0
	Run.used_wishes.append(idea["id"])
	Progress.discover_wish(idea["id"])
	refresh()
	say(idea["title"])
	Sounds.play("charge", 0.0, 1.0)
	Effects.play(self, "magic-circle", _marker.position + Vector2(0, 14))
	await _wait(0.7)
	Sounds.play("release")
	if answer != "":
		await _clear_tree(tree, answer, idea)
	elif idea["kind"] == "heal":
		Sounds.play("heal")
		Effects.play(self, "holy-heal", _marker.position + Vector2(0, 14))
		say("You feel better: +%d HP" % Run.heal(roundi(40 * strength)))
	elif idea["kind"] == "mana":
		Run.gain_mana(Run.MAX_MANA)
		Effects.play(self, "mana-pickup", _marker.position)
		say("Your mana is full again.")
	else:
		Effects.play(self, "void-implosion", _marker.position)
		say("Too greedy! The wish turns on you: %d HP" % Run.heal(-12))
	await _wait(0.5)
	Run.save_run()
	refresh()
	busy = false


func _tree_ahead() -> int:
	for id: int in Run.here()["next"]:
		if Run.stops[id]["kind"] == "blocked":
			return id
	return -1


func _clear_tree(id: int, answer: String, idea: Dictionary) -> void:
	var button := _stops[id]
	var foot := button.position + button.size / 2 + Vector2(0, 11)
	Sounds.play(idea["types"][0] if not idea["types"].is_empty() else "arcane")
	for effect: String in [idea["effect"], idea["impact"]]:
		if effect != "":
			Effects.play(self, effect, foot if Effects.stands(effect) else foot - Vector2(0, 24), 0.8, 1.0)
	await _wait(0.6)
	Run.stops[id]["kind"] = CLEARED[answer][0]
	button.stop["kind"] = CLEARED[answer][0]
	Effects.play(self, "death-poof" if answer != "wake" else "leaf-storm", foot - Vector2(0, 20))
	say(CLEARED[answer][1])
	if answer == "wake":
		Run.heal(18)
		await _receive({"kind": "item", "id": 0})
	refresh()
	if answer == "fly":
		await _walk(Run.at, id)
		Run.walk_to(id)


func _shudder(button: MapStop) -> void:
	var rest := button.position
	var tween := create_tween()
	for x in [2, -2, 1, 0]:
		tween.tween_property(button, "position", rest + Vector2(x, 0), 0.05)


func _walk(from: int, to: int) -> void:
	var points: PackedVector2Array = _curves[Vector2i(from, to)]
	var lift := Vector2(0, -20)
	var steps := func(amount: float) -> void: _marker.position = points[clampi(int(amount), 0, points.size() - 1)] + lift * minf(1.0, 0.4 + amount / 12.0)
	var tween := create_tween()
	tween.tween_method(steps, 0.0, float(points.size() - 1), 0.55)
	await tween.finished


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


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
	_charms.tapped.connect(say)
	add_child(_charms)


## Where a stop stands on this screen. The mini boss guards the river in the middle.
func _spot(stop: Dictionary) -> Vector2:
	var margin: Vector2 = ScreenScale.safe_margin()
	var floor_y := _view.y - STRIP - margin.y
	var left := margin.x + 20
	var boss_x := _view.x - margin.x - 52
	var river := _view.x / 2
	var x := 0.0
	match int(stop["col"]):
		0:
			x = left
		1, 2, 3:
			x = lerpf(left + 40, river - 74, (stop["col"] - 1) / 2.0)
		RunMap.MINI_COL:
			x = river - 34
		RunMap.BOSS_COL:
			return Vector2(boss_x, floor_y * 0.5).round()
		_:
			x = lerpf(river + 26, boss_x - 58, (stop["col"] - RunMap.MINI_COL - 1) / 3.0)
	var y := lerpf(38, floor_y - 20, stop["lane"] / float(RunMap.LANES - 1))
	if stop["kind"] not in ["start", "mini"]:
		x += sin(stop["id"] * 12.9) * 4
		y += sin(stop["id"] * 7.7 + 1.0) * 5
	return Vector2(x, y).round()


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
		for id: int in button.stop["next"]:
			var points := _curve(button.stop, Run.stops[id])
			_curves[Vector2i(button.stop["id"], id)] = points
			var step := Run.walked.find(button.stop["id"])
			trails.append([points, step >= 0 and step + 1 < Run.walked.size() and Run.walked[step + 1] == id])
	orb.position = Vector2(_view.x - margin.x - 64, floor_y - 40).round()
	_ground.paint(_view, floor_y, trails, spots, boss, [Rect2(0, 0, 148 + margin.x, 24), Rect2(orb.position, orb.size), Rect2(boss - Vector2(46, 50), Vector2(92, 96))], Run.stops.size() * 31 + int(Run.stops[1]["lane"]) * 7 + 5)
	_flies.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_strip.offset_top = -STRIP - margin.y
	_strip.offset_bottom = -margin.y
	_strip.offset_left = margin.x + 2
	_strip.offset_right = -margin.x - 2
	_title.position = Vector2(margin.x + 6, 4)
	_charms.position = Vector2(margin.x + 12 + _title.get_combined_minimum_size().x, 3)
	_sound.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_sound.position = Vector2(_view.x - margin.x - 32, 5)
	_marker.position = _spot(Run.here()) - (Vector2(0, 20) if Run.at != 0 else Vector2.ZERO)
	_draw_boss(boss)


func _draw_boss(at: Vector2) -> void:
	var old := _ground.get_node_or_null("Boss")
	if old:
		old.free()
	var info: Dictionary = Roster.ENEMIES[Run.boss()].duplicate()
	if info.has("map"):
		info["art"] += "/map"
		info["anims"] = {"idle": info["anims"]["idle"]}
		info.merge(info["map"], true)
	var boss := Fighter.new()
	boss.name = "Boss"
	boss.setup(Run.boss(), info)
	boss.is_hero = true  # No health bar on the map.
	boss.position = at + Vector2(6, 38)
	_ground.add_child(boss)
	var label := Label.new()
	label.text = info["title"]
	label.add_theme_color_override("font_color", Color("ffb09a"))
	boss.add_child(label)
	label.position = Vector2(-roundf(label.get_minimum_size().x / 2), 5)
