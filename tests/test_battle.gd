extends Node
## Checks the wishes, the map and the screens, then plays whole runs automatically.
## Run: godot --headless --fixed-fps 60 res://tests/test_battle.tscn
## One part: -- --only=checks (or map, shop, journey, careless, clever, show1, show2, show3, show4)
## Other runs, for a steadier win rate: -- --only=clever --runs=24 --from=24
## Pictures: -- --shots=FOLDER --part=0 to 3 (without --headless)

## An iPhone 16 Pro without the parts beside the camera cutout.
const SAFE_SCREEN := Vector2i(2252, 1206)
const BOT_WISHES := [
	"a giant frozen hammer", "dragon", "thunderstorm", "pack of wolves", "excalibur", "anvil", "acid", "ray gun", "gold coins",
	"volcano", "black hole", "axe", "skeleton army", "knight", "spider", "meteor", "poison", "ghost", "tornado", "spear", "bear", "lava",
	"grim reaper", "unicorn", "valkyrie", "minotaur",
]
## text, expected id (or "" when it shouldn't be understood), a type it must have
const WISHES := [
	["I wish for a giant frozen hammer!", "hammer", "ice"], ["LIGHTNING", "lightning", "lightning"], ["lightening", "lightning", "lightning"],
	["dragn", "dragon", "fire"], ["black hole", "black hole", "shadow"], ["infinite wishes", "greed", "shadow"], ["kill everyone", "greed", "shadow"],
	["qwxzjk", "", ""], ["the", "", ""], ["", "", ""], ["   ", "", ""], ["\U01F600", "", ""], ["wolves", "wolf", "sharp"], ["electric wolf", "wolf", "lightning"],
	["knives", "dagger", "sharp"], ["i want the biggest hammer", "hammer", "heavy"], ["of", "", ""], ["destroy them with fire", "fire", "fire"],
	["infinite gold", "gold", "shiny"], ["firehammer", "hammer", "fire"], ["skelton", "skeleton", "shadow"], ["katana", "sword", "sharp"],
	["ray gun", "ray gun", "arcane"], ["gun", "gun", "loud"], ["ice gun", "ice gun", "ice"], ["ice dragon", "dragon", "ice"], ["a black dragon", "dragon", "shadow"],
	["golden dragon", "dragon", "holy"], ["giant spider queen", "spider queen", "poison"], ["a giant bear", "grizzly", "heavy"], ["the grim reaper", "grim reaper", "shadow"], ["a shield", "shield", ""], ["cherry blossoms", "petal storm", "nature"],
]
const MODERN := ["airplane", "a pizza", "fire truck", "light bulb", "robots", "I want a fridge", "rubber duck", "donuts", "pack of robots"]

var _failures := 0
var _only := ""
var _runs := 24
var _first_run := 0
var _book := WishBook.new()


func _ready() -> void:
	Progress.saving = false
	Progress.wishes = []
	Progress.weaknesses = {}
	Progress.unknown = []
	Run.live = false
	# Parts run at the same time, so each needs its own save.
	Run.path = "user://test_run_%d.save" % OS.get_process_id()
	var shots := ""
	var part := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=")
		if arg.begins_with("--runs="):
			_runs = int(arg.trim_prefix("--runs="))
		if arg.begins_with("--from="):
			_first_run = int(arg.trim_prefix("--from="))
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
		if arg.begins_with("--part="):
			part = int(arg.trim_prefix("--part="))
	if shots != "":
		await _take_shots(shots, part)
		get_tree().quit()
		return
	# Without a display the window starts tiny. Use an iPhone 16 Pro's screen.
	get_window().size = Vector2i(2622, 1206)
	if _only in ["", "checks"]:
		for track: String in ["title", "map", "battle", "elite", "mini", "boss"]:
			_check(ResourceLoader.exists(Sounds.MUSIC + track + ".ogg"), "no music for " + track)
		_check_wishes()
		await _check_battle_taps()
	if _only in ["", "map"]:
		_check_maps()
		await _check_map_screen()
	if _only in ["", "shop"]:
		_check_wares()
		_check_saving()
		await _check_rewards()
		await _check_shop_screen()
	if _only in ["", "journey"]:
		await _play_journey()
	for style in ["careless", "clever"]:
		if _only in ["", style]:
			await _play_runs(style)
	for quarter in 4:
		if _only in ["", "show%d" % (quarter + 1)]:
			await _show_wishes(quarter)
	print("%s (%d failures)" % ["PASSED" if _failures == 0 else "FAILED", _failures])
	get_tree().quit(mini(_failures, 1))


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		if _failures <= 25:
			print("FAIL: ", what)


