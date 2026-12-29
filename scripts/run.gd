extends Node
## One run: what the wizard carries, which world they're in, that world's map, and
## where they are on it. A run goes through one world after another, and everything
## the wizard carries comes along. It's saved after every stop, so closing the game
## never loses a run.

## Raise this whenever what's saved changes. Older saves are then ignored.
const VERSION := 3
const MAX_MANA := Roster.MAX_MANA
## How many single-use items fit in the bag, whatever they are.
const MAX_ITEMS := 3
const MAX_SPELLS := 4
const MAX_CHARMS := 5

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
## Charms found this run, by id.
var charms: Array[String] = []
## Wishes already granted this run, by id.
var used_wishes: Array[String] = []
## Which world this is, counting from 1.
var world := 1
## The world's map, made by RunMap. Each stop's id is its place in this list.
var stops: Array = []
## Shops use this too, so leaving the game and coming back never changes their wares.
var map_seed := 0
var at := 0
var walked: Array[int] = []
var seen_events: Array[String] = []
## The enemies of the battle being fought, and what kind of stop it is.
var fight: Array = []
var fight_kind := ""
## Shown when the map opens, such as what a battle gave you.
var news := ""
## Tests turn this off to play without saving or changing screens.
var live := true


func start(new_seed := randi()) -> void:
	active = true
	hp = Roster.HERO["hp"]
	mana = MAX_MANA
	charge = 0.0
	items.assign(Roster.ITEMS.map(func(item: Dictionary) -> int: return item["count"]))
	gold = 0
	spells.assign(Roster.FIRST_SPELLS)
	charms.clear()
	used_wishes.clear()
	seen_events.clear()
	map_seed = new_seed
	enter_world(1)
	news = ""
	save_run()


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


func walk_to(id: int) -> void:
	at = id
	walked.append(id)


func heal(amount: int) -> int:
	var before := hp
	hp = clampi(hp + amount, 1, Roster.HERO["hp"])
	return hp - before


func gain_mana(amount: int) -> void:
	mana = clampi(mana + amount, 0, MAX_MANA)


## Adds up what the charms do in one way, such as "shield". 0 when none do.
func charm(effect: String) -> float:
	var total := 0.0
	for id in charms:
		total += float(Roster.CHARMS[id].get(effect, 0.0))
	return total


## Pays out the gold for a won battle and returns how much it was.
func win_gold() -> int:
	var amounts: Array = Roster.GOLD[Roster.level_of(fight_kind, here()["col"])]
	var won := roundi(randi_range(amounts[0], amounts[1]) * (1.0 + charm("gold")))
	gold += won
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
		end()
	if active:
		save_run()
	if live:
		get_tree().change_scene_to_file("res://scenes/map.tscn" if active else "res://scenes/main.tscn")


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
			"version": VERSION, "hp": hp, "mana": mana, "charge": charge, "items": items, "used": used_wishes,
			"gold": gold, "spells": spells, "charms": charms, "seed": map_seed, "world": world,
			"stops": stops, "at": at, "walked": walked, "events": seen_events, "news": news,
		})


## Picks up a saved run. Returns false when there isn't one.
func load_run() -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	var data: Variant = file.get_var() if file else null
	if not data is Dictionary or data.get("version", 0) != VERSION:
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
	stops = data["stops"]
	at = data["at"]
	walked.assign(data["walked"])
	seen_events.assign(data["events"])
	news = data["news"]
	active = true
	return true
