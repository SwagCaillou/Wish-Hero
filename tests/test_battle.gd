extends Node
## Checks the wishes, the map and the screens, then plays whole runs automatically.
## Run: godot --headless --fixed-fps 60 res://tests/test_battle.tscn
## One part: -- --only=checks (or moves, menus, book, words, map, shop, journey, careless, staff, clever, show1, show2, show3, show4)
## Other runs, for a steadier win rate: -- --only=clever --runs=24 --from=24
## With a charm from the start: -- --only=clever --charm=cracked
## Cheats: -- --only=staller (defends until the wish bar is full), freezer (Splash, Ice Shard, again) or warder (Ward whenever it can)
## Pictures: -- --shots=FOLDER --part=0 to 3 (without --headless)

## An iPhone 16 Pro without the parts beside the camera cutout.
const SAFE_SCREEN := Vector2i(2252, 1206)
const BOT_WISHES := [
	"a frozen hammer", "dragon", "thunderstorm", "pack of wolves", "excalibur", "anvil", "acid", "ray gun", "gold coins",
	"volcano", "black hole", "axe", "skeleton army", "knight", "spider", "meteor", "poison", "ghost", "tornado", "spear", "bear", "lava",
	"grim reaper", "unicorn", "valkyrie", "minotaur",
]
## text, expected id (or "" when it shouldn't be understood), a type it must have
const WISHES := [
	["I wish for a frozen hammer!", "hammer", "ice"], ["LIGHTNING", "lightning", "lightning"], ["lightening", "lightning", "lightning"],
	["dragn", "", ""], ["black hole", "black hole", "shadow"], ["infinite wishes", "greed", "shadow"], ["kill everyone", "greed", "shadow"],
	["qwxzjk", "", ""], ["the", "", ""], ["", "", ""], ["   ", "", ""], ["\U01F600", "", ""], ["wolves", "wolf", "sharp"], ["electric wolf", "wolf", "lightning"],
	["knives", "dagger", "sharp"], ["i want the biggest hammer", "hammer", "heavy"], ["of", "", ""], ["destroy them with fire", "fire", "fire"],
	["infinite gold", "gold", "shiny"], ["firehammer", "hammer", "fire"], ["skelton", "", ""], ["katana", "sword", "sharp"],
	["ray gun", "ray gun", "arcane"], ["gun", "gun", "loud"], ["ice gun", "ice gun", "ice"], ["ice dragon", "dragon", "ice"], ["a black dragon", "dragon", "shadow"],
	["golden dragon", "dragon", "holy"], ["giant spider queen", "spider queen", "poison"], ["a giant bear", "grizzly", "heavy"], ["the grim reaper", "grim reaper", "shadow"], ["a shield", "shield", ""], ["cherry blossoms", "petal storm", "nature"],
]
## Two of the words that describe each of these, which is one too many.
const CROWDED := {
	"a giant frozen hammer": ["giant", "frozen"], "big huge anvil": ["big", "huge"], "giant fire hammer": ["giant", "fire"], "flaming hammer of ice": ["flaming", "ice"],
	"giant red dragon": ["giant", "red"], "giant frozen": ["giant", "frozen"], "army of huge wolves": ["army of", "huge"], "legendary angry wolf": ["legendary", "angry"],
	"giant firehammer": ["giant", "fire"], "giant frozen ham": ["giant", "frozen"],
}
## One describing word at most, however it's put.
const ROOMY := ["fire hammer", "giant fire sword", "sword of fire", "firehammer", "giant ice dragon", "giant spider queen", "army of skeletons", "a hundred wolves", "3 wolves", "a knight with a sword", "please shoot a fluffy wolf at them", "destroy them with a flaming sword", "i'd like a wolf to eat my foes", "blow them away with a storm"]
## The word in each of these that nobody taught the book.
const STRANGE := {"blorpy hammer": "blorpy", "hammer of blorp": "blorp", "dragn": "dragn", "a giant puma": "puma", "corsair": "corsair", "not a dragon": "not", "frozen qwxzjk": "qwxzjk", "blorpy fnord wolf": "blorpy"}
const MODERN := ["airplane", "a pizza", "fire truck", "light bulb", "robots", "I want a fridge", "rubber duck", "donuts", "pack of robots"]

var _failures := 0
var _only := ""
var _runs := 24
var _first_run := 0
var _speed := 5.0
## Whether clever players use the hidden groves.
var _groves := true
## A charm everyone starts with, to see how much it does.
var _charm := ""
## Perks everyone starts with, for the same reason.
var _perks: PackedStringArray = []
var _book := WishBook.new()


func _ready() -> void:
	Progress.saving = false
	Progress.wishes = []
	Progress.weaknesses = {}
	Progress.unknown = []
	Progress.met = []
	# Everyone starts from nothing here, whatever the player on this computer has done.
	Progress.deeds = []
	Progress.combos = []
	Progress.immunities = {}
	Progress.wins = 0
	Progress.bosses = {}
	Progress.seen_opening = true
	Progress.favorite = ""
	Progress.robes = "midnight"
	Progress.perks = []
	Progress.show_weaknesses = false
	Progress.shake_on = true
	# Tips are for new players. The check of the tips forgets these again.
	Progress.tips = TipNote.TIPS.keys()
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
		if arg.begins_with("--tough="):
			Roster.tough = float(arg.trim_prefix("--tough="))
		if arg.begins_with("--fierce="):
			Roster.fierce = float(arg.trim_prefix("--fierce="))
		if arg.begins_with("--speed="):
			_speed = float(arg.trim_prefix("--speed="))
		if arg.begins_with("--hex="):
			Battle.hex_drain = float(arg.trim_prefix("--hex=").get_slice("/", 0))
			Battle.hex_slows = float(arg.trim_prefix("--hex=").get_slice("/", 1))
		if arg.begins_with("--charm="):
			_charm = arg.trim_prefix("--charm=")
		if arg.begins_with("--perks="):
			_perks = arg.trim_prefix("--perks=").split(",")
		if arg == "--no-groves":
			_groves = false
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
		for track: String in ["title", "opening", "map", "battle", "late", "elite", "mini", "boss"]:
			_check(ResourceLoader.exists(Sounds.MUSIC + track + ".ogg"), "no music for " + track)
		_check_wishes()
		await _check_battle_taps()
		await _check_log()
		await _check_snare()
		await _check_entrances()
	if _only in ["", "moves"]:
		await _check_flying()
		await _check_leeroy()
		await _check_story()
		await _check_enemy_moves()
	if _only in ["", "menus"]:
		await _check_targets()
		await _check_wheel()
		await _check_pause()
		await _check_tips_and_talk()
		await _check_look_and_end()
		await _check_scenes()
		await _check_achievements()
		await _check_sanctum()
		await _check_opening()
		await _check_voices()
	if _only in ["", "book"]:
		await _check_morrow()
		print("Wizard Book: checked")
	if _only in ["", "words"]:
		await _check_hit_text()
	if _only in ["", "map"]:
		_check_maps()
		await _check_map_screen()
		await _check_groves()
		await _check_walking()
	if _only in ["", "shop"]:
		_check_wares()
		_check_paths()
		_check_perks()
		await _check_saving()
		await _check_rewards()
		await _check_shop_screen()
		await _check_text()
	if _only in ["", "journey"]:
		await _play_journey()
	for style in ["careless", "staff", "clever"]:
		if _only in ["", style]:
			await _play_runs(style)
	# Players who try to cheat the rules. Only when asked for: they should win less than
	# someone who plays well.
	if _only in ["staller", "freezer", "warder"]:
		await _play_runs(_only)
	for quarter in 4:
		if _only in ["", "show%d" % (quarter + 1)]:
			await _show_wishes(quarter)
	print("%s (%d failures)" % ["PASSED" if _failures == 0 else "FAILED", _failures])
	get_tree().quit(mini(_failures, 1))


## Starts a run on a path that changes nothing the checks look at.
func _start_run(map_seed: int) -> void:
	Run.start(map_seed)
	Run.wish_path = "pack"
	Run.path_asked = true
	Run.toured = 1


## Nobody guards, so the numbers are what they should be.
func _lower_guards(battle: Battle) -> void:
	for foe in battle.enemies:
		foe.block = 0
		foe.on_guard = false
		foe.plan = "attack"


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

	# Describing words never burn, poison or stun, and each kind works once per run.
	for case: Array in [["flaming turtle", "fire"], ["fire turtle", "fire"], ["frozen turtle", "ice"], ["poisonous hammer", "poison"], ["frozen dragon", "ice"], ["frozen", "ice"], ["giant anvil", "giant"]]:
		var got := _book.read(case[0])
		_check(got["inflicts"].is_empty() and got["describes"] == [case[1]], "'%s' should use up '%s' and inflict nothing, got %s and %s" % [case[0], case[1], got["describes"], got["inflicts"]])
		var again := _book.read(case[0], [], [case[1]])
		_check(not again["ok"] if case[0] == "frozen" else (not again["spent"].is_empty() and again["describes"].is_empty() and again["power"] <= got["power"] and case[1] not in again["types"]), "'%s' should add nothing the second time, got %s" % [case[0], again])
	_check(_book.read("fiery dragon")["inflicts"].has("burn") and _book.read("ice dragon")["inflicts"].keys() == ["stun"] and _book.read("ice dragon")["describes"].is_empty(), "a dragon is a creature of its own, whatever describes it")
	_check(_book.read("red dragon", [], ["fire"])["spent"].is_empty() , "colors are free")
	for text: String in CROWDED:
		var got := _book.read(text)
		_check(got.get("reason", "") == "crowded" and got["words"].slice(0, 2) == CROWDED[text], "'%s' has two describing words, got %s" % [text, got.get("words", got["id"])])
	for text: String in ROOMY:
		_check(_book.read(text)["ok"] and _book.stranger(text) == "", "'%s' should be allowed, got %s" % [text, _book.read(text).get("reason", "")])
	for text: String in STRANGE:
		var got := _book.read(text)
		_check(got.get("reason", "") == "unknown" and got["words"] == [STRANGE[text]], "'%s' has a word nobody knows, got %s" % [text, got.get("words", got["id"])])
		_check(_book.stranger(text + " ") == STRANGE[text] and _book.marks(text + " ").any(func(mark: Array) -> bool: return mark[2] == "not_here"), "'%s' should be pointed out in '%s'" % [STRANGE[text], text])
	_check(_book.read("red")["reason"] == "bare" and _book.read("the")["reason"] == "empty", "a color or a 'the' is nothing to wish for")
	for word: String in _book.modifiers:
		_check(float(_book.modifiers[word].get("power", 1.0)) <= 1.2, "'%s' shouldn't add more than a fifth" % word)
	_check(_book.marks("flaming turtle", [], ["fire"])[0][2] == "used", "a used describing word should turn grey")

	# Every wish stays inside its own range and lands great hits as often as it says. A full
	# bar beats two halves for most wishes, and always for epic ones.
	var worth := {}
	var ranges := {}
	for id: String in _book.wishes:
		var wish: Dictionary = _book.wishes[id]
		_check(int(wish["rank"]) in [1, 2, 3, 4] and wish["hits"][0] < wish["hits"][1] and wish["great"] >= 0.1 and wish["great"] <= 0.5, "%s needs a rank, a range and odds" % id)
		if wish.get("kind", "attack") != "attack":
			continue
		var kind := "all" if wish.get("all", false) or wish.get("many", false) else "attack"
		ranges["%s %s" % [wish["hits"], wish["great"]]] = true
		var idea := {"hits": wish["hits"], "great": wish["great"], "power": 1.0, "hits_all": kind == "all"}
		for i in 30:
			var rolled := Battle.roll(idea, kind, 1.0)
			_check(rolled[0] >= wish["hits"][0] - 0.01 and rolled[0] <= wish["hits"][1] + 0.01, "%s rolled %s outside %s" % [id, rolled[0], wish["hits"]])
		# Worked out rather than rolled, so luck can't change the answer.
		var usual := float(wish["great"]) * 5.0 / 6.0 + (1.0 - float(wish["great"])) / 3.0
		var full := lerpf(wish["hits"][0], wish["hits"][1], usual)
		var half := lerpf(Battle.WEAKENED[kind][0], Battle.WEAKENED[kind][1], usual)
		var rank := int(wish["rank"])
		var score: Array = worth.get_or_add(rank, [0, 0])
		score[0] += int(full > half * 2)
		score[1] += 1
	_check(ranges.size() > 300, "wishes should feel different, there are only %d ranges" % ranges.size())
	_check(worth[2][0] > worth[2][1] * 0.95 and worth[3][0] == worth[3][1] and worth[4][0] == worth[4][1], "a full bar should usually beat two halves: %s" % worth)
	var greats := 0
	for i in 2000:
		greats += int(Battle.roll(_book.read("dagger"), "attack", 1.0)[1])
	_check(absf(greats / 2000.0 - _book.read("dagger")["great"]) < 0.04, "a dagger should land great hits as often as it says")
	print("Wishes worth more at a full bar than at two halves, by rank: %s, %d different ranges" % [worth, ranges.size()])

	var words := 0
	var seen := {}
	for id: String in _book.wishes:
		var entry: Dictionary = _book.wishes[id]
		_check(entry.has("effect"), id + " needs an effect")
		for status: String in entry.get("inflicts", {}):
			_check(Battle.STATUS_WORDS.has(status) and entry["inflicts"][status] > 0.0 and entry["inflicts"][status] < 1.0, "%s: %s should be a chance" % [id, status])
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
	for case: Array in [["arcan", "e"], ["a giant hamme", "r"], ["black hol", "e"], ["lightni", "ng"], ["arcane", ""], ["ice breath", ""], ["arc", ""], ["arca", ""], ["ham", ""], ["drag", ""], ["fire", ""], ["", ""]]:
		_check(_book.ghost(case[0]) == case[1], "'%s' should be finished with '%s', got '%s'" % [case[0], case[1], _book.ghost(case[0])])
	for case: Array in [["magma", ""], ["corsair", "pirates"], ["a giant puma", "lion"], ["dragn", "dragon"], ["basalt ", "lava"], ["arcane", ""], ["hamm", ""], ["pum", ""], ["airplane", ""], ["qwxzjk", ""], ["fire", ""], ["ice breath", ""]]:
		_check(_book.similar(case[0]) == case[1], "'%s' should suggest '%s', got '%s'" % [case[0], case[1], _book.similar(case[0])])
	_check(_book.similar("puma", ["lion"]) == "" and _book.swap("a puma of fire", "lion") == "a lion of fire " and _book.similar("a puma of fire") == "lion", "a similar word should replace what was typed, unless it's used")
	for word: String in _book._similar:
		_check(_book._word_to_wish.has(_book._similar[word]) and not _book._knows(word), "'%s' in similar.json is already known, or leads nowhere" % word)
		_check(_book.read(word).get("reason", "") == "unknown" and _book.similar(word) == _book._similar[word], "'%s' should only suggest '%s'" % [word, _book._similar[word]])
	for word: String in _book._word_to_wish:
		for i in range(1, word.length()):
			_check(_book.ghost(word.left(i)).length() <= maxi(1, word.length() / 4 + 1), "'%s' gives away too much" % word.left(i))
			_check(not " " in word or _book.stranger(word.left(i)) == "", "'%s' shouldn't turn red on the way to '%s'" % [word.left(i), word])
	_check(_book.finish("fire") == "fire" and _book.finish("qwx") == "qwx", "finish should only complete real words")
	_check(_book.marks("Fire hammer!", ["hammer"]) == [[0, 4, "wish"], [5, 6, "used"]], "used words should be marked, got %s" % [_book.marks("Fire hammer!", ["hammer"])])
	_check(_book.ghost("hamme", ["hammer"]) == "", "used wishes shouldn't be finished")
	# Nothing gives a wish's rarity away before it's made.
	var box := WishBox.new(_book)
	box.charge = 1.0
	add_child(box)
	var told := {}
	for id: String in ["mushroom", "halberd", "wyvern", "titan"]:
		box.set_text(_book.wishes[id]["words"][0])
		told[[_book.marks(box.input.text).map(func(mark: Array) -> String: return mark[2]), box._power.text, box.hint.text]] = int(_book.wishes[id]["rank"])
	for rank in 5:
		var word := WishWord.new(WishShow.WORD_COLORS[rank], rank)
		add_child(word)
		_check(WishWord.RANKS[rank] == (["Weakened"] + WishBox.RANKS.slice(1))[rank] and WishWord.rank_width(rank) < 56, "the word over WISH! should say how rare it is, and fit")
		word.queue_free()
	_check(told.size() == 1, "common and legendary wishes should look the same while typing, got %s" % [told])
	box.queue_free()
	var started := Time.get_ticks_usec()
	for text in ["h", "ha", "ham", "hammx", "zzqxwv", "a giant froz"]:
		_book.read(text)
		_book.ghost(text)
		_book.similar(text)
		_book.marks(text)
	print("Wish book: %d wishes, %d words, %.1f ms per letter typed" % [_book.wishes.size(), words, (Time.get_ticks_usec() - started) / 6000.0])