func _check_wishes() -> void:
	for case: Array in WISHES:
		var got := _book.read(case[0])
		_check(got["id"] == case[1] and got["ok"] == (case[1] != ""), "'%s' became '%s', expected '%s'" % [case[0], got["id"], case[1]])
		if got["ok"] and case[2] != "":
			_check(case[2] in got["types"], "'%s' should be %s, got %s" % [case[0], case[2], got["types"]])
	for text: String in MODERN:
		_check(_book.read(text).get("reason", "") == "not_here", "'%s' should not exist, got %s" % [text, _book.read(text)["id"]])
	_check(_book.read("infinite gold")["kind"] == "backfire", "infinite anything should backfire")
	_check(_book.read("excalibur", ["excalibur"])["reason"] == "used", "a used wish should be refused")

	var words := 0
	var seen := {}
	for id: String in _book.wishes:
		var entry: Dictionary = _book.wishes[id]
		_check(entry.has("effect"), id + " needs an effect")
		for look: Dictionary in [entry] + entry.get("variants", []):
			for key in ["effect", "extra", "impact", "on_hero", "flight", "muzzle"]:
				_check(not look.has(key) or ResourceLoader.exists("res://assets/effects/%s.png" % look[key]), "%s: no art for %s" % [id, look.get(key, "")])
		for type: String in entry["types"]:
			_check(WishShow.TYPE_GLOW.has(type), id + " has unknown type " + type)
		_check(entry.get("kind", "attack") != "attack" or not entry["types"].is_empty(), id + " needs a type")
		for word: String in entry["words"]:
			words += 1
			_check(not seen.has(word), "'%s' is in both %s and %s" % [word, id, seen.get(word, "")])
			seen[word] = id
			var got := _book.read(word)
			_check(got["id"] == id, "'%s' alone became '%s', expected '%s'" % [word, got["id"], id])
	_check(_book.ghost("a giant ham", _book.suggest("a giant ham")) == "mer", "the rest of the word should show")
	_check(_book.finish("fire") == "fire" and _book.finish("qwx") == "qwx", "finish should only complete real words")
	_check(_book.marks("Fire hammer!", ["hammer"]) == [[0, 4, "known"], [5, 6, "used"]], "used words should be marked, got %s" % [_book.marks("Fire hammer!", ["hammer"])])
	_check("hammer" not in _book.suggest("ham", [], ["hammer"]), "used wishes shouldn't be suggested")
	var started := Time.get_ticks_usec()
	for text in ["h", "ha", "ham", "hammx", "zzqxwv", "a giant froz"]:
		_book.read(text)
		_book.suggest(text)
		_book.marks(text)
	print("Wish book: %d wishes, %d words, %.1f ms per letter typed" % [_book.wishes.size(), words, (Time.get_ticks_usec() - started) / 6000.0])


## Makes hundreds of maps and checks that each one can be played.
func _check_maps() -> void:
	var kinds := {}
	var blocked := 0
	var bosses := {}
	for map_seed in 400:
		var stops := RunMap.generate(map_seed)
		var boss: String = stops.back()["group"][0]
		bosses[boss] = bosses.get(boss, 0) + 1
		var starts: int = stops[0]["next"].size()
		_check(starts == 3, "map %d has %d ways in" % [map_seed, starts])
		for stop: Dictionary in stops:
			kinds[stop["kind"]] = kinds.get(stop["kind"], 0) + 1
			_check(stop["kind"] == "boss" or not stop["next"].is_empty(), "map %d: stop %d leads nowhere" % [map_seed, stop["id"]])
			_check(stop["kind"] == "start" or not RunMap.came_from(stops, stop["id"]).is_empty(), "map %d: stop %d can't be reached" % [map_seed, stop["id"]])
			_check(stop["kind"] == "boss" or stop["next"].any(func(id: int) -> bool: return stops[id]["kind"] != "blocked"), "map %d: stop %d is a dead end" % [map_seed, stop["id"]])
			if stop["kind"] in ["battle", "elite", "mini", "boss"]:
				_check(stop["group"].size() in [1, 2], "map %d: %s has %s" % [map_seed, stop["kind"], stop["group"]])
			if stop["kind"] == "blocked":
				blocked += 1
		_check(stops.any(func(stop: Dictionary) -> bool: return stop["col"] == RunMap.REST_COL and stop["kind"] == "camp"), "map %d has no last campfire" % map_seed)
		var shops := stops.filter(func(stop: Dictionary) -> bool: return stop["kind"] == "shop")
		_check(shops.size() in [1, 2] and shops.all(func(stop: Dictionary) -> bool: return stop["col"] > 1), "map %d has %d shops" % [map_seed, shops.size()])
		_check(shops.any(func(stop: Dictionary) -> bool: return stop["col"] > RunMap.MINI_COL and _leads_to(stops, 0, stop["id"])), "map %d has no late shop within reach" % map_seed)
	_check(RunMap.generate(7) == RunMap.generate(7), "the same seed should give the same map")
	var pool: Array = Roster.GROUPS["boss"].filter(func(group: Array) -> bool: return ResourceLoader.exists(Roster.ENEMIES[group[0]]["art"] + "/idle.png"))
	_check(pool.size() >= 2 and bosses.size() == pool.size(), "every boss should turn up, got %s" % bosses)
	for id: String in Roster.ENEMIES:
		var info: Dictionary = Roster.ENEMIES[id]
		for anim: String in info["anims"]:
			var sheet: String = "%s/%s.png" % [info["art"], anim]
			if ResourceLoader.exists(info["art"] + "/idle.png"):
				_check(ResourceLoader.exists(sheet) and int(load(sheet).get_width()) % int(info["cell"].x) == 0 and load(sheet).get_height() == info["cell"].y, "%s doesn't fit its cells" % sheet)
	print("Maps: 400 checked, %.1f blocked paths each, stops: %s, bosses: %s" % [blocked / 400.0, kinds, bosses])


## Whether a stop can be reached from another without clearing a tree.
func _leads_to(stops: Array, from: int, goal: int) -> bool:
	var open := [from]
	for id: int in open:
		if id == goal:
			return true
		for next: int in stops[id]["next"]:
			if next not in open and stops[next]["kind"] != "blocked":
				open.append(next)
	return false


