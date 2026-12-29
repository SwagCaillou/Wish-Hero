extends Node
## What the player keeps between runs: wishes and weaknesses they've discovered.

const PATH := "user://progress.json"
const MAX_UNKNOWN := 200

var wishes: Array = []
var weaknesses := {}
## Wishes the book didn't understand. Kept on this device so new words can be
## added to data/wishes.json later.
var unknown: Array = []
var sound_on := true
## Tests turn this off so they never touch the player's real save.
var saving := true


func _ready() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if data is Dictionary:
		wishes = data.get("wishes", [])
		weaknesses = data.get("weaknesses", {})
		unknown = data.get("unknown", [])
		sound_on = data.get("sound_on", true)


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


func set_sound(on: bool) -> void:
	sound_on = on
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
		file.store_string(JSON.stringify({"wishes": wishes, "weaknesses": weaknesses, "unknown": unknown, "sound_on": sound_on}))