## Every boss arrives in its own way, and leaves everything as a battle needs it, whether the
## player watches or taps.
func _check_entrances() -> void:
	for id: String in ["treant", "widow", "warchief"]:
		if not ResourceLoader.exists(Roster.ENEMIES[id]["art"] + "/idle.png"):
			continue
		for taps in [false, true]:
			_start_run(1)
			Run.fight = [id, "slime"]
			Run.fight_kind = "boss"
			var battle: Battle = load("res://scenes/battle.tscn").instantiate()
			add_child(battle)
			var boss := battle.enemies[0]
			_check(not battle._hud.visible and boss.bare and not battle.enemies[1].visible and Sounds._track == "", "%s should have the screen to itself, and silence" % id)
			var began := Engine.get_process_frames()
			var card: Array = []
			if taps:
				await get_tree().create_timer(0.5).timeout
				await _tap(Vector2(200, 100))
			else:
				await _until(func() -> bool:
					card.assign(battle._stage.get_children().filter(func(part: Node) -> bool: return part is BossCard))
					return not card.is_empty() or not battle.busy)
				_check(not card.is_empty(), "%s should get a title card" % id)
			if not card.is_empty():
				var view := battle.get_viewport_rect().size
				await get_tree().create_timer(0.8).timeout
				var words: Sprite2D = card[0]._name
				var half: float = BossCard.WIDE / 2 * words.scale.x / BossCard.FINE
				_check(words.modulate.a == 1.0 and card[0]._line.modulate.a == 1.0 and words.position.x - half > 8 and words.position.x + half < card[0]._face_x - 50 and card[0]._face_x < view.x - 20, "%s's name should fit between the edge and the face" % id)
				_check(card[0]._twin.sprite_frames == boss.sprite.sprite_frames and card[0]._twin.is_playing(), "the card should show %s" % id)
			await _until(func() -> bool: return not battle.busy)
			_check(battle._stage.get_children().all(func(part: Node) -> bool: return not part is BossCard or part.is_queued_for_deletion() or part._open < 1.0), "the card should be gone before the battle starts")
			var lasted := (Engine.get_process_frames() - began) / 60.0
			# Someone may raise a guard first, which takes a moment.
			_check(lasted < (2.6 if taps else 10.0) and (taps or lasted > 4.0), "%s's entrance lasted %.1f seconds%s" % [id, lasted, " with a tap" if taps else ""])
			await get_tree().create_timer(0.6).timeout
			_check(Sounds._track == "boss" and battle._hud.visible and battle._hud.ring.buttons.size() == 5, "%s's music and the menu should be there after it" % id)
			for who: Fighter in [battle.hero] + battle.enemies:
				_check(who.visible and not who.bare and who.position == who.home and who.modulate == Color.WHITE and who.sprite.position == Vector2.ZERO and (who.sprite.material.shader == Fighter.ROBES if who.is_hero else who.sprite.material.shader.code == Fighter.FLASH), "%s should stand ready after %s arrives" % [who.title, id])
			_check(not boss.symbols().is_empty(), "%s should show what it plans" % id)
			battle.queue_free()
			await get_tree().process_frame
	for id: String in ["name_treant", "name_widow", "name_warchief", "name_victory", "line_treant", "line_widow", "line_warchief"]:
		var picture := load("res://assets/ui/%s.png" % id) as Texture2D
		_check(picture != null and picture.get_width() * BigName.FINE <= 330 and picture.get_image().has_mipmaps(), "%s needs a picture that fits, and smaller copies of it so it stays smooth" % id)
	print("Entrances: checked")


## Old Bramble's vines hurt when they catch you, and go on hurting while they hold you.
func _check_snare() -> void:
	Engine.time_scale = 3.0
	_start_run(1)
	Run.fight = ["treant", "slime"]
	Run.fight_kind = "battle"
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	var boss := battle.enemies[0]
	battle.enemies[1].stunned = true
	boss.plan = "web"
	battle.use_item(0)
	await battle.player_turn
	var caught := battle.hero.max_hp - battle.hero.hp
	_check(caught >= 3 and battle.hero.web == Battle.HERO_STATUS_TURNS and battle.hero.grip == 3, "vines should hurt and hold on, they took %d" % caught)
	_check("3 HP a turn" in SymbolTip.about(battle.hero, "web", 2)[1], "the symbol should say what the vines do")
	for turn in 3:
		var before := battle.hero.hp
		for foe in battle.enemies:
			foe.stunned = true
		battle.target = battle.enemies[1]
		battle.enemies[1].hp = 500
		battle.attack()
		await battle.player_turn
		_check(before - battle.hero.hp == (3 if turn < 2 else 0), "vines should take 3 for two turns, turn %d took %d" % [turn + 1, before - battle.hero.hp])
	battle.queue_free()
	await get_tree().process_frame
	Engine.time_scale = 1.0
	print("Snare: checked")


## The diary of battles for tuning: off in tests, and complete when it's on.
func _check_log() -> void:
	_start_run(5)
	Run.fight = ["mossling", "slime"]
	Run.fight_kind = "battle"
	Run.charge = 1.0
	_check(not BattleLog.new().on, "tests shouldn't write in the player's log")
	var path := "user://test_log_%d.log" % OS.get_process_id()
	var full := FileAccess.open(path, FileAccess.WRITE)
	full.store_string("x".repeat(BattleLog.MAX_SIZE + 1))
	full.close()
	BattleLog.testing = true
	BattleLog.path = path
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	var moss := battle.enemies[0]
	_lower_guards(battle)
	battle._hud.wish_box.submit("qwxzjk")
	moss.plan = "venom"
	battle.wish("river")
	await battle.player_turn
	battle.enemies[1].hp = 1
	battle._aim(battle.enemies[1])
	battle.attack()
	await battle.player_turn
	for foe in battle._alive():
		foe.hp = 1
	battle.cast(0)
	await battle.fight_over
	await get_tree().process_frame
	battle._hud.choice_box.buttons.get_child(1).pressed.emit()
	await get_tree().process_frame
	var text := FileAccess.get_file_as_string(path)
	if "--show-log" in OS.get_cmdline_user_args():
		print(text)
	for part: String in ["Mossling, Dewdrop", "Path: pack", "Bag: 1 Potion", "Turn 1. Wizard 60 HP, 30 MP, wish 100%", "\"qwxzjk\", which the book doesn't know", "\"river\" is river", "Mossling: venom | Wizard ", "Attack at Dewdrop | Dewdrop ", "Fire Bolt at Mossling | Mossling ", "WON in 3 turns", "- Your reward: You find ", "Take nothing. Picked after "]:
		_check(part in text, "the battle log should mention '%s'" % part)
	BattleLog.testing = false
	_check(text.length() < 5000 and FileAccess.file_exists(path + ".old"), "a long log should start again")
	for file: String in [path, path + ".old"]:
		DirAccess.remove_absolute(file)
	battle.queue_free()
	await get_tree().process_frame


## Every enemy plays out every move that hurts, calls each hit, and stands where it stood.
func _check_enemy_moves() -> void:
	Engine.time_scale = 3.0
	var longest := {}
	for id: String in Roster.ENEMIES:
		if not ResourceLoader.exists(Roster.ENEMIES[id]["art"] + "/idle.png"):
			continue
		_start_run(1)
		Run.fight = [id]
		Run.fight_kind = "battle"
		var battle: Battle = load("res://scenes/battle.tscn").instantiate()
		add_child(battle)
		await battle.player_turn
		var foe := battle.enemies[0]
		_check(foe.data.get("way", "") != "", "%s needs a way to attack" % id)
		for move: String in foe.data["moves"]:
			_check(foe.does(move) != "" and BattleStory.text({"words": "%s %s" % [foe.title, foe.does(move)], "hits": [[battle.hero, 5, false], [battle.hero, 5, false]], "gains": [], "notes": [], "missed": false}).length() < 75, "%s needs short words for %s" % [id, move])
			if move in ["guard", "heal", "rally", "hex"]:
				continue
			for misses: bool in [false, true]:
				battle.hero.hp = 60
				battle.hero.aloft = 1.0 if misses else 0.0
				var hits := [0]
				var began := Engine.get_process_frames()
				await battle._foes.blow(foe, move, battle.hero, misses, func() -> bool:
					hits[0] += 1
					_check(foe.is_away and foe.symbols().is_empty(), "%s's health bar shouldn't come along to %s" % [id, move])
					return not misses)
				await battle._foes.leave()
				var lasted := (Engine.get_process_frames() - began) / 20.0
				longest[move] = maxf(longest.get(move, 0.0), lasted)
				_check(hits[0] == int(Roster.MOVES[move].get("hits", 1)), "%s should hit %d times with %s, got %d" % [id, Roster.MOVES[move].get("hits", 1), move, hits[0]])
				_check(lasted > 1.2 and lasted < (6.0 if move == "slam" else 4.4), "%s takes %.1f seconds for %s" % [id, lasted, move])
				await get_tree().create_timer(0.6).timeout
				_check(foe.position == foe.home and foe.sprite.position == Vector2.ZERO and foe.sprite.scale == Vector2.ONE and foe.sprite.rotation == 0.0 and not foe.sprite.flip_h and foe.sprite.offset == -Vector2(foe.data["feet"]) and foe.z_index == 0 and foe.visible and not foe.is_away, "%s should stand as before after %s" % [id, move])
				_check(is_equal_approx(Engine.time_scale, 3.0) and battle.hero.modulate == Color.WHITE and battle.hero.sprite.offset == -Vector2(battle.hero.data["feet"]), "%s with %s should leave time and the wizard alone" % [id, move])
			battle.hero.aloft = 0.0
		battle.queue_free()
		await get_tree().process_frame
	Engine.time_scale = 1.0
	print("Enemy moves: checked. The longest, in seconds: %s" % longest)


## Flying: nothing reaches the wizard for one turn, or only half of it when the wish is weak.
func _check_flying() -> void:
	Engine.time_scale = 4.0
	for text: String in ["fly", "I want to fly", "let me fly", "levitate", "make me fly away", "wings", "flying"]:
		_check(_book.read(text)["id"] == "wings" and _book.read(text)["kind"] == "fly", "'%s' should make the wizard fly, got %s" % [text, _book.read(text)["id"]])
	_check(_book.read("flying dagger")["id"] == "dagger" and _book.read("winged horse")["kind"] == "attack", "flying things are still things")
	_start_run(1)
	Run.fight = ["mossling", "weaver"]
	Run.fight_kind = "battle"
	Run.charge = 1.0
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	battle.enemies[0].plan = "venom"
	battle.enemies[1].plan = "web"
	battle.wish("fly")
	await _until(func() -> bool: return battle.hero.aloft > 0.0)
	_check(battle.hero.aloft == 1.0 and battle.hero.sprite.position.y < -50.0, "a full wish should lift the wizard out of reach")
	await battle.player_turn
	_check(battle.hero.hp == 60 and battle.hero.poison == 0 and battle.hero.web == 0, "nothing should reach a flying wizard, got %d HP" % battle.hero.hp)
	_check("out of reach" in battle._hud.words(), "the story should say why nothing hit: '%s'" % battle._hud.words())
	_check(battle.hero.aloft == 0.0 and battle.hero.sprite.position.y == 0.0, "the wizard should be back on the ground")
	battle.enemies[0].plan = "attack"
	battle.enemies[1].plan = "attack"
	battle.defend()
	await battle.player_turn
	_check(battle.hero.hp < 60, "flying should only last a turn")
	# A weak wish only lifts them halfway.
	Run.used_wishes.clear()
	battle.charge = Battle.WISH_READY
	battle.wish("fly")
	await _until(func() -> bool: return battle.hero.aloft > 0.0)
	_check(is_equal_approx(battle.hero.aloft, Battle.FLY_WEAK), "a weak wish should dodge half the time, got %.2f" % battle.hero.aloft)
	var dodged := 0
	for i in 400:
		dodged += int(battle._dodges())
	_check(absi(dodged - 200) < 50, "about half should miss, got %d of 400" % dodged)
	battle.queue_free()
	await get_tree().process_frame
	Engine.time_scale = 1.0
	print("Flying: checked")


## The hero with no plan: hits everyone hard, makes the rest furious, and is remembered.
func _check_leeroy() -> void:
	Engine.time_scale = 4.0
	for text: String in ["leeroy jenkins", "LEEROY JENKINS", "Leeeeeeeroy Jenkins!", "leroy jenkins", "LEEEEEROOOOOY"]:
		_check(_book.read(text)["id"] == "leeroy", "'%s' should be heard, got %s" % [text, _book.read(text)["id"]])
	var had := Run.max_mana()
	_start_run(1)
	Run.fight = ["mossling", "mossling"]
	Run.fight_kind = "battle"
	Run.charge = 1.0
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	_lower_guards(battle)
	for foe in battle.enemies:
		foe.max_hp = 500
		foe.hp = 500
	battle.wish("leeroy jenkins")
	await battle.player_turn
	_check(battle.enemies.all(func(foe: Fighter) -> bool: return foe.hp <= 500 - 30 and foe.power == Battle.MAX_POWER), "he should hurt everyone and make them furious")
	_check(Progress.deeds == ["leeroy"] and Run.max_mana() == had + 1, "the deed should give 1 MP for good")
	_check("furious" in battle._story.lines.map(BattleStory.text).reduce(func(all: String, line: String) -> String: return all + line, ""), "the story should warn about it")
	Run.used_wishes.clear()
	_check(not Progress.earn("leeroy") and Run.max_mana() == had + 1, "a deed only counts once")
	battle.queue_free()
	await get_tree().process_frame
	Progress.deeds.clear()
	Engine.time_scale = 1.0
	print("Leeroy: checked")


## Who it's for comes after what it is: attacks, spells and wishes ask, unless there's only one.
func _check_targets() -> void:
	Engine.time_scale = 3.0
	get_window().size = SAFE_SCREEN
	_start_run(1)
	Run.fight = ["mossling", "goblin"] if ResourceLoader.exists(Roster.ENEMIES["goblin"]["art"] + "/idle.png") else ["mossling", "slime"]
	Run.fight_kind = "battle"
	Run.spells.assign([0, 2, 8])
	Run.items.assign([1, 1, 0])
	Progress.weaknesses = {"mossling": ["fire"]}
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	await get_tree().process_frame
	await get_tree().process_frame
	var hud := battle._hud
	var other: Fighter = battle.enemies[1]
	var where := func(foe: Fighter) -> Vector2: return foe.get_global_transform_with_canvas() * Vector2(0, -foe.body_height)
	_check(hud.ring.buttons.map(func(button: RuneButton) -> String: return button.title) == ["Attack", "Spells", "Wish", "Items", "Defend"], "the menu should be all there")
	await _tap(hud.ring.named("Attack").middle())
	await get_tree().create_timer(0.8).timeout
	_check(not battle.busy and hud.ring.buttons.size() == 2 and hud.ring.named("Attack").about == "Who is it for?" and hud.ring.named("Back") != null, "Attack should ask who it's for")
	_check(hud._tags.size() == 2 and battle.enemies.all(func(foe: Fighter) -> bool: return foe.targeted), "every enemy should be named and pointed at")
	var said := hud._tags[0].find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text.replace("\n", " "))
	_check(said == ["Mossling", "Weak to fire"], "a tag should tell what's known, got %s" % [said])
	for tag in hud._tags:
		_check(get_viewport().get_visible_rect().encloses(tag.get_global_rect()) and tag.position.x > hud.ring.words_end(), "a tag should be on the screen, clear of the menu, at %s" % tag.get_global_rect())
	await _tap(where.call(other))
	_check(battle.busy and battle.target == other and not battle._then.is_valid(), "a tap should pick the enemy")
	await battle.player_turn
	_check(hud._tags.all(func(tag: Variant) -> bool: return not is_instance_valid(tag)) and not battle.enemies[0].targeted and hud.ring.named("Defend") != null, "names and arrows should go again")
	# A spell for one asks, and Back leads to the spells. One for everyone starts at once.
	battle.mana = 30
	battle._refresh()
	await hud.show_menu("spells")
	# A tap on the words counts as much as one on the medallion.
	await _tap(hud.ring.named("Fire Bolt").middle() + Vector2(70, 6))
	await get_tree().create_timer(0.8).timeout
	_check(battle._then.is_valid() and hud.ring.named("Fire Bolt").about == "Who is it for?" and not battle.busy, "Fire Bolt should ask who it's for")
	await _tap(hud.ring.named("Fire Bolt").middle())
	_check(battle._then.is_valid(), "what was picked is no button any more")
	await _tap(hud.ring.named("Back").middle())
	await get_tree().create_timer(0.8).timeout
	_check(hud.ring.named("Thunder") != null and not battle._then.is_valid() and battle.mana == 30, "Back should lead to the spells again, for free")
	await _tap(hud.ring.named("Thunder").middle())
	_check(battle.busy and hud.ring.buttons.is_empty(), "Thunder hits everyone, so it shouldn't ask, and the menu should go")
	await battle.player_turn
	# The developer's eye keeps them up in the main menu too, but not while anyone acts.
	Progress.show_weaknesses = true
	battle._aim(battle.target)
	for frame in 2:
		await get_tree().process_frame
	_check(hud._tags.size() == 2 and hud.ring.named("Wish") != null and "Weak to" in hud._tags[1].find_children("*", "Label", true, false)[1].text, "the open eye should show every weakness in the main menu")
	for tag in hud._tags:
		_check(get_viewport().get_visible_rect().encloses(tag.get_global_rect()) and not tag.get_global_rect().intersects(hud.gear.get_global_rect()) and tag.position.x > hud.ring.words_end(), "a tag shouldn't be behind a button or words, it's at %s" % tag.get_global_rect())
	battle.defend()
	_check(hud._tags.is_empty(), "no tags while anyone acts")
	await battle.player_turn
	_check(hud._tags.size() == 2, "they should be back on the next turn")
	Progress.show_weaknesses = false
	battle._aim(battle.target)
	_check(hud._tags.is_empty(), "a closed eye should show nothing")
	await hud.show_menu("items")
	_check(hud.ring.buttons.size() == 4 and "heal" in hud.ring.named("Potion").about and hud.ring.named("Empty").disabled, "items should say what they do, and there should be room for a third")
	await _tap(hud.ring.named("Back").middle())
	# Only one left: nothing to ask.
	battle.enemies[0].hp = 0
	battle._on_chosen("attack", 0)
	_check(battle.busy and battle.target == other, "with one enemy left, Attack should just attack")
	await battle.player_turn
	battle.queue_free()
	await get_tree().process_frame
	Progress.weaknesses = {}
	get_window().size = Vector2i(2622, 1206)
	Engine.time_scale = 1.0
	print("Targets: checked")