func _check_map_screen() -> void:
	# Find a map with a tree across a path from the first column.
	var map_seed := 0
	while not RunMap.generate(map_seed).any(func(stop: Dictionary) -> bool: return stop["kind"] == "blocked" and stop["col"] == 2):
		map_seed += 1
	for case: Array in [["fire", "loot"], ["axe", "camp"], ["wings", "clear"], ["love", "clear"], ["ice", "clear"], ["shield", "blocked"]]:
		Run.start(map_seed)
		var tree: int = Run.stops.filter(func(stop: Dictionary) -> bool: return stop["kind"] == "blocked" and stop["col"] == 2)[0]["id"]
		var before: Dictionary = RunMap.came_from(Run.stops, tree)[0]
		Run.walk_to(before["id"])
		Run.hp = 30
		var map: MapScreen = load("res://scenes/map.tscn").instantiate()
		add_child(map)
		await get_tree().process_frame
		if case[0] == "fire":
			_check(tree not in map.choices() and not map.choices().is_empty(), "a blocked path should leave another way")
			await _tap(map._stops[tree].get_global_rect().get_center())
			_check(Run.at == before["id"] and "wish" not in map._words.text.to_lower(), "a blocked path shouldn't be walkable, or mention wishes: '%s'" % map._words.text)
			await _tap(map.orb.get_global_rect().get_center())
			_check(not map.wish_box.visible, "the wish box should stay shut until a wish is ready")
			Run.charge = 0.8
			map.refresh()
			await _tap(map.orb.get_global_rect().get_center())
			_check(map.wish_box.visible, "the star should open the wish box")
			_type("fir")
			await get_tree().process_frame
			await _press_enter()
		else:
			Run.charge = 0.8
			map.refresh()
			map.wish_box.wished.emit(case[0])
		for i in 400:
			if not map.busy:
				break
			await get_tree().process_frame
		_check(not map.busy and Run.stops[tree]["kind"] == case[1], "%s should make the tree a %s, got %s" % [case[0], case[1], Run.stops[tree]["kind"]])
		_check((Run.charge == 0.8) == (case[0] == "shield"), "%s: only a wish that works should cost anything" % case[0])
		_check((Run.at == tree) == (case[0] == "wings"), "only wings should carry you over")
		if case[0] == "axe":
			map.travel(tree)
			await _until(func() -> bool: return map.choice_box.visible)
			map.choice_box.buttons.get_child(0).pressed.emit()
			await _until(func() -> bool: return not map.busy)
			_check(Run.hp == 30 + MapScreen.CAMP_HEAL and Run.at == tree, "the campfire should heal, got %d" % Run.hp)
		map.queue_free()
		await get_tree().process_frame
	print("Map wishes: checked")


## Gold, prices and what each thing does when you take it.
func _check_wares() -> void:
	Run.start(5)
	_check(Run.spells == [0] and Run.item_count() <= Run.MAX_ITEMS, "a run starts with one spell and no more items than fit")
	_check(Wares.rewards("battle").all(func(ware: Dictionary) -> bool: return ware["kind"] == "spell"), "the first win should offer spells")
	Run.spells.append(1)
	for kind: String in ["battle", "elite", "mini"]:
		var charms := 0
		for i in 200:
			var wares := Wares.rewards(kind)
			_check(wares.size() == 3 and wares.all(func(ware: Dictionary) -> bool: return Wares.icon(ware) != null and Wares.say(ware) != ""), "%s should offer three things, got %s" % [kind, wares])
			_check(wares.all(func(ware: Dictionary) -> bool: return ware["kind"] != "heal"), "herbs are no use at full health")
			charms += wares.filter(func(ware: Dictionary) -> bool: return ware["kind"] == "charm").size()
		_check(absf(charms / 200.0 - Roster.CHARM_CHANCE[kind]) < 0.13, "%s offered %d charms in 200 wins" % [kind, charms])
	Run.start(5)
	for id in Roster.CHARMS:
		_check(ResourceLoader.exists(Wares.ICONS + id + ".png"), "no picture for " + id)
	for ware: Dictionary in [{"kind": "spell", "id": 4}, {"kind": "charm", "id": "oak"}, {"kind": "item", "id": 1}, {"kind": "gold", "amount": 16}, {"kind": "wish", "amount": 0.25}]:
		_check(Wares.give(ware) != "", "%s should say something" % ware)
	_check(Run.spells == [0, 4] and Run.charms == ["oak"] and Run.items == [1, 2, 0] and Run.gold == 16 and Run.charge == 0.25, "everything given should be there")
	_check(Run.charm("shield") == Roster.CHARMS["oak"]["shield"] and Run.charm("gold") == 0, "only owned charms should count")
	_check(4 not in Wares.choices("spell") and "oak" not in Wares.choices("charm"), "known things shouldn't be offered again")
	# Three items are all that fit, whatever they are.
	var smoke := {"kind": "item", "id": 2}
	_check(Wares.in_the_way(smoke) == [{"kind": "item", "id": 0}, {"kind": "item", "id": 1}], "a full bag should ask what to leave behind, got %s" % [Wares.in_the_way(smoke)])
	Wares.give(smoke, {"kind": "item", "id": 1})
	_check(Run.items == [1, 1, 1] and Run.item_count() == Run.MAX_ITEMS, "the new item should take the old one's place, got %s" % [Run.items])
	_check(Wares.in_the_way(smoke).size() == 2, "nobody would swap a smoke bomb for a smoke bomb")
	Run.items.assign([0, 0, 0])
	_check(Wares.in_the_way(smoke).is_empty(), "an empty bag has room")
	Run.spells.assign([0, 1, 2, 3])
	_check(Wares.in_the_way({"kind": "spell", "id": 7}).size() == Run.MAX_SPELLS and 7 in Wares.choices("spell"), "someone with every spell slot full can still swap one")
	Wares.give({"kind": "spell", "id": 7}, {"kind": "spell", "id": 1})
	_check(Run.spells == [0, 7, 2, 3], "the new spell should replace the one let go, got %s" % [Run.spells])
	Run.charms.assign(Roster.CHARMS.keys().slice(0, Run.MAX_CHARMS))
	_check(Wares.rewards("mini").size() == 3 and Wares.choices("charm").is_empty() and Shop.new().wares.size() == 5, "someone with every charm slot full should still get other things")
	# The next world has a new map, and everything carried comes along.
	var carried := [Run.gold, Run.spells.duplicate(), Run.charms.duplicate(), Run.hp]
	var old_map := Run.stops
	Run.enter_world(2)
	_check(Run.world == 2 and Run.stops != old_map and Run.at == 0 and carried == [Run.gold, Run.spells, Run.charms, Run.hp], "a new world shouldn't end the run")

	Run.start(5)
	Run.walk_to(1)
	var shop := Shop.new()
	_check(shop.wares == Shop.new().wares and shop.wares.size() == 5, "coming back to a shop shouldn't change it")
	var before := [Run.gold, Run.items.duplicate(), Run.spells.duplicate(), Run.charms.duplicate(), Run.charge]
	for i in shop.wares.size():
		_check("afford" in shop.buy(i), "nothing should be free")
	_check(not shop.reroll() and shop.rerolls == 0 and before == [Run.gold, Run.items, Run.spells, Run.charms, Run.charge], "being too poor should change nothing")
	Run.gold = shop.wares[2]["price"]
	shop.buy(2)
	_check(Run.gold == 0 and Run.spells.size() == 2 and shop.wares[2]["sold"], "buying should cost gold and give the spell")
	Run.gold = 500
	shop.buy(2)
	_check(Run.gold == 500 and Run.spells.size() == 2, "nothing can be bought twice")
	Run.charge = 1.0
	shop.buy(4)
	_check(Run.gold == 500, "a full star shouldn't take stardust")
	var old := shop.wares.duplicate()
	_check(shop.reroll() and Run.gold == 490 and shop.reroll_price() == 15 and shop.wares != old, "a reroll should bring new wares and cost more next time")
	print("Wares: checked")


