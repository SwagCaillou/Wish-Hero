class_name WishBook
extends RefCounted
## Turns whatever the player types into something the battle can use, and
## finishes words that are nearly typed.
## The words live in data/wishes.json, so new wishes need no code.

const PATH := "res://data/wishes.json"
## Words the book doesn't have, listed under the closest one it does.
const SIMILAR := "res://data/similar.json"
## How alike a misspelled word must be to count, from 0 to 1.
const CLOSE_ENOUGH := 0.66
## How much of a word may still be missing for the book to finish it. Anything more
## would give away wishes the player should find themselves.
const MISSING := 0.25

var wishes: Dictionary
## Describing word -> what it does.
var modifiers := {}
var _ignored := {}
var _joiners := {}
## Modern and silly things that do not belong in this world.
var _not_here := {}
var _words_in := RegEx.create_from_string("[A-Za-z0-9'\u2019]+")
var _stretched := RegEx.create_from_string("([a-z])\\1{2,}")
var _word_to_wish := {}
var _similar := {}
## Every wish word and describing word, best first within each wish.
var _all_words: Array[String] = []
## The color each type gives a picture, taken from its describing words.
var _type_tint := {}
## Words in the longest phrase, such as "pie in the face".
var _longest := 1


static var _shared: WishBook


## One book for anyone who only wants to look something up.
static func shared() -> WishBook:
	if _shared == null:
		_shared = WishBook.new()
	return _shared


func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	wishes = data["wishes"]
	for word in _list(data["ignore"]):
		_ignored[word] = true
	for word in _list(data["joiners"]):
		_joiners[word] = true
	for word in _list(data["not_here"]):
		_not_here[word] = true
	for id: String in wishes:
		wishes[id]["words"] = _list(wishes[id]["words"])
		for word: String in wishes[id]["words"]:
			_word_to_wish[word] = id
			_add_word(word)
	for mod: Dictionary in data["modifiers"]:
		# Describing words with the same key are the same kind: "flaming" and "fiery" are
		# both "fire". Colors and the like have none, because they change nothing.
		mod["key"] = mod.get("type", _list(mod["words"])[0] if mod.get("power", 1.0) != 1.0 or mod.has("all") else "")
		if mod.has("type") and mod.has("tint") and not _type_tint.has(mod["type"]):
			_type_tint[mod["type"]] = mod["tint"]
		for word in _list(mod["words"]):
			modifiers[word] = mod
			_add_word(word)
	var alike: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SIMILAR))
	for known: String in alike:
		for word in _list(alike[known]):
			_similar[word] = known