## Whoever is hit, and however tall they are: the numbers and words over them can be read, and
## so can their name and what they plan. On an iPhone, and in a window on a computer.
func _check_hit_text() -> void:
	Engine.time_scale = 3.0
	var groups: Array = []
	for level: String in ["early", "late", "elite", "mini"]:
		groups.append_array(Roster.GROUPS[level])
	for boss: String in Roster.HELPERS:
		groups.append_array(Roster.HELPERS[boss].map(func(helper: String) -> Array: return [boss, helper]))
	groups = groups.filter(func(group: Array) -> bool: return group.all(func(id: String) -> bool: return ResourceLoader.exists(Roster.ENEMIES[id]["art"] + "/idle.png")))
	for screen: Array in [[Vector2i(2622, 1206), Vector2(36, 13)], [Vector2i(1572, 723), Vector2.ZERO]]:
		get_window().size = screen[0]
		ScreenScale.pretend = screen[1]
		for group: Array in groups:
			_start_run(1)
			Run.fight = group
			Run.fight_kind = "battle"
			var battle: Battle = load("res://scenes/battle.tscn").instantiate()
			add_child(battle)
			await battle.player_turn
			var hud := battle._hud
			var view := get_viewport().get_visible_rect().grow_individual(-screen[1].x, 0, -screen[1].x, 0)
			var who := " and ".join(group)
			var hint := func(foe: Fighter) -> Rect2: return foe.symbols()[-1][0]
			for foe in battle.enemies:
				foe.max_hp = 500
				foe.hp = 500
				foe.plan = "attack"
				foe.plan_hidden = false
				# With everything known, the tags are as big as they get.
				Progress.weaknesses[foe.id] = foe.weak
				Progress.immunities[foe.id] = foe.data.get("open", {}).keys().filter(func(status: String) -> bool: return foe.data["open"][status] <= 0.0)
			hud.ask_target("Fire Bolt", "attack")
			for frame in 3:
				await get_tree().process_frame
			for tag: FoeTag in hud._tags:
				var at := tag.get_global_rect()
				_check(view.encloses(at) and absf(at.get_center().x - tag.foe.position.x) < 46, "%s: the tag of %s should be over it, at %s" % [who, tag.foe.title, at])
				for other: FoeTag in hud._tags:
					_check(other == tag or not at.intersects(other.get_global_rect()), "%s: the tags shouldn't overlap" % who)
				for foe in battle.enemies:
					_check(not at.intersects(hint.call(foe)), "%s: the tag of %s shouldn't cover what %s plans" % [who, tag.foe.title, foe.title])
			await hud.show_menu()
			hud.tell(range(2).map(func(_i: int) -> Array: return ["You cast Thunder: The Pale Widow 16!, Mossling 12! Overload! The Pale Widow is stunned.", Color.WHITE]))
			await get_tree().process_frame
			for foe in battle.enemies:
				var at: Rect2 = hint.call(foe)
				_check(view.encloses(at), "%s: what %s plans should be on the screen, at %s" % [who, foe.title, at])
				for part: Control in [hud.gear, hud.story_button, hud.book_button, hud._message_box]:
					_check(not at.intersects(part.get_global_rect()), "%s: what %s plans shouldn't be behind anything, at %s" % [who, foe.title, at])
			if group[0] in Roster.HELPERS:
				battle._said.clear()
				battle._speak(battle.enemies[0], "meet")
				await get_tree().process_frame
				await get_tree().process_frame
				var bubble: SpeechBubble = hud._root.get_children().filter(func(part: Node) -> bool: return part is SpeechBubble)[0]
				_check(view.encloses(bubble.get_global_rect()) and not bubble.get_global_rect().intersects(hint.call(battle.enemies[0])), "%s: words shouldn't cover the plan, at %s" % [who, bubble.get_global_rect()])
				_check(bubble.position.x > hud.ring.words_end() and bubble.position.y - 7 > hud.roof(bubble.position.x, bubble.position.x + bubble.size.x), "%s: words shouldn't cover the menu or the story, at %s" % [who, bubble.get_global_rect()])
				hud.ask_target("Fire Bolt", "attack")
				_check(not bubble.visible, "%s: nobody should talk over the names" % who)
				await hud.show_menu()
				_check(bubble.visible, "%s: it should go on talking when they're gone" % who)
			# The most that can come at once, and another hit right after it.
			battle.busy = true
			hud.hide_menu()
			Progress.weaknesses = {}
			battle._story.you("You wish: \"an enormous army of flaming skeletons\"")
			await get_tree().process_frame
			for foe in battle.enemies:
				battle._strike(foe, 40.0, [foe.weak[0]], false, true)
				# A combo is only named once, however many it hits.
				if foe == battle.enemies[0]:
					battle._float(foe, "Deep freeze!", "a8ecff", 20, HitText.TITLE)
				# No wish does more than two of these.
				for status: String in ["burn", "stun"]:
					battle._afflict(foe, status, 1.0)
			var kinds := {}
			for id: String in group:
				kinds[id] = true
			_check(battle._numbers.texts.size() == group.size() * 3 + kinds.size() + 1, "%s: everything should be told, there are %d texts" % [who, battle._numbers.texts.size()])
			for i in 45:
				if i == 8:
					for foe in battle.enemies:
						battle._strike(foe, 40.0, [], false, true)
				if i == 16:
					battle._story.news("New combo: Deep freeze! Ice locks the wet in place.")
				await get_tree().process_frame
				if i % 3 > 0:
					continue
				for text in battle._numbers.texts:
					var at := battle._numbers.room(text)
					# It may start a little lower, before it rises.
					_check(view.encloses(at) and text["box"].end.y < hud._feet.position.y and absf(at.get_center().x - text["who"].position.x) < 46, "%s: '%s' should be over %s, at %s" % [who, text["words"], text["who"].title, at])
					# A new line above takes a moment to make way for.
					_check(at.position.y >= hud.roof(at.position.x, at.end.x) or i in range(16, 26), "%s: '%s' shouldn't be behind anything, at %s" % [who, text["words"], at])
					for other in battle._numbers.texts:
						_check(is_same(other, text) or not text["box"].intersects(other["box"]) or i in range(16, 26), "%s: '%s' and '%s' shouldn't overlap" % [who, text["words"], other["words"]])
			battle.queue_free()
			await get_tree().process_frame
	Progress.weaknesses = {}
	Progress.immunities = {}
	ScreenScale.pretend = Vector2.ZERO
	get_window().size = Vector2i(2622, 1206)
	Engine.time_scale = 1.0
	print("Hit text: checked for %d groups" % groups.size())


## The pause menu stops everything, and leads out of a run.
func _check_pause() -> void:
	get_window().size = SAFE_SCREEN
	_start_run(1)
	Run.fight = ["slime"]
	Run.fight_kind = "battle"
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	var menu := battle._hud.pause_menu
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	process_mode = Node.PROCESS_MODE_ALWAYS
	battle.process_mode = Node.PROCESS_MODE_PAUSABLE
	battle.attack()
	menu.open()
	await get_tree().process_frame
	var at := battle.hero.position
	for i in 40:
		await get_tree().process_frame
	_check(get_tree().paused and menu.visible and battle.hero.position == at, "everything should stand still while it's open")
	_check(get_viewport().get_visible_rect().encloses(menu._panel.get_global_rect()), "the pause menu should fit, it's at %s" % menu._panel.get_global_rect())
	Progress.set_music(0.0)
	Progress.set_sounds(0.5)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Sounds")) and absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Sounds")) + 6.0) < 0.1, "both volumes should work by themselves")
	var dial: VolumeDial = menu._column.get_child(1)
	await _tap(dial.get_global_rect().position + Vector2(VolumeDial.FIRST + VolumeDial.STEP * 6.5, 10))
	_check(is_equal_approx(Progress.music_volume, 0.7), "a tap on the seventh bar should set the music to 7, got %.1f" % Progress.music_volume)
	Progress.set_music(1.0)
	Progress.set_sounds(1.0)
	menu.close()
	_check(not get_tree().paused, "closing it should let the battle go on")
	await battle.player_turn
	Progress.shake_on = false
	battle._show.shake(9.0)
	for i in 5:
		await get_tree().process_frame
		_check(battle._stage.position == Vector2.ZERO, "nothing should shake once that's off")
	Progress.shake_on = true
	menu.open()
	menu._ask_to_give_up()
	await get_tree().process_frame
	_check(Run.active, "giving up should ask first")
	menu._column.get_child(-1).get_child(0).pressed.emit()
	_check(not Run.active and Run.ending == "gave_up" and not get_tree().paused, "giving up should end the run")
	process_mode = Node.PROCESS_MODE_INHERIT
	battle.queue_free()
	await get_tree().process_frame
	get_window().size = Vector2i(2622, 1206)
	print("Pause: checked")


## Tips come once and give nothing away. Enemies who can talk do so at the right moments.
func _check_tips_and_talk() -> void:
	Engine.time_scale = 3.0
	get_window().size = SAFE_SCREEN
	for tip: String in TipNote.TIPS:
		var words: String = TipNote.TIPS[tip].to_lower()
		_check(["combo", "wet", "chill", "tree", "burn it", "leeroy"].all(func(secret: String) -> bool: return secret not in words), "the tip '%s' gives something away" % tip)
	Progress.tips = []
	_start_run(1)
	Run.fight = ["mossling", "slime"]
	Run.fight_kind = "battle"
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	await get_tree().process_frame
	var note := battle._hud.tip
	_check(note.visible and "fears" in note._words.text and Progress.tips == ["weakness"], "the first battle should bring a tip, got %s" % [Progress.tips])
	_check(get_viewport().get_visible_rect().encloses(note.get_global_rect()), "a tip should fit the screen, it's at %s" % note.get_global_rect())
	battle.attack()
	await battle.player_turn
	_check(Progress.tips.count("weakness") == 1 and "hint" in Progress.tips, "each tip should come once, and another the next turn, got %s" % [Progress.tips])
	battle.queue_free()
	await get_tree().process_frame
	Progress.tips = TipNote.TIPS.keys()
	# What's said after a win fits the narrowest phone, and every kind of win has its line.
	for fits: String in VictoryShow.SAYS:
		for line: String in VictoryShow.SAYS[fits]:
			_check(FitText.width(line) < 360 and line[-1] == ".", "'%s' should be short enough" % line)
	for case: Array in [["widow", "boss", 0.1, "widow"], ["", "battle", 0.2, "close"], ["", "mini", 0.9, "mini"], ["", "elite", 0.9, "elite"], ["", "battle", 0.9, "any"]]:
		_check(VictoryShow.say({"boss": case[0], "kind": case[1], "hp": case[2], "hurt": 5, "turns": 6, "by_wish": false}) in VictoryShow.SAYS[case[3]], "a win like %s should get the line for %s" % [case, case[3]])
	var voices := Voices.all()
	for id: String in voices:
		_check(Roster.ENEMIES.has(id) or id == "clan", "%s speaks but doesn't exist" % id)
		for when: String in voices[id]:
			_check(when in ["meet", "alone", "half", "winning", "last", "wish", "again", "freed", "who"], "%s has lines for '%s', which never comes" % [id, when])
			var lines: Array = voices[id][when].values() if voices[id][when] is Dictionary else voices[id][when]
			for line: String in lines.reduce(func(all: Array, some: Variant) -> Array: return all + (some if some is Array else [some]), []):
				_check(line.length() <= 60 and (when in ["who", "freed"] or line[-1] in ".?!"), "'%s' is too long for a bubble, or not finished" % line)
	_start_run(1)
	Run.fight = ["treant", "slime"]
	Run.fight_kind = "boss"
	battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	await get_tree().process_frame
	var boss := battle.enemies[0]
	var bubbles := func() -> Array: return battle._hud._root.get_children().filter(func(part: Node) -> bool: return part is SpeechBubble)
	_check(battle._said[boss] == ["meet"] and bubbles.call().size() == 1, "a boss should have something to say when you meet")
	_check(get_viewport().get_visible_rect().encloses(bubbles.call()[0].get_global_rect()), "a bubble should stay on the screen, it's at %s" % bubbles.call()[0].get_global_rect())
	await get_tree().create_timer(6.0).timeout
	_check(bubbles.call().is_empty(), "words should fade")
	_check(not battle._speak(boss, "meet") and not battle._speak(battle.enemies[1], "meet"), "nobody says the same twice, and slimes don't talk")
	boss.hp = int(boss.max_hp * 0.4)
	battle.defend()
	await battle.player_turn
	_check("half" in battle._said[boss], "a boss should speak up at half health, said %s" % [battle._said[boss]])
	battle.queue_free()
	await get_tree().process_frame
	get_window().size = Vector2i(2622, 1206)
	Engine.time_scale = 1.0
	print("Tips and talk: checked")


## The pictures that begin the story: a tap goes on, Skip leaves, and the words fit every screen.
func _check_opening() -> void:
	Engine.time_scale = 4.0
	for screen: Array in [[Vector2i(2622, 1206), Vector2(36, 13)], [Vector2i(1560, 720), Vector2.ZERO], [Vector2i(1920, 1080), Vector2.ZERO], [Vector2i(2360, 1640), Vector2.ZERO]]:
		get_window().size = screen[0]
		ScreenScale.pretend = screen[1]
		var opening := Opening.new()
		add_child(opening)
		var over := [false]
		var play := func() -> void:
			await opening.play()
			over[0] = true
		play.call()
		var view := get_viewport().get_visible_rect()
		for page in range(1, Opening.PAGES + 1):
			var waited := 0.0
			while waited < 9.0 and not (opening.page == page and opening._words.modulate.a == 1.0):
				await get_tree().create_timer(0.2).timeout
				waited += 0.2
			_check(opening.page == page and opening._night.color.a == 0.0 and opening._words.modulate.a == 1.0, "page %d should be up on %s, it's %d" % [page, screen[0], opening.page])
			_check(view.grow_individual(-screen[1].x, 0, -screen[1].x, 0).encloses(opening._words.get_global_rect()) and opening._words.position.y > view.size.y * 0.7, "the words of page %d should fit %s, they're at %s" % [page, screen[0], opening._words.get_global_rect()])
			_check(opening._picture.get_global_rect().encloses(view), "the picture should fill %s" % screen[0])
			await _tap(view.get_center())
			await get_tree().create_timer(0.9).timeout
		_check(over[0], "it should be over after the last picture")
		opening.queue_free()
	var skipped := Opening.new()
	add_child(skipped)
	var gone := [false]
	var leave := func() -> void:
		await skipped.play()
		gone[0] = true
	leave.call()
	await get_tree().create_timer(1.0).timeout
	await _tap(skipped._skip.get_global_rect().get_center())
	await get_tree().create_timer(0.8).timeout
	_check(gone[0] and skipped.page == 1, "Skip should leave from the first picture")
	skipped.queue_free()
	_check(Opening.ENDS.size() == "Somebodysave me".length(), "every letter in the book should have its end")
	# Once it's been seen, the settings on the title can show it again.
	for seen: bool in [false, true]:
		Progress.seen_opening = seen
		var menu := PauseMenu.new("title")
		add_child(menu)
		menu.open()
		_check(menu.find_children("*", "Button", true, false).any(func(button: Button) -> bool: return "opening" in button.text) == seen, "the opening should be in the settings once it's been seen")
		menu.close()
		menu.queue_free()
	ScreenScale.pretend = Vector2.ZERO
	get_window().size = Vector2i(2622, 1206)
	Engine.time_scale = 1.0
	print("Opening: checked")


## What enemies say about wishes and about earlier runs, and that nobody repeats themselves.
func _check_voices() -> void:
	var voices := Voices.all()
	for about: String in Voices.ABOUT:
		for id: String in Voices.ABOUT[about]:
			_check(_book.wishes.has(id), "nobody can wish for '%s'" % id)
	for id: String in Voices.STORMS + Voices.BOOKS:
		_check(_book.wishes.has(id), "nobody can wish for '%s'" % id)
	for id: String in voices:
		for reason: String in voices[id].get("wish", {}):
			_check(Voices.ABOUT.has(reason) or reason in ["poison", "magic", "fire", "ice", "storm", "holy", "alive", "safe", "hard", "weak"], "%s waits for '%s', which never comes" % [id, reason])
	# wish, who hears it, what it does to them, and a line it must bring.
	for case: Array in [
		["dragon", "goblin", 20, "What did you just wake up?"], ["goblin gang", "goblin", 20, "Those are not ours. Whose are they?"], ["ghost", "archer", 20, "I know that voice. He is dead."],
		["gold", "cutthroat", 20, "Keep it. We were promised more than that."], ["tea", "goblin", -1, "You could ask for anything, and you ask for that?"], ["shield", "goblin", -1, "Hide all you like. We have all night."],
		["lightning", "goblin", 20, "There was not one cloud up there."], ["hammer", "goblin", 5, "The book does not like you much."], ["hammer", "goblin", 40, "They said to fetch a book. Just a book."], ["hammer", "cutthroat", 40, "I should have asked for more coin."],
		["ice", "goblin", 20, "I can see my own breath."], ["fire", "goblin", 20, "You will burn the forest down with us in it."], ["light", "goblin", 20, "Who are you praying to?"],
		["poison", "poisoner", 20, "That is my trade you are stealing."], ["bow", "archer", 20, "You did not even aim."], ["death", "hexer", 20, "You called him by name. Fool."], ["curse", "hexer", 20, "I learned that one before I could walk."], ["magic missile", "hexer", 20, "Whose hand is writing in there?"], ["hammer", "hexer", 40, "I gave an eye for less than that."],
		["giant", "brute", 20, "Big. I am bigger."], ["giant wolf", "brute", 20, "Big. I am bigger."], ["hammer", "brute", 40, "Good. Again."], ["hammer", "brute", 5, "Was that the wind?"],
		["axe", "treant", 20, "I used to carry one of those."], ["tree", "treant", 20, "That one I did not plant."], ["fire", "treant", 20, "I put out every fire in this forest. Once."], ["wolf", "treant", 20, "Let it tread softly. There are saplings here."], ["hammer", "treant", 5, "Rain has hurt me more."], ["hammer", "treant", 40, "Ask it for less. I should have."],
		["spider", "widow", 20, "That is not one of mine."], ["hug", "widow", -1, "Careful with that word. I asked for it too."], ["fire", "widow", 20, "Not near the little ones."], ["wolf", "widow", 20, "Does its mother know where it is?"], ["hammer", "widow", 5, "Is that all? Come closer, then."], ["hammer", "widow", 40, "It gives you what you say, dear. Never what you mean."],
		["titan", "warchief", 20, "Make it as tall as you like. It will look up to me."], ["goblins", "warchief", 20, "They kneel to me. Even yours."], ["king", "warchief", 20, "I asked for more than a crown."], ["library", "warchief", 20, "That book knows my name. Do not read it aloud."], ["hammer", "warchief", 5, "I was hit harder as a child."], ["hammer", "warchief", 40, "Good. They are watching."],
	]:
		_start_run(1)
		var foe := Fighter.new()
		# Only who it is matters here. The phone version doesn't have everyone's art.
		foe.id = case[1]
		var idea := _book.read(case[0])
		var heard := []
		for i in 60:
			var remark := Voices.about_wish([foe], idea, {foe: case[2]} if case[2] >= 0 else {}, false)
			if not remark.is_empty() and remark[1] not in heard:
				heard.append(remark[1])
		_check(idea["ok"] and case[3] in heard, "%s should have '%s' to say about %s, heard %s" % [case[1], case[3], case[0], heard])
		foe.free()
	_start_run(1)
	var chief := Fighter.new()
	chief.id = "warchief"
	Run.used_wishes.assign(["fire", "lava"])
	_check(Voices.about_wish([chief], _book.read("fireball"), {chief: 20}, false).is_empty(), "two fires shouldn't bother the Warchief")
	Run.used_wishes.assign(["fire", "lava", "fireball"])
	_check(Voices.about_wish([chief], _book.read("fireball"), {chief: 20}, false)[1] == "My clan smells of your smoke.", "the third fire should")
	Run.said.append("My clan smells of your smoke.")
	_check(Voices.about_wish([chief], _book.read("fireball"), {chief: 20}, false).is_empty(), "nobody should repeat themselves in a run")
	chief.free()
	# Every boss remembers what happened, and says nothing if nothing did.
	for case: Array in [
		["treant", [], ""], ["treant", [false], "You came back. The roots remember your taste."], ["treant", [false, false, false], "Three times you came. Three times the roots drank."], ["treant", [true, false, false], "You came back. The roots remember your taste."],
		["treant", [true], "You cut me down once. I grew."], ["treant", [true, false, true], "You gave me quiet, and the book took it back."],
		["widow", [false], "I kept a thread of you from last time."], ["widow", [true, false, false], "Twice I tucked you in. You never stay."], ["widow", [false, true], "You let them all go. I had to call them home again."], ["widow", [true, true], "Every time you free me, I wake up here."],
		["warchief", [false], "I stepped over you once. I remember the hat."], ["warchief", [false, false], "Twice you fell here. Only I remember it."], ["warchief", [true], "You beat me once. Nobody here knows. I do."], ["warchief", [true, true], "I fall, and I wake up here. What do you wake up to?"],
	]:
		Progress.bosses = {}
		for won: bool in case[1]:
			Progress.meet_boss(case[0], won)
		_check(Voices.reunion(case[0]) == case[2], "%s after %s should say '%s', says '%s'" % [case[0], case[1], case[2], Voices.reunion(case[0])])
	Progress.bosses = {}
	# A real battle: the wish lands, someone remarks on it once, and it's kept for the run.
	Engine.time_scale = 5.0
	_start_run(2)
	Run.fight = ["treant", "slime"]
	Run.fight_kind = "boss"
	Run.charge = 1.0
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	battle.hero.max_hp = 9999
	battle.hero.hp = 9999
	battle.enemies[0].max_hp = 999
	battle.enemies[0].hp = 999
	battle.target = battle.enemies[0]
	battle.wish("axe")
	await battle.player_turn
	_check("wish" in battle._said[battle.enemies[0]] and "I used to carry one of those." in Run.said, "Old Bramble should know an axe when he sees one, said %s" % [Run.said])
	battle.charge = 1.0
	battle.wish("tree")
	await battle.player_turn
	_check("That one I did not plant." not in Run.said, "one remark about wishes a battle is enough")
	battle.enemies[0].hp = 100
	_check(not battle._speak(battle.enemies[0], "half") and not battle._speak(battle.enemies[0], "winning") and battle._said[battle.enemies[0]] == ["meet", "wish"], "a boss should say one thing during a battle, said %s" % [battle._said[battle.enemies[0]]])
	# It's beaten, and for a moment it's who it was.
	battle.enemies[1].hp = 0
	battle.enemies[0].hp = 1
	battle.enemies[0].block = 0
	battle.target = battle.enemies[0]
	var freed := [""]
	battle._hud._root.child_entered_tree.connect(func(part: Node) -> void:
		if part is SpeechBubble and part._name == "A forester":
			freed[0] = part.said)
	battle.attack()
	await battle.fight_over
	_check(Run.said.size() == 2, "meeting, a wish and being set free should be all, said %s" % [Run.said])
	_check(freed[0] == "I only wanted to look after them. Are they still standing?", "a boss that falls should be set free, said '%s'" % freed[0])
	_check(Progress.bosses.get("treant", {}).get("won", 0) == 1 and Voices.freed("treant")["line"] == "Quiet again. Thank you.", "it should be remembered, got %s" % Progress.bosses)
	battle.queue_free()
	await get_tree().process_frame
	Progress.bosses = {}
	Progress.wins = 0
	Progress.wishes = []
	Progress.weaknesses = {}
	Engine.time_scale = 1.0
	print("Voices: checked")