func _check_saving() -> void:
	Run.start(9)
	Run.walk_to(2)
	Run.gold = 77
	for ware: Dictionary in [{"kind": "spell", "id": 6}, {"kind": "charm", "id": "quill"}, {"kind": "item", "id": 2}]:
		Wares.give(ware)
	var shop := Shop.new()
	Run.live = true
	Run.save_run()
	Run.live = false
	Run.start(10)
	_check(Run.gold == 0 and Run.spells == [0] and Run.charms.is_empty(), "a new run should start without gold or finds")
	_check(Run.load_run() and Run.gold == 77 and Run.spells == [0, 6] and Run.charms == ["quill"] and Run.items == [1, 1, 1] and Run.at == 2 and Run.world == 1, "a saved run should come back whole")
	_check(Shop.new().wares == shop.wares, "loading shouldn't change a shop")
	var file := FileAccess.open(Run.path, FileAccess.WRITE)
	file.store_var({"version": Run.VERSION - 1, "hp": 10})
	file.close()
	_check(not Run.load_run(), "a save from an older version should be ignored")
	DirAccess.remove_absolute(Run.path)
	print("Saving: checked")


## Wins a battle and takes a card with a real tap.
func _check_rewards() -> void:
	for kind: String in ["battle", "elite"]:
		Run.start(1)
		Run.walk_to(1)
		Run.fight = ["slime"]
		Run.fight_kind = kind
		if kind == "elite":
			Run.spells.append(1)
		Run.hp = 33
		Run.mana = 12
		var battle: Battle = load("res://scenes/battle.tscn").instantiate()
		add_child(battle)
		await battle.player_turn
		battle.target.hp = 1
		battle.attack()
		var box := battle._hud.choice_box
		await _until(func() -> bool: return box.visible)
		await get_tree().process_frame
		await get_tree().process_frame
		var least: int = Roster.GOLD["easy" if kind == "battle" else kind][0]
		var gold := Run.gold
		_check(gold >= least and str(gold) in box._text.text, "%s should pay at least %d gold, got %d" % [kind, least, gold])
		_check(Run.hp == 33 and Run.mana == 15, "winning shouldn't heal, got %d HP and %d MP" % [Run.hp, Run.mana])
		var card: WareCard = box.cards.get_child(1)
		_check(box.cards.get_child_count() == 3 and (kind == "elite" or card.ware["kind"] == "spell"), "a win should offer three cards, and the first one spells")
		_check(card.size.y >= card.get_child(0).get_combined_minimum_size().y and box._panel.size.y < 234, "a card's words should fit")
		var had := [Run.gold, Run.hp, Run.items.duplicate(), Run.spells.size(), Run.charms.size()]
		await _tap(card.get_global_rect().get_center())
		_check(not box.visible and had != [Run.gold, Run.hp, Run.items, Run.spells.size(), Run.charms.size()] and Run.news != "", "tapping a card should give %s" % card.ware)
		battle.queue_free()
		await get_tree().process_frame

	# Every charm that works in battle, and the most spells anyone can know.
	get_window().size = SAFE_SCREEN
	Run.start(1)
	Run.fight = ["mossling", "slime"]
	Run.fight_kind = "battle"
	Run.charms.assign(["oak", "briar", "quill", "ember", "star"])
	Run.spells.append_array([1, 3, 8])
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	var foe := battle.target
	foe.max_hp = 500
	foe.hp = 500
	_check(battle.hero.block == Roster.CHARMS["oak"]["shield"] and is_equal_approx(battle.charge, 0.05), "the acorn and the star should help from the start")
	battle._hud.show_menu("spells")
	await get_tree().process_frame
	await get_tree().process_frame
	for button: Button in battle._hud.menu.get_children():
		var words := button.text.get_slice("\n", 0)
		var needs := button.get_theme_font("font").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
		_check(needs <= button.size.x - 10, "'%s' needs %d, has %d" % [words, needs, button.size.x - 10])
	battle.cast(0)
	_check(battle.mana == Battle.MAX_MANA, "the first spell should be free")
	await battle.player_turn
	_check(foe.burn == 1 and battle._hud._charms.get_child_count() == 5, "fire should burn on, got %d" % foe.burn)
	_check(foe.hp <= 500 - 15 - Battle.BURN_DAMAGE - 2, "the brooch should hurt whoever touches the wizard, %d left" % foe.hp)
	_check(battle.spell_cost(0) == 5, "the second spell shouldn't be free")
	battle.hero.block = 0
	battle.cast(8)
	await _until(func() -> bool: return battle.hero.block > 0)
	_check(battle.hero.block == 10, "Ward should shield the wizard")
	await battle.player_turn
	battle.queue_free()
	await get_tree().process_frame
	get_window().size = Vector2i(2622, 1206)
	print("Rewards: checked")