## Returns {"ok": false, "reason", "id"} or the finished wish:
## id, title, kind, types, power, size, all, many, tint, heard_as, and how it
## looks: style, picture, actor, flight, effect, extra, impact, beam_tint, on_hero,
## muzzle, shots, breath. "ice dragon" and "dragon" are one wish that looks different.
##
## Describing a wish works once per run for each kind of describing word, and `described`
## holds the kinds already used. `describes` has the ones this wish uses up, and `spent`
## the words that add nothing any more. `inflicts` is the chance of each status, and it
## never comes from describing words: a flaming turtle doesn't burn anyone.
func read(text: String, used: Array = [], described: Array = []) -> Dictionary:
	var words := _split(text)
	if words.is_empty():
		return {"ok": false, "reason": "empty", "id": ""}
	var at := 0
	while at < words.size():
		if _is_not_here(words, at):
			return {"ok": false, "reason": "not_here", "id": ""}
		at += maxi(_known_length(words, at), 1)

	var found: Array[String] = []
	var mods: Array[Dictionary] = []
	var unknown: Array[String] = []
	var joined_at := -1
	var i := 0
	while i < words.size():
		# Longest phrases first, so "black hole" isn't just a hole.
		var taken := 0
		for length in range(mini(_longest, words.size() - i), 1, -1):
			var phrase := " ".join(words.slice(i, i + length))
			if _word_to_wish.has(phrase):
				found.append(_word_to_wish[phrase])
				taken = length
			elif modifiers.has(phrase):
				mods.append(modifiers[phrase].merged({"word": phrase}))
				taken = length
			if taken > 0:
				break
		# In "giant spider queen", "spider queen" matters more than "giant spider".
		if taken > 0 and modifiers.has(words[i]) and _phrase(words, i + 1, _word_to_wish) >= taken:
			mods.append(modifiers[words[i]].merged({"word": words[i]}))
			if found.size() > 0 and _word_to_wish.get(" ".join(words.slice(i, i + taken)), "") == found[-1]:
				found.pop_back()
			i += 1
			continue
		if taken > 0:
			i += taken
			continue
		var word := words[i]
		i += 1
		if _joiners.has(word):
			if joined_at < 0 and not found.is_empty():
				joined_at = found.size()
		elif modifiers.has(word):
			mods.append(modifiers[word].merged({"word": word}))
		elif _lookup(word) != "":
			found.append(_lookup(word))
		elif not _ignored.has(word):
			unknown.append(word)

	# Only fall back to guessing when nothing was understood.
	var heard_as := ""
	if found.is_empty():
		for word in unknown:
			if _similar.has(word):
				heard_as = _similar[word]
				found.append(_word_to_wish[heard_as])
				break
			found = _split_compound(word)
			if not found.is_empty():
				break
			var guess := _closest(word)
			if modifiers.has(guess):
				mods.append(modifiers[guess].merged({"word": guess}))
			elif guess != "":
				found.append(_word_to_wish[guess])
				heard_as = guess
				break
	var spent: Array[String] = []
	var kinds := {}
	for mod: Dictionary in mods.duplicate():
		if mod["key"] in described:
			spent.append(mod["word"])
		if mod["key"] in described or kinds.has(mod["key"]):
			mods.erase(mod)
		elif mod["key"] != "":
			kinds[mod["key"]] = true
	# "Flying" describes a dagger well enough, but by itself it's a wish to fly.
	for mod: Dictionary in mods.duplicate():
		if found.is_empty() and mod.has("alone"):
			found.append(mod["alone"])
			mods.erase(mod)
	var only_described := found.is_empty()
	if found.is_empty():
		for mod in mods:
			if mod.has("type"):
				found.append(_wish_for_type(mod["type"]))
				break
	var greedy := mods.any(func(mod: Dictionary) -> bool: return mod.has("greedy"))
	if found.is_empty() and greedy:
		found.append("greed")
	if found.is_empty() and mods.any(func(mod: Dictionary) -> bool: return mod.get("size", 1.0) > 1.3):
		found.append("giant")
	if found.is_empty():
		return {"ok": false, "reason": "used" if not spent.is_empty() else "unknown", "id": ""}

	# "destroy them with fire" is a fire wish, not a greedy one.
	if found.any(func(id: String) -> bool: return id != "greed"):
		joined_at -= found.slice(0, maxi(joined_at, 0)).count("greed")
		found = found.filter(func(id: String) -> bool: return id != "greed")
	# "fire sword" and "sword of fire" are both swords.
	var main := found[joined_at - 1] if joined_at > 0 else found[-1]
	if main in used:
		return {"ok": false, "reason": "used", "id": main}

	# "ice dragon" is a creature of its own. "Frozen dragon" only looks like one.
	var nouns := {}
	for word in words:
		if not modifiers.has(word):
			nouns[word] = true
	for id in found:
		if id != main:
			nouns[id] = true
	var wish := _variant(wishes[main], nouns)
	var looks_described := false
	if not wish.has("when"):
		var looks := {}
		for mod in mods:
			looks[mod["word"]] = true
			looks[mod.get("type", "")] = true
		wish = _variant(wishes[main], looks)
		looks_described = wish.has("when")
	var describes: Array[String] = []
	var types: Array = wish.get("types", []).duplicate()
	var power := 1.0
	var size := 1.0
	var hits_all := bool(wish.get("all", false))
	var many := bool(wish.get("many", false))
	var tint: String = wish.get("tint", "")
	# What the wish is by itself, whatever describes it. Only this can set off combos.
	var own: Array = [] if only_described or looks_described else types.duplicate()
	for other in found:
		for type in wishes[other].get("types", []):
			if other != main and type not in types:
				if type in described:
					spent.append(other)
					continue
				types.append(type)
				describes.append(type)
				if tint == "" and not wish.has("when"):
					tint = _type_tint.get(type, "")
	for mod in mods:
		if mod["key"] != "" and mod["key"] not in describes and (not mod.has("type") or mod["type"] not in types or only_described or looks_described):
			describes.append(mod["key"])
		power *= float(mod.get("power", 1.0))
		size *= float(mod.get("size", 1.0))
		many = many or bool(mod.get("all", false))
		if not wish.has("when"):
			tint = mod.get("tint", tint)
		if mod.has("type") and mod["type"] not in types:
			types.push_front(mod["type"])

	return {
		"ok": true,
		"id": main,
		"title": text.strip_edges().to_upper().left(32),
		"kind": "backfire" if greedy else wish.get("kind", "attack"),
		"types": types,
		"own": own,
		"power": clampf(power, 0.7, 1.4),
		"rank": int(wish["rank"]),
		"hits": wish["hits"],
		"great": float(wish["great"]),
		"inflicts": {} if only_described or looks_described else wish.get("inflicts", {}),
		"describes": describes,
		"spent": spent,
		"size": clampf(size, 0.6, 1.8),
		"all": hits_all or many or greedy,
		"hits_all": hits_all,
		"many": many,
		"style": wish.get("style", "cast"),
		"picture": wish.get("picture", ""),
		"actor": Array(_list(wish.get("actor", "")) if wish.has("actor") else [""]).pick_random(),
		"flight": wish.get("flight", ""),
		"effect": wish.get("effect", ""),
		"extra": wish.get("extra", ""),
		"impact": wish.get("impact", ""),
		"beam_tint": wish.get("beam_tint", ""),
		"on_hero": wish.get("on_hero", ""),
		"muzzle": wish.get("muzzle", ""),
		"sound": wish.get("sound", ""),
		"shots": wish.get("shots", 1),
		"breath": wish.get("breath", false),
		"enrages": wish.get("enrages", false),
		"deed": wish.get("deed", ""),
		"tint": tint,
		"heard_as": heard_as,
	}


