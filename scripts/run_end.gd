class_name RunEnd
extends Control
## The end of a run, won or lost: how far it went, what happened along the way, and how close
## the next thing to unlock is. Losing should still feel like getting somewhere.

const TITLES := {"won": "%s is safe", "lost": "The run ends here", "gave_up": "You turn back"}
const DISC := 15.0
## How many of the closest wish paths to show.
const NEXT := 2

var _panel := PanelContainer.new()
var _column := VBoxContainer.new()
var _hurried := false


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	_set_the_scene()
	_column.add_theme_constant_override("separation", 5)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.add_child(_column)
	_panel.add_child(margin)
	add_child(_panel)
	Curtain.open(self, 0.8)
	Sounds.music("title")
	await _tell()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_hurried = true


## The forest at night, with the wizard standing or lying in what light there is.
func _set_the_scene() -> void:
	var view := get_viewport_rect().size
	var won := Run.ending == "won"
	var stage := Node2D.new()
	add_child(stage)
	var forest := Sprite2D.new()
	forest.texture = load(Battle.PRIVATE_BACKDROP if ResourceLoader.exists(Battle.PRIVATE_BACKDROP) else "res://assets/backgrounds/forest.png")
	forest.centered = false
	forest.position = Vector2(roundf((view.x - forest.texture.get_width()) / 2 - 90), view.y - forest.texture.get_height() + 14)
	forest.modulate = Color(0.62, 0.66, 0.78) if won else Color(0.26, 0.28, 0.42)
	stage.add_child(forest)
	var hero := Fighter.new()
	hero.is_hero = true
	hero.setup("hero", Roster.HERO)
	stage.add_child(hero)
	hero.position = Vector2(roundf(ScreenScale.safe_margin().x + 56), view.y - 34)
	var light := WishArt.soft_light(Color("ffe08a") if won else Color("7f92e0"), 90)
	light.position = hero.position + Vector2(0, -30)
	light.modulate.a = 0.7 if won else 0.5
	stage.add_child(light)
	stage.move_child(light, 1)
	if won:
		hero.act("wish")
		for i in 3:
			Effects.play(stage, "magic-motes", hero.position + Vector2(-20 + i * 22, -40 - i * 12), 1.0, 60.0)
	elif Run.ending == "lost":
		hero.pose("defeat", hero.sprite.sprite_frames.get_frame_count("defeat") - 1)
		hero.modulate = Color(0.75, 0.78, 0.95)
	Effects.play(stage, "fireflies", hero.position + Vector2(40, -50), 1.0, 120.0)


func _tell() -> void:
	var view := get_viewport_rect().size
	var edge: float = ScreenScale.safe_margin().x
	var wide := minf(view.x - edge * 2 - 118, 350.0)
	_panel.custom_minimum_size.x = wide
	var stop: int = Run.here()["col"]
	var title: String = TITLES[Run.ending]
	_label(title % Roster.WORLDS[Run.world - 1] if Run.ending == "won" else title, "ffd83c", 20)
	_label(FitText.lines(_story(stop), wide - 30), "e8e0f8")
	var road := Road.new(wide - 24)
	_column.add_child(road)
	var numbers := _add_facts()
	var hit: Label = null
	if Run.tally["best"] > 0:
		hit = _label("Best hit: %d with %s" % [Run.tally["best"], _short(Run.tally["best_by"], 26)], "ffc98a")
		hit.modulate.a = 0.0

	var opened := Roster.PATHS.keys().filter(func(id: String) -> bool:
		var now := Progress.path_progress(id)
		return now[0] >= now[1] and Run.tally["before"].get(id, 0) < now[1])
	var bars: Array[PathBar] = []
	for id: String in opened + _closest().slice(0, maxi(NEXT - opened.size(), 1)):
		var bar := PathBar.new(id, Run.tally["before"].get(id, 0), wide - 24)
		_column.add_child(bar)
		bars.append(bar)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.add_child(_button("New run", true, func() -> void:
		Run.start()
		_leave("res://scenes/map.tscn")))
	row.add_child(_button("To the title", false, _leave.bind("res://scenes/main.tscn")))
	_column.add_child(row)
	_panel.reset_size()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_panel.position = Vector2(roundf(view.x - edge - wide - 6), roundf(maxf((view.y - _panel.size.y) / 2, 3)))

	# One thing after another, so it's worth watching. A tap shows it all at once.
	await wait(0.7)
	await road.walk(self)
	for number in numbers:
		number.modulate.a = 1.0
		sound("pick", -8.0, 1.0)
		await wait(0.16)
	if hit:
		hit.modulate.a = 1.0
		await wait(0.25)
	for bar in bars:
		await bar.fill(self)