func _check_shop_screen() -> void:
	get_window().size = SAFE_SCREEN
	# Find a shop that has one of the rare charms.
	var map_seed := 0
	while true:
		map_seed += 1
		Run.start(map_seed)
		Run.charms.assign(["oak", "root"])
		Run.at = Run.here()["next"][0]
		if Shop.new().wares[3]["kind"] == "charm":
			break
	Run.at = 0
	Run.stops[Run.here()["next"][0]]["kind"] = "shop"
	Run.stops[Run.here()["next"][0]]["group"] = []
	Run.items.assign([2, 1, 0])
	Run.gold = 245
	var map: MapScreen = load("res://scenes/map.tscn").instantiate()
	add_child(map)
	await get_tree().process_frame
	var strip_end := map._strip.position.x + map._strip.get_combined_minimum_size().x
	_check(strip_end <= map.orb.position.x + 8, "the strip ends at %d, under the star at %d" % [strip_end, map.orb.position.x])
	_check(map._strip.get_combined_minimum_size().y <= MapScreen.STRIP, "the strip is too tall")
	_check(map._gold.text == "245", "the strip should show the gold")
	Run.gold = 5
	await _tap(map._charms.get_child(1).get_global_rect().get_center())
	_check("Potions heal" in map._words.text, "tapping a charm should explain it, got '%s'" % map._words.text)
	map.travel(Run.here()["next"][0])
	var box := map.choice_box
	await _until(func() -> bool: return box.visible)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(box._panel.size.x <= 450 and box._panel.size.y <= 234, "the shop should fit a phone, it's %s" % box._panel.size)
	await _tap(box.cards.get_child(2).get_global_rect().get_center())
	_check(box.visible and "afford" in box._text.text and Run.gold == 5, "the shop should say when you can't afford something")
	Run.gold = 200
	await _tap(box.cards.get_child(3).get_global_rect().get_center())
	_check(Run.charms.size() == 3 and Run.gold == 200 - Roster.CHARM_PRICE and box.cards.get_child(3).disabled, "tapping a card should buy it")
	_check(map._gold.text == str(Run.gold) and map._charms.get_child_count() == 3, "the map should show what's left and what's new")
	# The bag is full, so buying an item asks what to leave behind first.
	await get_tree().process_frame
	var held := Wares.in_the_way(box.cards.get_child(0).ware).size()
	await _tap(box.cards.get_child(0).get_global_rect().get_center())
	_check(held > 0 and box._title.text == "Your bag is full" and box.cards.get_child_count() == held and Run.gold == 200 - Roster.CHARM_PRICE, "a full bag should ask before you pay")
	await get_tree().process_frame
	await _tap(box.buttons.get_child(0).get_global_rect().get_center())
	_check(box._title.text == "The wandering merchant" and Run.items == [2, 1, 0] and Run.gold == 200 - Roster.CHARM_PRICE, "keeping everything should cost nothing")
	await get_tree().process_frame
	await _tap(box.buttons.get_child(0).get_global_rect().get_center())
	_check(Run.gold == 200 - Roster.CHARM_PRICE - Shop.REROLL_PRICE and not box.cards.get_child(0).ware.has("sold"), "new wares should cost gold")
	await get_tree().process_frame
	await _tap(box.buttons.get_child(1).get_global_rect().get_center())
	await _until(func() -> bool: return not map.busy)
	_check(not box.visible, "Leave should close the shop")
	map.queue_free()
	await get_tree().process_frame
	get_window().size = Vector2i(2622, 1206)
	print("Shop: checked")