## Some wishes come in several kinds. The first one whose words, or type of
## magic, were asked for replaces the usual look and types.
func _variant(wish: Dictionary, said: Dictionary) -> Dictionary:
	for variant: Dictionary in wish.get("variants", []):
		for reason in _list(variant["when"]):
			if said.has(reason):
				var special := wish.duplicate()
				special.merge(variant, true)
				return special
	return wish


## Which stretches of the text mean something, as [start, length, state], where state is
## "rank1" to "rank4" for a wish, "known" for a describing word, "used" or "not_here".
func marks(text: String, used: Array = [], described: Array = []) -> Array:
	var spots := _words_in.search_all(text)
	var words := PackedStringArray()
	for spot in spots:
		words.append(spot.get_string().to_lower().replace("'", "").replace("\u2019", ""))
	var result := []
	var i := 0
	while i < words.size():
		var state := "not_here" if _is_not_here(words, i) else "known"
		var length := _known_length(words, i) if state == "known" else _phrase(words, i, _not_here)
		if length == 0 and not _ignored.has(words[i]) and not _joiners.has(words[i]):
			var is_done := i < words.size() - 1 or text.ends_with(" ")
			if _lookup(words[i]) != "" or not _split_compound(words[i]).is_empty() or (is_done and _closest(words[i]) != ""):
				length = 1
		if length > 0:
			var wish := " ".join(words.slice(i, i + length))
			if state == "known" and (_word_to_wish.get(wish, "") in used or (modifiers.has(wish) and modifiers[wish]["key"] in described) or (length == 1 and _lookup(wish) in used)):
				state = "used"
			elif state == "known":
				var id: String = _word_to_wish.get(wish, _lookup(wish) if length == 1 else "")
				if id != "" and not modifiers.has(wish):
					state = "rank%d" % int(wishes[id]["rank"])
			var last: RegExMatch = spots[i + length - 1]
			result.append([spots[i].get_start(), last.get_end() - spots[i].get_start(), state])
		i += maxi(length, 1)
	return result


## The last letters of the word being typed: "hamme" gives "r". Empty when more than
## that is missing, or when the word is already understood.
func ghost(text: String, used: Array = []) -> String:
	var words := _split(text)
	if words.is_empty() or text.ends_with(" ") or _knows(words[-1]):
		return ""
	for at in words.size():
		if at + _known_length(words, at) == words.size():
			return ""  # "ice breath" is finished, even though "breathe" is a word too.
	var typed := words[-1]
	for length in range(mini(_longest, words.size()), 0, -1):
		var start := " ".join(words.slice(words.size() - length))
		var best := ""
		for word in _all_words:
			var rest := word.length() - start.length()
			if rest < 1 or rest > maxi(1, int((typed.length() + rest) * MISSING)) or not word.begins_with(start) or _word_to_wish.get(word, "") in used:
				continue
			if best == "" or word.length() < best.length():
				best = word
		if best != "" and typed.length() > 2:
			return best.substr(start.length())
	return ""


