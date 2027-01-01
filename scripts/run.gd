extends Node
## One run: what the wizard carries, which world they're in, that world's map, and
## where they are on it. A run goes through one world after another, and everything
## the wizard carries comes along. It's saved after every stop, so closing the game
## never loses a run.

## Raise this whenever what's saved changes. Saves older than OLDEST are ignored; the ones in
## between are filled in, see load_run.
const VERSION := 11
const OLDEST := 7
const MAX_MANA := Roster.MAX_MANA
## How many single-use items fit in the bag, whatever they are.
const MAX_ITEMS := 3
const MAX_SPELLS := 4
const MAX_CHARMS := 5
## How much harder a spell hits once the runes have sharpened it.
const SHARPENED := 1.5

## Tests use another file, so they never touch a real run.
var path := "user://run.save"
var active := false
var hp := 0
var mana := 0
var charge := 0.0
var gold := 0
## How many of each of Roster.ITEMS.
var items: Array[int] = []
## Known spells, as places in Roster.SPELLS.
var spells: Array[int] = []
## The ones among them that were made stronger, and maximum health on top of the usual. Both
## come from hidden groves, see MapScreen.
var sharpened: Array[int] = []
var extra_hp := 0
## Charms found this run, by id.
var charms: Array[String] = []
## The perks this run began with. Changing them in the Sanctum counts from the next one.
var perks: Array[String] = []
## The wish path for this run, from Roster.PATHS, or empty. path_asked: the player has had
## the choice, if there was one.
var wish_path := ""
var path_asked := false
## Wishes already granted this run, by id.
var used_wishes: Array[String] = []
## Kinds of describing words used this run, such as "fire" for "flaming".
var described: Array[String] = []
## Which world this is, counting from 1.
var world := 1
## The world's map, made by RunMap. Each stop's id is its place in this list.
var stops: Array = []
## Shops use this too, so leaving the game and coming back never changes their wares.
var map_seed := 0
var at := 0
var walked: Array[int] = []
var seen_events: Array[String] = []
## What enemies have said in this run, so nobody says it again.
var said: Array[String] = []
## The enemies of the battle being fought, and what kind of stop it is.
var fight: Array = []
var fight_kind := ""
## The last world whose map the player has been shown from end to end.
var toured := 0
## What happened so far, for the end of the run. best_by: what dealt the best hit. by: who
## ended it. before: how far each wish path was when the run began.
var tally := {}
## How the last run ended: "won", "lost" or "gave_up".
var ending := ""
## Shown when the map opens, such as what a battle gave you.
var news := ""
## Tests turn this off to play without saving or changing screens.
var live := true


func start(new_seed := randi()) -> void:
	active = true
	extra_hp = 0
	sharpened.clear()
	charms.clear()
	wish_path = ""
	perks.assign(Progress.perks.filter(func(id: String) -> bool: return id in Progress.open_perks()).slice(0, Roster.MAX_PERKS))
	hp = max_hp()
	mana = max_mana()
	charge = 0.0
	items.assign(Roster.ITEMS.map(func(item: Dictionary) -> int: return item["count"]))
	gold = int(charm("purse"))
	spells.assign(Roster.FIRST_SPELLS)
	path_asked = false
	used_wishes.clear()
	described.clear()
	seen_events.clear()
	said.clear()
	tally = _fresh_tally()
	ending = ""
	map_seed = new_seed
	toured = 0
	enter_world(1)
	news = ""
	save_run()


func _fresh_tally() -> Dictionary:
	var fresh := {"seconds": 0.0, "turns": 0, "beaten": 0, "new_wishes": 0, "best": 0, "best_by": "", "gold": 0, "by": "", "before": {}}
	for id: String in Roster.PATHS:
		fresh["before"][id] = Progress.path_progress(id)[0]
	return fresh


## Starts a world's map from the beginning. What the wizard carries stays.
func enter_world(number: int) -> void:
	world = number
	stops = RunMap.generate(map_seed + (world - 1) * 7919)
	at = 0
	walked.assign([0])


## The id of the boss waiting at the end of this world.
func boss() -> String:
	return stops.back()["group"][0]


func item_count() -> int:
	return items.reduce(func(sum: int, n: int) -> int: return sum + n, 0)


func here() -> Dictionary:
	return stops[at]


## How many stops this world has, the boss included. Maps can be longer in older runs.
func length() -> int:
	return stops.back()["col"]


## Where the wizard can walk from here. A tree may bar the rest.
func ways() -> Array:
	return here()["next"].filter(func(id: int) -> bool: return not stops[id].get("barred", false))


func walk_to(id: int) -> void:
	at = id
	walked.append(id)


func heal(amount: int) -> int:
	var before := hp
	if amount > 0:
		amount = roundi(amount * (1.0 + charm("heal")))
	hp = clampi(hp + amount, 1, max_hp())
	return hp - before


func max_hp() -> int:
	return Roster.HERO["hp"] + extra_hp + int(charm("max_hp"))


## How hard a spell hits, compared to the usual.
func force(spell: int) -> float:
	return SHARPENED if spell in sharpened else 1.0


func gain_mana(amount: int) -> void:
	mana = clampi(mana + amount, 0, max_mana())