## Plays a whole run through the real screens, with weak enemies, and quits in the
## middle of the first battle to see where Continue puts the wizard.
func _play_journey() -> void:
	Engine.time_scale = 4.0
	seed(4)
	Run.live = true
	Run.start(4)
	var tree := get_tree()
	tree.current_scene = null  # So this test stays while the screens change.
	tree.change_scene_to_file("res://scenes/map.tscn")
	var quit_once := false
	var seen := {}
	var most_gold := 0
	for i in 60000:
		await tree.process_frame
		var scene := tree.current_scene
		if not Run.active and scene != null and scene.name == "Main":
			break
		most_gold = maxi(most_gold, Run.gold)
		if scene is MapScreen and scene.is_node_ready():
			if scene.choice_box.visible:
				seen[scene.choice_box._title.text] = true
				var open: Array = (scene.choice_box.cards.get_children() + scene.choice_box.buttons.get_children()).filter(func(button: Button) -> bool: return not button.disabled)
				open.pick_random().pressed.emit()
			elif not scene.busy and Run.active:
				Run.hp = Roster.HERO["hp"]
				var ways: Array = scene.choices()
				var shops := ways.filter(func(id: int) -> bool: return Run.stops.any(func(stop: Dictionary) -> bool: return stop["kind"] == "shop" and stop["col"] > RunMap.MINI_COL and _leads_to(Run.stops, id, stop["id"])))
				scene.travel(ways.pick_random() if shops.is_empty() else shops.pick_random())
		elif scene is Battle and scene.is_node_ready():
			var box: ChoiceBox = scene._hud.choice_box
			if box.visible:
				seen[box._title.text] = true
				var picks := box.cards.get_children() + box.buttons.get_children()
				picks.pick_random().pressed.emit()
			elif not scene.busy and not quit_once:
				quit_once = true
				var there := Run.at
				_check(Run.load_run() and Run.at != there and there in Run.here()["next"], "quitting mid-battle should put you back before it, not past it")
				tree.change_scene_to_file("res://scenes/map.tscn")
				await tree.process_frame
			elif not scene.busy:
				for foe: Fighter in scene.enemies:
					foe.hp = mini(foe.hp, 6)
				scene.attack()
	_check(not Run.active and Run.here()["kind"] == "boss", "the run should reach the boss and end, stopped at %s" % Run.here())
	_check(not FileAccess.file_exists(Run.path), "a finished run shouldn't be saved")
	_check(most_gold > 40 and seen.has("Victory!") and seen.has("The wandering merchant") and seen.has("The Old Forest is safe!"), "the run should have rewards, a shop and an ending, saw %s" % [seen.keys()])
	Run.live = false
	print("Journey: checked, with %s" % ", ".join(seen.keys()))


func _check_battle_taps() -> void:
	Run.start(1)
	Run.fight = ["mossling", "slime"]
	Run.fight_kind = "battle"
	Run.charge = 1.0
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	await get_tree().process_frame
	var other: Fighter = battle.enemies[1]
	await _tap(other.position + Vector2(0, -15))
	_check(battle.target == other, "tapping an enemy should aim at it")
	var menu := battle._hud.menu
	await _tap(menu.get_child(1).get_global_rect().get_center())
	_check(menu.get_child(0).text.begins_with("Fire Bolt"), "Spells should list the spells")
	_check(menu.get_child(1).disabled and menu.get_child(1).text == "Empty", "a wizard with one spell should see room for more")
	await _tap(menu.get_child(Run.MAX_SPELLS).get_global_rect().get_center())
	await _tap(menu.get_child(3).get_global_rect().get_center())
	var box := battle._hud.wish_box
	_check(box.visible and box.input.is_editing(), "Wish should open the box, ready to type")
	_type("a hamm")
	await get_tree().process_frame
	_check(box.input._ghost == "er", "the rest of hammer should show, got '%s'" % box.input._ghost)
	var area := box.input.get_global_rect()
	await _tap(area.position + Vector2(9 + box.input._width("a hamm") + 5, area.size.y / 2))
	_check(box.input.text == "a hammer " and box.input.is_editing(), "tapping the faint word should fill it in, got '%s'" % box.input.text)
	box.set_text("airplane")
	await _press_enter()
	_check(box.visible and battle.charge == 1.0, "a modern wish should be refused for free")
	box.set_text("ice")
	await _press_enter()
	_check(Run.used_wishes == ["ice"] and battle.busy and not box.visible, "Enter should grant the wish, got %s" % [Run.used_wishes])
	await battle.player_turn
	battle.charge = 1.0
	battle.wish("qwxzjk")
	await battle.player_turn
	_check(is_equal_approx(battle.charge, 1.0 - Battle.FIZZLE_COST) and Progress.unknown == ["qwxzjk"], "a failed wish should refund most of the bar")
	battle.queue_free()
	await get_tree().process_frame


