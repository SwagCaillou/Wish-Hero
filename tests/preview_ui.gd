extends Node
## Takes pictures of menus and screens: -- --out=FOLDER --only=menu,spells,... (without --headless)
## In a battle: menu, spells, items, target, pause, tip, speech, reward, look. The end of a run:
## lost, won, gave_up. The map: map, title. Places on it: camp, shop, loot, spring, traveler,
## ring, cache, stone, lights, shrine, bridge, nest, mirror. The title screen: home, sanctum.
## ROBES=crimson in front of the command dresses the wizard in other robes.
## --phone keeps a phone's margins free.

## The art of these may not be shared, so the public version doesn't have it. Others step in.
const STAND_INS := {"goblin": "mossling", "wolf": "weaver", "warchief": "treant"}

var _out := ""
var _only: PackedStringArray = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
		if arg == "--phone":
			ScreenScale.pretend = Vector2(36, 13)
	Progress.saving = false
	Progress.robes = OS.get_environment("ROBES") if OS.has_environment("ROBES") else "midnight"
	Progress.wishes = ["fire", "spear", "thunder", "magic", "sword", "gun", "magic missile", "storm", "bow", "ray gun", "meteor shower", "dragon", "feast", "wall of fire", "healing", "hammer"]
	Progress.weaknesses = {"goblin": ["lightning"], "wolf": ["fire"]}
	Progress.tips = TipNote.TIPS.keys()
	Run.live = false
	Run.path = "user://film_%d.save" % OS.get_process_id()
	seed(3)
	if _wants(["menu", "spells", "items", "target", "pause"]):
		await _battle_pictures()
	if _wants(["tip", "speech"]):
		await _talk_pictures()
	if _wants(["reward", "look"]):
		await _reward_pictures()
	if _wants(["lost", "won", "gave_up"]):
		await _end_pictures()
	if _wants(["home", "sanctum"]):
		await _home_pictures()
	if _wants(["map", "title"]):
		await _map_pictures()
	if _wants(EventScene.NIGHT.keys()):
		await _scene_pictures()
	get_tree().quit()


func _wants(any: Array) -> bool:
	return _only.is_empty() or any.any(func(one: String) -> bool: return one in _only)


func _start(group: Array, kind := "battle") -> Battle:
	Run.start(3)
	Run.path_asked = true
	Run.toured = 1
	Run.fight = group.map(func(id: String) -> String: return id if ResourceLoader.exists(Roster.ENEMIES[id]["art"] + "/idle.png") else STAND_INS[id])
	Run.fight_kind = kind
	Run.spells.assign([0, 6, 2, 10])
	Run.items.assign([1, 1, 1])
	Run.charms.assign(["oak", "quill"])
	Run.perks.assign(["coin", "robes"])
	Run.charge = 0.6
	Run.mana = 8
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	return battle


func _battle_pictures() -> void:
	var battle := _start(["goblin", "wolf"])
	await battle.player_turn
	battle.mana = 8
	battle._refresh()
	battle._hud.show_menu()
	await _shot("menu", 0.5)
	battle._hud.show_menu("spells")
	await _shot("spells", 0.6)
	battle._hud.show_menu("items")
	await _shot("items", 0.6)
	battle._on_chosen("spell", 0)
	await _shot("target", 0.6)
	battle._on_went_back()
	battle._hud.show_menu()
	battle._hud.pause_menu.open()
	await _shot("pause", 0.4)
	battle._hud.pause_menu.close()
	battle.queue_free()
	await get_tree().process_frame


func _talk_pictures() -> void:
	Progress.tips = []
	var battle := _start(["goblin", "slime"])
	await battle.player_turn
	battle._said.clear()
	battle._speak(battle.enemies[0], "meet")
	await _shot("tip", 1.4)
	battle.queue_free()
	await get_tree().process_frame
	Progress.tips = TipNote.TIPS.keys()
	battle = _start(["warchief", "goblin"], "boss")
	await battle.player_turn
	await _shot("speech", 1.2)
	battle.queue_free()
	await get_tree().process_frame


func _reward_pictures() -> void:
	var battle := _start(["goblin"])
	Run.walk_to(Run.here()["next"][0])
	await battle.player_turn
	battle.enemies[0].hp = 1
	battle.attack()
	while not battle._hud.choice_box.visible:
		await get_tree().process_frame
	await _shot("reward", 0.4)
	battle._hud.choice_box.buttons.get_child(0).pressed.emit()
	await _shot("look", 0.8)
	battle.queue_free()
	await get_tree().process_frame


