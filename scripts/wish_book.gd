class_name WishBook
extends RefCounted
## Turns whatever the player types into something the battle can use, and
## suggests words while they type.
## The words live in data/wishes.json, so new wishes need no code.

const PATH := "res://data/wishes.json"
## How alike a misspelled word must be to count, from 0 to 1.
const CLOSE_ENOUGH := 0.66
const MIN_SUGGEST := 2

var wishes: Dictionary
## Describing word -> what it does.
var modifiers := {}
var _ignored := {}
var _joiners := {}
## Modern and silly things that do not belong in this world.
var _not_here := {}
var _words_in := RegEx.create_from_string("[A-Za-z0-9'\u2019]+")
var _word_to_wish := {}
## Every wish word and describing word, best first within each wish.
var _all_words: Array[String] = []
## The color each type gives a picture, taken from its describing words.
var _type_tint := {}
## Words in the longest phrase, such as "pie in the face".
var _longest := 1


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
		if mod.has("type") and mod.has("tint") and not _type_tint.has(mod["type"]):
			_type_tint[mod["type"]] = mod["tint"]
		for word in _list(mod["words"]):
			modifiers[word] = mod
			_add_word(word)


## Returns {"ok": false, "reason", "id"} or the finished wish:
## id, title, kind, types, power, size, all, many, tint, heard_as, and how it
## looks: style, picture, actor, flight, effect, extra, impact, beam_tint, on_hero,
## muzzle, shots, breath. "ice dragon" and "dragon" are one wish that looks different.
func read(text: String, used: Array = []) -> Dictionary:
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
				mods.append(modifiers[phrase])
				taken = length
			if taken > 0:
				break
		# In "giant spider queen", "spider queen" matters more than "giant spider".
		if taken > 0 and modifiers.has(words[i]) and _phrase(words, i + 1, _word_to_wish) >= taken:
			mods.append(modifiers[words[i]])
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
			mods.append(modifiers[word])
		elif _lookup(word) != "":
			found.append(_lookup(word))
		elif not _ignored.has(word):
			unknown.append(word)

	# Only fall back to guessing when nothing was understood.
	var heard_as := ""
	if found.is_empty():
		for word in unknown:
			found = _split_compound(word)
			if not found.is_empty():
				break
			var guess := _closest(word)
			if modifiers.has(guess):
				mods.append(modifiers[guess])
			elif guess != "":
				found.append(_word_to_wish[guess])
				heard_as = guess
				break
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
		return {"ok": false, "reason": "unknown", "id": ""}

	# "destroy them with fire" is a fire wish, not a greedy one.
	if found.any(func(id: String) -> bool: return id != "greed"):
		joined_at -= found.slice(0, maxi(joined_at, 0)).count("greed")
		found = found.filter(func(id: String) -> bool: return id != "greed")
	# "fire sword" and "sword of fire" are both swords.
	var main := found[joined_at - 1] if joined_at > 0 else found[-1]
	if main in used:
		return {"ok": false, "reason": "used", "id": main}

	var wish := _variant(wishes[main], main, words, found, mods)
	var types: Array = wish.get("types", []).duplicate()
	var power := float(wish.get("power", 1.0))
	var size := 1.0
	var hits_all := bool(wish.get("all", false))
	var many := bool(wish.get("many", false))
	var tint: String = wish.get("tint", "")
	for other in found:
		for type in wishes[other].get("types", []):
			if other != main and type not in types:
				types.append(type)
				if tint == "" and not wish.has("when"):
					tint = _type_tint.get(type, "")
	for mod in mods:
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
		"power": clampf(power, 0.7, 1.4),
		"size": clampf(size, 0.6, 1.8),
		"all": hits_all or many or greedy,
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
		"tint": tint,
		"heard_as": heard_as,
	}


## Some wishes come in several kinds. The first one whose words, or type of
## magic, were asked for replaces the usual look and types.
func _variant(wish: Dictionary, main: String, words: PackedStringArray, found: Array[String], mods: Array[Dictionary]) -> Dictionary:
	if not wish.has("variants"):
		return wish
	var said := {}
	for word in words:
		said[word] = true
	for id in found:
		if id != main:
			said[id] = true
	for mod in mods:
		said[mod.get("type", "")] = true
	for variant: Dictionary in wish["variants"]:
		for reason in _list(variant["when"]):
			if said.has(reason):
				var special := wish.duplicate()
				special.merge(variant, true)
				return special
	return wish


## Words that could finish what's being typed, best first. `known` wishes are
## ones the player has discovered, so they come first; `used` ones are left out.
func suggest(text: String, known: Array = [], used: Array = [], limit := 4) -> Array[String]:
	var result: Array[String] = []
	var words := _split(text)
	if words.is_empty() or text.ends_with(" "):
		return result
	# Try the last few words together first: "ice cr" should find "ice cream".
	for length in range(mini(_longest, words.size()), 0, -1):
		var start := " ".join(words.slice(words.size() - length))
		if start.length() < MIN_SUGGEST:
			continue
		var matches: Array = []
		for word in _all_words:
			if not word.begins_with(start) or word == start:
				continue
			var id: String = _word_to_wish.get(word, "")
			if id in used:
				continue
			var rank := word.length()
			if id in known:
				rank -= 100
			elif id != "" and wishes[id]["words"][0] == word:
				rank -= 4
			matches.append([rank, word, id if id != "" else word])
		matches.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
		# One word per wish, so "swordsman" isn't crowded out by swords.
		var seen := {}
		for found: Array in matches:
			if found[1] in result or seen.has(found[2]):
				continue
			seen[found[2]] = true
			result.append(found[1])
			if result.size() == limit:
				return result
	if result.is_empty() and not _knows(words[-1]):
		var guess := _closest(words[-1])
		if guess != "" and _word_to_wish.get(guess, "") not in used:
			result.append(guess)
	return result


## Which stretches of the text mean something, as [start, length, state], where
## state is "known", "used" or "not_here".
func marks(text: String, used: Array = []) -> Array:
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
			if state == "known" and (_word_to_wish.get(wish, "") in used or (length == 1 and _lookup(wish) in used)):
				state = "used"
			var last: RegExMatch = spots[i + length - 1]
			result.append([spots[i].get_start(), last.get_end() - spots[i].get_start(), state])
		i += maxi(length, 1)
	return result


## The rest of the word being typed: "ham" gives "mer". Empty when the last word
## is already understood.
func ghost(text: String, suggested: Array[String]) -> String:
	var words := _split(text)
	if suggested.is_empty() or words.is_empty() or text.ends_with(" "):
		return ""
	var done := marks(text)
	if not done.is_empty() and done[-1][0] + done[-1][1] == text.length():
		return ""
	for length in range(mini(_longest, words.size()), 0, -1):
		var start := " ".join(words.slice(words.size() - length))
		if suggested[0].begins_with(start):
			return suggested[0].substr(start.length())
	return ""


## Fills in a half-typed last word, so wishing for "a giant ham" works.
func finish(text: String, known: Array = [], used: Array = []) -> String:
	return text + ghost(text, suggest(text, known, used))


## The text after picking a suggestion.
func complete(text: String, word: String) -> String:
	var words := _split(text)
	var keep := maxi(words.size() - 1, 0)
	for length in range(mini(_longest, words.size()), 0, -1):
		if word.begins_with(" ".join(words.slice(words.size() - length))):
			keep = words.size() - length
			break
	return (" ".join(words.slice(0, keep)) + " " + word).strip_edges() + " "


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
	return clean.split(" ", false)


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
