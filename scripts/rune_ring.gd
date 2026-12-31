class_name RuneRing
extends Control
## The battle menu: medallions on the edge of the magic circle around the wizard. It unfolds
## along the circle when it's the player's turn, and is gone while anyone acts. The circle
## itself is behind the wizard, see RuneSeal. What's on the menu is up to battle_hud.gd.
##
## It's a wheel: hold a finger on it and drag, and everything on it comes along. Let go and it
## rolls on a little and clicks into place. What leaves at one end comes back at the other.

## How far it's turned, in places, while it turns. The magic circle goes along with it.
signal turning(turn: float)
## It has come to rest.
signal turned(places: int)

const REACH := 92.0
const PLACES := 5
## How far to the right everything but the wish stands at most.
const INNER := 84.0
## From one place to the next, in degrees, more or less.
const APART := 27.0
## A finger that moves this far drags the wheel instead of tapping a button.
const DRAGS := 5.0
## How far out it can still be held, how much it rolls on, and how quickly it settles.
const HOLD := 46.0
const ROLLS := 0.2
const SETTLES := 13.0
## Where the five places are, in degrees. With more words beside them they need other ones.
const WAYS := [-55.0, -29.0, 0.0, 29.0, 55.0]
const WAYS_TALL := [-51.5, -21.7, 0.0, 21.7, 51.5]
const UNFOLDS := 0.26
const FOLDS := 0.14

## The buttons there are right now.
var buttons: Array[RuneButton] = []
## Answers whether something else is in front of the menu.
var blocked := func() -> bool: return false
## How far it's turned, in places: 1 is everything one place further down.
var turn := 0.0

## Where it's rolling to, and how fast the finger moved, in places a second.
var _goal := 0
var _speed := 0.0
var _held := false
var _is_dragged := false
var _is_moving := false
var _from := Vector2.ZERO
var _last := Vector2.ZERO
var _turn_before := 0.0
var _is_tall := false


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


## The middle of the circle on a screen this big. The wizard and everyone else stand by it.
static func middle(view: Vector2) -> Vector2:
	var margin: Vector2 = ScreenScale.safe_margin()
	return Vector2(50 + maxf(margin.x - 10, 0), view.y - maxf(margin.y, 13) - 94).round()


## Where words beside a place begin. is_tall: when some of them take more than one line.
static func words_from(view: Vector2, place: int, is_tall: bool) -> float:
	return middle(view).x + roundf(minf(cos(deg_to_rad((WAYS_TALL if is_tall else WAYS)[place])) * REACH, INNER)) + RuneButton.WORDS


## Puts these on the circle instead of whatever was there. from_middle: they come out of the
## middle, at the start of a turn. lit: the place that glows.
## start: how far it's turned already.
func lay(new_ones: Array[RuneButton], from_middle: bool, lit := -1, charge_before := 0.0, start := 0) -> void:
	for old in buttons:
		old.queue_free()
		remove_child(old)
	buttons = new_ones
	_held = false
	_goal = start
	turn = start
	_rest()
	_is_tall = buttons.any(func(button: RuneButton) -> bool: return button.look == "plain" and button.tall() > 26)
	var widest := 0.0
	for button in buttons:
		if button.look != "wish":
			widest = maxf(widest, button.words_wide(1.0))
	for button in buttons:
		match button.look:
			"wish":
				button.wide = ceili(maxf(button.words_wide() + 58, 116))
			"back":
				button.wide = 0
			_:
				button.wide = ceili(widest) + 54
		button.lit = button.place == lit
		if button.mouse_filter != MOUSE_FILTER_IGNORE:
			button.mouse_entered.connect(light.bind(button))
		add_child(button)
		button.settle(middle(size))
	_place_all()
	for button in buttons:
		button.unfold(UNFOLDS, from_middle, charge_before)


## Folds the menu up. It takes no more taps from now on.
func fold() -> void:
	_held = false
	_rest()
	for button in buttons:
		button.fold(FOLDS)
	buttons.clear()


## Lets one of them glow, and only that one.
func light(which: RuneButton) -> void:
	if not which.disabled and not _is_moving:
		for button in buttons:
			button.lit = button == which


## After the screen has changed its size.
func settle() -> void:
	for button in buttons:
		button.settle(middle(size))
	_place_all()


## The button with this name.
func named(title: String) -> RuneButton:
	for button in buttons:
		if button.title == title:
			return button
	return null


## How far to the right the words reach.
func words_end() -> float:
	return buttons.reduce(func(most: float, button: RuneButton) -> float: return maxf(most, button.words_end()), 0.0)


## The top of the highest medallion.
func top() -> float:
	return middle(size).y - 92.0


## Whether the finger on the screen has turned the wheel. Then letting go is no tap.
func was_dragged() -> bool:
	return _is_dragged


