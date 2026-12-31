class_name RuneButton
extends BaseButton
## One place on the magic circle: a gold medallion and the ribbon beside it, which are one
## button together. The rim of the wish's medallion is the wish bar.

## Where the words start, from the middle of the medallion.
const WORDS := 23
const WORDS_WISH := 31
const LINE := 11

## "plain", "wish" (the big one), "back" (a small one without a ribbon) or "empty" (room for more).
var look := "plain"
var title := ""
var about := ""
var cost := ""
var fill := Color.WHITE
var icon: Texture2D
## Which of the five places on the circle it has, from the top.
var place := 0
## Where that is, as an angle.
var way := 0.0
## How wide the ribbon is.
var wide := 0
## From 0 to 1: how much bigger it is, because it's in the middle of the wheel. The wish is made
## big, so it's the other way around for it: see RuneRing.
var grows := 0.0
## Glows, because it's under the mouse or was the last one used.
var lit := false:
	set(value):
		lit = value
		queue_redraw()
## How far it has unfolded: the medallion moves along the circle first, then the ribbon opens.
var part := 1.0:
	set(value):
		part = value
		_move_front()
		queue_redraw()
## Whether it comes from the middle of the menu, or is just there.
var travels := true
## How full the wish bar is, and how much of a bar a wish needs.
var charge := 0.0
var notch := 0.5

var _shown_charge := 0.0
var _bar: ImageTexture
var _picture: Image
## The book and its sparkles move all the time, so they're drawn by themselves.
var _front := Control.new()
var _halos: Array[Sprite2D] = []
var _time := 0.0
var _tween: Tween


func _init(what: Dictionary) -> void:
	for key: String in what:
		set(key, what[key])
	focus_mode = FOCUS_NONE
	if look != "wish":
		return
	for light: Array in [[46, "a868ff"], [32, "ffe08a"]]:
		var halo := Sprite2D.new()
		halo.texture = RuneArt.glow(light[0], light[0])
		halo.self_modulate = Color(light[1])
		halo.show_behind_parent = true
		add_child(halo)
		_halos.append(halo)
	_front.mouse_filter = MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_book)
	add_child(_front)


## How tall the ribbon is: a line for the name, and the words under it.
func tall() -> int:
	return 32 if _is_big() else 15 + LINE * (title.count("\n") + about.count("\n") + int(about != ""))


## How much room the words take beside the medallion. at: how much bigger it is then.
func words_wide(at := grows) -> float:
	if look == "back":
		return 0.0
	var top := FitText.width(title, 20 if _is_big() else 10) * _swell(1.6, at) + (0.0 if cost == "" else FitText.width(cost) + 10)
	return maxf(top, FitText.width(about))


## Where the words end on the screen.
func words_end() -> float:
	return middle().x + (_words_from() + words_wide()) * scale.x if look != "back" else 0.0


## The middle of the medallion on the screen.
func middle() -> Vector2:
	return position + _middle()


## Half of its height when it's this much bigger.
func half_tall(at: float) -> float:
	return {"wish": 22.0, "back": 15.0}.get(look, (15.0 if tall() <= 26 else 18.0) + 7.0 * at)


## How big something is at 1, in steps that keep its pixels whole. Only plain ones swell.
func _swell(much: float, at := grows) -> float:
	if look not in ["plain", "empty"]:
		return 1.0
	var zoom := get_window().content_scale_factor if is_inside_tree() else 5.0
	return lerpf(1.0, roundf(much * zoom) / zoom, at)


## Goes to its place around the middle of the circle. smooth: it's on its way, so it doesn't have
## to be on a whole pixel.
func settle(around: Vector2, smooth := false) -> void:
	var half := half_tall(grows)
	size = Vector2(_middle().x + (18.0 if look == "back" else float(wide)), half * 2.0)
	pivot_offset = Vector2(_middle().x, half)
	position = around + _spot(way) - pivot_offset
	if not smooth:
		position = position.round()
	_move_front()
	queue_redraw()


## A spot on the circle, from its middle. In the middle of the menu, everything but the wish
## stands a little further in, so its words have as much room as beside it.
func _spot(at: float) -> Vector2:
	var spot := Vector2.from_angle(at) * RuneRing.REACH
	if look in ["plain", "empty"]:
		spot.x = minf(spot.x, RuneRing.INNER - 7.0 * grows)
	return spot


func unfold(seconds: float, from_middle: bool, charge_before := 0.0) -> void:
	travels = from_middle
	part = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "part", 1.0, seconds)
	if look == "wish":
		_fill(charge_before)
		if charge != charge_before:
			_tween.tween_method(_fill, charge_before, charge, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Folds up again and is gone. Taps don't count any more.
func fold(seconds: float) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	disabled = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "part", 0.0, seconds * part)
	_tween.tween_callback(queue_free)


func _is_big() -> bool:
	return look == "wish" and title == "Wish"


func _middle() -> Vector2:
	return Vector2({"wish": 25.0, "back": 16.0}.get(look, 18.0), roundf(size.y / 2.0))


func _words_from() -> int:
	return WORDS_WISH if look == "wish" else WORDS + roundi(7.0 * grows)


func _reach() -> int:
	return {"wish": 23, "back": 14}.get(look, 16)


## How far it still is from its place.
func _off() -> Vector2:
	if not travels:
		return Vector2.ZERO
	var there := 1.0 - pow(1.0 - part, 3.0)
	return (_spot(way * there) - _spot(way)).round()


func _process(delta: float) -> void:
	if look != "wish":
		return
	_time += delta
	var is_ready := charge >= notch
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	for i in _halos.size():
		_halos[i].modulate.a = 0.0 if not is_ready else part * ([0.5 + pulse * 0.25, 0.4 + pulse * 0.3][i] if charge >= 1.0 else [0.3, 0.0][i] + pulse * 0.08)
	if is_ready:
		_front.queue_redraw()


