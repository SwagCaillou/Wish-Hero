extends Node
## Takes pictures of the numbers and words over whoever is hit: -- --out=FOLDER --only=treant,widow,warchief,brute,pair
## Each gets a few hits: what a spell does the first time, a combo, and a great hit from a wish.
## With menus in the list: the plan, the names and what they say instead. --phone keeps a phone's margins free.

const GROUPS := {"treant": ["treant", "mossling"], "widow": ["widow", "weaver"], "warchief": ["warchief", "goblin"], "brute": ["brute"], "pair": ["wolf", "hexer"]}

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
	Progress.tips = TipNote.TIPS.keys()
	Run.live = false
	Run.path = "user://film_%d.save" % OS.get_process_id()
	for group: String in GROUPS:
		if not _only.is_empty() and group not in _only:
			continue
		if GROUPS[group].all(func(id: String) -> bool: return ResourceLoader.exists(Roster.ENEMIES[id]["art"] + "/idle.png")):
			await _hits(group)
		else:
			print("%s isn't in this version, because its art may not be shared" % group)
	get_tree().quit()


func _hits(group: String) -> void:
	seed(5)
	Progress.weaknesses = {}
	Run.start(3)
	Run.path_asked = true
	Run.toured = 1
	Run.fight = GROUPS[group]
	Run.fight_kind = "battle"
	Run.spells.assign([0, 1, 2, 11])
	Run.items.assign([1, 0, 0])
	Run.charms.assign(["ember"])
	Run.charge = 0.6
	Run.mana = 30
	var battle: Battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)
	await battle.player_turn
	var foe := battle.enemies[0]
	if "menus" in _only:
		Progress.weaknesses = {foe.id: ["fire", "sharp"]}
		foe.plan = "slam"
		foe.plan_hidden = false
		battle._start_player_turn()
		await _shot(group + "_turn", 0.6)
		battle._on_chosen("spell", 0)
		await _shot(group + "_target", 0.6)
		battle._on_went_back()
		battle._hud.show_menu("spells")
		await _shot(group + "_spells", 0.6)
		battle._hud.show_menu()
		battle._said.clear()
		battle._speak(foe, "meet")
		await _shot(group + "_speech", 1.8)
		battle.queue_free()
		await get_tree().process_frame
		return
	for other in battle.enemies:
		other.max_hp = 200
		other.hp = 200
		other.stunned = false
	# The spell that does the most at once to this one.
	foe.wet = 3
	var spell: int = {"treant": 0, "widow": 1, "warchief": 2, "brute": 1, "pair": 0}[group]
	await _hit(battle, foe, group + "_spell", battle.cast.bind(spell))
	foe.wet = 3
	await _hit(battle, foe, group + "_combo", battle.cast.bind(2))
	await _hit(battle, foe, group + "_great", func() -> void:
		battle._begin("wish")
		battle._story.you("You wish: \"army of scythes\"")
		battle._strike(foe, 38, ["sharp"], false, true)
		battle._afflict(foe, "burn", 1.0)
		battle._afflict(foe, "stun", 1.0))
	battle.queue_free()
	await get_tree().process_frame


## Hits, then takes two pictures: as the number appears, and when it has risen.
func _hit(battle: Battle, foe: Fighter, title: String, how: Callable) -> void:
	battle.busy = false
	battle.mana = 30
	foe.block = 0
	foe.on_guard = false
	battle.target = foe
	var before := foe.hp
	how.call()
	while foe.hp == before:
		await get_tree().process_frame
	await _shot(title + "_a", 0.12)
	await _shot(title + "_b", 0.7)
	# Everyone else waits for the next picture.
	if title.ends_with("_great"):
		return
	for other in battle.enemies:
		other.stunned = true
	await battle.player_turn


func _shot(title: String, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, title])