## The map can be looked at while choosing a reward, and every run ends on a screen that fits.
func _check_look_and_end() -> void:
	get_window().size = SAFE_SCREEN
	_start_run(3)
	Run.walk_to(Run.here()["next"][0])
	Run.fight = ["slime"]
	Run.fight_kind = "battle"
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	battle.enemies[0].hp = 1
	battle.attack()
	var box := battle._hud.choice_box
	await _until(func() -> bool: return box.visible)
	await get_tree().process_frame
	var gold := Run.gold
	var offered := box.cards.get_children().map(func(card: WareCard) -> Dictionary: return card.ware)
	var here := Run.at
	box.buttons.get_child(0).pressed.emit()
	await get_tree().process_frame
	var maps := battle.find_children("*", "MapScreen", true, false)
	_check(maps.size() == 1 and maps[0].looking and not maps[0].orb.visible, "See the map should show it, to look at")
	if maps.size() == 1:
		maps[0]._on_stop_pressed(maps[0]._stops[maps[0].choices()[0]])
		_check(Run.at == here, "nobody walks while only looking")
		maps[0].looked.emit()
	await _until(func() -> bool: return box.visible)
	_check(Run.gold == gold and box.cards.get_children().map(func(card: WareCard) -> Dictionary: return card.ware) == offered, "the same rewards should still be there")
	battle.queue_free()
	await get_tree().process_frame

	for ending: String in ["lost", "won", "gave_up"]:
		Progress.wishes = _book.wishes.keys().filter(func(id: String) -> bool: return "fire" in _book.wishes[id]["types"]).slice(0, 12)
		_start_run(3)
		while Run.here()["col"] < {"lost": 13, "won": 14, "gave_up": 1}[ending]:
			Run.walk_to(Run.ways()[0])
		Run.tally.merge({"seconds": 5025.0, "turns": 147, "beaten": 21, "new_wishes": 14, "best": 189, "best_by": "\"a giant frozen hammer of certain doom\"", "gold": 1143, "by": "Elder Mossling"}, true)
		Run.tally["before"]["embers"] = 9
		Run.ending = ending
		Run.active = false
		var end: RunEnd = load("res://scenes/end.tscn").instantiate()
		add_child(end)
		await get_tree().create_timer(6.5).timeout
		_check(get_viewport().get_visible_rect().encloses(end._panel.get_global_rect()), "the end of a run should fit when %s, it's at %s" % [ending, end._panel.get_global_rect()])
		var words := end.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
		_check("83:45" in words and "21" in words and "189 with" in " ".join(words), "the end should tell what happened, got %s" % [words])
		_check(ending != "lost" or "You fell to an Elder Mossling at stop 13 of 14." in words, "it should tell where it ended, got %s" % [words])
		_check(end.find_children("*", "Button", true, false).size() == 2, "there should be two ways on")
		for label: Label in end.find_children("*", "Label", true, false):
			for line in label.text.split("\n"):
				_check(FitText.width(line, label.get_theme_font_size("font_size")) <= end._panel.size.x - 10, "'%s' should fit" % line)
		end.queue_free()
		await get_tree().process_frame
	Progress.wishes = []
	get_window().size = Vector2i(2622, 1206)
	print("Looking ahead and endings: checked")


## Every place has a scene, and its words and choices fit a phone.
func _check_scenes() -> void:
	get_window().size = SAFE_SCREEN
	_start_run(1)
	var events: Array = JSON.parse_string(FileAccess.get_file_as_string(MapScreen.EVENTS))
	for place: String in ["camp", "shop", "loot", "grove_charm", "grove_spring", "grove_altar", "grove_rune"] + events.map(func(event: Dictionary) -> String: return event["id"]):
		_check(EventScene.NIGHT.has(place), "%s needs a scene" % place)
		var about := events.filter(func(event: Dictionary) -> bool: return event["id"] == place)
		var scene := EventScene.new(place, about[0]["title"] if not about.is_empty() else "A place")
		add_child(scene)
		var asks := [["Words.", ["Yes", "No"]]]
		if not about.is_empty():
			asks = [[about[0]["text"], about[0]["choices"].map(func(choice: Dictionary) -> String: return choice["label"])]]
			for choice: Dictionary in about[0]["choices"]:
				asks.append([choice["say"] + "\n+20 HP,  -10 MP,  Wish +50%", ["Continue"]])
		for ask: Array in asks:
			scene.ask(ask[0], ask[1])
			await get_tree().process_frame
			await get_tree().process_frame
			_check(get_viewport().get_visible_rect().encloses(scene._panel.get_global_rect()) and FitText.width(scene._text.text) <= scene._panel.size.x - 12, "'%s' should fit its scene, the panel is at %s" % [ask[0], scene._panel.get_global_rect()])
			_check(scene.is_asking() and scene._buttons.get_child_count() == ask[1].size(), "%s should offer its choices" % place)
			scene.picked.emit(0)
			_check(not scene.is_asking(), "a choice should count once")
		scene.react({"hp": 5, "mana": 3, "charge": 0.2, "opened": true})
		scene.react({"hp": -5})
		await get_tree().process_frame
		scene.queue_free()
		await get_tree().process_frame
	get_window().size = Vector2i(2622, 1206)
	print("Scenes: checked")


## The wall of achievements on the title screen: everything's on it, everything fits, and a
## secret stays one until it's found out.
func _check_achievements() -> void:
	for screen: Array in [[Vector2i(2622, 1206), Vector2(36, 13)], [Vector2i(1572, 723), Vector2.ZERO]]:
		get_window().size = screen[0]
		ScreenScale.pretend = screen[1]
		for all_done: bool in [false, true]:
			Progress.deeds = Roster.DEEDS.keys() if all_done else []
			Progress.wishes = _book.wishes.keys() if all_done else ["fire", "lava"]
			_open_perks(all_done)
			var title: Control = load("res://scenes/main.tscn").instantiate()
			add_child(title)
			await get_tree().process_frame
			await get_tree().process_frame
			var view := get_viewport().get_visible_rect().grow_individual(-screen[1].x, 0, -screen[1].x, -screen[1].y)
			for part: Control in title.get_node("Column").get_children():
				_check(not part.visible or view.encloses(part.get_global_rect()), "%s should fit the title screen, it's at %s" % [part.name, part.get_global_rect()])
			var page: Achievements = title.get_children().filter(func(part: Node) -> bool: return part is Achievements)[0]
			_check(not page.visible, "the page should wait until it's opened")
			await _tap(title.get_node("Column/More/Achievements").get_global_rect().get_center())
			await get_tree().process_frame
			var tiles := page._wall.get_children()
			_check(page.visible and tiles.size() == Roster.DEEDS.size() + Roster.PATHS.size() + Roster.PERKS.size() and page._count.text == "%d of %d" % [tiles.size() if all_done else 0, tiles.size()], "the wall should have everything on it, it says %s" % page._count.text)
			for tile: Achievements.Tile in tiles:
				await _tap(tile.get_global_rect().get_center())
				await get_tree().process_frame
				await get_tree().process_frame
				var words := " ".join(page._details.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text.replace("\n", " ")))
				_check(tile.chosen and tile.one["icon"] != null and tile.one["how"].ends_with(".") and view.encloses(page._panel.get_global_rect()), "%s should fit the screen, the page is at %s" % [tile.one["title"], page._panel.get_global_rect()])
				if tile.one["secret"]:
					_check(all_done == (tile.one["title"] in words) and "leeroy" not in words.to_lower(), "a secret should stay one until it's done, it says '%s'" % words)
				else:
					_check(tile.one["title"] in words and tile.one["gives"] in words and ("Earned" in words) == all_done, "%s should say what it takes and gives, it says '%s'" % [tile.one["title"], words])
				for label: Label in page._details.find_children("*", "Label", true, false):
					_check(FitText.width(label.text, label.get_theme_font_size("font_size")) <= Achievements.WORDS + 1, "'%s' should fit beside the wall" % label.text)
			if not all_done:
				_check(tiles[0].one["title"] == "Path of Embers" and tiles[-1].one["secret"], "the closest should come first and the secret last, got %s" % tiles[0].one["title"])
			await _tap(page._panel.find_children("*", "Button", true, false)[0].get_global_rect().get_center())
			_check(not page.visible, "Back should close it")
			title.queue_free()
			await get_tree().process_frame
	Progress.deeds = []
	Progress.wishes = []
	_open_perks(false)
	ScreenScale.pretend = Vector2.ZERO
	get_window().size = Vector2i(2622, 1206)
	print("Achievements: checked")


## Does what opens every perk, or forgets it all. Wishes are left alone.
func _open_perks(open: bool) -> void:
	Progress.perks = []
	Progress.met = ["slime", "mossling", "weaver", "treant"] if open else []
	Progress.combos = Roster.COMBOS.keys().slice(0, 2) if open else []
	Progress.bosses = {"treant": {"won": 1, "lost": 0, "last": "won"}} if open else {}


## Perks are earned, three at most come along, and each does what it says for the whole run.
func _check_perks() -> void:
	Progress.wishes = []
	_open_perks(false)
	_check(Progress.open_perks().is_empty() and not Progress.equip("coin", true), "a new player should have no perks")
	Progress.perks = ["well"]
	Run.start(3)
	_check(Run.perks.is_empty() and Run.max_hp() == Roster.HERO["hp"], "a locked perk shouldn't do anything")
	Progress.bosses = {"treant": {"won": 0, "lost": 2, "last": "lost"}}
	_check("well" not in Progress.open_perks(), "losing to a boss shouldn't open the well")
	_open_perks(true)
	Progress.wishes = _book.wishes.keys().slice(0, 20)
	_check(Progress.open_perks().size() == Roster.PERKS.size(), "every perk should be within reach, got %s" % [Progress.open_perks()])
	_check(Progress.equip("coin", true) and not Progress.equip("coin", true) and Progress.equip("robes", true) and Progress.equip("well", true) and not Progress.equip("embers", true), "three different perks fit, no more")
	var mana := Roster.MAX_MANA + Progress.gift("mana")
	Run.start(3)
	_check(Run.gold == 25 and Run.max_hp() == 62 and Run.hp == 62 and Run.max_mana() == mana + 6 and Run.mana == mana + 6 and is_equal_approx(Run.charm("slow_bar"), 0.15), "perks should count from the start: %d gold, %d of %d HP, %d MP" % [Run.gold, Run.hp, Run.max_hp(), Run.mana])
	Run.live = true
	Run.save_run()
	Run.live = false
	Progress.perks = ["embers"]
	_check(Run.max_hp() == 62 and Run.load_run() and Run.perks == ["coin", "robes", "well"] and Run.charm("camp") == 0.0, "changing perks shouldn't change a run that's under way")
	Run.end()
	DirAccess.remove_absolute(Run.path)
	Run.start(3)
	_check(Run.charm("camp") == 6.0 and Run.gold == 0 and Run.max_hp() == Roster.HERO["hp"], "the next run should have the new ones")
	for id: String in Roster.PERKS:
		_check(Wares.icon({"kind": "perk", "id": id}) != null and Roster.PERKS[id]["needs"].size() == 1, "%s needs a picture and something that opens it" % id)
	_open_perks(false)
	Progress.wishes = []
	Run.start(3)
	print("Perks: checked")


## The Sanctum: everything in it fits, locked paths can be read but not chosen, and robes and
## the favorite are kept.
func _check_sanctum() -> void:
	for screen: Array in [[Vector2i(2622, 1206), Vector2(36, 13)], [Vector2i(1572, 723), Vector2.ZERO]]:
		get_window().size = screen[0]
		ScreenScale.pretend = screen[1]
		for all_open: bool in [false, true]:
			Progress.wishes = _book.wishes.keys() if all_open else []
			_open_perks(all_open)
			Progress.favorite = ""
			Progress.robes = "midnight"
			var title: Control = load("res://scenes/main.tscn").instantiate()
			add_child(title)
			await get_tree().process_frame
			await get_tree().process_frame
			var view := get_viewport().get_visible_rect().grow_individual(-screen[1].x, 0, -screen[1].x, -screen[1].y)
			var room: Sanctum = title.get_children().filter(func(part: Node) -> bool: return part is Sanctum)[0]
			await _tap(title.get_node("Column/More/Sanctum").get_global_rect().get_center())
			_check(room.visible and room.part == "path", "the button should open the Sanctum")
			for part: String in ["weapon", "path", "robes", "perk"]:
				await get_tree().process_frame
				await _tap((room._perks.get_child(0) if part == "perk" else room._slots.get_node(part)).get_global_rect().get_center())
				_check(room.part == part, "a tap should open %s" % part)
				for one in Sanctum.all(part):
					await get_tree().process_frame
					var tile: Sanctum.Tile = room._wall.get_children().filter(func(other: Sanctum.Tile) -> bool: return other.one["id"] == one["id"])[0]
					await _tap(tile.get_global_rect().get_center())
					await get_tree().process_frame
					await get_tree().process_frame
					_check(room.looked_at == one["id"] and view.encloses(room._panel.get_global_rect()), "%s should fit the screen, the Sanctum is at %s" % [one["id"], room._panel.get_global_rect()])
					for label: Label in room._details.find_children("*", "Label", true, false):
						_check(FitText.width(label.text, label.get_theme_font_size("font_size")) <= Sanctum.WORDS + 1, "'%s' should fit beside the wizard" % label.text)
					var button: Button = room._details.get_node_or_null("Choice")
					if part == "perk":
						var had_room := Progress.perks.size() < Roster.MAX_PERKS
						_check((button != null) == (all_open and had_room), "%s should have a button only when it can be equipped" % one["id"])
						if button:
							await _tap(button.get_global_rect().get_center())
							_check(one["id"] in Progress.perks, "%s should be equipped now" % one["id"])
						continue
					_check((button != null) == (part == "path" and all_open), "only an open path can be the favorite, see %s" % one["id"])
					if button:
						await _tap(button.get_global_rect().get_center())
						_check(Progress.favorite == one["id"], "%s should be the favorite now" % one["id"])
					if part == "robes":
						_check(Progress.robes == one["id"] and room._hero.sprite.material.get_shader_parameter("dyed") == Roster.ROBES[one["id"]].has("dye"), "%s robes should be worn at once" % one["id"])
			if all_open:
				room._show_part("path")
				await get_tree().process_frame
				await get_tree().process_frame
				await _tap(room._details.get_node("Choice").get_global_rect().get_center())
				_check(Progress.favorite == "", "a second tap should let the favorite go")
				_check(Progress.perks.size() == Roster.MAX_PERKS, "three perks should fit, no more, got %s" % [Progress.perks])
				var first: String = Progress.perks[0]
				await get_tree().process_frame
				await _tap(room._perks.get_child(0).get_global_rect().get_center())
				await get_tree().process_frame
				await get_tree().process_frame
				await _tap(room._details.get_node("Choice").get_global_rect().get_center())
				_check(first not in Progress.perks and Progress.perks.size() == Roster.MAX_PERKS - 1, "a second tap should take a perk off")
			await get_tree().process_frame
			await _tap(room._panel.find_children("*", "Button", true, false)[0].get_global_rect().get_center())
			_check(not room.visible, "Back should close it")
			title.queue_free()
			await get_tree().process_frame
	Progress.wishes = []
	_open_perks(false)
	Progress.favorite = ""
	Progress.robes = "midnight"
	ScreenScale.pretend = Vector2.ZERO
	get_window().size = Vector2i(2622, 1206)
	print("Sanctum: checked")


