class_name Sanctum
extends Control
## Where the wizard gets ready between runs, opened from the title screen: the weapon, a
## favorite wish path, the color of the robes and up to three perks. What's chosen on the left can be changed on
## the right. It's kept in Progress and counts from the next run on; robes change at once.

signal closed

const ACROSS := 5
const WORDS := 206.0
const GOLD := Color("ffd83c")
const VIOLET := Color("a898c8")
const PALE := Color("e8e0f8")
const BLUE := Color("9cd0fa")
const HERO := preload("res://assets/characters/hero/idle.png")
## Where the staff's gem and the robes are in the wizard's picture.
const STAFF_AT := Rect2(65, 32, 21, 22)
const ROBES_AT := Rect2(38, 66, 21, 22)

## What's open on the right: "weapon", "path", "robes" or "perk".
var part := "path"
## The one that's being looked at there.
var looked_at := ""

var _panel := PanelContainer.new()
var _count := Label.new()
var _slots := VBoxContainer.new()
## The places for perks, under the wizard.
var _perks := HBoxContainer.new()
var _perks_title := Label.new()
var _wall := GridContainer.new()
var _details := VBoxContainer.new()
var _hero := Fighter.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	hide()
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.02, 0.1, 0.72)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dim)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.add_child(_make_top())
	var row := HBoxContainer.new()
	# As tall as the most there is to say, so the page never changes size.
	row.custom_minimum_size.y = 163
	row.add_theme_constant_override("separation", 10)
	_slots.add_theme_constant_override("separation", 0)
	row.add_child(_slots)
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override("separation", 2)
	middle.add_child(_make_stage())
	_perks.add_theme_constant_override("separation", 0)
	middle.add_child(_perks)
	_perks_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(_perks_title)
	row.add_child(middle)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 5)
	_wall.columns = ACROSS
	for side in ["h_separation", "v_separation"]:
		_wall.add_theme_constant_override(side, 4)
	right.add_child(_wall)
	_details.custom_minimum_size = Vector2(WORDS, 0)
	_details.add_theme_constant_override("separation", 4)
	right.add_child(_details)
	row.add_child(right)
	column.add_child(row)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8 if side in ["left", "right"] else 6)
	margin.add_child(column)
	_panel.add_child(margin)
	add_child(_panel)


func open() -> void:
	Sounds.play("tap")
	show()
	_show_part("path")


func close() -> void:
	Sounds.play("tap")
	hide()
	closed.emit()


## The robes as they are now, on any picture of the wizard.
static func dye(look: ShaderMaterial, robes := Progress.robes) -> void:
	var tone: Array = Roster.ROBES.get(robes, {}).get("dye", [])
	look.set_shader_parameter("dyed", not tone.is_empty())
	if not tone.is_empty():
		look.set_shader_parameter("dye", Vector3(tone[0], tone[1], tone[2]))