## The most mana the wizard can hold, with what their deeds have added for good.
func max_mana() -> int:
	return MAX_MANA + Progress.gift("mana") + int(charm("max_mana"))


## Up to three of the unlocked paths to choose from, with the favorite always first, so that
## unlocking more never makes it rarer. The others are the same every time for the same run, so
## closing the game doesn't deal new ones.
func path_choices() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed + 77
	var open := Progress.open_paths()
	var dealt := []
	if Progress.favorite in open:
		open.erase(Progress.favorite)
		dealt.append(Progress.favorite)
	while dealt.size() < 3 and not open.is_empty():
		dealt.append(open.pop_at(rng.randi() % open.size()))
	return dealt


## An empty id goes without one.
func choose_path(id: String) -> void:
	path_asked = true
	wish_path = id
	spells.assign([Roster.PATHS.get(id, {}).get("spell", Roster.FIRST_SPELLS[0])])
	save_run()


## Adds up what the charms, the perks and the wish path do in one way, such as "shield". 0 when none do.
func charm(effect: String) -> float:
	var total := float(Roster.PATHS[wish_path].get(effect, 0.0)) if wish_path != "" else 0.0
	for id in charms:
		total += float(Roster.CHARMS[id].get(effect, 0.0))
	for id in perks:
		total += float(Roster.PERKS.get(id, {}).get(effect, 0.0))
	return total


## Pays out the gold for a won battle and returns how much it was.
func win_gold() -> int:
	var amounts: Array = Roster.GOLD[Roster.level_of(fight_kind, here()["col"])]
	var won := roundi(randi_range(amounts[0], amounts[1]) * (1.0 + charm("gold")))
	gold += won
	tally["gold"] += won
	return won


## Returns false, and takes nothing, when there isn't enough gold.
func pay(price: int) -> bool:
	if gold < price:
		return false
	gold -= price
	return true


func begin_fight(stop: Dictionary) -> void:
	fight = stop["group"]
	fight_kind = stop["kind"]
	if live:
		get_tree().change_scene_to_file("res://scenes/battle.tscn")


## Called when the player leaves a finished battle.
func finish_fight(won: bool) -> void:
	if won and fight_kind == "boss" and world < Roster.WORLDS.size():
		enter_world(world + 1)
	elif not won or fight_kind == "boss":
		ending = "won" if won else "lost"
		end()
	if active:
		save_run()
	if live:
		get_tree().change_scene_to_file("res://scenes/map.tscn" if active else "res://scenes/end.tscn")


## The player has had enough of this one.
func give_up() -> void:
	ending = "gave_up"
	end()
	if live:
		get_tree().change_scene_to_file("res://scenes/end.tscn")


## Counts the time played, whatever speed the game runs at. Not while it's paused.
func _process(delta: float) -> void:
	if active:
		tally["seconds"] += delta / Engine.time_scale


## Remembers the hardest hit of the run.
func note_hit(damage: int, by: String) -> void:
	if damage > tally["best"]:
		tally["best"] = damage
		tally["best_by"] = by


func end() -> void:
	active = false
	if live and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func save_run() -> void:
	if not live:
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_var({
			"version": VERSION, "hp": hp, "mana": mana, "charge": charge, "items": items, "used": used_wishes, "described": described, "path": wish_path,
			"gold": gold, "spells": spells, "charms": charms, "seed": map_seed, "world": world,
			"extra_hp": extra_hp, "sharpened": sharpened, "said": said, "perks": perks,
			"stops": stops, "at": at, "walked": walked, "events": seen_events, "news": news, "toured": toured, "path_asked": path_asked, "tally": tally,
		})


## Picks up a saved run. Returns false when there isn't one.
func load_run() -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	var data: Variant = file.get_var() if file else null
	if not data is Dictionary or data.get("version", 0) < OLDEST or data["version"] > VERSION:
		return false
	hp = data["hp"]
	mana = data["mana"]
	charge = data["charge"]
	items.assign(data["items"])
	gold = data["gold"]
	spells.assign(data["spells"])
	charms.assign(data["charms"])
	map_seed = data["seed"]
	world = data["world"]
	used_wishes.assign(data["used"])
	described.assign(data["described"])
	wish_path = data["path"]
	stops = data["stops"]
	at = data["at"]
	walked.assign(data["walked"])
	seen_events.assign(data["events"])
	news = data["news"]
	# Version 7 knew nothing of these.
	toured = data.get("toured", world)
	path_asked = data.get("path_asked", true)
	tally = data.get("tally", _fresh_tally())
	# Nor did version 8 of these. A tree used to stand in place of a stop, with nothing behind it.
	extra_hp = data.get("extra_hp", 0)
	sharpened.assign(data.get("sharpened", []))
	# Version 9 didn't remember what was said.
	said.assign(data.get("said", []))
	# Nor version 10 of perks.
	perks.assign(data.get("perks", []))
	for stop: Dictionary in stops:
		if stop["kind"] == "blocked":
			stop.merge({"kind": "grove", "barred": true, "prize": RunMap.PRIZES[posmod(map_seed + int(stop["id"]), RunMap.PRIZES.size())]}, true)
	active = true
	return true
