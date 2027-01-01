class_name CharmRow
extends HBoxContainer
## The wish path and the charms found this run, as small pictures, and on the map the perks it
## began with. SymbolTip tells what each one does.

## In battle the messages need the room.
var with_perks := false
var _shown: Array = []


func _init() -> void:
	add_theme_constant_override("separation", 0)
	mouse_filter = MOUSE_FILTER_IGNORE


func refresh() -> void:
	_shown = Run.charms.map(func(id: String) -> Dictionary: return {"kind": "charm", "id": id})
	if with_perks:
		_shown.append_array(Run.perks.map(func(id: String) -> Dictionary: return {"kind": "perk", "id": id}))
	if Run.wish_path != "":
		_shown.push_front({"kind": "path", "id": Run.wish_path})
	for old in get_children():
		remove_child(old)
		old.queue_free()
	for ware: Dictionary in _shown:
		var picture := TextureRect.new()
		picture.texture = Wares.icon(ware)
		picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		picture.custom_minimum_size = Vector2(24, 22)
		picture.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(picture)


## For SymbolTip: where each picture is, and what to say about it.
func symbols() -> Array:
	return range(mini(_shown.size(), get_child_count())).map(func(i: int) -> Array: return [get_child(i).get_global_rect(), Wares.title(_shown[i]), Wares.say(_shown[i])])