func _move_front() -> void:
	if look == "wish":
		_front.position = _middle() + _off()
		_front.modulate.a = clampf(part * 2.5, 0.0, 1.0)
		for halo in _halos:
			halo.position = _front.position
		_front.queue_redraw()


func _draw_book() -> void:
	WishArt.draw(_front, Vector2.ZERO, charge >= notch, _time)
	if charge >= 1.0:
		for i in 5:
			WishArt.sparkle(_front, Vector2.from_angle(i * 1.26 + 0.4) * (27 + i % 2 * 3), 2 + i % 2, sin(_time * 3.0 + i * 1.9))


## Paints the wish bar around the medallion, and a mark where a wish becomes possible.
func _fill(amount: float) -> void:
	_shown_charge = amount
	var reach := _reach()
	if _picture == null:
		_picture = Image.create_empty(reach * 2 + 9, reach * 2 + 9, false, Image.FORMAT_RGBA8)
	for spot: Array in RuneArt.bar_around(reach):
		_picture.set_pixelv(spot[0], spot[2] if spot[1] < amount else (Color("d8b45a") if absf(spot[1] - notch) < 0.007 else spot[3]))
	if _bar == null:
		_bar = ImageTexture.create_from_image(_picture)
	else:
		_bar.update(_picture)
	queue_redraw()


func _draw() -> void:
	var seen := clampf(part * 2.5, 0.0, 1.0)
	var open := clampf((part - 0.35) / 0.65, 0.0, 1.0)
	open = 1.0 - pow(1.0 - open, 2.0)
	var strength := 0.4 if look == "empty" or (disabled and mouse_filter != MOUSE_FILTER_IGNORE) else 1.0
	var at := _middle() + _off() + Vector2(0, 1 if is_pressed() and strength == 1.0 else 0)
	var reach := _reach()
	if lit and strength == 1.0 and look != "back":
		if wide > 0 and look != "wish":
			var light := RuneArt.glow(wide / 2 + 18, 20)
			draw_texture(light, at + Vector2(-20, -20), Color(1.0, 0.7, 0.24, 0.32 * open))
		var round_ := RuneArt.glow(reach + 10, reach + 10)
		var broad := round_.get_size() * _swell(1.4)
		draw_texture_rect(round_, Rect2(at - broad / 2, broad), false, Color(1.0, 0.85, 0.44, 0.75 * seen))
	if wide > 0:
		var kind := "dim" if strength < 1.0 else ("wish" if look == "wish" else ("lit" if lit else "plain"))
		var cloth := RuneArt.ribbon(kind, wide, tall())
		var high := tall() + 2 + roundf(7.0 * grows if look != "wish" else 0.0)
		draw_texture_rect_region(cloth, Rect2(at + Vector2(4, -roundf(high / 2.0)), Vector2(roundf(wide * open), high)), Rect2(0, 0, roundf(wide * open), tall() + 2), Color(1, 1, 1, seen))
	draw_set_transform(at, 0.0, Vector2.ONE * _swell(1.4))
	_medal(Vector2.ZERO, reach, strength, seen)
	draw_set_transform(Vector2.ZERO)
	if look == "back":
		RuneArt.say(self, title, at + Vector2(0, 4), RuneArt.GOLD if lit else Color.WHITE, seen, 1)
		return
	_words(at, strength, clampf((open - 0.3) / 0.7, 0.0, 1.0))


func _medal(at: Vector2, reach: int, strength: float, seen: float) -> void:
	# The parts of a medallion lie over each other, so they come in quickly instead of fading.
	if seen < 0.3:
		return
	RuneArt.medal(self, at, reach, fill, strength * (0.75 if look == "back" and not lit else 1.0))
	if look == "wish" and _bar:
		draw_texture(_bar, at - Vector2.ONE * (reach + 4))
	elif icon:
		draw_texture(icon, (at - icon.get_size() / 2).round(), Color.WHITE if strength == 1.0 else Color(0.62, 0.58, 0.7, 0.6))


func _words(at: Vector2, strength: float, seen: float) -> void:
	if seen <= 0.0:
		return
	var usable := strength == 1.0
	var from := at + Vector2(_words_from(), 0)
	if _is_big():
		RuneArt.say(self, title, from + Vector2(0, 4), RuneArt.GOLD if usable else Color("a89cc0"), seen, 0, 20)
		RuneArt.say(self, about, from + Vector2(0, 14), Color("e8d8ff") if usable else Color("a89cc0"), seen)
		return
	# In the middle of the wheel the name is bigger, and the rest makes room for it.
	var big := _swell(1.6)
	var more := roundf(6.0 * grows) if look != "wish" else 0.0
	var y := -tall() / 2 + LINE + int(more / 2)
	for line in title.split("\n"):
		draw_set_transform(from + Vector2(0, y), 0.0, Vector2.ONE * big)
		RuneArt.say(self, line, Vector2.ZERO, (RuneArt.GOLD if lit or cost != "" or look == "wish" else Color.WHITE) if usable else Color("a89cc0"), seen)
		draw_set_transform(Vector2.ZERO)
		y += LINE
	if cost != "":
		RuneArt.say(self, cost, from + Vector2(wide - 47 - roundf(7.0 * grows), -tall() / 2 + LINE + int(more / 2)), Color("8cc8ff") if usable else Color("ff7a6a"), seen, 2)
	for line in about.split("\n", false):
		RuneArt.say(self, line, from + Vector2(0, y), Color("e0d6f4") if usable else Color("9a90ae"), seen)
		y += LINE