## What happened is told above the battle until the player acts again, and kept in the log.
func _check_story() -> void:
	Engine.time_scale = 3.0
	get_window().size = SAFE_SCREEN
	_start_run(1)
	Run.fight = ["mossling", "slime"]
	Run.fight_kind = "battle"
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	var hud := battle._hud
	for foe in battle.enemies:
		foe.plan = "attack"
	battle.attack()
	await battle.player_turn
	await get_tree().process_frame
	var told := hud.words()
	for part: String in ["You strike Mossling: ", "Mossling rams you with its cap: ", "Dewdrop leaps on you: ", " damage."]:
		_check(part in told, "the story should say '%s', got '%s'" % [part, told])
	var box := hud._message_box.get_global_rect()
	_check(box.end.y < 84 and not box.intersects(hud.story_button.get_global_rect()) and not box.intersects(hud._charms.get_global_rect()), "the story should leave room for the fight, it's at %s" % box)
	await get_tree().create_timer(4.0).timeout
	_check(hud.words() == told, "the story should stay until the player acts")
	# Every enemy's health is there in numbers, clear of the buttons and of each other.
	var bars := battle.enemies.map(func(foe: Fighter) -> Rect2: return foe.get_global_transform_with_canvas() * Rect2(-foe._bar_width() / 2.0, 5, foe._bar_width(), 9))
	_check(not bars[0].intersects(bars[1]) and bars.all(func(bar: Rect2) -> bool: return bar.position.x > hud.ring.words_end() and get_viewport().get_visible_rect().encloses(bar)), "health bars should have room: %s, the menu until %d" % [bars, hud.ring.words_end()])
	await _tap(hud.story_button.get_global_rect().get_center())
	await get_tree().process_frame
	await get_tree().process_frame
	var panel := hud.story_panel
	_check(panel.visible and panel._list.get_child_count() >= 4 and panel._list.get_child(0).text == "Turn 1", "the scroll should open the battle log")
	_check(get_viewport().get_visible_rect().encloses(panel._panel.get_global_rect()), "the log should fit the screen, it's at %s" % panel._panel.get_global_rect())
	for label: Label in panel._list.get_children():
		_check(FitText.width(label.text) <= panel._list.size.x + 1, "'%s' should fit the log" % label.text)
	await _tap(hud.story_button.get_global_rect().get_center())
	_check(not panel.visible, "the scroll should close it again")
	await _tap(hud.story_button.get_global_rect().get_center())
	await _tap(Vector2(6, 120))
	_check(not panel.visible, "a tap beside it should close it too")
	battle.queue_free()
	await get_tree().process_frame
	get_window().size = Vector2i(2622, 1206)
	Engine.time_scale = 1.0
	print("Story: checked")


## Makes hundreds of maps and checks that each one can be played.
func _check_maps() -> void:
	var kinds := {}
	var prizes := {}
	var bosses := {}
	var ways := 0
	var fights := 0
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
			_check(stop["kind"] == "boss" or stop["next"].any(func(id: int) -> bool: return not stops[id].get("barred", false)), "map %d: stop %d is a dead end" % [map_seed, stop["id"]])
			if stop["kind"] in ["battle", "elite", "mini", "boss"]:
				_check(stop["group"].size() in [1, 2], "map %d: %s has %s" % [map_seed, stop["kind"], stop["group"]])
			if stop["kind"] == "grove":
				prizes[stop["prize"]] = prizes.get(stop["prize"], 0) + 1
				var before := RunMap.came_from(stops, stop["id"])
				_check(stop["barred"] and stop["prize"] in RunMap.PRIZES and before.size() == 1 and before[0]["next"].size() > 1, "map %d: one path should lead to the grove, and another past it" % map_seed)
				_check(stops.all(func(other: Dictionary) -> bool: return other == stop or other["col"] != stop["col"] or other["lane"] > stop["lane"]), "map %d: nothing may be behind the tree" % map_seed)
				_check(stop["next"].all(func(id: int) -> bool: return _leads_to(stops, before[0]["id"], id)), "map %d: whoever skips the grove should miss nothing else" % map_seed)
			for id: int in stop["next"]:
				for other: Dictionary in stops:
					_check(other["col"] != stop["col"] or other["next"].all(func(goal: int) -> bool: return (other["lane"] - stop["lane"]) * (stops[goal]["lane"] - stops[id]["lane"]) >= 0), "map %d: the paths from %d and %d cross" % [map_seed, stop["id"], other["id"]])
		_check(stops.filter(func(stop: Dictionary) -> bool: return stop["kind"] == "grove").size() == 1, "map %d should have one grove" % map_seed)
		for way: Array in _ways(stops, 0, true):
			_check(way.size() == RunMap.REST_COL and way.filter(func(kind: String) -> bool: return kind in ["battle", "elite", "mini"]).size() >= 8 and way.count("shop") == 1 and way.count("grove") <= 1, "map %d has a way through the grove with %s" % [map_seed, way])
		for way: Array in _ways(stops, 0):
			var fights_on_it := way.filter(func(kind: String) -> bool: return kind in ["battle", "elite", "mini"]).size()
			ways += 1
			fights += fights_on_it
			_check(way.size() == RunMap.REST_COL and fights_on_it >= 9 and way.count("shop") == 1 and way[-1] == "camp" and way[RunMap.MINI_COL - 1] == "mini", "map %d has a way with %s" % [map_seed, way])
	_check(RunMap.generate(7) == RunMap.generate(7), "the same seed should give the same map")
	var pool: Array = Roster.GROUPS["boss"].filter(func(group: Array) -> bool: return ResourceLoader.exists(Roster.ENEMIES[group[0]]["art"] + "/idle.png"))
	_check(pool.size() >= 2 and bosses.size() == pool.size(), "every boss should turn up, got %s" % bosses)
	for id: String in Roster.ENEMIES:
		var info: Dictionary = Roster.ENEMIES[id]
		if not ResourceLoader.exists(info["art"] + "/idle.png"):
			continue  # Phones don't have everyone.
		var fighter := Fighter.new()
		fighter.setup(id, info)
		info = fighter.data
		fighter.free()
		for anim: String in info["anims"]:
			var sheet: String = "%s/%s.png" % [info["art"], anim]
			if ResourceLoader.exists(info["art"] + "/idle.png"):
				_check(ResourceLoader.exists(sheet) and int(load(sheet).get_width()) % int(info["cell"].x) == 0 and load(sheet).get_height() == info["cell"].y, "%s doesn't fit its cells" % sheet)
	_check(prizes.size() == 4 and prizes.values().min() > 60, "every prize should turn up about as often, got %s" % prizes)
	print("Maps: 400 checked, %.1f fights on each way to the boss, stops: %s, prizes: %s, bosses: %s" % [fights / float(ways), kinds, prizes, bosses])


## Every way from a stop to the boss without clearing a tree, or also with it, as the kinds of
## stops on it.
func _ways(stops: Array, from: int, cleared := false) -> Array:
	var all := []
	for next: int in stops[from]["next"]:
		var kind: String = stops[next]["kind"]
		if kind == "boss":
			return [[]]
		if cleared or not stops[next].get("barred", false):
			all.append_array(_ways(stops, next, cleared).map(func(rest: Array) -> Array: return [kind] + rest))
	return all


## Whether a stop can be reached from another without clearing a tree.
func _leads_to(stops: Array, from: int, goal: int) -> bool:
	var open := [from]
	for id: int in open:
		if id == goal:
			return true
		for next: int in stops[id]["next"]:
			if next not in open and not stops[next].get("barred", false):
				open.append(next)
	return false


func _check_map_screen() -> void:
	# What each wish does to the tree: gold, health, and whether it's out of the way.
	for case: Array in [["fire", 12, 0, true], ["axe", 0, 10, true], ["wings", 0, 0, true], ["love", 0, 0, true], ["ice", 0, 0, true], ["shield", 0, 0, false]]:
		_start_run(4)
		var tree: int = _grove()["id"]
		var before: Dictionary = RunMap.came_from(Run.stops, tree)[0]
		Run.walk_to(before["id"])
		Run.hp = 30
		var map: MapScreen = load("res://scenes/map.tscn").instantiate()
		add_child(map)
		await get_tree().process_frame
		if case[0] == "fire":
			_check(tree not in map.choices() and not map.choices().is_empty(), "a barred path should leave another way")
			for thing: Control in [map._trees[tree], map._stops[tree]]:
				map.say("")
				await _tap(thing.get_global_rect().get_center())
				_check(Run.at == before["id"] and "tree" in map._words.text and "wish" not in map._words.text.to_lower(), "a barred path shouldn't be walkable, or mention wishes: '%s'" % map._words.text)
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
		_check(Run.stops[tree]["barred"] != case[3] and (tree in map.choices() or Run.at == tree) == case[3] and map._trees.has(tree) == (case[0] in ["shield", "wings"]), "%s should %s the way" % [case[0], "open" if case[3] else "not open"])
		_check(Run.gold == case[1] and Run.hp == 30 + case[2] and Run.items[0] == 1 + int(case[0] == "love"), "%s should leave %d gold and %d HP, got %d and %d" % [case[0], case[1], case[2], Run.gold, Run.hp - 30])
		_check((Run.charge == 0.8) == (case[0] == "shield"), "%s: only a wish that works should cost anything" % case[0])
		if case[0] == "wings":
			await _until(func() -> bool: return map.scene != null and map.scene.is_asking())
		_check((Run.at == tree) == (case[0] == "wings"), "only wings should carry you over")
		map.queue_free()
		await get_tree().process_frame
	print("Map wishes: checked")


## The hidden grove of the map being played.
func _grove() -> Dictionary:
	return Run.stops.filter(func(stop: Dictionary) -> bool: return stop["kind"] == "grove")[0]


## Each prize does what it says, and closing the game changes nothing about it.
func _check_groves() -> void:
	Engine.time_scale = 3.0
	get_window().size = SAFE_SCREEN
	var offered := []
	for prize: String in ["charm", "charm", "spring", "altar", "rune", "full"]:
		_start_run(4)
		var grove := _grove()
		Run.walk_to(RunMap.came_from(Run.stops, grove["id"])[0]["id"])
		grove["barred"] = false
		grove["prize"] = "charm" if prize == "full" else prize
		Run.hp = 30
		Run.charge = 0.1
		Run.spells.assign([0, 8, 2, 5])
		Run.used_wishes.assign(["fire", "leeroy", "grim reaper", "dagger", "dragon"])
		if prize == "full":
			Run.charms.assign(Roster.CHARMS.keys().slice(0, Run.MAX_CHARMS))
		var map: MapScreen = load("res://scenes/map.tscn").instantiate()
		add_child(map)
		await get_tree().process_frame
		map.travel(grove["id"])
		await _until(func() -> bool: return map.scene != null and map.scene.is_asking())
		var view := get_viewport().get_visible_rect()
		for button: Button in map.scene._buttons.get_children():
			_check(view.encloses(button.get_global_rect()) and FitText.width(button.text) < button.size.x - 6, "%s: '%s' should fit, at %s" % [prize, button.text, button.get_global_rect()])
		var choices := map.scene._buttons.get_children().map(func(button: Button) -> String: return button.text)
		map.scene.picked.emit(0)
		if prize == "charm":
			await _until(func() -> bool: return map.choice_box.visible)
			offered.append(map.choice_box.cards.get_children().map(func(card: WareCard) -> String: return card.ware["id"]))
			map.choice_box.picked.emit(0)
			await _until(func() -> bool: return map.scene != null and map.scene.is_asking())
			_check(Run.charms == [offered[-1][0]], "the charm should be ours, got %s" % [Run.charms])
		else:
			await get_tree().process_frame
		match prize:
			"spring", "full":
				_check(Run.max_hp() == Roster.HERO["hp"] + 8 and Run.hp == 58, "the spring should add 8 and heal 20, got %d of %d" % [Run.hp, Run.max_hp()])
			"altar":
				_check(choices.size() == 3 and choices[0] == "Grim Reaper" and "Leeroy" not in choices and "grim reaper" not in Run.used_wishes and Run.used_wishes.size() == 4 and Run.charge == 1.0, "the altar should give back the best wish and never name the secret one, offered %s" % [choices])
			"rune":
				_check(choices.size() == 4 and Run.sharpened == [0] and "17 fire damage" in Wares.does({"kind": "spell", "id": 0}) and "8 lightning" in Wares.does({"kind": "spell", "id": 2}), "the runes should sharpen one spell: %s" % Wares.does({"kind": "spell", "id": 0}))
		_check(FitText.width(map.scene._text.text) <= map.scene._panel.size.x - 12, "%s: what it says should fit" % prize)
		map.scene.picked.emit(0)
		await _until(func() -> bool: return not map.busy)
		_check(Run.at == grove["id"] and map._stops[grove["id"]].state != "next" and not map.choices().is_empty(), "%s: the road should go on" % prize)
		map.queue_free()
		await get_tree().process_frame
	_check(offered[0] == offered[1] and offered[0].size() == 3, "the chest should hold the same charms after closing the game, got %s" % [offered])
	# In battle, and after closing the game.
	_start_run(4)
	Run.extra_hp = 8
	Run.hp = 68
	Run.sharpened.assign([0])
	Run.fight = ["boar"] if ResourceLoader.exists(Roster.ENEMIES["boar"]["art"] + "/idle.png") else ["weaver"]
	Run.fight_kind = "battle"
	Run.live = true
	Run.save_run()
	Run.live = false
	Run.extra_hp = 0
	Run.sharpened.clear()
	_check(Run.load_run() and Run.max_hp() == 68 and Run.hp == 68 and Run.sharpened == [0], "both should be saved")
	DirAccess.remove_absolute(Run.path)
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	_lower_guards(battle)
	var foe := battle.enemies[0]
	foe.weak = []
	foe.resist = []
	foe.max_hp = 300
	foe.hp = 300
	battle.cast(0)
	await _until(func() -> bool: return foe.hp < 300)
	_check(battle.hero.max_hp == 68 and 300 - foe.hp in range(14, 20), "a sharpened Fire Bolt should hit for about 17, got %d" % (300 - foe.hp))
	battle.queue_free()
	await get_tree().process_frame
	Run.spells.assign([0, 1, 2, 3])
	Wares.give({"kind": "spell", "id": 4}, {"kind": "spell", "id": 0})
	_check(Run.sharpened.is_empty(), "letting go of a spell should also let go of what the runes did")
	get_window().size = Vector2i(2622, 1206)
	Engine.time_scale = 1.0
	print("Groves: checked")


## The wizard walks at a pace you can follow, the board keeps up, and dragging it only looks.
func _check_walking() -> void:
	get_window().size = SAFE_SCREEN
	_start_run(3)
	Run.toured = 0
	var map: MapScreen = load("res://scenes/map.tscn").instantiate()
	add_child(map)
	var view := get_viewport().get_visible_rect()
	var boss: MapStop = map._stops.back()
	_check(map.busy and view.encloses(boss.get_global_rect()), "a new world should start with its boss, it's at %s" % boss.get_global_rect())
	var titles := map.get_children().filter(func(part: Node) -> bool: return part is WorldTitle)
	_check(titles.size() == 1 and ResourceLoader.exists("res://assets/ui/world_%d.png" % Roster.WORLDS.size()), "a new world should show its name")
	await get_tree().create_timer(8.6).timeout
	_check(not map.busy and map._scroll == 0.0 and Run.toured == 1 and not is_instance_valid(titles[0]), "then the map should run back to the wizard")
	var spread := map._stops.map(func(stop: MapStop) -> float: return stop.position.x)
	_check(spread.max() > view.size.x, "a long map should be wider than a phone")
	# Dragging from a stop you could go to only moves the board.
	var next: MapStop = map._stops[map.choices()[0]]
	var from := next.get_global_rect().get_center()
	for step: Array in [["down", 0], ["move", -30], ["move", -60], ["up", -60]]:
		var at := from + Vector2(step[1], 0)
		if step[0] == "move":
			var move := InputEventMouseMotion.new()
			move.position = at
			move.global_position = at
			move.relative = Vector2(-30, 0)
			move.button_mask = MOUSE_BUTTON_MASK_LEFT
			get_viewport().push_input(move, true)
		else:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = at
			click.global_position = at
			click.pressed = step[0] == "down"
			get_viewport().push_input(click, true)
		await get_tree().process_frame
	_check(is_equal_approx(map._scroll, 60.0) and Run.at == 0 and not map.busy, "dragging should move the board and nothing else, moved %d" % map._scroll)
	# A tap walks there, hop by hop.
	Run.stops[next.stop["id"]]["kind"] = "event"
	Run.stops[next.stop["id"]]["group"] = []
	map._scroll_to(0)
	var began := Engine.get_process_frames()
	var spots := {}
	await _tap(next.get_global_rect().get_center())
	while map._walking:
		spots[map._marker.position.x] = true
		await get_tree().process_frame
	var lasted := (Engine.get_process_frames() - began) / 60.0
	_check(lasted > 1.0 and lasted < 4.0 and spots.size() > 25 and Run.at == next.stop["id"], "walking should be something to watch: %.1f seconds, %d places" % [lasted, spots.size()])
	await _until(func() -> bool: return map.scene != null and map.scene.is_asking())
	map.queue_free()
	await get_tree().process_frame
	# Far along, the map opens where the wizard is.
	while Run.here()["col"] < RunMap.REST_COL:
		Run.walk_to(Run.ways()[0])
	map = load("res://scenes/map.tscn").instantiate()
	add_child(map)
	await get_tree().process_frame
	_check(view.has_point(map._marker.global_position) and view.encloses(map._stops.back().get_global_rect()), "the map should open where the wizard stands, at %s" % map._marker.global_position)
	map.queue_free()
	await get_tree().process_frame
	get_window().size = Vector2i(2622, 1206)
	print("Walking: checked")


## Gold, prices and what each thing does when you take it.
func _check_wares() -> void:
	_start_run(5)
	_check(Run.spells == [0] and Run.items == [1, 0, 0], "a run starts with one spell and one potion")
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
	_start_run(5)
	Run.items.assign([1, 1, 0])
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

	_start_run(5)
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