func _story(stop: int) -> String:
	match Run.ending:
		"won":
			return "You finished World %d. The road goes no further yet." % Run.world
		"lost":
			var by: String = Run.tally["by"]
			if by == "":
				return "You fell at stop %d of %d." % [stop, Run.length()]
			# Bosses have names. Everyone else is one of many.
			var named := by.begins_with("The ") or by == Roster.ENEMIES["treant"]["title"]
			return "You fell to %s%s at stop %d of %d." % ["" if named else ("an " if by[0] in "AEIOU" else "a "), by, stop, Run.length()]
	return "You made it to stop %d of %d." % [stop, Run.length()]


## The numbers of the run, two next to each other. Returns the ones that appear one by one.
func _add_facts() -> Array[Label]:
	var seconds := int(Run.tally["seconds"])
	var facts := GridContainer.new()
	facts.columns = 4
	facts.size_flags_horizontal = SIZE_SHRINK_CENTER
	facts.add_theme_constant_override("h_separation", 8)
	facts.add_theme_constant_override("v_separation", 1)
	_column.add_child(facts)
	var numbers: Array[Label] = []
	for fact: Array in [["Time", "%d:%02d" % [seconds / 60, seconds % 60]], ["Turns", Run.tally["turns"]], ["Enemies beaten", Run.tally["beaten"]], ["Gold found", Run.tally["gold"]], ["Wishes made", Run.used_wishes.size()], ["New wishes", Run.tally["new_wishes"]]]:
		facts.add_child(_text(fact[0], "a898c8"))
		var number := _text(str(fact[1]), "ffffff")
		number.custom_minimum_size.x = 34
		number.modulate.a = 0.0
		facts.add_child(number)
		numbers.append(number)
	return numbers


## The locked wish paths, closest first. What this run brought closer counts for more.
func _closest() -> Array:
	var open := Progress.open_paths()
	var locked := Roster.PATHS.keys().filter(func(id: String) -> bool: return id not in open)
	var far := {}
	for id: String in locked:
		var progress := Progress.path_progress(id)
		var gained: int = progress[0] - int(Run.tally["before"].get(id, 0))
		far[id] = 1.0 - progress[0] / float(progress[1]) - minf(gained * 0.05, 0.2)
	locked.sort_custom(func(a: String, b: String) -> bool: return far[a] < far[b])
	return locked


func _short(words: String, longest: int) -> String:
	return words if words.length() <= longest else words.left(longest - 2).strip_edges() + ".." + ("\"" if words.begins_with("\"") else "")


## Waits, unless the player has tapped to see everything now.
func wait(seconds: float) -> void:
	while seconds > 0.0 and not _hurried and is_inside_tree():
		await get_tree().process_frame
		seconds -= get_process_delta_time()


func sound(which: String, volume_db: float, pitch: float) -> void:
	if not _hurried:
		Sounds.play(which, volume_db, pitch)


func _leave(scene: String) -> void:
	_hurried = true  # Whatever is still counting up can stop.
	Sounds.play("tap")
	await Curtain.close(self)
	get_tree().change_scene_to_file(scene)


func _label(words: String, color: String, size_ := 10) -> Label:
	var label := _text(words, color, size_)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(label)
	return label


func _text(words: String, color: String, size_ := 10) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", size_)
	label.add_theme_color_override("font_color", Color(color))
	return label