## Everything that could go in a place, as {id, icon, open, worn}.
static func all(where: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	match where:
		"weapon":
			for id: String in Roster.WEAPONS:
				found.append({"id": id, "icon": _cut(STAFF_AT), "open": true, "worn": true})
		"path":
			var open_ones := Progress.open_paths()
			for id: String in Roster.PATHS:
				found.append({"id": id, "icon": Wares.icon({"kind": "path", "id": id}), "open": id in open_ones, "worn": id == Progress.favorite and id in open_ones})
		"perk":
			for id: String in Roster.PERKS:
				var is_open := id in Progress.open_perks()
				found.append({"id": id, "icon": Wares.icon({"kind": "perk", "id": id}), "open": is_open, "worn": is_open and id in Progress.perks})
		"robes":
			for id: String in Roster.ROBES:
				found.append({"id": id, "icon": _cut(ROBES_AT), "robes": id, "open": true, "worn": id == Progress.robes})
	return found


static func _cut(from: Rect2) -> AtlasTexture:
	var piece := AtlasTexture.new()
	piece.atlas = HERO
	piece.region = from
	return piece


func _make_top() -> Control:
	var top := HBoxContainer.new()
	var back := Button.new()
	back.text = "Back"
	back.focus_mode = FOCUS_NONE
	back.custom_minimum_size = Vector2(60, 24)
	back.pressed.connect(close)
	top.add_child(back)
	var heading := _label("Sanctum", GOLD, 20)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(heading)
	_count.custom_minimum_size.x = 60
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.add_theme_color_override("font_color", VIOLET)
	top.add_child(_count)
	return top


func _make_stage() -> Control:
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(114, 0)
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	stage.draw.connect(func() -> void:
		stage.draw_rect(Rect2(Vector2.ZERO, stage.size), Color("4a3a68"))
		stage.draw_rect(Rect2(Vector2.ONE, stage.size - Vector2(2, 2)), Color("1a1228"))
		stage.draw_set_transform(Vector2(57, _floor(stage)), 0.0, Vector2(1.0, 0.25))
		stage.draw_circle(Vector2.ZERO, 34, Color("33264e")))
	_hero.is_hero = true
	_hero.setup("hero", Roster.HERO)
	stage.add_child(_hero)
	stage.resized.connect(func() -> void: _hero.position = Vector2(53, _floor(stage)))
	return stage


## Where the wizard's feet are, so that he stands in the middle.
func _floor(stage: Control) -> float:
	return roundf(stage.size.y / 2.0) + 38.0


func _show_part(which: String) -> void:
	part = which
	looked_at = ""
	var every := all(part)
	for one in every:
		if one["worn"]:
			looked_at = one["id"]
	for one in every:
		if looked_at == "" and one["open"]:
			looked_at = one["id"]
	if looked_at == "":
		looked_at = every[0]["id"]
	_refresh()


func _refresh() -> void:
	_hero.dress()
	_clear(_slots)
	for which: String in ["weapon", "path", "robes"]:
		var worn := all(which).filter(func(one: Dictionary) -> bool: return one["worn"])
		var slot := Tile.new(worn[0] if not worn.is_empty() else {"id": "", "open": false, "worn": false})
		slot.name = which
		slot.chosen = which == part
		slot.pressed.connect(func() -> void:
			Sounds.play("tap")
			_show_part(which))
		_slots.add_child(slot)
		var title := _label(which.capitalize(), GOLD if which == part else PALE)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_slots.add_child(title)
	_clear(_perks)
	var equipped := all("perk").filter(func(one: Dictionary) -> bool: return one["worn"])
	for i in Roster.MAX_PERKS:
		var slot := Tile.new(equipped[i] if i < equipped.size() else {"id": "", "open": false, "worn": false})
		slot.chosen = part == "perk" and slot.one["id"] == looked_at
		slot.pressed.connect(func() -> void:
			Sounds.play("tap")
			_show_part("perk")
			if slot.one["id"] != "":
				looked_at = slot.one["id"]
				_refresh())
		_perks.add_child(slot)
	_perks_title.text = "Perks"
	_perks_title.add_theme_color_override("font_color", GOLD if part == "perk" else PALE)
	_clear(_wall)
	var every := all(part)
	for one in every:
		var tile := Tile.new(one)
		tile.chosen = one["id"] == looked_at
		tile.marked = one["worn"] and every.size() > 1
		tile.pressed.connect(_look_at.bind(one["id"]))
		_wall.add_child(tile)
	_count.text = "%d of %d" % [every.filter(func(one: Dictionary) -> bool: return one["open"]).size(), every.size()] if part in ["path", "perk"] else ""
	_clear(_details)
	match part:
		"weapon":
			_tell_about(Roster.WEAPONS[looked_at])
		"path":
			_tell_path()
		"perk":
			_tell_perk()
		"robes":
			_tell_about(Roster.ROBES[looked_at])
	_panel.reset_size()
	_panel.set_anchors_and_offsets_preset(PRESET_CENTER)


## Robes are put on by tapping them. A path is only shown, because locked ones can be read too.
func _look_at(id: String) -> void:
	Sounds.play("tap")
	looked_at = id
	if part == "robes":
		Progress.wear(id)
	_refresh()


func _tell_about(one: Dictionary) -> void:
	_details.add_child(_label(FitText.lines(one["title"], WORDS, 20), GOLD, 20))
	_details.add_child(_label(FitText.lines(one["say"], WORDS), PALE))


func _tell_path() -> void:
	var path: Dictionary = Roster.PATHS[looked_at]
	var is_open := looked_at in Progress.open_paths()
	_details.add_child(_label(FitText.lines("Path of " + str(path["title"]), WORDS, 20), GOLD if is_open else Color.WHITE, 20))
	_details.add_child(_label(FitText.lines(path["say"], WORDS), PALE))
	if not is_open:
		_tell_how(path["how"], Progress.path_progress(looked_at))
		return
	_details.add_child(_label("You start with %s." % Roster.SPELLS[path.get("spell", Roster.FIRST_SPELLS[0])]["title"], BLUE))
	var is_favorite := looked_at == Progress.favorite
	_add_choice("Always offered" if is_favorite else "Always offer this path", is_favorite, func() -> void: Progress.set_favorite("" if is_favorite else looked_at))


func _tell_perk() -> void:
	var perk: Dictionary = Roster.PERKS[looked_at]
	var is_open := looked_at in Progress.open_perks()
	_details.add_child(_label(FitText.lines(perk["title"], WORDS, 20), GOLD if is_open else Color.WHITE, 20))
	_details.add_child(_label(FitText.lines(perk["say"], WORDS), PALE))
	if not is_open:
		_tell_how(perk["how"], Progress.perk_progress(looked_at))
		return
	var is_worn := looked_at in Progress.perks
	if not is_worn and Progress.perks.size() >= Roster.MAX_PERKS:
		_details.add_child(_label("You carry %d perks already.\nTake one off to make room." % Roster.MAX_PERKS, BLUE))
		return
	_add_choice("Equipped" if is_worn else "Equip", is_worn, func() -> void: Progress.equip(looked_at, not is_worn))
	if Run.active:
		_details.add_child(_label(FitText.lines("Changes count from your next run.", WORDS), BLUE))


## What opens something that's still locked, and how far along it is.
func _tell_how(how: String, progress: Array) -> void:
	_details.add_child(_label(FitText.lines(how + ".", WORDS), BLUE))
	_details.add_child(Achievements.Bar.new(progress[0], progress[1]))


## The button under what's being looked at. is_on: it's chosen, and a tap undoes that.
func _add_choice(words: String, is_on: bool, action: Callable) -> void:
	var button := Button.new()
	button.name = "Choice"
	button.text = words
	if is_on:
		button.icon = load("res://assets/map/check.png")
	else:
		button.theme_type_variation = &"GoldButton"
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(150, 26)
	button.size_flags_horizontal = SIZE_SHRINK_BEGIN
	button.pressed.connect(func() -> void:
		Sounds.play("tap")
		action.call()
		_refresh())
	_details.add_child(button)


func _clear(box: Container) -> void:
	for old in box.get_children():
		box.remove_child(old)
		old.queue_free()


func _label(words: String, color: Color, size_ := 10) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", size_)
	label.add_theme_color_override("font_color", color)
	return label


## One picture in a frame: gold when it can be used, dark when it's locked or empty.
class Tile extends Button:
	var one := {}
	var chosen := false
	## A small gold corner on what's in use.
	var marked := false

	func _init(what: Dictionary) -> void:
		one = what
		custom_minimum_size = Vector2(38, 32)
		focus_mode = FOCUS_NONE
		for look in ["normal", "hover", "pressed"]:
			add_theme_stylebox_override(look, StyleBoxEmpty.new())
		if one.has("robes"):
			var look := ShaderMaterial.new()
			look.shader = Fighter.ROBES
			Sanctum.dye(look, one["robes"])
			material = look

	func _draw() -> void:
		var frame := Rect2(2, 1, 34, 30)
		if chosen:
			draw_rect(frame.grow(1), Color.WHITE)
		draw_rect(frame, Color("d8a030") if one["open"] else Color("4a3a68"))
		draw_rect(frame.grow(-1), Color("6a4416") if one["open"] else Color("2a1f42"))
		draw_rect(frame.grow(-2), Color("3a2a52") if one["open"] else Color("1a1228"))
		if one.has("icon"):
			var icon: Texture2D = one["icon"]
			draw_texture(icon, (frame.get_center() - icon.get_size() / 2).floor(), Color.WHITE if one["open"] else Color(0.5, 0.46, 0.6))
		if marked:
			for i in 8:
				draw_rect(Rect2(frame.end.x - 1 - (8 - i), frame.position.y + 1 + i, 8 - i, 1), Color("ffd83c"))