## No paths at first. Each is unlocked for good, helps a little, and up to three are offered.
func _check_paths() -> void:
	Progress.wishes = []
	Progress.wins = 0
	Progress.bosses = {}
	Progress.seen_opening = true
	_check(Progress.open_paths().is_empty() and Run.path_choices().is_empty(), "a new player should have no paths, got %s" % [Progress.open_paths()])
	var fires := _book.wishes.keys().filter(func(id: String) -> bool: return "fire" in _book.wishes[id]["types"])
	Progress.wishes = fires.slice(0, 11)
	_check("embers" not in Progress.open_paths() and Progress.path_progress("embers") == [11, 12], "11 fire wishes shouldn't open Embers yet")
	Progress.wishes = fires.slice(0, 12)
	_check("embers" in Progress.open_paths(), "12 fire wishes should open Embers")
	Progress.wishes = _book.wishes.keys().filter(func(id: String) -> bool: return _book.wishes[id].get("style", "") == "summon").slice(0, 10)
	_check("pack" in Progress.open_paths(), "10 creatures should open the Pack, got %s" % [Progress.path_progress("pack")])
	Progress.wishes = []
	Progress.wins = 3
	_check(Progress.open_paths().is_empty() and Run.path_choices().is_empty(), "saving the forest shouldn't open a path")
	Progress.wins = 0
	Progress.bosses = {}
	Progress.seen_opening = true
	Progress.wishes = _book.wishes.keys()
	_check(Progress.open_paths().size() == Roster.PATHS.size(), "every path should be within reach, got %s" % [Progress.open_paths()])
	Run.start(12)
	var dealt := Run.path_choices()
	_check(dealt.size() == 3 and dealt == Run.path_choices() and dealt[0] != dealt[1] and dealt[1] != dealt[2] and dealt[0] != dealt[2], "three different paths, the same after closing the game, got %s" % [dealt])
	var hands := {}
	for map_seed in 40:
		Run.start(map_seed)
		hands[str(Run.path_choices())] = true
	_check(hands.size() > 8, "different runs should deal different paths")
	# A favorite is always there, however many are open, and the others still change.
	Progress.favorite = "tide"
	hands.clear()
	for map_seed in 40:
		Run.start(map_seed)
		var hand := Run.path_choices()
		_check(hand.size() == 3 and hand[0] == "tide" and hand.count("tide") == 1 and hand[1] != hand[2] and hand == Run.path_choices(), "the favorite should always be offered, once, got %s" % [hand])
		hands[str(hand)] = true
	_check(hands.size() > 8, "the other two should still differ from run to run")
	Progress.wishes = fires.slice(0, 12)
	_check("tide" not in Run.path_choices(), "a favorite that isn't open can't be offered")
	Progress.wishes = _book.wishes.keys()
	Progress.favorite = ""
	Run.choose_path("")
	_check(Run.spells == Roster.FIRST_SPELLS and Run.path_asked and Run.charm("great") == 0.0, "going without a path should be fine")
	for id: String in Roster.PATHS:
		var path: Dictionary = Roster.PATHS[id]
		var ware := {"kind": "path", "id": id}
		_check(Wares.icon(ware) != null and Wares.say(ware) != "" and path.has("needs") and path.has("how"), "%s needs a picture, words and something that unlocks it" % id)
		for number: String in ["great", "arc", "again", "combo", "shadow", "heal", "weak_wish"]:
			_check(path.get(number, 0.0) <= 0.25, "%s should only help a little" % id)
		Run.start(3)
		Run.choose_path(id)
		_check(Run.spells == [path.get("spell", 0)] and Run.wish_path == id, "%s should start with its own spell" % id)
	Run.choose_path("light")
	Run.hp = 20
	_check(Run.heal(10) == 11, "the Path of Light should heal a little more")
	Run.charms.assign(["bark"])
	Run.wish_path = "pack"
	Run.hp = 20
	_check(Run.heal(10) == 5, "Iron Bark should heal less")
	Progress.wishes = []
	Progress.wins = 0
	Progress.bosses = {}
	Progress.seen_opening = true
	print("Paths: checked")


func _check_saving() -> void:
	_start_run(9)
	Run.walk_to(2)
	Run.gold = 77
	Run.wish_path = "tide"
	for ware: Dictionary in [{"kind": "spell", "id": 6}, {"kind": "charm", "id": "quill"}, {"kind": "item", "id": 2}]:
		Wares.give(ware)
	var shop := Shop.new()
	Run.live = true
	Run.save_run()
	Run.live = false
	_start_run(10)
	_check(Run.gold == 0 and Run.spells == [0] and Run.charms.is_empty(), "a new run should start without gold or finds")
	_check(Run.load_run() and Run.gold == 77 and Run.spells == [0, 6] and Run.charms == ["quill"] and Run.items == [1, 0, 1] and Run.at == 2 and Run.world == 1 and Run.wish_path == "tide", "a saved run should come back whole")
	_check(Shop.new().wares == shop.wares, "loading shouldn't change a shop")
	var file := FileAccess.open(Run.path, FileAccess.WRITE)
	file.store_var({"version": Run.OLDEST - 1, "hp": 10})
	file.close()
	_check(not Run.load_run(), "a save from a much older version should be ignored")
	# A run from just before the update goes on, with its longer map.
	_start_run(9)
	Run.live = true
	Run.save_run()
	Run.live = false
	file = FileAccess.open(Run.path, FileAccess.READ)
	var old: Dictionary = file.get_var()
	file.close()
	old["version"] = 7
	for key: String in ["toured", "path_asked", "tally", "extra_hp", "sharpened", "said", "perks"]:
		old.erase(key)
	# Trees stood in place of a stop then, with nothing behind them.
	var tree := 0
	for stop: Dictionary in old["stops"]:
		if stop["kind"] == "grove":
			tree = stop["id"]
			stop["kind"] = "blocked"
			stop.erase("barred")
			stop.erase("prize")
	for stop: Dictionary in old["stops"]:
		stop["col"] = int(stop["col"] * 18 / 14.0)
	file = FileAccess.open(Run.path, FileAccess.WRITE)
	file.store_var(old)
	file.close()
	_check(Run.load_run() and Run.path_asked and Run.toured == 1 and Run.tally["turns"] == 0 and Run.length() == 18, "a run from the version before should go on")
	_check(Run.stops[tree]["kind"] == "grove" and Run.stops[tree]["barred"] and Run.stops[tree]["prize"] in RunMap.PRIZES and Run.max_hp() == Roster.HERO["hp"], "its trees should have groves now, got %s" % Run.stops[tree])
	var map: MapScreen = load("res://scenes/map.tscn").instantiate()
	add_child(map)
	await get_tree().process_frame
	_check(not map.busy and map._stops.back().position.x < map._wide - 40, "its map should still fit its board")
	for button in map._stops:
		for thing: TextureButton in map._trees.values():
			if button.stop["kind"] != "grove" and Rect2(thing.position, thing.size).has_point(button.position + button.size / 2):
				_check(thing.get_index() < button.get_index(), "a tree shouldn't stand in front of stop %d" % button.stop["id"])
	map.queue_free()
	DirAccess.remove_absolute(Run.path)
	print("Saving: checked")


## Wins a battle and takes a card with a real tap.
func _check_rewards() -> void:
	for kind: String in ["battle", "elite"]:
		_start_run(1)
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
	_start_run(1)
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
	_check(battle.hero.block == Roster.CHARMS["oak"]["shield"] and is_equal_approx(battle.charge, Roster.CHARMS["star"]["charge"]), "the acorn and the star should help from the start")
	battle._hud.show_menu("spells")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(battle._hud.ring.buttons.size() == 5 and battle._hud.ring.buttons.all(func(button: RuneButton) -> bool: return not button.disabled), "every known spell should have a place and be ready")
	_lower_guards(battle)
	battle.cast(0)
	_check(battle.mana == Run.max_mana(), "the first spell should be free")
	await battle.player_turn
	_check(foe.burn == 1 and battle._hud._charms.get_child_count() == 6, "fire should burn on, got %d" % foe.burn)
	_check(foe.hp <= 500 - 13 - Battle.BURN_DAMAGE - 2, "the brooch should hurt whoever touches the wizard, %d left" % foe.hp)
	_check(battle.spell_cost(0) == 5, "the second spell shouldn't be free")
	battle.hero.block = 0
	battle.cast(8)
	await _until(func() -> bool: return battle.hero.block > 0)
	_check(battle.hero.block == Roster.SPELLS[8]["shield"], "Ward should shield the wizard")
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
		_start_run(map_seed)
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
	await _tap(map._charms.get_child(2).get_global_rect().get_center())
	var tip: SymbolTip = map.get_children().filter(func(part: Node) -> bool: return part is SymbolTip)[0]
	_check(tip.visible and tip._title.text == "Mandrake Root" and "Potions heal" in tip._words.text, "tapping a charm should explain it, got '%s'" % tip._words.text)
	map.travel(Run.here()["next"][0])
	var box := map.choice_box
	await _answer(map, 0)
	await _until(func() -> bool: return box.visible)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(box._panel.size.x <= 450 and box._panel.size.y <= 234, "the shop should fit a phone, it's %s" % box._panel.size)
	await _tap(box.cards.get_child(2).get_global_rect().get_center())
	_check(box._purse.is_visible_in_tree() and box._health.is_visible_in_tree() and not tip.visible, "the shop should show the gold, the bag and the health")
	_check(box.visible and "afford" in box._text.text and Run.gold == 5, "the shop should say when you can't afford something")
	Run.gold = 200
	await _tap(box.cards.get_child(3).get_global_rect().get_center())
	_check(Run.charms.size() == 3 and Run.gold == 200 - Roster.CHARM_PRICE and box.cards.get_child(3).disabled, "tapping a card should buy it")
	_check(map._gold.text == str(Run.gold) and map._charms.get_child_count() == 4, "the map should show what's left and what's new")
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
## Symbols explain themselves, and nothing that's written runs past its box or the screen.
func _check_text() -> void:
	get_window().size = SAFE_SCREEN
	var broken := FitText.lines("The Pale Widow", 58)
	_check(broken == "The Pale\nWidow" and FitText.lines("Thorns", 58) == "Thorns", "long text should break in two even lines, got '%s'" % broken)
	_start_run(1)
	# Every charm on the narrowest shop card, between the longest other wares.
	var box := ChoiceBox.new()
	add_child(box)
	var tallest := 0.0
	for id: String in Roster.CHARMS:
		box.ask("The wandering merchant", "The merchant pulls back another cloth.", [["New wares", 10], "Leave"], [{"kind": "item", "id": 1, "price": 16}, {"kind": "item", "id": 2, "price": 18}, {"kind": "spell", "id": 6, "price": 40}, {"kind": "charm", "id": id, "price": 90}, {"kind": "wish", "amount": 0.5, "price": 28}], true)
		await get_tree().process_frame
		await get_tree().process_frame
		tallest = maxf(tallest, box._panel.size.y)
		_check(box._panel.size.x <= 450 and box._panel.size.y <= 234, "the shop should fit a phone with %s, it's %s" % [id, box._panel.size])
		_check_labels(box, id)
	box.queue_free()
	# Everything that can be offered after a battle, and the paths.
	var three := ChoiceBox.new()
	add_child(three)
	for wares: Array in [Roster.PATHS.keys().map(func(id: String) -> Dictionary: return {"kind": "path", "id": id}), Roster.CHARMS.keys().map(func(id: String) -> Dictionary: return {"kind": "charm", "id": id}), range(Roster.SPELLS.size()).map(func(i: int) -> Dictionary: return {"kind": "spell", "id": i}), range(Roster.ITEMS.size()).map(func(i: int) -> Dictionary: return {"kind": "item", "id": i})]:
		for i in range(0, wares.size(), 3):
			three.ask("Choose your wish path", "You find 21 gold. Choose one more thing to take with you.", ["Take nothing"], wares.slice(i, i + 3))
			await get_tree().process_frame
			await get_tree().process_frame
			_check(three._panel.size.y <= 241, "%s should fit a phone, it's %s" % [wares.slice(i, i + 3), three._panel.size])
			_check_labels(three, str(wares[i]["id"]))
	three.queue_free()
	for event: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(MapScreen.EVENTS)):
		for choice: Dictionary in event["choices"]:
			_check(FitText.width(choice["label"]) <= 94, "'%s' should fit its button" % choice["label"])

	# Every spell and item beside the tallest boss, on a phone with all its margins.
	get_window().size = Vector2i(2622, 1206)
	ScreenScale.pretend = Vector2(36, 13)
	_start_run(1)
	Run.fight = ["treant", "mossling"]
	Run.fight_kind = "battle"
	Run.items.assign([1, 1, 1])
	var narrow: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(narrow)
	await narrow.player_turn
	for i in range(0, Roster.SPELLS.size(), 4):
		Run.spells.assign(range(i, mini(i + 4, Roster.SPELLS.size())))
		narrow._refresh()
		narrow._hud.show_menu("spells")
		_check_ring(narrow, "a phone")
	narrow._hud.show_menu("items")
	_check_ring(narrow, "a phone")
	narrow.queue_free()
	await get_tree().process_frame
	ScreenScale.pretend = Vector2.ZERO
	get_window().size = SAFE_SCREEN

	# The battle's buttons and messages, with as many charms as anyone can carry.
	_start_run(1)
	Run.charms.assign(Roster.CHARMS.keys().slice(0, Run.MAX_CHARMS))
	Run.fight = ["mossling", "slime"]
	Run.fight_kind = "battle"
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	var hud := battle._hud
	for i in range(0, Roster.SPELLS.size(), 4):
		Run.spells.assign(range(i, mini(i + 4, Roster.SPELLS.size())))
		battle._refresh()
		await hud.show_menu("spells")
		await get_tree().create_timer(0.3).timeout
		_check_ring(battle, "spells")
	for full: float in [0.0, 0.5, 0.99, 1.0]:
		battle.charge = full
		battle._refresh()
		hud.show_menu()
		await get_tree().create_timer(0.3).timeout
		_check_ring(battle, "a wish at %d%%" % int(full * 100))
	await hud.show_menu()
	await get_tree().create_timer(0.3).timeout
	hud.say("The Pale Widow drops on you from above: 18 damage. You're poisoned.")
	await get_tree().process_frame
	var message: Rect2 = hud._message_box.get_global_rect()
	_check(not message.intersects(hud._charms.get_global_rect()) and not message.intersects(hud.story_button.get_global_rect()), "a long message should stay clear of the corners: %s, charms %s" % [message, hud._charms.get_global_rect()])
	# Every symbol has words, and the mouse finds them.
	var foe := battle.enemies[0]
	for id: String in Fighter.STATUS.keys() + Fighter.PLANS.keys().map(func(plan: String) -> String: return "plan_" + plan):
		for who: Fighter in [battle.hero, foe]:
			var words := SymbolTip.about(who, id, 2)
			_check(words.size() == 2 and words[1].ends_with("."), "%s needs words" % id)
	_check(SymbolTip.about(foe, "wet", 3)[1] == "Soaked for 3 more turns." and SymbolTip.about(foe, "wet", 1)[1] == "Soaked for 1 more turn.", "wet should only say how long it lasts")
	foe.wet = 3
	foe.plan = "attack"
	foe.plan_hidden = false
	var tip: SymbolTip = hud._root.get_children().filter(func(part: Node) -> bool: return part is SymbolTip)[0]
	for look: Array in [[foe.symbols()[0], "Wet"], [foe.symbols()[-1], "Attack"], [hud._charms.symbols()[0], "Path of the Pack"]]:
		var move := InputEventMouseMotion.new()
		move.position = look[0][0].get_center()
		get_viewport().push_input(move, true)
		await get_tree().process_frame
		await get_tree().process_frame
		_check(tip.visible and tip._title.text == look[1] and get_viewport().get_visible_rect().encloses(tip.get_global_rect()), "the mouse on %s should explain it on the screen, got '%s' at %s" % [look[1], tip._title.text, tip.get_global_rect()])
	await _tap(Vector2(225, 60))
	await get_tree().process_frame
	_check(not tip.visible, "the words should go once the mouse is elsewhere")
	battle.queue_free()
	await get_tree().process_frame

	# Boss names on the map, and messages that get out of the way.
	Run.charms.clear()
	for boss: String in ["treant", "widow", "warchief"]:
		_start_run(1)
		Run.stops.back()["group"] = [boss]
		var map: MapScreen = load("res://scenes/map.tscn").instantiate()
		add_child(map)
		await get_tree().process_frame
		map._scroll_to(map._wide)
		var name_area: Rect2 = map._boss_name.get_global_rect()
		_check(get_viewport().get_visible_rect().encloses(name_area) and not name_area.intersects(map.orb.get_global_rect()), "%s's name should be on the screen, it's at %s" % [boss, name_area])
		for stop in map._stops:
			var middle := stop.get_global_rect().get_center()
			_check(stop.stop["kind"] == "boss" or middle.distance_to(middle.clamp(name_area.position, name_area.end)) > 10.0, "%s's name should stay clear of the %s at %s, it's at %s" % [boss, stop.stop["kind"], middle, name_area])
		if boss == "treant":
			map.say("You take the purse: +16 gold.")
			_check(map._message.visible, "a message should show")
			await _tap(Vector2(225, 120))
			_check(not map._message.visible, "a tap should send a message away")
			map.say("You take the purse: +16 gold.")
			await get_tree().create_timer(3.6).timeout
			_check(not map._message.visible, "a message should go away by itself")
		map.queue_free()
		await get_tree().process_frame
	get_window().size = Vector2i(2622, 1206)
	print("Text: checked. The tallest shop is %d of 234 pixels" % tallest)