## Walks random paths. careless: doesn't know the weaknesses. clever: does, and
## looks for campfires when hurt.
func _play_runs(style: String) -> void:
	Engine.time_scale = 4.0
	var wins := 0
	var lost_at := {}
	var fights := 0
	var turns := 0
	var most_wishes := 0
	var boss_wishes := 0
	var frames := 0
	var hp_at_boss := 0
	var earned := 0
	var finds := {}
	var bosses := {}
	for run in range(_first_run, _first_run + _runs):
		seed(run)
		Run.start(run)
		var wishes := BOT_WISHES.duplicate()
		wishes.shuffle()
		while Run.active:
			var ways: Array = Run.here()["next"].filter(func(id: int) -> bool: return Run.stops[id]["kind"] != "blocked")
			var way: int = ways.pick_random()
			if style == "clever":
				for id: int in ways:
					if Run.stops[id]["kind"] == ("camp" if Run.hp < 38 else "loot"):
						way = id
				if Run.gold >= 45 and Run.hp >= 30:
					for id: int in ways:
						if Run.stops.any(func(stop: Dictionary) -> bool: return stop["kind"] == "shop" and _leads_to(Run.stops, id, stop["id"])):
							way = id
			Run.walk_to(way)
			var stop := Run.here()
			match stop["kind"]:
				"camp":
					if Run.hp < 42:
						Run.heal(MapScreen.CAMP_HEAL)
					else:
						Run.gain_mana(MapScreen.CAMP_MANA)
				"loot":
					_take(Wares.any_item(), style == "clever")
				"shop":
					_go_shopping(style == "clever", finds)
				"event":
					Run.heal([8, 0, -5].pick_random())
					Run.charge = minf(Run.charge + [0.2, 0.0].pick_random(), 1.0)
			if stop["group"].is_empty():
				continue
			Run.begin_fight(stop)
			var gold := Run.gold
			if stop["kind"] == "boss":
				hp_at_boss += Run.hp
			var battle: Battle = load("res://scenes/battle.tscn").instantiate()
			add_child(battle)
			var before := Run.used_wishes.size()
			var result := [false, false]
			battle.fight_over.connect(func(won: bool) -> void:
				result[0] = true
				result[1] = won)
			var spent := 0
			while not result[0] and spent < 30000:
				if not battle.busy:
					turns += 1
					_take_turn(battle, wishes, style == "clever")
					_check(battle.busy, "an action should block the next one")
				spent += 1
				await get_tree().process_frame
			_check(result[0], "a battle never ended: %s" % [stop["group"]])
			frames += spent
			fights += 1
			if stop["kind"] in ["battle", "elite"]:
				most_wishes = maxi(most_wishes, Run.used_wishes.size() - before)
			if stop["kind"] == "boss":
				boss_wishes += Run.used_wishes.size() - before
				wins += int(result[1])
				var name: String = stop["group"][0]
				var score: Array = bosses.get_or_add(name, [0, 0])
				score[0] += int(result[1])
				score[1] += 1
			if not result[1]:
				lost_at[stop["kind"]] = lost_at.get(stop["kind"], 0) + 1
			var box := battle._hud.choice_box
			if result[1] and stop["kind"] != "boss":
				earned += Run.gold - gold
				_check(Run.hp == battle.hero.hp and Run.mana == battle.mana, "winning shouldn't give back health or mana")
				var wares := box.cards.get_children().map(func(card: WareCard) -> Dictionary: return card.ware)
				var picked := _choose(wares, style == "clever")
				if _take(wares[picked], style == "clever"):
					finds[wares[picked]["kind"]] = finds.get(wares[picked]["kind"], 0) + 1
				_check(Run.item_count() <= Run.MAX_ITEMS and Run.spells.size() <= Run.MAX_SPELLS, "nobody should carry more than fits")
				box.buttons.get_child(0).pressed.emit()
			else:
				box.buttons.get_child(0).pressed.emit()
			await get_tree().process_frame
			battle.queue_free()
			await get_tree().process_frame
	var boss_fights: int = maxi(wins + int(lost_at.get("boss", 0)), 1)
	print("%s player won %d of %d runs. Lost to: %s. %.1f battles a run, %.1f turns each, about %.0f minutes of battle. Most wishes in a battle: %d, against the boss: %.1f. HP at the boss: %d. Gold a run: %d. Took or bought: %s. Bosses beaten: %s" % [
		style.capitalize(), wins, _runs, lost_at, fights / float(_runs), turns / float(fights), frames * 4 / 60.0 / 60.0 / _runs, most_wishes, boss_wishes / float(boss_fights), hp_at_boss / boss_fights, earned / _runs, finds, bosses])


## Takes something, making room for it if that's worth it. Returns whether it was.
func _take(ware: Dictionary, clever: bool) -> bool:
	var held := Wares.in_the_way(ware)
	var left_behind := {}
	if not held.is_empty():
		held.shuffle()
		if clever and ware["kind"] == "item":
			held = held.filter(func(old: Dictionary) -> bool: return ware["id"] == 0 and old["id"] != 0)
		if held.is_empty() or (not clever and randf() < 0.5) or (clever and ware["kind"] == "spell"):
			return false
		left_behind = held[0]
	Wares.give(ware, left_behind)
	return true


## Picks a reward: what helps most right now, or anything at all unless badly hurt.
func _choose(wares: Array, clever: bool) -> int:
	if not clever:
		for i in wares.size():
			if wares[i]["kind"] == "heal" and Run.hp < 26:
				return i
		return randi() % wares.size()
	var worth := wares.map(func(ware: Dictionary) -> int:
		if ware["kind"] == "item":
			return 0 if Run.item_count() >= Run.MAX_ITEMS and ware["id"] != 0 else (8 if ware["id"] == 0 and Run.items[0] < 2 else 4)
		return {"heal": 9 if Run.hp < 36 else 0, "charm": 7, "spell": 7 if Run.spells.size() < Run.MAX_SPELLS else 0, "gold": 5, "wish": 3}[ware["kind"]])
	return worth.find(worth.max())


func _go_shopping(clever: bool, finds: Dictionary) -> void:
	var shop := Shop.new()
	for step in 8:
		var open := shop.wares.filter(func(ware: Dictionary) -> bool: return shop.refusal(shop.wares.find(ware)) == "" and Wares.in_the_way(ware).is_empty() and not (ware["kind"] == "wish" and Run.charge > 0.75))
		if open.is_empty():
			if Run.gold < shop.reroll_price() + 25 or not shop.reroll():
				return
			continue
		if not clever and randf() < 0.3:
			return
		var ware: Dictionary = open[_choose(open, clever)]
		var before := Run.gold
		shop.buy(shop.wares.find(ware))
		_check(ware.has("sold") and Run.gold == before - ware["price"] and Run.gold >= 0, "buying %s went wrong" % ware)
		finds[ware["kind"]] = finds.get(ware["kind"], 0) + 1


func _take_turn(battle: Battle, wishes: Array, clever: bool) -> void:
	if clever:
		var weak: Array = battle.target.weak
		wishes.sort_custom(func(a: String, b: String) -> bool: return _hits(a, weak) < _hits(b, weak))
	var danger := battle.enemies.any(func(foe: Fighter) -> bool: return foe.alive() and foe.winding_up)
	if battle.hero.hp < 22 and battle.items[0] > 0:
		battle.use_item(0)
	elif danger and battle.charge >= Battle.WISH_READY and "shield" not in Run.used_wishes:
		battle.wish("shield")
	elif battle.charge >= 0.8 and not wishes.is_empty():
		battle.wish(wishes.pop_back())
	elif clever and battle.mana >= 9 and _best_spell(battle.target) >= 0:
		battle.cast(_best_spell(battle.target))
	elif clever and battle.mana >= 16 and "fire" not in battle.target.resist:
		battle.cast(Run.spells[0])
	elif not clever and battle.mana >= 9 and randf() < 0.55:
		battle.cast(Run.spells.pick_random())
	elif battle.mana < 5 and battle.items[1] > 0:
		battle.use_item(1)
	else:
		battle.attack()