## The one word the book has that's closest to an unknown last word, in meaning or in
## spelling. Empty when the word is known, or could still become a known one.
func similar(text: String, used: Array = []) -> String:
	var words := _split(text)
	if words.is_empty() or _knows(words[-1]) or ghost(text) != "" or not _split_compound(words[-1]).is_empty():
		return ""
	for at in words.size():
		if at + maxi(_known_length(words, at), _phrase(words, at, _not_here)) == words.size():
			return ""
	var typed := words[-1]
	var found: String = _similar.get(typed, "")
	if found == "":
		if (_all_words + _similar.keys()).any(func(word: String) -> bool: return word.begins_with(typed)):
			return ""
		found = _closest(typed)
	return "" if _word_to_wish.get(found, "") in used else found


## The text with its last word replaced.
func swap_last(text: String, word: String) -> String:
	var words := _split(text)
	return " ".join(Array(words.slice(0, -1)) + [word]) + " "


## Fills in the last letters, so wishing for "a giant hamme" works.
func finish(text: String, used: Array = []) -> String:
	return text + ghost(text, used)

## "missile" is modern, but "magic missile" is a spell: the longer phrase wins.
func _is_not_here(words: PackedStringArray, at: int) -> bool:
	var length := _phrase(words, at, _not_here)
	return length > 0 and length >= _known_length(words, at)


func _known_length(words: PackedStringArray, at: int) -> int:
	return maxi(_phrase(words, at, _word_to_wish), _phrase(words, at, modifiers))


## How many words starting at `at` form a phrase in `list`, longest first.
func _phrase(words: PackedStringArray, at: int, list: Dictionary) -> int:
	for length in range(mini(maxi(_longest, 3), words.size() - at), 0, -1):
		var phrase := " ".join(words.slice(at, at + length))
		if list.has(phrase) or (is_same(list, _not_here) and phrase.length() > 3 and list.has(phrase.trim_suffix("s"))):
			return length
	return 0


func _add_word(word: String) -> void:
	_all_words.append(word)
	_longest = maxi(_longest, word.count(" ") + 1)


func _list(text: String) -> PackedStringArray:
	return text.split(", ", false)


func _split(text: String) -> PackedStringArray:
	var clean := ""
	for c in text.to_lower():
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			clean += c
		elif c not in "'\u2019":
			clean += " "
	# "Leeeeeroy" is still "Leeroy".
	return _stretched.sub(clean, "$1$1", true).split(" ", false)


func _knows(word: String) -> bool:
	return modifiers.has(word) or _ignored.has(word) or _joiners.has(word) or _lookup(word) != ""


## Finds the wish for a word, allowing for endings such as -s, -ing and -ed.
func _lookup(word: String) -> String:
	if _word_to_wish.has(word):
		return _word_to_wish[word]
	if word.length() < 4 or _ignored.has(word):
		return ""
	var stems: Array[String] = [word + "s"]
	if word.ends_with("ves"):
		stems.append_array([word.trim_suffix("ves") + "f", word.trim_suffix("ves") + "fe"])
	if word.ends_with("ies"):
		stems.append(word.trim_suffix("ies") + "y")
	for ending: String in ["s", "es", "ing", "ed", "er", "y"]:
		var stem := word.trim_suffix(ending)
		if stem == word or stem.length() < 3:
			continue
		stems.append(stem)
		if ending != "s":
			stems.append(stem + "e")
			if stem[-1] == stem[-2]:
				stems.append(stem.left(-1))
	for stem in stems:
		if _word_to_wish.has(stem):
			return _word_to_wish[stem]
	return ""


## "firehammer" becomes fire and hammer.
func _split_compound(word: String) -> Array[String]:
	var result: Array[String] = []
	for at in range(word.length() - 3, 2, -1):
		var second := _lookup(word.substr(at))
		if second != "" and _word_to_wish.has(word.left(at)):
			result.append(_word_to_wish[word.left(at)])
			result.append(second)
			break
	return result


func _closest(word: String) -> String:
	if word.length() < 4:
		return ""
	var best := ""
	var best_score := CLOSE_ENOUGH
	for known in _all_words:
		if known.length() < 4 or absi(known.length() - word.length()) > 2:
			continue
		var score := word.similarity(known)
		# People usually get the first letter right.
		if known[0] != word[0]:
			score -= 0.12
		if score > best_score:
			best = known
			best_score = score
	return best


func _wish_for_type(type: String) -> String:
	for id: String in wishes:
		var types: Array = wishes[id].get("types", [])
		if not types.is_empty() and types[0] == type and wishes[id].get("kind", "attack") == "attack":
			return id
	return ""
