class_name Achievements
extends Control
## Everything that can be earned for good, opened from the title screen: a wall of pictures,
## and beside it what the chosen one takes, how far along it is, and what it gives. Earned ones
## come first, then whatever is closest. Of a secret one you only see that it's there.

const ACROSS := 5
const GOLD := Color("ffd83c")
const VIOLET := Color("a898c8")
## How wide the words beside the wall can be.
const WORDS := 196.0

var _panel := PanelContainer.new()
var _count := Label.new()
var _wall := GridContainer.new()
var _details := VBoxContainer.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	hide()
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.02, 0.1, 0.72)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dim)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.add_child(_make_top())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_wall.columns = ACROSS
	for side in ["h_separation", "v_separation"]:
		_wall.add_theme_constant_override(side, 4)
	row.add_child(_wall)
	_details.custom_minimum_size = Vector2(WORDS, 124)
	_details.add_theme_constant_override("separation", 5)
	row.add_child(_details)
	column.add_child(row)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.add_child(column)
	_panel.add_child(margin)
	add_child(_panel)


func open() -> void:
	Sounds.play("tap")
	for old in _wall.get_children():
		_wall.remove_child(old)
		old.queue_free()
	var every := all()
	for one in every:
		var tile := Tile.new(one)
		tile.pressed.connect(func() -> void:
			Sounds.play("tap")
			_choose(tile))
		_wall.add_child(tile)
	_count.text = "%d of %d" % [every.filter(func(one: Dictionary) -> bool: return one["done"] >= one["need"]).size(), every.size()]
	_choose(_wall.get_child(0))
	show()
	_panel.reset_size()
	_panel.set_anchors_and_offsets_preset(PRESET_CENTER)


## Everything there is to earn, as {title, how, gives, icon, done, need, secret}, in the order
## of the wall.
static func all() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for id: String in Roster.DEEDS:
		var deed: Dictionary = Roster.DEEDS[id]
		found.append({"title": deed["title"], "how": deed["how"], "gives": deed["say"], "icon": load("res://assets/wares/deed_%s.png" % id), "done": int(id in Progress.deeds), "need": 1, "secret": deed.get("secret", false)})
	for id: String in Roster.PATHS:
		var path: Dictionary = Roster.PATHS[id]
		var progress := Progress.path_progress(id)
		found.append({"title": "Path of " + str(path["title"]), "how": path["how"] + ".", "gives": path["say"], "icon": Wares.icon({"kind": "path", "id": id}), "done": progress[0], "need": progress[1], "secret": false})
	for id: String in Roster.PERKS:
		var perk: Dictionary = Roster.PERKS[id]
		var progress := Progress.perk_progress(id)
		found.append({"title": perk["title"], "how": perk["how"] + ".", "gives": "Perk: " + perk["say"], "icon": Wares.icon({"kind": "perk", "id": id}), "done": progress[0], "need": progress[1], "secret": false})
	var rank := func(one: Dictionary) -> float:
		if one["done"] >= one["need"]:
			return 2.0
		return -1.0 if one["secret"] else one["done"] / float(one["need"])
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return rank.call(a) > rank.call(b))
	return found


func _make_top() -> Control:
	var top := HBoxContainer.new()
	var back := Button.new()
	back.text = "Back"
	back.focus_mode = FOCUS_NONE
	back.custom_minimum_size = Vector2(60, 24)
	back.pressed.connect(func() -> void:
		Sounds.play("tap")
		hide())
	top.add_child(back)
	var heading := _label("Achievements", GOLD, 20)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(heading)
	_count.custom_minimum_size.x = 60
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.add_theme_color_override("font_color", VIOLET)
	top.add_child(_count)
	return top


func _choose(tile: Tile) -> void:
	for other: Tile in _wall.get_children():
		other.chosen = other == tile
	for old in _details.get_children():
		_details.remove_child(old)
		old.queue_free()
	var one := tile.one
	var is_done: bool = one["done"] >= one["need"]
	if one["secret"] and not is_done:
		_details.add_child(_label("A secret", Color.WHITE, 20))
		_details.add_child(_label("You'll know it when it happens.", VIOLET))
		return
	_details.add_child(_label(FitText.lines(one["title"], WORDS, 20), GOLD if is_done else Color.WHITE, 20))
	_details.add_child(_label(FitText.lines(one["how"], WORDS), Color("e8e0f8")))
	if is_done:
		_details.add_child(_label("Earned", GOLD))
	else:
		_details.add_child(Bar.new(one["done"], one["need"]))
	_details.add_child(_label(FitText.lines(one["gives"], WORDS), Color("9cd0fa")))


func _label(words: String, color: Color, size_ := 10) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", size_)
	label.add_theme_color_override("font_color", color)
	return label


## One picture on the wall: in a gold frame once it's earned, dark with a small bar before.
class Tile extends Button:
	var one := {}
	var chosen := false:
		set(value):
			chosen = value
			queue_redraw()

	func _init(what: Dictionary) -> void:
		one = what
		custom_minimum_size = Vector2(36, 38)
		focus_mode = FOCUS_NONE
		for look in ["normal", "hover", "pressed"]:
			add_theme_stylebox_override(look, StyleBoxEmpty.new())

	func _draw() -> void:
		var is_done: bool = one["done"] >= one["need"]
		var frame := Rect2(1, 1, 34, 30)
		if chosen:
			draw_rect(frame.grow(1), Color.WHITE)
		draw_rect(frame, Color("d8a030") if is_done else Color("4a3a68"))
		draw_rect(frame.grow(-1), Color("6a4416") if is_done else Color("2a1f42"))
		draw_rect(frame.grow(-2), Color("3a2a52") if is_done else Color("1a1228"))
		var middle := frame.get_center()
		if one["secret"] and not is_done:
			draw_string(get_theme_default_font(), middle + Vector2(-5, 7), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("6a5a88"))
			return
		var icon: Texture2D = one["icon"]
		draw_texture(icon, (middle - icon.get_size() / 2).floor(), Color.WHITE if is_done else Color(0.62, 0.58, 0.72))
		if not is_done:
			var bar := Rect2(1, 33, 34, 4)
			draw_rect(bar, Color("0f0a16"))
			draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(roundf(32.0 * one["done"] / one["need"]), 2)), Color("b98cff"))


## How far along the chosen one is.
class Bar extends Control:
	var _done := 0
	var _need := 1

	func _init(done: int, need: int) -> void:
		_done = done
		_need = need
		custom_minimum_size = Vector2(WORDS, 12)

	func _draw() -> void:
		var bar := Rect2(0, 2, size.x - 50, 8)
		draw_rect(bar, Color("0f0a16"))
		draw_rect(bar.grow(-1), Color("33264e"))
		draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(roundf((bar.size.x - 2) * _done / _need), 6)), Color("b98cff"))
		draw_string(get_theme_default_font(), Vector2(0, 9), "%d of %d" % [_done, _need], HORIZONTAL_ALIGNMENT_RIGHT, size.x, 10, Color("a898c8"))
