extends Node
## What the player keeps between runs: wishes and weaknesses they've discovered.

## Shows the developer's buttons, such as the one that gives away weaknesses. Turn this
## off before the game goes to anyone else.
const DEVELOPER := true
const PATH := "user://progress.json"
const MAX_UNKNOWN := 200

var wishes: Array = []
var weaknesses := {}
## Statuses that turned out not to work on an enemy.
var immunities := {}
var combos: Array = []
## Everyone the wizard has fought, for the Wizard Book.
var met: Array = []
## Things done that are remembered for good, from Roster.DEEDS.
var deeds: Array = []
## How many worlds have been saved.
var wins := 0
## How it went with each boss, by id: how often the wizard won and lost, and "last", which of
## the two it was last time. Bosses remember it, see voices.gd.
var bosses := {}
## Wishes the book didn't understand. Kept on this device so new words can be
## added to data/wishes.json later.
var unknown: Array = []
## From 0 to 1.
var music_volume := 1.0
var sound_volume := 1.0
var shake_on := true
## Tips already shown, by id. Each is shown once.
var tips: Array = []
## Whether they've seen how the story begins.
var seen_opening := false
## Chosen in the Sanctum: the wish path that's always offered, or empty, and the robes.
var favorite := ""
var robes := "midnight"
## The perks the next run starts with, from Roster.PERKS.
var perks: Array = []
## The developer's button: battles show every weakness, without counting it as found.
var show_weaknesses := false
## Tests turn this off so they never touch the player's real save.
var saving := true


func _ready() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if data is Dictionary:
		wishes = data.get("wishes", [])
		weaknesses = data.get("weaknesses", {})
		immunities = data.get("immunities", {})
		combos = data.get("combos", [])
		deeds = data.get("deeds", [])
		wins = int(data.get("wins", 0))
		bosses = data.get("bosses", {})
		unknown = data.get("unknown", [])
		met = data.get("met", [])
		# Older versions only kept what was found out about them.
		meet(weaknesses.keys() + immunities.keys() + bosses.keys())
		# Older versions could only turn everything off.
		var before := 1.0 if data.get("sound_on", true) else 0.0
		music_volume = data.get("music_volume", before)
		sound_volume = data.get("sound_volume", before)
		shake_on = data.get("shake_on", true)
		tips = data.get("tips", [])
		seen_opening = data.get("seen_opening", false)
		favorite = data.get("favorite", "")
		robes = data.get("robes", "midnight")
		perks = data.get("perks", [])
		show_weaknesses = DEVELOPER and data.get("show_weaknesses", false)


## Returns true the first time a wish is made.
func discover_wish(id: String) -> bool:
	if id in wishes:
		return false
	wishes.append(id)
	_save()
	return true


## Returns true the first time an enemy's weakness is found.
func discover_weakness(enemy: String, type: String) -> bool:
	var known: Array = weaknesses.get_or_add(enemy, [])
	if type in known:
		return false
	known.append(type)
	_save()
	return true


func meet(who: Array) -> void:
	var fresh := false
	for enemy: String in who:
		if enemy not in met:
			met.append(enemy)
			fresh = true
	if fresh:
		_save()


func discover_immunity(enemy: String, status: String) -> void:
	var known: Array = immunities.get_or_add(enemy, [])
	if status not in known:
		known.append(status)
		_save()


## Returns true the first time a deed is done.
func earn(id: String) -> bool:
	if id in deeds or not Roster.DEEDS.has(id):
		return false
	deeds.append(id)
	_save()
	return true


## Adds up what the deeds give for good, such as "mana".
func gift(what: String) -> int:
	var total := 0
	for id: String in deeds:
		total += int(Roster.DEEDS.get(id, {}).get(what, 0))
	return total


## Called when a battle with a boss is over.
func meet_boss(id: String, won: bool) -> void:
	var past: Dictionary = bosses.get_or_add(id, {"won": 0, "lost": 0, "last": ""})
	past["last"] = "won" if won else "lost"
	past[past["last"]] = int(past[past["last"]]) + 1
	_save()


func count_win() -> void:
	wins += 1
	_save()


## How far a wish path is from opening, as [done, needed].
func path_progress(id: String) -> Array:
	var needs: Dictionary = Roster.PATHS[id].get("needs", {})
	if needs.has("wins"):
		return [mini(wins, needs["wins"]), needs["wins"]]
	if not needs.has("count"):
		return [0, 0]
	var done := wishes.size()
	if needs.has("types") or needs.has("creatures"):
		var book := WishBook.shared().wishes
		done = wishes.filter(func(wish: String) -> bool:
			if not book.has(wish):
				return false
			return book[wish].get("style", "") == "summon" if needs.has("creatures") else book[wish]["types"].any(func(type: String) -> bool: return type in needs["types"])).size()
	return [mini(done, needs["count"]), needs["count"]]


## The wish paths the player can be dealt.
func open_paths() -> Array:
	return Roster.PATHS.keys().filter(func(id: String) -> bool: return path_progress(id)[0] >= path_progress(id)[1])


## How far a perk is from opening, as [done, needed].
func perk_progress(id: String) -> Array:
	var needs: Dictionary = Roster.PERKS[id]["needs"]
	var what: String = needs.keys()[0]
	var done := 0
	match what:
		"met":
			done = met.size()
		"wishes":
			done = wishes.size()
		"combos":
			done = combos.size()
		"bosses":
			done = bosses.values().filter(func(past: Dictionary) -> bool: return int(past["won"]) > 0).size()
	return [mini(done, needs[what]), needs[what]]


func open_perks() -> Array:
	return Roster.PERKS.keys().filter(func(id: String) -> bool: return perk_progress(id)[0] >= perk_progress(id)[1])


## Returns true the first time a combo goes off.
func discover_combo(id: String) -> bool:
	if id in combos:
		return false
	combos.append(id)
	_save()
	return true


func set_music(amount: float) -> void:
	music_volume = amount
	Sounds.set_volumes()
	_save()


func set_sounds(amount: float) -> void:
	sound_volume = amount
	Sounds.set_volumes()
	_save()


func set_shake(on: bool) -> void:
	shake_on = on
	_save()


## Returns true the first time a tip comes up.
func first_time(tip: String) -> bool:
	if tip in tips:
		return false
	tips.append(tip)
	_save()
	return true


func see_opening() -> void:
	seen_opening = true
	_save()


func set_favorite(id: String) -> void:
	favorite = id
	_save()


func wear(id: String) -> void:
	robes = id
	_save()


## Equips a perk, or takes it off. Returns false when it isn't open or there's no room.
func equip(id: String, on: bool) -> bool:
	if on and (id in perks or id not in open_perks() or perks.size() >= Roster.MAX_PERKS):
		return false
	if on:
		perks.append(id)
	else:
		perks.erase(id)
	_save()
	return true


func set_show_weaknesses(on: bool) -> void:
	show_weaknesses = on
	_save()


func note_unknown(text: String) -> void:
	if text not in unknown and unknown.size() < MAX_UNKNOWN:
		unknown.append(text)
		_save()


func _save() -> void:
	if not saving:
		return
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"wishes": wishes, "weaknesses": weaknesses, "immunities": immunities, "combos": combos, "met": met, "deeds": deeds, "wins": wins, "bosses": bosses, "unknown": unknown, "music_volume": music_volume, "sound_volume": sound_volume, "shake_on": shake_on, "tips": tips, "seen_opening": seen_opening, "favorite": favorite, "robes": robes, "perks": perks, "show_weaknesses": show_weaknesses}))