func _end_pictures() -> void:
	for ending: String in ["lost", "won", "gave_up"]:
		if not _wants([ending]):
			continue
		Run.start(3)
		var stops := {"lost": 7, "won": 14, "gave_up": 3}
		while Run.here()["col"] < stops[ending]:
			Run.walk_to(Run.here()["next"].filter(func(id: int) -> bool: return Run.stops[id]["kind"] != "blocked")[0])
		Run.tally.merge({"seconds": 754.0, "turns": 47, "beaten": 11, "new_wishes": 4, "best": 89, "best_by": "\"giant frozen hammer of doom\"", "gold": 143, "by": "The Brute"}, true)
		Run.tally["before"] = {"blades": 3, "storm": 2, "embers": 2}
		Run.used_wishes.assign(["a", "b", "c", "d", "e", "f"])
		if ending == "won":
			Progress.wins = 1
			Run.tally["before"]["light"] = 0
		Run.ending = ending
		Run.active = false
		var end: RunEnd = load("res://scenes/end.tscn").instantiate()
		add_child(end)
		await _shot(ending, 5.5)
		end.queue_free()
		await get_tree().process_frame


func _scene_pictures() -> void:
	Run.start(3)
	Run.hp = 34
	Run.mana = 17
	Run.charge = 0.4
	var events := {}
	for event: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(MapScreen.EVENTS)):
		events[event["id"]] = event
	for place: String in EventScene.NIGHT:
		if not _wants([place]):
			continue
		var event: Dictionary = events.get(place, {"title": {"camp": "A quiet campfire", "shop": "The wandering merchant", "loot": "A hidden chest"}.get(place, ""), "text": {"camp": "The fire crackles. How will you spend the night?", "shop": "A lantern sways above a cart of strange wares. \"Come closer, wizard. Looking is free.\"", "loot": "Half buried in the leaves, and not locked."}.get(place, ""), "choices": [{"label": "Rest: +26 HP"}, {"label": "Study: +20 MP"}]})
		var scene := EventScene.new(place, event["title"])
		add_child(scene)
		scene.ask(event["text"], event["choices"].map(func(choice: Dictionary) -> String: return choice["label"]))
		await _shot("scene_" + place, 1.3)
		scene.queue_free()
		await get_tree().process_frame


func _home_pictures() -> void:
	var before := Progress.wishes
	Progress.wishes = WishBook.shared().wishes.keys().filter(func(id: String) -> bool: return WishBook.shared().wishes[id]["types"].any(func(type: String) -> bool: return type in ["sharp", "lightning"])).slice(0, 40)
	var home: Control = load("res://scenes/main.tscn").instantiate()
	add_child(home)
	await _shot("home", 0.6)
	home.get_node("Column/More/Sanctum").pressed.emit()
	var sanctum: Sanctum = home.get_children().filter(func(part: Node) -> bool: return part is Sanctum)[0]
	Progress.set_favorite("blades")
	Progress.met = ["slime", "mossling", "weaver", "treant"]
	Progress.combos = Roster.COMBOS.keys().slice(0, 2)
	Progress.equip("coin", true)
	Progress.equip("robes", true)
	for part: String in ["path", "robes", "weapon", "perk"]:
		sanctum._show_part(part)
		await _shot("sanctum_" + part, 0.3)
	sanctum._show_part("path")
	sanctum._look_at("tide")
	await _shot("sanctum_locked", 0.3)
	sanctum._show_part("perk")
	sanctum._look_at("well")
	await _shot("sanctum_perk_locked", 0.2)
	home.get_node("Column/More/Achievements").pressed.emit()
	sanctum.hide()
	await _shot("achievements", 0.2)
	home.get_children().filter(func(part: Node) -> bool: return part is Achievements)[0].hide()
	for robes: String in Roster.ROBES:
		sanctum._show_part("robes")
		sanctum._look_at(robes)
		await _shot("robes_" + robes, 0.2)
	sanctum.close()
	await _shot("home_robes", 0.3)
	Progress.wear("midnight")
	Progress.perks = []
	Progress.met = []
	Progress.combos = []
	Progress.set_favorite("")
	Progress.wishes = before
	home.queue_free()
	await get_tree().process_frame


func _map_pictures() -> void:
	Progress.tips = []
	Run.start(3)
	Run.path_asked = true
	var map: MapScreen = load("res://scenes/map.tscn").instantiate()
	add_child(map)
	await _shot("title0", 0.9)
	await _shot("title", 0.9)
	await _shot("title2", 0.55)
	await get_tree().create_timer(5.6).timeout
	await _shot("map", 0.5)
	map.queue_free()


func _shot(title: String, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, title])