func _button(words: String, gold: bool, action: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(104, 26)
	if gold:
		button.theme_type_variation = &"GoldButton"
	button.pressed.connect(action)
	return button


## Every stop of the way, as small pictures up to where the wizard got.
class Road extends Control:
	var _walked: Array = []
	var _shown := 0
	var _step := 0.0

	func _init(wide: float) -> void:
		custom_minimum_size = Vector2(wide, 19)
		_step = (wide - DISC) / float(Run.length() - 1)
		_walked = Run.walked.slice(1).map(func(id: int) -> String: return Run.stops[id]["kind"])

	func walk(end: RunEnd) -> void:
		while _shown < _walked.size():
			_shown += 1
			queue_redraw()
			end.sound("tap", -12.0, 0.55 + 0.03 * _shown)
			await end.wait(0.1)
		if Run.ending == "lost":
			end.sound("hit", -4.0, 0.6)

	func _draw() -> void:
		draw_rect(Rect2(DISC / 2, 9, size.x - DISC, 1), Color("4a3a68"))
		for i in Run.length():
			var middle := Vector2(roundf(DISC / 2 + i * _step), 9)
			if i >= _shown:
				draw_rect(Rect2(middle - Vector2(1, 1), Vector2(3, 3)), Color("6a5a88"))
				continue
			var kind: String = _walked[i]
			var icon := MapGround.texture("icon_" + str({"mini": "elite", "boss": "elite", "clear": "loot", "blocked": "event"}.get(kind, kind)))
			var fell_here := i == _walked.size() - 1 and Run.ending == "lost"
			draw_circle(middle, 9.0, Color("7a2430") if fell_here else Color("2a1c3e"))
			draw_texture(icon, (middle - icon.get_size() / 2).round())


## How far one wish path is from opening. What this run added fills up in front of you.
class PathBar extends Control:
	var _id := ""
	var _done := 0
	var _need := 1
	var _goal := 0
	var _flash := 0.0
	# Kept, because a picture that's only drawn turns white once it's let go.
	var _icon: Texture2D

	func _init(id: String, before: int, wide: float) -> void:
		_id = id
		_icon = Wares.icon({"kind": "path", "id": id})
		var progress := Progress.path_progress(id)
		_done = before
		_goal = progress[0]
		_need = progress[1]
		custom_minimum_size = Vector2(wide, 24)

	func fill(end: RunEnd) -> void:
		while _done < _goal:
			_done += 1
			queue_redraw()
			end.sound("coin", -8.0, 0.8 + _done * 0.05)
			await end.wait(0.18)
		if _goal >= _need:
			Sounds.play("discover")
			create_tween().tween_method(func(v: float) -> void:
				_flash = v
				queue_redraw(), 1.0, 0.0, 1.2)
			await end.wait(0.6)

	func _draw() -> void:
		var is_open := _done >= _need
		var font := get_theme_default_font()
		if _flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size).grow(2), Color(1.0, 0.85, 0.35, _flash * 0.6))
		draw_texture(_icon, Vector2(0, 2), Color.WHITE if is_open else Color(0.6, 0.55, 0.75))
		var title := "Path of " + str(Roster.PATHS[_id]["title"])
		draw_string(font, Vector2(26, 10), "Unlocked: %s!" % title if is_open else title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("ffd83c") if is_open else Color("e8e0f8"))
		draw_string(font, Vector2(0, 10), "%d of %d" % [mini(_done, _need), _need], HORIZONTAL_ALIGNMENT_RIGHT, size.x, 10, Color("a898c8"))
		if is_open:
			draw_string(font, Vector2(26, 21), Roster.PATHS[_id]["say"], HORIZONTAL_ALIGNMENT_LEFT, size.x - 26, 10, Color("cbb8f4"))
			return
		var bar := Rect2(26, 15, size.x - 26, 6)
		draw_rect(bar, Color("0f0a16"))
		draw_rect(bar.grow(-1), Color("33264e"))
		draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(roundf((bar.size.x - 2) * clampf(_done / float(_need), 0, 1)), 4)), Color("b98cff"))