func _hits(text: String, weak: Array) -> int:
	return _book.read(text)["types"].filter(func(type: String) -> bool: return type in weak).size()


func _best_spell(foe: Fighter) -> int:
	for i in Run.spells:
		if Roster.SPELLS[i]["types"].any(func(type: String) -> bool: return type in foe.weak):
			return i
	return -1


## Grants every wish once, a quarter of them at a time, to prove each plays out.
func _show_wishes(quarter: int) -> void:
	Engine.time_scale = 6.0
	Run.start(1)
	Run.fight = ["mossling", "slime"]
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	var ids := _book.wishes.keys()
	var shown := 0
	for i in range(quarter, ids.size(), 4):
		for foe in battle.enemies:
			foe.max_hp = 9999
			foe.hp = 9999
		battle.hero.hp = 40
		battle.hero.block = 0
		battle.charge = 1.0
		Run.used_wishes.clear()
		var text: String = _book.wishes[ids[i]]["words"][0]
		if i % 3 == 0:
			text = "army of huge " + text
		var before: int = battle.enemies[0].hp + battle.enemies[1].hp
		battle.wish(text)
		_check(battle.busy and Run.used_wishes == [ids[i]], "'%s' should be granted as %s, got %s" % [text, ids[i], Run.used_wishes])
		if not battle.busy:
			continue
		await battle.player_turn
		var after: int = battle.enemies[0].hp + battle.enemies[1].hp
		_check(after < before or _book.wishes[ids[i]].get("kind", "attack") in ["heal", "shield", "mana"], "%s should hurt someone" % ids[i])
		shown += 1
	print("Granted %d wishes" % shown)
	battle.queue_free()
	await get_tree().process_frame


func _until(done: Callable) -> void:
	for i in 600:
		if done.call():
			return
		await get_tree().process_frame
	_check(false, "waited too long")


func _type(text: String) -> void:
	for c in text:
		var key := InputEventKey.new()
		key.unicode = c.unicode_at(0)
		key.pressed = true
		get_viewport().push_input(key)


func _press_enter() -> void:
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	get_viewport().push_input(enter)
	await get_tree().process_frame


func _tap(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	get_viewport().push_input(move, true)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = at
		click.global_position = at
		click.pressed = down
		get_viewport().push_input(click, true)
		await get_tree().process_frame


func _take_shots(folder: String, part: int) -> void:
	# A map for each boss this build has.
	var map_seed: int = [3, 11, 25, 40][part]
	Run.start(map_seed)
	while part > 0 and Run.boss() != ["", "warchief", "widow", "treant"][part] and map_seed < 90:
		map_seed += 1
		Run.start(map_seed)
	if part > 0:
		while Run.here()["col"] < [0, 2, 5, 7][part]:
			Run.walk_to(Run.here()["next"].filter(func(id: int) -> bool: return Run.stops[id]["kind"] != "blocked")[0])
		Run.hp = 31
		Run.mana = 14
		Run.charge = [0.0, 0.3, 0.8, 1.0][part]
	var map: MapScreen = load("res://scenes/map.tscn").instantiate()
	add_child(map)
	await _shot(folder, "map%d" % part, 0.8)
	if part == 1:
		map.choice_box.ask("The mushroom ring", "A perfect circle of pale mushrooms. The air inside it shimmers.", ["Step inside", "Go around"])
		await _shot(folder, "event", 0.3)
	map.queue_free()
	if part < 2:
		await _shop_shots(folder, part)
	Run.fight = [["weaver", "mossling"], ["warchief", "goblin"], ["widow", "weaver"], ["treant", "slime"]][part]
	Run.fight_kind = "battle" if part == 0 else "boss"
	Run.charge = 1.0
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	for foe in battle.enemies:
		foe.max_hp = 900
		foe.hp = 900
	await _shot(folder, "battle%d" % part, 0.2)
	battle._hud.show_menu("items")
	await _shot(folder, "items%d" % part, 0.2)
	battle.enemies[0].act("attack")
	await _shot(folder, "attack%d" % part, 0.33)
	battle.wish(["treant", "walking forest", "excalibur", "kraken"][part])
	await _shot(folder, "wish%d" % part, [2.65, 2.65, 1.78, 1.6][part])


## The shop, a reward and the spell list. Part 1 is as narrow as a phone's safe area.
func _shop_shots(folder: String, part: int) -> void:
	if part == 1:
		get_window().size = Vector2i(1351, 723)
	Run.start(3)
	Run.gold = 62
	Run.charms.assign(["oak", "quill", "ember"].slice(0, 3 - part))
	Run.stops[1]["kind"] = "shop"
	Run.stops[1]["group"] = []
	var map: MapScreen = load("res://scenes/map.tscn").instantiate()
	add_child(map)
	await _shot(folder, "strip%d" % part, 0.5)
	map.travel(1)
	await _shot(folder, "shop%d" % part, 1.5)
	map.queue_free()
	Run.spells.append_array([1, 3, 6])
	Run.fight = ["mossling"]
	Run.fight_kind = "elite"
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	battle._hud.show_menu("spells")
	await _shot(folder, "spells%d" % part, 0.2)
	battle.target.hp = 1
	battle.attack()
	await _shot(folder, "reward%d" % part, 3.5)
	battle.queue_free()


func _shot(folder: String, title: String, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, title])