## The Wizard Book: everything fits on its pages, it opens in all three places, it costs nothing
## in battle, and it never gives away what hasn't been found.
func _check_morrow() -> void:
	Engine.time_scale = 4.0
	var kept := [Progress.wishes, Progress.met, Progress.weaknesses, Progress.immunities, Progress.combos, Progress.bosses, Progress.seen_opening]
	var book := WishBook.shared().wishes
	var known: Array = book.keys().filter(func(id: String) -> bool: return hash(id) % 4 == 0)
	for screen: Array in [[Vector2i(2622, 1206), Vector2(36, 13)], [Vector2i(1572, 723), Vector2.ZERO], [Vector2i(1920, 1080), Vector2.ZERO], [Vector2i(1024, 768), Vector2.ZERO]]:
		get_window().size = screen[0]
		ScreenScale.pretend = screen[1]
		for much: String in ["nothing", "some", "all"]:
			Progress.wishes = {"nothing": [], "some": known, "all": book.keys()}[much]
			Progress.met = {"nothing": [], "some": ["slime", "mossling", "treant"], "all": Roster.ENEMIES.keys()}[much]
			Progress.combos = {"nothing": [], "some": ["shatter"], "all": Roster.COMBOS.keys()}[much]
			Progress.bosses = {} if much != "all" else {"treant": {"won": 1, "lost": 0, "last": "won"}, "widow": {"won": 2, "lost": 3, "last": "won"}, "warchief": {"won": 1, "lost": 0, "last": "won"}}
			Progress.weaknesses = {}
			Progress.immunities = {}
			Progress.seen_opening = much != "nothing"
			var morrow := Morrow.new()
			add_child(morrow)
			for at in Morrow.MARKS.size():
				morrow.open(at)
				await get_tree().create_timer(0.5).timeout
				var choices: Array = [morrow.chosen()]
				if much == "all" and screen[0].x == 2622:
					choices = [Morrow.KINDS, morrow._creatures(), Roster.COMBOS.keys(), ["night"] + Morrow.BOSSES.filter(func(id: String) -> bool: return id in morrow._creatures())][at]
				for what: String in choices:
					if what != morrow.chosen():
						morrow.choose(what)
					for page in morrow.sheets():
						if page > 0:
							morrow.leaf(1)
							await get_tree().create_timer(0.5).timeout
						await get_tree().process_frame
						await get_tree().process_frame
						_check_pages(morrow, "%s, %s, %s: \"%s\" page %d" % [screen[0], much, Morrow.MARKS[at], what, page + 1])
				if much != "all":
					var said := "\n".join(morrow.words.map(func(one: Array) -> String: return one[1].to_lower()))
					for id: String in Roster.ENEMIES:
						# "Goblin" is also something to wish for.
						if at > 0 and id not in Progress.met:
							_check(Roster.ENEMIES[id]["title"].to_lower() not in said, "the book gives away %s" % id)
					for id: String in Roster.COMBOS:
						if id not in Progress.combos:
							_check(Roster.COMBOS[id]["title"].to_lower().trim_suffix("!") not in said, "the book gives away %s" % id)
					for id: String in Morrow.BOSSES:
						_check(Morrow.REMARKS[id][1].to_lower().left(20) not in said, "the book tells who %s was before it's free" % id)
					_check("weak to" not in said or "???" in said, "weaknesses nobody found should be ???")
				morrow.close()
			_check(Morrow.KINDS.all(func(kind: String) -> bool: return Morrow._made(kind).all(func(id: String) -> bool: return id in Progress.wishes)), "the book should only list wishes that were made")
			morrow.queue_free()
			await get_tree().process_frame
	# Older saves know whom they have met from what they found out.
	Progress.met = []
	Progress.meet(["wolf", "slime", "wolf"])
	_check(Progress.met == ["wolf", "slime"], "everyone should be met once, not %s" % [Progress.met])
	# In a battle it opens at the enemy, takes no turn, and stays shut while others act.
	get_window().size = Vector2i(1572, 723)
	ScreenScale.pretend = Vector2.ZERO
	_start_run(3)
	Run.fight = ["mossling", "slime"]
	Run.fight_kind = "battle"
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	_check(battle._hud.book_button.disabled, "the book should wait for the wizard's turn")
	await battle.player_turn
	await get_tree().create_timer(0.8).timeout
	_check("mossling" in Progress.met and "slime" in Progress.met, "enemies should be in the book from the first battle on")
	var before := [battle.mana, battle.hero.hp, battle.charge, battle.enemies[0].hp, battle.busy]
	await _tap(battle._hud.book_button.get_global_rect().get_center())
	await get_tree().create_timer(0.5).timeout
	var open_book := battle._hud.morrow
	_check(open_book.visible and open_book.mark == 1 and open_book.chosen() == "mossling", "in battle the book should open at the enemy")
	var spot := func(at: Vector2) -> Vector2: return open_book._book.get_transform() * at
	await _tap(spot.call(Vector2(1260, Morrow.FIRST_MARK + 25)))
	await get_tree().create_timer(0.6).timeout
	_check(open_book.mark == 0, "tapping a bookmark should turn to it")
	await _tap(spot.call(Morrow.WAY_OUT))
	await get_tree().create_timer(0.2).timeout
	_check(not open_book.visible, "the X should close the book")
	_check(before == [battle.mana, battle.hero.hp, battle.charge, battle.enemies[0].hp, battle.busy], "looking something up should cost nothing")
	battle._hud.hide_menu()
	_check(battle._hud.book_button.disabled, "the book should stay shut while others act")
	battle.queue_free()
	await get_tree().process_frame
	Progress.wishes = kept[0]
	Progress.met = kept[1]
	Progress.weaknesses = kept[2]
	Progress.immunities = kept[3]
	Progress.combos = kept[4]
	Progress.bosses = kept[5]
	Progress.seen_opening = kept[6]
	Engine.time_scale = _speed


## Nothing written in the book runs into something else or off the paper.
func _check_pages(morrow: Morrow, where: String) -> void:
	_check(not morrow.words.is_empty(), "%s: something should be written there" % where)
	for i in morrow.words.size():
		var room: Rect2 = morrow.words[i][0]
		var is_mark: bool = morrow.words[i][1] in Morrow.MARKS and room.position.x > 1190
		if not is_mark:
			_check(Rect2(150, 40, 492, 560).encloses(room) or Rect2(670, 40, 490, 560).encloses(room), "%s: \"%s\" doesn't stay on its page: %s" % [where, morrow.words[i][1], room])
		for j in range(i + 1, morrow.words.size()):
			_check(not room.intersects(morrow.words[j][0]), "%s: \"%s\" runs into \"%s\"" % [where, morrow.words[i][1], morrow.words[j][1]])


## The menu is a wheel: it follows the finger, clicks into place, and dragging it is no tap.
## However it's turned, everything has room.
func _check_wheel() -> void:
	Engine.time_scale = 4.0
	for screen: Array in [[Vector2i(2622, 1206), Vector2(36, 13)], [Vector2i(1560, 720), Vector2.ZERO], [Vector2i(1920, 1080), Vector2.ZERO], [SAFE_SCREEN, Vector2.ZERO]]:
		get_window().size = screen[0]
		ScreenScale.pretend = screen[1]
		_start_run(3)
		Run.fight = ["mossling", "slime"]
		Run.fight_kind = "battle"
		Run.spells.assign([0, 1, 2, 5])
		Run.items.assign([1, 1, 1])
		var battle: Battle = load("res://scenes/battle.tscn").instantiate()
		add_child(battle)
		await battle.player_turn
		var hud := battle._hud
		for which: String in ["main", "spells", "items"]:
			for places in 5:
				hud._turns[which] = places
				hud.show_menu(which)
				await get_tree().create_timer(0.8).timeout
				_check_ring(battle, "%s, %s turned by %d" % [screen[0], which, places])
				_check(hud.ring.buttons.all(func(button: RuneButton) -> bool: return button.modulate.a == 1.0), "%s: everything should be there when it rests" % which)
		hud._turns.clear()
		hud.show_menu()
		await get_tree().create_timer(0.8).timeout
		var ring := hud.ring
		# One place further down, slowly.
		await _drag(ring, 0, RuneRing.APART)
		_check(ring.slot(0) == 1 and not battle.busy and not battle._then.is_valid() and hud._open == "main", "dragging should turn the wheel and nothing else, Attack is in place %d" % ring.slot(0))
		_check(get_viewport().gui_snap_controls_to_pixels and ring.buttons.all(func(button: RuneButton) -> bool: return button.position == button.position.round()), "at rest everything should be on whole pixels again")
		_check_ring(battle, "after dragging")
		# All the way round, past the end.
		for i in 4:
			await _drag(ring, 1, RuneRing.APART)
		_check(ring.slot(0) == 0, "five places on should be where it began, got %d" % ring.slot(0))
		await _drag(ring, 3, -RuneRing.APART * 2)
		_check(ring.slot(0) == 3 and hud._turns["main"] == 3, "it should turn the other way too, and be remembered, got %d" % ring.slot(0))
		# What's in another place still does what it did.
		await _tap(ring.named("Spells").middle())
		await get_tree().create_timer(0.5).timeout
		_check(hud._open == "spells" and ring.named("Fire Bolt") != null, "a tap should still open the spells")
		await _tap(ring.named("Back").middle())
		await get_tree().create_timer(0.5).timeout
		_check(ring.slot(0) == 3, "the menu should be as it was left")
		await _tap(ring.named("Attack").middle())
		await get_tree().create_timer(0.5).timeout
		_check(battle._then.is_valid() and ring.named("Attack").place == 3, "Attack should ask who it's for, right where it is")
		await _drag(ring, 3, RuneRing.APART)
		_check(ring.turn == 0.0, "there's nothing to turn while it asks")
		battle.queue_free()
		await get_tree().process_frame
	ScreenScale.pretend = Vector2.ZERO
	get_window().size = Vector2i(2622, 1206)
	Engine.time_scale = 1.0
	print("Wheel: checked")


## Holds what's in a place of the wheel, moves it along the circle and lets go.
func _drag(ring: RuneRing, place: int, degrees: float) -> void:
	var middle := RuneRing.middle(ring.size)
	var from := deg_to_rad(RuneRing.WAYS[place])
	var at := middle + Vector2.from_angle(from) * RuneRing.REACH
	for step in 14:
		var event: InputEventMouse = InputEventMouseMotion.new() if step not in [0, 13] else InputEventMouseButton.new()
		if event is InputEventMouseButton:
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = step == 0
			if step == 13:
				# Held still for a moment, so it doesn't roll on.
				await get_tree().create_timer(0.5).timeout
		else:
			at = middle + Vector2.from_angle(from + deg_to_rad(degrees) * step / 12.0) * RuneRing.REACH
		event.position = at
		event.global_position = at
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	await get_tree().create_timer(1.6).timeout

## Everything on the circle is on the screen, clear of each other and of the enemies.
func _check_ring(battle: Battle, what: String) -> void:
	var ring := battle._hud.ring
	var view := get_viewport().get_visible_rect()
	for button in ring.buttons:
		_check(button.about.count("\n") <= 1, "%s: '%s' should fit on two lines" % [what, button.about])
		_check(view.encloses(button.get_global_rect()), "%s: %s should be on the screen, at %s" % [what, button.title, button.get_global_rect()])
		for foe in battle.enemies:
			_check(button.words_end() < foe.position.x - 20, "%s: the words of %s should end before %s, at %d" % [what, button.title, foe.title, button.words_end()])
		for other in ring.buttons:
			_check(other == button or not button.get_global_rect().intersects(other.get_global_rect()), "%s: %s and %s shouldn't overlap" % [what, button.title, other.title])
		for line in button.about.split("\n", false):
			_check(button._words_from() + FitText.width(line) <= button.wide, "%s: '%s' should fit its ribbon" % [what, line])


## Every line in a box should fit where it is.
func _check_labels(box: ChoiceBox, what: String) -> void:
	for label: Label in box.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			for word in label.text.split(" ") if label.autowrap_mode != TextServer.AUTOWRAP_OFF else label.text.split("\n"):
				_check(FitText.width(word, label.get_theme_font_size("font_size")) <= label.size.x + 1, "'%s' doesn't fit beside %s: %d wide" % [word, what, label.size.x])
	for card: WareCard in box.cards.get_children():
		_check(card.size.y >= card.get_child(0).get_combined_minimum_size().y, "the card of %s is too short" % what)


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
		if scene is RunEnd and scene.is_node_ready():
			seen["the end"] = true
			var ways_out := scene.find_children("*", "Button", true, false)
			if not ways_out.is_empty():
				ways_out[-1].pressed.emit()
		if not Run.active and scene != null and scene.name == "Main":
			break
		most_gold = maxi(most_gold, Run.gold)
		if scene is MapScreen and scene.is_node_ready():
			if scene.choice_box.visible:
				seen[scene.choice_box._title.text] = true
				var open: Array = (scene.choice_box.cards.get_children() + scene.choice_box.buttons.get_children()).filter(func(button: Button) -> bool: return not button.disabled)
				open.pick_random().pressed.emit()
			elif scene.scene != null:
				if scene.scene.is_asking():
					seen[scene.scene._title] = true
					scene.scene.picked.emit(randi() % scene.scene._buttons.get_child_count())
			elif not scene.busy and Run.active:
				Run.hp = Roster.HERO["hp"]
				var ways: Array = scene.choices()
				var shops := ways.filter(func(id: int) -> bool: return Run.stops.any(func(stop: Dictionary) -> bool: return stop["kind"] == "shop" and stop["col"] > RunMap.MINI_COL and _leads_to(Run.stops, id, stop["id"])))
				scene.travel(ways.pick_random() if shops.is_empty() else shops.pick_random())
		elif scene is Battle and scene.is_node_ready():
			var box: ChoiceBox = scene._hud.choice_box
			if box.visible:
				seen[box._title.text] = true
				var picks := box.cards.get_children() + box.buttons.get_children().filter(func(button: Button) -> bool: return button.text != "See the map")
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
	_check(most_gold > 40 and seen.has("Your reward") and seen.has("The wandering merchant") and seen.has("the end") and Run.ending == "won", "the run should have rewards, a shop and an ending, saw %s" % [seen.keys()])
	Run.live = false
	print("Journey: checked, with %s" % ", ".join(seen.keys()))


