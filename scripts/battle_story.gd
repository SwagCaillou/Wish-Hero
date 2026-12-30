class_name BattleStory
extends RefCounted
## Tells a battle in plain words, one short line for everything anyone does and what came of
## it. The lines about this round stand above the battle until the player acts again, and the
## scroll button opens all of them. (BattleLog is something else: a diary for the developer.)

signal changed

const YOU := Color("b4dcff")
const FOE := Color("ffc0ae")
const NEWS := Color("ffd83c")
const DANGER := Color("ff9a3c")
## How many lines fit above the battle: what the wizard did, two enemies, and two guards.
const SHOWN := 5

## Every line so far: {"turn", "color", "words", "hits": [[who, amount, weak]], "gains", "notes", "missed"}.
var lines: Array[Dictionary] = []
var turn := 0
## Where the lines about this round begin.
var _from := 0
var _stirred := false


## The player acts: a new round begins, and the last one makes room for it.
func you(words: String) -> void:
	_from = lines.size()
	_begin(words, YOU)


func foe(words: String) -> void:
	_begin(words, FOE)


## Something worth knowing, on a line of its own. quiet: only for the battle log.
func news(words: String, color := NEWS, quiet := false) -> void:
	_begin(words, color)
	lines[-1]["quiet"] = quiet


## Damage to someone, as part of whatever happened last. 0 means all of it was stopped.
func hit(who: Fighter, amount: int, weak := false) -> void:
	_last()["hits"].append([who, amount, weak])
	_stir()


## Something gained, such as "+28 HP".
func gain(what: String) -> void:
	_last()["gains"].append(what)
	_stir()


## A short sentence about what else happened, said once.
func note(sentence: String) -> void:
	if sentence not in _last()["notes"]:
		_last()["notes"].append(sentence)
		_stir()


## Nobody was there to be hit.
func miss() -> void:
	_last()["missed"] = true
	_stir()


## This round, as [words, color].
func recent() -> Array:
	var loud := lines.slice(_from).filter(func(line: Dictionary) -> bool: return not line.get("quiet", false))
	return loud.slice(maxi(loud.size() - SHOWN, 0)).map(func(line: Dictionary) -> Array: return [text(line), line["color"]])


static func text(line: Dictionary) -> String:
	var said: String = line["words"]
	var results: Array[String] = []
	var amounts := {}
	for one: Array in line["hits"]:
		amounts.get_or_add(one[0], []).append("blocked" if one[1] == 0 else "%d%s" % [one[1], "!" if one[2] else ""])
	for who: Fighter in amounts:
		var many: String = " + ".join(amounts[who])
		# Who was hit goes without saying when the line names them already.
		if amounts.size() == 1 and (who.is_hero or who.title in said):
			results.append(many if many == "blocked" else many.trim_suffix("!") + " damage" + ("!" if many.ends_with("!") else ""))
		else:
			results.append("%s %s" % ["you" if who.is_hero else who.title, many])
	results.append_array(line["gains"])
	if not results.is_empty():
		said += ": " + ", ".join(results)
	if line["missed"]:
		said += ", but you're out of reach"
	if said[-1] not in ".!?":
		said += "."
	return " ".join([said] + line["notes"])


func _begin(words: String, color: Color) -> void:
	lines.append({"turn": turn, "color": color, "words": words, "hits": [], "gains": [], "notes": [], "missed": false})
	_stir()


## Tells whoever is listening, once for everything that happens at the same moment.
func _stir() -> void:
	if not _stirred:
		_stirred = true
		(func() -> void:
			_stirred = false
			changed.emit()).call_deferred()


func _last() -> Dictionary:
	if lines.is_empty():
		_begin("", YOU)
	return lines[-1]