## Where something is on the wheel right now, counted from the top.
func slot(place: int) -> int:
	return posmod(place + roundi(turn), PLACES)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_is_dragged = false
			if _can_hold(event.position):
				_held = true
				_from = event.position
				_last = event.position
				_speed = 0.0
				_turn_before = turn
		elif _held:
			_held = false
			if _is_dragged:
				_goal = roundi(turn + clampf(_speed * ROLLS, -2.0, 2.0))
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and _can_hold(event.position):
		_goal += 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
		_is_moving = true
	elif event is InputEventMouseMotion and _held:
		if not _is_dragged and event.position.distance_to(_from) > DRAGS:
			_is_dragged = true
			_is_moving = true
			_last = event.position
		if _is_dragged:
			_drag_to(event.position)


## Holding it works anywhere on the circle and on the words beside it.
func _can_hold(at: Vector2) -> bool:
	if buttons.size() <= 2 or not is_visible_in_tree() or blocked.call():
		return false
	return at.distance_to(middle(size)) < REACH + HOLD or buttons.any(func(button: RuneButton) -> bool: return button.get_global_rect().has_point(at))


## The wheel follows the finger around the middle. Close to the middle that would be far too
## quick, so there it counts as further out.
func _drag_to(at: Vector2) -> void:
	var arm := _last - middle(size)
	var out := maxf(arm.length(), 55.0)
	var along := -arm.normalized().orthogonal()
	_last = at
	_turn_to(turn + rad_to_deg((at - middle(size) - arm).dot(along) / out) / APART)


func _process(delta: float) -> void:
	if _held:
		# Someone who stops before letting go wants it to stay there.
		_speed = lerpf(_speed, (turn - _turn_before) / maxf(delta, 0.001), 1.0 - exp(-delta * 18.0))
		_turn_before = turn
		return
	if not _is_moving:
		return
	var left := _goal - turn
	if absf(left) < 0.006:
		_turn_to(_goal)
		_rest()
		turned.emit(posmod(_goal, PLACES))
	else:
		_turn_to(turn + left * (1.0 - exp(-delta * SETTLES)))


func _turn_to(much: float) -> void:
	if roundi(much) != roundi(turn):
		Sounds.play("tap", -15.0, 1.4)
	turn = much
	# While it moves, it isn't bound to whole pixels, or it would jerk.
	get_viewport().gui_snap_controls_to_pixels = false
	_place_all()
	for button in buttons:
		button.lit = slot(button.place) == PLACES / 2 and not button.disabled
	turning.emit(turn)


func _rest() -> void:
	_is_moving = false
	if is_inside_tree():
		get_viewport().gui_snap_controls_to_pixels = true
	_place_all()


## Puts everything where it belongs, as far as the wheel is turned.
func _place_all() -> void:
	if buttons.is_empty():
		return
	var whole := floori(turn)
	var part := turn - whole
	var here := _ways(whole)
	var there := _ways(whole + 1) if part > 0.0 else here
	for button in buttons:
		var from: float = here[button]
		var to: float = there[button]
		var seen := 1.0
		var way := lerpf(from, to, part)
		if part > 0.0 and posmod(button.place + whole, PLACES) == PLACES - 1:
			# It leaves at the bottom and comes back at the top.
			way = from + APART * part if part < 0.5 else to - APART * (1.0 - part)
			seen = absf(part * 2.0 - 1.0)
		button.way = deg_to_rad(way)
		button.modulate.a = seen
		button.grows = _middle_of(button.place + turn)
		button.scale = Vector2.ONE * _scale(button, button.place + turn)
		button.settle(middle(size), _is_moving)


## 1 in the middle of the wheel, 0 one place further on.
func _middle_of(at: float) -> float:
	return 1.0 - clampf(absf(fposmod(at + 0.5, PLACES) - 0.5 - PLACES / 2), 0.0, 1.0)


## The wish is made for the middle, so it's smaller everywhere else. In steps that keep its
## pixels whole.
func _scale(button: RuneButton, at: float) -> float:
	if button.look != "wish":
		return 1.0
	var zoom := get_window().content_scale_factor if is_inside_tree() else 5.0
	return lerpf(roundf(0.8 * zoom) / zoom, 1.0, _middle_of(at))


## The angle of every button when the wheel rests at this turn. Usually these are the five
## places, but something tall pushes its neighbors further out.
func _ways(whole: int) -> Dictionary:
	var there: Array = []
	there.resize(PLACES)
	for button in buttons:
		there[posmod(button.place + whole, PLACES)] = button
	var ys: Array = (WAYS_TALL if _is_tall else WAYS).map(func(way: float) -> float: return sin(deg_to_rad(way)) * REACH)
	var center := PLACES / 2
	for side: int in [-1, 1]:
		var inner := center
		for step in range(1, center + 1):
			var at := center + side * step
			if there[at] == null:
				continue
			if there[inner] != null:
				var room := (_half(there[at], at) + _half(there[inner], inner)) + 1.0
				ys[at] = maxf(ys[at] * side, ys[inner] * side + room) * side
			inner = at
	var found := {}
	for at in PLACES:
		if there[at] != null:
			found[there[at]] = rad_to_deg(asin(clampf(ys[at] / REACH, -0.94, 0.94)))
	return found


func _half(button: RuneButton, at: int) -> float:
	return button.half_tall(_middle_of(at)) * _scale(button, at)