func _check_battle_taps() -> void:
	_start_run(1)
	Run.fight = ["mossling", "slime"]
	Run.fight_kind = "battle"
	Run.charge = 1.0
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	await get_tree().process_frame
	_lower_guards(battle)
	var other: Fighter = battle.enemies[1]
	await _tap(other.position + Vector2(0, -15))
	_check(battle.target == other, "tapping an enemy should aim at it")
	battle.target.burn = 2
	battle.target.poison = 3
	battle.hero.block = 7
	_check(battle.target.statuses() == [["burn", 2], ["poison", 3]] and battle.hero.statuses() == [["shield", 7]], "statuses should show how long they last")
	battle.target.burn = 0
	battle.target.poison = 0
	battle.hero.block = 0
	_check(battle._known(other) == "Weakness unknown", "a new enemy's weakness should be a mystery")
	await _tap(battle._hud.peek.get_global_rect().get_center())
	_check("lightning, ice" in battle._known(other) and Progress.weaknesses.is_empty(), "the developer's button should show weaknesses without finding them, got '%s'" % battle._known(other))
	await _tap(battle._hud.peek.get_global_rect().get_center())
	_check(battle._known(other) == "Weakness unknown", "tapping it again should hide them")
	_check("eak" not in battle._hud.words(), "the story is no place for weaknesses, it says '%s'" % battle._hud.words())
	var ring := battle._hud.ring
	await _tap(ring.named("Spells").middle())
	await get_tree().create_timer(0.3).timeout
	_check(ring.named("Fire Bolt") != null and ring.named("Attack") == null, "Spells should show every spell")
	_check(ring.buttons.size() == 5 and ring.buttons[1].disabled and ring.buttons[1].title == "Empty", "a wizard with one spell should see room for more")
	await _tap(ring.named("Back").middle())
	await get_tree().create_timer(0.3).timeout
	_check(ring.named("Attack") != null, "Back should bring the ordinary menu back")
	await _tap(ring.named("Wish").middle())
	var box := battle._hud.wish_box
	_check(box.visible and box.input.is_editing(), "Wish should open the box, ready to type")
	_type("a hamme")
	await get_tree().process_frame
	_check(box.input._ghost == "r", "the rest of hammer should show, got '%s'" % box.input._ghost)
	var area := box.input.get_global_rect()
	await _tap(area.position + Vector2(9 + box.input._width("a hamme") + 5, area.size.y / 2))
	_check(box.input.text == "a hammer " and box.input.is_editing(), "tapping the faint word should fill it in, got '%s'" % box.input.text)
	box.set_text("puma")
	await get_tree().process_frame
	_check(box.similar.visible and box.similar.text == "lion?", "an unknown word should offer a similar one")
	await _tap(box.similar.get_global_rect().get_center())
	_check(box.input.text == "lion " and not box.similar.visible, "tapping it should swap the word, got '%s'" % box.input.text)
	box.set_text("airplane")
	await _press_enter()
	_check(box.visible and battle.charge == 1.0, "a modern wish should be refused for free")
	box.set_text("ice")
	await _press_enter()
	_check(Run.used_wishes.is_empty() and not battle.busy and not box.visible and battle._then.is_valid(), "a wish for one enemy should ask for which")
	await _tap(ring.named("Back").middle())
	_check(box.visible and box.input.text == "ice" and not battle._then.is_valid(), "Back should lead to the wish again, got '%s'" % box.input.text)
	await _press_enter()
	await get_tree().create_timer(0.3).timeout
	await _tap(other.position + Vector2(0, -15))
	_check(Run.used_wishes == ["ice"] and battle.busy and battle.target == other, "a tap on an enemy should grant the wish there, got %s" % [Run.used_wishes])
	await battle.player_turn
	battle.charge = 1.0
	box.open()
	for case: Array in [["frozen qwxzjk", "qwxzjk"], ["giant frozen hammer", "giant"], ["red", "red"], ["the", "Type"]]:
		box.set_text(case[0])
		await _press_enter()
		_check(box.visible and box.input.text == case[0] and case[1] in box.hint.text and battle.charge == 1.0 and not battle.busy, "'%s' should be refused for free, with the reason: '%s'" % [case[0], box.hint.text])
		_check(box.hint.get_minimum_size().x <= box.size.x - 60, "'%s' should fit on the screen" % box.hint.text)
		if case[0] == "frozen qwxzjk":
			_check(box.input.get_selected_text() == "qwxzjk" and Progress.unknown == ["qwxzjk"], "the unknown word should be ready to type over, and remembered")
	box.close()
	# Statuses depend on the wish and on the enemy.
	var moss := battle.enemies[0]
	var dew := battle.enemies[1]
	for foe in [moss, dew]:
		foe.max_hp = 90000
		foe.hp = 90000
		foe.stunned = false
	battle._afflict(moss, "poison", 1.0)
	battle._afflict(dew, "burn", 1.0)
	_check(moss.poison == 0 and dew.burn == 0 and Progress.immunities == {"mossling": ["poison"], "slime": ["burn"]}, "a Mossling can't be poisoned and a Dewdrop can't burn, got %s" % Progress.immunities)
	_check("Immune to poison" in battle._known(moss), "an immunity should show once it's found")
	var burned := 0
	var weakly := 0
	for i in 400:
		for full: float in [1.0, 0.0]:
			moss.burn = 0
			battle._wish_strike(moss, "attack", _book.read("fireball"), full)
			if full == 1.0:
				burned += int(moss.burn > 0)
			else:
				weakly += int(moss.burn > 0)
		battle._wish_strike(moss, "shield", _book.read("frozen turtle"), 1.0)
		_check(not moss.stunned, "a described turtle should never stun")
	_check(absf(burned / 400.0 - 0.7) < 0.09 and absf(weakly / 400.0 - 0.35) < 0.09, "a fireball should burn a Mossling 70%% of the time, half as often when weakened, got %d and %d of 400" % [burned, weakly])
	await get_tree().process_frame

	# Combos: each needs the right state and the right magic, and describing words set off
	# nothing and leave nothing.
	var clear := func() -> void:
		for foe: Fighter in [moss, dew]:
			foe.hp = 90000
			for mark in ["wet", "chill", "burn", "poison", "frozen"]:
				foe.set(mark, 0)
			foe.stunned = false
	for case: Array in [["wet", "lightning", "overload"], ["wet", "ice", "deep_freeze"], ["chill", "anvil", "shatter"], ["burn", "wind", "firestorm"], ["poison", "fireball", "toxic_blast"], ["chill", "lightning", ""], ["wet", "electric turtle", ""], ["", "anvil", ""]]:
		clear.call()
		if case[0] != "":
			moss.set(case[0], 2)
		battle._announced = ""
		var set_off := battle._find_combo(moss, _book.read(case[1])["own"])
		_check(set_off.get("id", "") == case[2], "%s on %s should be '%s', got '%s'" % [case[1], case[0], case[2], set_off.get("id", "")])
		battle._wish_strike(moss, "attack", _book.read(case[1]), 1.0)
		if case[2] != "":
			_check(case[2] in Progress.combos and (case[0] == "burn" or moss.get(case[0]) == 0), "%s should be found, and use up %s" % [case[2], case[0]])
		if case[2] == "firestorm":
			_check(dew.burn == 0, "a Dewdrop can't burn, not even in a firestorm")
		if case[2] == "toxic_blast":
			_check(dew.hp == 90000 - Roster.COMBOS["toxic_blast"]["blast"], "a toxic blast should reach the others too")
	clear.call()
	battle._wish_strike(moss, "shield", _book.read("wet turtle"), 1.0)
	_check(moss.wet == 0 and moss.chill == 0, "a described turtle should leave nothing behind")
	battle._wish_strike(moss, "attack", _book.read("river"), 1.0)
	_check(moss.wet == Roster.MARK_TURNS, "a river should leave them wet")
	# Freezing the same enemy over and over gets harder.
	var froze := 0
	for i in 200:
		clear.call()
		moss.frozen = 2
		moss.wet = 2
		battle._after_hit(moss, ["ice"], battle._find_combo(moss, ["ice"]))
		froze += int(moss.stunned)
	_check(froze > 25 and froze < 80, "the third deep freeze should work about one time in four, got %d of 200" % froze)
	clear.call()
	await get_tree().process_frame

	# Enemies choose at random, but never the same thing three times in a row, never open
	# with their biggest blow, and every move of theirs turns up.
	for id: String in Roster.ENEMIES:
		if not ResourceLoader.exists(Roster.ENEMIES[id]["art"] + "/idle.png"):
			continue
		var foe := Fighter.new()
		foe.setup(id, Roster.ENEMIES[id])
		var turned_up := {}
		var openers := {}
		var orders := {}
		for fight in 60:
			foe.past.clear()
			foe.power = 0
			foe.hp = foe.max_hp if fight % 2 == 0 else int(foe.max_hp * 0.4)
			for turn in 8:
				battle._make_plan(foe)
				turned_up[foe.plan] = true
				if turn == 0:
					openers[foe.plan] = true
				_check(turn < 2 or not (foe.past[0] == foe.plan and foe.past[1] == foe.plan), "%s did %s three times in a row" % [id, foe.plan])
				_check(turn > 0 or foe.plan != "slam", "%s shouldn't open with a big blow" % id)
				foe.past.push_front(foe.plan)
			orders[str(foe.past)] = true
		_check(turned_up.size() == Roster.ENEMIES[id]["moves"].size() and orders.size() > 20, "%s should be unpredictable: %d moves, %d orders in 60 fights" % [id, turned_up.size(), orders.size()])
		_check(not Roster.ENEMIES[id]["moves"].has("slam") or (Roster.ENEMIES[id].has("slam") and Roster.ENEMIES[id].has("tell")), "%s needs numbers and words for its big blow" % id)
		foe.free()
	# What enemies do to the wizard.
	for case: Array in [["venom", "poison"], ["web", "web"], ["hex", "hex"]]:
		moss.plan = case[0]
		dew.stunned = true
		battle.busy = false
		battle.defend()
		await battle.player_turn
		_check(battle.hero.get(case[1]) == Battle.HERO_STATUS_TURNS and battle.hero.statuses().any(func(status: Array) -> bool: return status[0] == case[1]), "%s should leave the wizard with %s" % [case[0], case[1]])
	# A real guard is a nuisance, not a wall.
	for id: String in Roster.ENEMIES:
		var stops: int = Battle.GUARD_BLOCK + int(Roster.ENEMIES[id]["hp"] * 0.06)
		_check(stops <= 11, "%s's guard stops too much: %d" % [id, stops])
	# A curse is on the wish bar, whoever casts spells or not.
	battle.charge = 0.5
	battle._fill_bar(0.2)
	_check(battle.charge == 0.5 and battle.spell_cost(0) == Roster.SPELLS[0]["cost"], "nothing should fill the bar while it's cursed, it's at %.2f" % battle.charge)
	battle.hero.hex = 0
	battle._fill_bar(0.2)
	_check(is_equal_approx(battle.charge, 0.7), "it should fill again afterwards, it's at %.2f" % battle.charge)
	Run.charms.append("cracked")
	battle._fill_bar(0.2)
	_check(is_equal_approx(battle.charge, 0.85), "with the Cracked Staff it should fill 25%% slower, it's at %.2f" % battle.charge)
	Run.charms.erase("cracked")
	battle.charge = 0.0
	for mark in ["poison", "web", "hex"]:
		battle.hero.set(mark, 0)
	# Guarding comes before the player acts, so there's something to decide. It costs the enemy
	# its turn, and the shield is gone again afterwards.
	moss.plan = "guard"
	dew.stunned = true
	await battle._raise_guards()
	var shield := moss.block
	_check(shield > 0 and moss.on_guard and "shield" in battle._hud.words() + BattleStory.text(battle._story.lines[-1]), "a Mossling that guards should have its shield up before you act")
	await battle._raise_guards()
	_check(moss.block == shield, "it should only go up once")
	battle.hero.hp = 60
	moss.hp = 90000
	battle.busy = false
	battle._aim(moss)
	battle.attack()
	await _until(func() -> bool: return moss.block < shield)
	_check(moss.hp > 90000 - Battle.ATTACK_DAMAGE, "the shield should stop some of the blow, %d got through" % (90000 - moss.hp))
	while moss.on_guard:
		await get_tree().process_frame
	_check(moss.block == 0, "the shield should be gone after its turn")
	await battle.player_turn
	_check(battle.hero.hp == 60 and moss.plan != "", "guarding should cost it its attack, got %d HP" % battle.hero.hp)
	clear.call()

	# Defending halves what gets through, and pays off against a big blow.
	battle._hud.show_menu()
	battle.hero.hp = 60
	battle.hero.guarding = true
	battle._hurt_hero(20)
	_check(battle.hero.hp == 50, "defending should halve a blow, got %d left" % battle.hero.hp)
	battle.hero.hp = 60
	battle.charge = 0.0
	battle.mana = 10
	moss.data = moss.data.merged({"slam": 20.0 / Roster.fierce, "tell": "!"})
	moss.plan = "slam"
	dew.stunned = true
	battle.busy = false
	battle.defend()
	await battle.player_turn
	_check(battle.hero.hp >= 48 and battle.hero.hp <= 52 and battle.mana == 10 + Battle.GUARD_MANA + Battle.MANA_PER_TURN and battle.charge >= Battle.CHARGE_BRACED, "bracing against a slam should halve it and fill the bar, got %d HP, %d MP, %.2f" % [battle.hero.hp, battle.mana, battle.charge])
	_check(not battle.hero.guarding, "bracing should end with the turn")
	moss.data = Roster.ENEMIES["mossling"]
	clear.call()

	battle.charge = 0.0
	for foe in battle.enemies:
		foe.max_hp = 500
		foe.hp = 500
	for i in 2:
		_check(battle.charge < Battle.WISH_READY, "one staff hit shouldn't be enough for a wish")
		battle.attack()
		await battle.player_turn
	_check(battle.charge >= Battle.WISH_READY, "two staff hits should be enough for a wish, got %.2f" % battle.charge)
	battle.queue_free()
	await get_tree().process_frame


## Walks random paths. careless: doesn't know the weaknesses. clever: does, and
## looks for campfires when hurt. staff: careless too, but swings the staff until a
## wish is ready, then makes it.
func _play_runs(style: String) -> void:
	Engine.time_scale = _speed
	var wins := 0
	var lost_at := {}
	var fights := 0
	var turns := 0
	var most_wishes := 0
	var boss_wishes := 0
	var battle_wishes := 0
	var battles := 0
	var frames := 0
	var hp_at_boss := 0
	var earned := 0
	var finds := {}
	var bosses := {}
	var by_path := {}
	for run in range(_first_run, _first_run + _runs):
		seed(run)
		Run.start(run)
		if not _perks.is_empty():
			Run.perks.assign(_perks)
			Run.hp = Run.max_hp()
			Run.mana = Run.max_mana()
			Run.gold = int(Run.charm("purse"))
		# Only players who know the game well have paths by now. They play all of them in turn.
		Run.choose_path(Roster.PATHS.keys()[run % Roster.PATHS.size()] if style == "clever" else "")
		if _charm != "":
			Run.charms.append(_charm)
		var walked_path := Run.wish_path
		var won_before := wins
		if style == "freezer":
			Run.spells.assign([9, 1])
		if style == "warder":
			Run.spells.assign([0, 8])
		var wishes := BOT_WISHES.duplicate()
		wishes.shuffle()
		while Run.active:
			var ways: Array = Run.ways()
			var way: int = ways.pick_random()
			if style == "clever":
				for id: int in ways:
					if Run.stops[id]["kind"] == ("camp" if Run.hp < 38 else "loot"):
						way = id
				if Run.gold >= 45 and Run.hp >= 30:
					for id: int in ways:
						if Run.stops.any(func(stop: Dictionary) -> bool: return stop["kind"] == "shop" and _leads_to(Run.stops, id, stop["id"])):
							way = id
				if _groves and Run.charge >= Battle.WISH_READY:
					for id: int in Run.here()["next"]:
						if Run.stops[id].get("barred", false):
							Run.charge = 0.0
							Run.stops[id]["barred"] = false
							way = id
			Run.walk_to(way)
			var stop := Run.here()
			match stop["kind"]:
				"camp":
					if Run.hp < 42:
						Run.heal(MapScreen.CAMP_HEAL + int(Run.charm("camp")))
					else:
						Run.gain_mana(MapScreen.CAMP_MANA)
				"loot":
					_take(Wares.any_item(), style == "clever")
				"shop":
					_go_shopping(style == "clever", finds)
				"grove":
					finds[stop["prize"]] = finds.get(stop["prize"], 0) + 1
					match stop["prize"]:
						"charm":
							if not Wares.choices("charm").is_empty():
								Wares.give({"kind": "charm", "id": Wares.choices("charm").pick_random()})
						"spring":
							Run.extra_hp += MapScreen.SPRING_MAX
							Run.hp += MapScreen.SPRING_MAX
							Run.heal(MapScreen.SPRING_HEAL)
						"altar":
							Run.charge = 1.0
						"rune":
							Run.sharpened.append(Run.spells.pick_random())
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
					_take_turn(battle, wishes, style)
					_check(battle.busy, "an action should block the next one")
				spent += 1
				await get_tree().process_frame
			_check(result[0], "a battle never ended: %s" % [stop["group"]])
			frames += spent
			fights += 1
			if stop["kind"] == "battle":
				battles += 1
				battle_wishes += Run.used_wishes.size() - before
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
				box.buttons.get_child(-1).pressed.emit()
			await get_tree().process_frame
			battle.queue_free()
			await get_tree().process_frame
		var tally: Array = by_path.get_or_add(walked_path, [0, 0])
		tally[0] += wins - won_before
		tally[1] += 1
	print("%s by path: %s" % [style.capitalize(), by_path])
	var boss_fights: int = maxi(wins + int(lost_at.get("boss", 0)), 1)
	print("%s player won %d of %d runs. Lost to: %s. %.1f battles a run, %.1f turns each, about %.1f minutes of battle animations. Wishes in a normal battle: %.1f, most in one: %d, against the boss: %.1f. HP at the boss: %d. Gold a run: %d. Took or bought: %s. Bosses beaten: %s" % [
		style.capitalize(), wins, _runs, lost_at, fights / float(_runs), turns / float(fights), frames * _speed / 60.0 / 60.0 / _runs, battle_wishes / float(maxi(battles, 1)), most_wishes, boss_wishes / float(boss_fights), hp_at_boss / boss_fights, earned / _runs, finds, bosses])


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


func _take_turn(battle: Battle, wishes: Array, style: String) -> void:
	var clever := style == "clever"
	if clever:
		var weak: Array = battle.target.weak
		wishes.sort_custom(func(a: String, b: String) -> bool: return _hits(a, weak) < _hits(b, weak))
	var danger := battle.enemies.any(func(foe: Fighter) -> bool: return foe.alive() and foe.plan == "slam" and not foe.plan_hidden and not foe.stunned)
	var combo_spell := _combo_spell(battle) if clever else -1
	if battle.hero.hp < 22 and battle.items[0] > 0:
		battle.use_item(0)
	elif danger and battle.charge >= Battle.WISH_READY and "shield" not in Run.used_wishes:
		battle.wish("shield")
	elif battle.charge >= Battle.WISH_READY and not wishes.is_empty() and _worth_a_wish(battle, style):
		battle.wish(wishes.pop_back())
	elif style == "staller":
		battle.defend()
	elif style == "freezer" and battle.mana >= battle.spell_cost(1):
		battle.cast(1 if battle.target.wet > 0 else 9)
	elif style == "warder" and battle.mana >= battle.spell_cost(8):
		battle.cast(8)
	elif danger and (randf() < 0.75 if clever else randf() < 0.3):
		battle.defend()
	elif style == "staff":
		battle.attack()
	elif combo_spell >= 0:
		battle.cast(combo_spell)
	elif clever and _best_spell(battle.target) >= 0 and battle.mana >= maxi(9, battle.spell_cost(_best_spell(battle.target))):
		battle.cast(_best_spell(battle.target))
	elif clever and battle.mana >= maxi(16, battle.spell_cost(Run.spells[0])) and "fire" not in battle.target.resist:
		battle.cast(Run.spells[0])
	elif not clever and battle.mana >= 9 and randf() < 0.55:
		var any: int = Run.spells.pick_random()
		if battle.mana >= battle.spell_cost(any):
			battle.cast(any)
		else:
			battle.attack()
	elif battle.mana < 5 and battle.items[1] > 0:
		battle.use_item(1)
	else:
		battle.attack()


## A spell that would set off a combo right now, or -1.
func _combo_spell(battle: Battle) -> int:
	for i in Run.spells:
		if battle.mana >= battle.spell_cost(i) and not battle._find_combo(battle.target, Roster.SPELLS[i]["types"]).is_empty():
			return i
	return -1


## careless wishes as soon as it can, more or less. The others wait for a full bar, unless
## a weakened wish is enough or things look bad.
func _worth_a_wish(battle: Battle, style: String) -> bool:
	if style == "careless":
		return randf() < 0.5
	if battle.charge >= 0.99:
		return style in ["staff", "staller", "freezer", "warder"] or battle.target.hp > 14 or battle._alive().size() > 1
	return battle.hero.hp < 16 or (style == "clever" and battle.target.hp in range(12, 19) and battle._alive().size() == 1)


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
	_start_run(1)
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
			# With this much health, guards and healing would swallow any wish.
			foe.block = 0
			foe.plan = "attack"
		battle.hero.hp = 40
		battle.hero.block = 0
		battle.charge = 1.0
		Run.used_wishes.clear()
		Run.described.clear()
		var text: String = _book.wishes[ids[i]]["words"][0]
		if i % 3 == 0:
			text = ("army of " if i % 2 == 0 else "huge ") + text
		var before: int = battle.enemies[0].hp + battle.enemies[1].hp
		battle.wish(text)
		_check(battle.busy and Run.used_wishes == [ids[i]], "'%s' should be granted as %s, got %s" % [text, ids[i], Run.used_wishes])
		if not battle.busy:
			continue
		await battle.player_turn
		var after: int = battle.enemies[0].hp + battle.enemies[1].hp
		_check(after < before or _book.wishes[ids[i]].get("kind", "attack") in ["heal", "shield", "mana", "fly"], "%s should hurt someone" % ids[i])
		shown += 1
	print("Granted %d wishes" % shown)
	battle.queue_free()
	await get_tree().process_frame


## Picks a choice in the scene the map shows, once there is one.
func _answer(map: MapScreen, index: int) -> void:
	await _until(func() -> bool: return map.scene != null and map.scene.is_asking())
	map.scene.picked.emit(index)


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
	_start_run(map_seed)
	while part > 0 and Run.boss() != ["", "warchief", "widow", "treant"][part] and map_seed < 90:
		map_seed += 1
		_start_run(map_seed)
	if part > 0:
		while Run.here()["col"] < [0, 2, 6, 8][part]:
			Run.walk_to(Run.ways()[0])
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
		Run.start(5 + part)
		var chooser: MapScreen = load("res://scenes/map.tscn").instantiate()
		add_child(chooser)
		await _shot(folder, "paths%d" % part, 0.6)
		chooser.queue_free()
		await get_tree().process_frame
		_start_run(3)
		await _shop_shots(folder, part)
	Run.fight = [["cutthroat", "archer"], ["warchief", "goblin"], ["poisoner", "goblin"], ["treant", "slime"]][part]
	Run.fight_kind = "battle" if part == 0 else "boss"
	Run.charge = 1.0
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	for foe in battle.enemies:
		foe.max_hp = 900
		foe.hp = 900
	if part > 0:
		Progress.show_weaknesses = part > 1
		battle.hero.block = 10
		battle.enemies[0].burn = 2
		battle.enemies[0].poison = 3
		battle.enemies[0].stunned = part == 3
		battle.enemies[0].plan = ["attack", "slam", "web", "heal"][part]
		battle.enemies[0].plan_hidden = false
		battle.enemies[1].poison = 1
		battle.enemies[1].stunned = part == 1
		battle.enemies[1].plan = "guard"
		battle.enemies[1].wet = 2
		battle.hero.guarding = true
		battle._aim(battle.target)
		battle._hud.peek.queue_redraw()
		if part == 1:
			battle.charge = 0.6
			Run.described.assign(["fire"])
			battle._refresh()
			battle._hud.show_menu()
	await _shot(folder, "battle%d" % part, 0.2)
	battle._hud.wish_box.open()
	battle._hud.wish_box.set_text(["a giant puma", "flaming turtle", "corsair", "arcane"][part])
	await _shot(folder, "typing%d" % part, 0.3)
	battle._hud.wish_box.close()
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
	_start_run(3)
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
	Run.spells.append_array([9, 10, 11])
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
