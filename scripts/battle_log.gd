class_name BattleLog
extends RefCounted
## A diary to read when tuning the game. For every battle: what enemies hinted at and did,
## what the player did, how long they thought about it, and every number that floated up.
## For the rest of a run: where they went, and what they chose from.
## Only kept when the game runs from Godot itself, never in a build for phones.

## Once it's longer than this, it moves to a second file and starts again.
const MAX_SIZE := 400000

static var path := "user://battles.log"
## Tests turn off saving, and the log with it. The test of the log turns it back on.
static var testing := false

var on: bool = testing or (Progress.DEVELOPER and Progress.saving and OS.has_feature("editor"))

var _lines: Array[String] = []
var _names := {}
var _turns := 0
## The last wish wasn't understood, which doesn't use up the turn.
var _same_turn := false
var _began := 0
var _turn_began := 0
var _hp := 0
var _mana := 0


func start(battle: Battle) -> void:
	if not on:
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file and file.get_length() > MAX_SIZE:
		file.close()
		DirAccess.rename_absolute(path, path + ".old")
	var met := {}
	for foe in battle.enemies:
		met[foe.title] = met.get(foe.title, 0) + 1
		_names[foe] = foe.title if met[foe.title] == 1 else "%s %d" % [foe.title, met[foe.title]]
	_began = Time.get_ticks_msec()
	_hp = battle.hero.hp
	_mana = battle.mana
	var bag: Array = range(Roster.ITEMS.size()).filter(func(i: int) -> bool: return battle.items[i] > 0).map(func(i: int) -> String: return "%d %s" % [battle.items[i], Roster.ITEMS[i]["title"]])
	_lines.append("\n=== %s  %s at stop %d of world %d: %s" % [Time.get_datetime_string_from_system(false, true), Run.fight_kind, Run.here()["col"], Run.world, ", ".join(_names.values())])
	_lines.append("Path: %s. Spells: %s. Bag: %s. Charms: %s. Gold: %d. Wishes made: %d. Map: %d.%s" % [
		Run.wish_path, _list(Run.spells.map(func(i: int) -> String: return Roster.SPELLS[i]["title"])), _list(bag),
		_list(Run.charms.map(func(id: String) -> String: return Roster.CHARMS[id]["title"])), Run.gold, Run.used_wishes.size(), Run.map_seed,
		" The eye shows weaknesses." if Progress.show_weaknesses else ""])


## How things stand when the player gets to choose, with each enemy's hint and real plan.
func turn(battle: Battle) -> void:
	if not on:
		return
	_turns += int(not _same_turn)
	_same_turn = false
	var foes := battle.enemies.filter(func(foe: Fighter) -> bool: return foe.alive()).map(func(foe: Fighter) -> String:
		var hint: String = "?" if foe.plan_hidden else str(Roster.MOVES[foe.plan]["plan"])
		return "%s %d/%d%s %s" % [_names[foe], foe.hp, foe.max_hp, _marks(foe), "can't move" if foe.stunned else "hints %s, plans %s" % [hint, foe.plan]])
	_lines.append("Turn %d. Wizard %d HP, %d MP, wish %d%%%s. %s" % [_turns, battle.hero.hp, battle.mana, roundi(battle.charge * 100), _marks(battle.hero), "; ".join(foes)])
	_turn_began = Time.get_ticks_msec()
	_write()


## What the player chose, from the names battle.gd uses for actions.
func act(battle: Battle, action: String) -> void:
	if not on:
		return
	var what := action.capitalize()
	var aimed := action in ["attack", "wish"]
	if action.begins_with("spell"):
		var spell: Dictionary = Roster.SPELLS[int(action.trim_prefix("spell"))]
		what = spell["title"]
		aimed = not spell.get("all", false) and not spell.has("shield")
	elif action.begins_with("item"):
		what = Roster.ITEMS[int(action.trim_prefix("item"))]["title"]
	_lines.append("  You after %s: %s%s" % [_seconds(_turn_began), what, " at " + str(_names[battle.target]) if aimed else ""])


## The wish itself, once the player has made one.
func wish(text: String, idea: Dictionary, full: float) -> void:
	add("\"%s\" is %s, %s %s, %d-%d x%.2f%s, %s, %d%% of its power" % [text, idea["id"], WishBox.RANKS[idea["rank"]].to_lower(), idea["kind"], idea["hits"][0], idea["hits"][1], idea["power"],
		" to all" if idea["all"] else "", _list(idea["types"]), roundi(full * 100)])


func misunderstood(text: String) -> void:
	if on:
		_lines.append("  You after %s: Wish \"%s\", which the book doesn't know" % [_seconds(_turn_began), text])
		_same_turn = true


func enemy(foe: Fighter, what: String) -> void:
	if on:
		_lines.append("  %s: %s" % [_names[foe], what])


## Anything that floated up over someone, such as damage. "!" means it hit a weakness.
func saw(who: Fighter, text: String) -> void:
	add("%s %s" % ["Wizard" if who.is_hero else str(_names.get(who, "?")), text])


## Adds to whatever happened last.
func add(text: String) -> void:
	if on and not _lines.is_empty():
		_lines[-1] += " | " + text


func finish(battle: Battle) -> void:
	if not on:
		return
	_lines.append("%s in %d turns and %s. HP %d to %d, MP %d to %d, wish %d%%." % ["WON" if battle.hero.alive() else "LOST", _turns, _seconds(_began), _hp, battle.hero.hp, _mana, battle.mana, roundi(battle.charge * 100)])
	_write()


## Anything outside a battle, such as a choice or a step on the map.
func note(text: String) -> void:
	if on:
		_lines.append(text.replace("\n", " "))
		_write()

func _marks(who: Fighter) -> String:
	var found := who.statuses().map(func(status: Array) -> String: return "%s %d" % status)
	return "" if found.is_empty() else " (%s)" % ", ".join(found)


func _list(things: Array) -> String:
	return "none" if things.is_empty() else ", ".join(things)


func _seconds(since: int) -> String:
	return "%.0f s" % ((Time.get_ticks_msec() - since) / 1000.0)


## Lines wait for the next try if the file can't be opened right now.
func _write() -> void:
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file:
		file.seek_end()
		file.store_string("\n".join(_lines) + "\n")
		_lines.clear()
