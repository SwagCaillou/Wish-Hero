class_name SymbolTip
extends PanelContainer
## Tells what a small symbol means while the mouse rests on it. On a phone, tapping the
## symbol does the same, until the next tap.

const WIDTH := 170.0
## Symbols are tiny, so a near miss counts too.
const REACH := 4.0
const FAR_AWAY := Vector2(-1000, -1000)

## Returns the symbols on the screen right now, each as [area, title, words].
var symbols: Callable

var _title := Label.new()
var _words := Label.new()
var _pointer := FAR_AWAY


func _init(find: Callable) -> void:
	symbols = find
	mouse_filter = MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	_title.add_theme_color_override("font_color", Color("ffd83c"))
	for label: Label in [_title, _words]:
		column.add_child(label)
	add_child(column)
	hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_pointer = FAR_AWAY


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer = event.position


## Looks again every frame, because symbols come and go while the mouse stays put.
func _process(_delta: float) -> void:
	var found := []
	var nearest := INF
	for symbol: Array in symbols.call():
		var away: float = symbol[0].get_center().distance_to(_pointer)
		if symbol[0].grow(REACH).has_point(_pointer) and away < nearest:
			nearest = away
			found = symbol
	visible = not found.is_empty()
	if not visible:
		return
	_title.text = found[1]
	_words.text = FitText.lines(found[2], WIDTH)
	reset_size()
	var area: Rect2 = found[0]
	var view := get_viewport_rect().size
	var edge: float = ScreenScale.safe_margin().x + 2
	position = Vector2(clampf(area.get_center().x - size.x / 2, edge, view.x - edge - size.x), area.position.y - size.y - 3).round()
	if position.y < 2:
		position.y = area.end.y + 3


## The title and words for a symbol beside a fighter. count: the number shown next to it.
static func about(who: Fighter, id: String, count: int) -> Array:
	var turns := "%d more turn%s" % [count, "" if count == 1 else "s"]
	match id:
		"burn":
			return ["Burning", "Loses %d HP a turn, for %s." % [Battle.BURN_DAMAGE + int(Run.charm("burn_more")), turns]]
		"poison":
			return ["Poisoned", "Loses %d HP a turn, for %s." % [Battle.HERO_POISON if who.is_hero else Battle.POISON_DAMAGE, turns]]
		# Never more than this: combos are for players to find.
		"wet":
			return ["Wet", "Soaked for %s." % turns]
		"chill":
			return ["Chilled", "Cold for %s." % turns]
		"stun":
			return ["Stunned", "Can't do anything on its next turn."]
		"web":
			if who.grip > 0:
				return ["Snared", "Your staff hits 50%% weaker and the vines take %d HP a turn, for %s." % [who.grip, turns]]
			return ["Tangled", "Your staff hits 50%% weaker, for %s." % turns]
		"hex":
			return ["Cursed", "Nothing fills your wish bar, for %s." % turns]
		"power":
			return ["Enraged", "Its blows hurt more until the battle ends."]
		"guard":
			return ["Defending", "You take 50% less damage until your next turn."]
		"shield":
			return ["Shield", "Stops the next %d damage%s." % [count, "" if who.is_hero else ", until its next turn"]]
		"plan_attack":
			return ["Attack", "It's going to attack."]
		"plan_slam":
			return ["Big blow", "It's going to hit very hard. Defend to take 50% less."]
		"plan_guard":
			return ["Guard", "It's protecting itself this turn, and won't attack."]
		"plan_trick":
			return ["Trick", "It's up to something else, such as poison, a curse or healing."]
		"plan_unknown":
			return ["Unknown", "It's hiding what it will do next."]
	return [id.capitalize(), ""]
