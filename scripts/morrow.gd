class_name Morrow
extends CanvasLayer
## The Wizard Book. Its name is Morrow, and it writes down whatever the wizard finds out: wishes
## made, creatures met, combos and the story. What isn't found yet is "???", and it never tells
## how to find it. It opens from the title screen, the map, and in battle on the wizard's own
## turn, for free.
##
## Everything is laid out for a book of 1376 x 640 and drawn as sharp as the screen. The empty
## book in assets/book is painted by plan/art-tools/morrow-art.ps1.

## It's closed again.
signal closed

const FONT := preload("res://assets/ui/pirata_one.ttf")
const BOOK := preload("res://assets/book/open.png")
const MARK := preload("res://assets/book/mark.png")
const MARK_ON := preload("res://assets/book/mark_on.png")
const MARKS := ["Wishes", "Creatures", "Combos", "Story"]

## What has to be on the screen: the book, its bookmarks and the way out.
const FRAME := Rect2(108, 0, 1246, 640)
const BOOK_AT := Rect2(60, 0, 1190, 640)
const COVER := Rect2(118, 24, 1074, 596)
## Where there's writing, on the left and on the right page.
const LEFT := Rect2(182, 60, 436, 524)
const RIGHT := Rect2(694, 60, 436, 524)
## One bare page in the picture of the book, for turning, and where the pages meet.
const LEAF := Rect2(656, 32, 514, 572)
const SPINE := 656.0
const FIRST_MARK := 128.0
const MARK_STEP := 66.0
const WAY_OUT := Vector2(1254, 74)
const TURNS := 0.34

const INK := Color("2c1a10")
const RED := Color("5a1512")
const BROWN := Color("6b4a2a")
const VIOLET := Color("4a1e8c")
## How rare a wish is, in ink: the same colors as WishShow's, dark enough for paper.
const RANK_INK := [Color("565c6c"), Color("4e5464"), Color("1a4a9c"), Color("6a2cb4"), Color("9a5208")]
const RANK_RING := [Color("8a90a0"), Color("9aa0b0"), Color("4ca4ff"), Color("b46cff"), Color("ffc62e")]

const KINDS := ["fire", "ice", "water", "lightning", "poison", "nature", "earth", "wind", "sharp", "heavy", "loud", "shiny", "holy", "shadow", "arcane", ""]
## Wishes on one page.
const ROWS := 6

const CREATURES := ["slime", "mossling", "weaver", "wolf", "boar", "goblin", "cutthroat", "poisoner", "archer", "hexer", "brute", "alpha", "elder", "treant", "widow", "warchief"]
const BOSSES := ["treant", "widow", "warchief"]
const CAN := {
	"double": "strikes twice", "slam": "heavy blows", "guard": "guards", "heal": "heals", "venom": "poisons",
	"web": "webs", "hex": "curses wishes", "rally": "rages",
}
## What Morrow has to say about each of them. A boss gets the second line once it's been freed.
const REMARKS := {
	"slime": ["Rain that forgot to dry."],
	"mossling": ["It grew where nobody walks. It would like to keep it that way."],
	"weaver": ["She works for someone larger."],
	"wolf": ["It does not hate you. It is hungry."],
	"boar": ["It has never gone around anything."],
	"goblin": ["He was sent to find me. He never asked why."],
	"cutthroat": ["Quiet, until it matters."],
	"poisoner": ["He has not tasted anything in years."],
	"archer": ["Patient, and always far away."],
	"hexer": ["The only one of them who can read. It has not made him wiser."],
	"brute": ["He was told to hold the crossing. Nobody told him to stop."],
	"alpha": ["The others eat when she has eaten."],
	"elder": ["Older than the path you came on."],
	"treant": ["I know this one. Ask me again when it is quiet.", "He asked to watch over the trees. I wrote down every word."],
	"widow": ["I know her hand. I will not read it to you yet.", "She asked that her children would never leave home. They never did."],
	"warchief": ["His name is in here, in very small letters.", "He asked that they would all look up to him. Now they do."],
}
## The night it begins, as it's told in the opening.
const NIGHT := [
	"She ran until she no longer knew the way back. They were getting closer.",
	"Then she fell. And under the roots of an old tree, something was glowing. She held on to it, and said the only thing she had left to wish for.",
	"The book was listening. It wrote down every word.",
	"She tore out the page, and ran. Nobody saw where.",
	"The rain came. The night went on. Two words were all that was left on the page.",
	"And because it was still a wish, somebody came.",
]

## Where it's open: which bookmark, what's chosen there, and which page of it.
var mark := 0
var sheet := 0

## What was chosen last under each bookmark.
var _chosen := ["none", "", "", ""]
var _root := Control.new()
var _dim := ColorRect.new()
var _book := Control.new()
## From the back to the front: the paper, pixel art, writing, and a page that's turning.
var _layers: Array[Layer] = []
## Screen pixels for each unit of the book.
var _fine := 1.0
## What can be tapped, as [where, what it does].
var _spots: Array = []
var _turning := 1.0
var _turns_back := false
## How the book was open before the page turned, as [mark, chosen, sheet].
var _before: Array = []
var _tween: Tween
var _pressed_at := Vector2.INF
var _summons: Dictionary
## Everything written on it right now, as [where, words].
var words: Array = []
## Which layer is being drawn, and onto what.
var _part := 0
var _on: Control

static var _cut := {}
static var _effects := {}
## Pictures turn white once nobody holds on to them, even while they're drawn.
static var _kept := {}


func _init() -> void:
	# Over everything but the curtain between two screens.
	layer = 60
	visible = false
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_dim.color = Color(0.03, 0.02, 0.06, 0.78)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dim)
	_book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.size = Vector2(1376, 640)
	_root.add_child(_book)
	for i in 4:
		var one := Layer.new()
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		one.set_anchors_preset(Control.PRESET_FULL_RECT)
		one.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if i == 1 else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		one.paint = _paint.bind(i)
		_layers.append(one)
		_book.add_child(one)
	_root.gui_input.connect(_on_input)


func _ready() -> void:
	get_window().size_changed.connect(_fit)
	_fit()


## at: which bookmark, or -1 for where it was open last. who: a creature to look up.
func open(at := -1, who := "") -> void:
	if visible:
		return
	if who != "" and who in _creatures():
		mark = 1
		_chosen[1] = who
		sheet = 0
	elif at >= 0:
		mark = at
		sheet = 0
	_choose_something()
	_fit()
	visible = true
	_turning = 1.0
	_redraw()
	Sounds.play("book")
	var rest := _book.position
	_restart().set_parallel()
	_tween.tween_property(_dim, "modulate:a", 1.0, 0.22).from(0.0)
	_tween.tween_property(_book, "modulate:a", 1.0, 0.18).from(0.0)
	_tween.tween_property(_book, "position:y", rest.y, 0.3).from(rest.y + 26.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func close() -> void:
	if not visible:
		return
	Sounds.play("tap")
	if _tween:
		_tween.kill()
	visible = false
	_fit()
	closed.emit()


## Turns to a bookmark.
func turn_to(at: int) -> void:
	if at == mark:
		return
	var old := [mark, _chosen[mark], sheet]
	mark = at
	sheet = 0
	_choose_something()
	_turn(old, old[0] > at)


## Looks at something else on the same page.
func choose(what: String) -> void:
	_chosen[mark] = what
	sheet = 0
	Sounds.play("tap")
	_redraw()


## The next page of what's chosen, or the one before.
func leaf(by: int) -> void:
	var next := clampi(sheet + by, 0, sheets() - 1)
	if next == sheet:
		return
	var old := [mark, _chosen[mark], sheet]
	sheet = next
	_turn(old, by < 0)


func chosen() -> String:
	return _chosen[mark]


## How many pages there are of what's chosen.
func sheets() -> int:
	match mark:
		0:
			return maxi(1, ceili(_made(_chosen[0]).size() / float(ROWS)))
		3:
			return NIGHT.size() if _chosen[3] == "night" else 1
	return 1


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _on_input(event: InputEvent) -> void:
	if event is not InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var at: Vector2 = _book.get_transform().affine_inverse() * event.position
	if event.pressed:
		_pressed_at = at
		return
	if _pressed_at == Vector2.INF:
		return
	var way := at - _pressed_at
	var from := _pressed_at
	_pressed_at = Vector2.INF
	if absf(way.x) > 60.0 and absf(way.x) > absf(way.y) * 1.5:
		if COVER.has_point(from):
			leaf(1 if way.x < 0.0 else -1)
		return
	if way.length() > 24.0:
		return
	for spot: Array in _spots:
		if spot[0].has_point(at):
			spot[1].call()
			return
	if not FRAME.has_point(at) or (at.x < COVER.position.x):
		close()


func _restart() -> Tween:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	return _tween


func _turn(old: Array, back: bool) -> void:
	_before = old
	_turns_back = back
	Sounds.play("page")
	_restart().tween_method(func(part: float) -> void:
		_turning = part
		_redraw(), 0.0, 1.0, TURNS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _redraw() -> void:
	for one in _layers:
		one.queue_redraw()


## As big as the screen allows, on whole screen pixels, clear of a phone's camera.
func _fit() -> void:
	if not is_inside_tree():
		return
	var zoom: float = get_window().content_scale_factor
	var screen := _root.get_viewport_rect().size * zoom
	var room := screen.x - ScreenScale.safe_margin().x * 2.0 * zoom
	_fine = minf(room / FRAME.size.x, screen.y / FRAME.size.y)
	_book.scale = Vector2.ONE * _fine / zoom
	_book.position = (((screen - FRAME.size * _fine) / 2.0 - FRAME.position * _fine) / zoom).round()
	_book.modulate.a = 1.0
	_dim.modulate.a = 1.0
	_redraw()


# --- What's known ---

func _creatures() -> Array:
	return CREATURES.filter(func(id: String) -> bool: return ResourceLoader.exists(Roster.ENEMIES[id]["art"] + "/idle.png"))


func _freed(id: String) -> bool:
	return int(Progress.bosses.get(id, {}).get("won", 0)) > 0


static func _of_kind(kind: String) -> Array:
	var all := WishBook.shared().wishes
	return all.keys().filter(func(id: String) -> bool: return kind in all[id]["types"] if kind != "" else all[id]["types"].is_empty())


## The wishes of a kind that have been made, the rarest first.
static func _made(kind: String) -> Array:
	var all := WishBook.shared().wishes
	var found := _of_kind(kind).filter(func(id: String) -> bool: return id in Progress.wishes)
	found.sort_custom(func(a: String, b: String) -> bool: return all[a]["rank"] > all[b]["rank"] or (all[a]["rank"] == all[b]["rank"] and a < b))
	return found


## Something that's been found is always open, if there is anything.
func _choose_something() -> void:
	match mark:
		0:
			if _chosen[0] != "none" and not _made(_chosen[0]).is_empty():
				return
			var best := "fire"
			for kind: String in KINDS:
				if _made(kind).size() > _made(best).size():
					best = kind
			_chosen[0] = best
		1:
			if _chosen[1] == "":
				var met := _creatures().filter(func(id: String) -> bool: return id in Progress.met)
				_chosen[1] = met[0] if not met.is_empty() else ""
		2:
			if _chosen[2] == "" and not Progress.combos.is_empty():
				_chosen[2] = Progress.combos[0]
		3:
			if _chosen[3] == "":
				_chosen[3] = "night"
	sheet = clampi(sheet, 0, sheets() - 1)


## What a wish does with a full wish bar.
static func does(id: String) -> String:
	var wish: Dictionary = WishBook.shared().wishes[id]
	var from := int(wish["hits"][0])
	var to := int(wish["hits"][1])
	match wish.get("kind", ""):
		"heal":
			return "Heals %d to %d HP" % [from, to]
		"shield":
			return "Shields you from %d to %d" % [from, to]
		"mana":
			return "Gives %d to %d MP" % [from, to]
		"fly":
			return "Nothing reaches you for a turn"
		"backfire":
			return "It turns on everyone, you too"
	var told := "%d to %d damage%s" % [from, to, " to all" if wish.get("all", false) else ""]
	for status: String in wish.get("inflicts", {}):
		told += ", %d%% %s" % [roundi(minf(wish["inflicts"][status], 0.95) * 100), status]
	return told


# --- Drawing ---

static func _picture(path: String) -> Texture2D:
	if not _kept.has(path):
		_kept[path] = load(path)
	return _kept[path]

## Goes through both pages once for each layer, and only draws what belongs to it.
func _paint(on: Control, part: int) -> void:
	_on = on
	_part = part
	if part == 0:
		for i in MARKS.size():
			if i != mark:
				on.draw_texture_rect(MARK, Rect2(1182, FIRST_MARK + i * MARK_STEP - 4, 158, 60), false)
		on.draw_texture_rect(MARK_ON, Rect2(1168, FIRST_MARK + mark * MARK_STEP - 4, 184, 60), false)
		on.draw_texture_rect(BOOK, BOOK_AT, false)
	if part == 3:
		_draw_turning_page()
		return
	if part == 2:
		_spots.clear()
		words.clear()
		for i in MARKS.size():
			_say(MARKS[i], Vector2(1206, FIRST_MARK + i * MARK_STEP + 35), 30, Color("ffe9b0") if i == mark else Color("ecdcb8"))
			_spots.append([Rect2(1192, FIRST_MARK + i * MARK_STEP - 7, 160, MARK_STEP), turn_to.bind(i)])
		_draw_way_out()
	var now := [mark, _chosen[mark], sheet]
	# The page that turns covers what changes.
	var halfway := _turning >= 0.5
	_write(true, now if halfway or _turns_back or _before.is_empty() else _before)
	_write(false, now if halfway or not _turns_back or _before.is_empty() else _before)


func _write(left: bool, at: Array) -> void:
	match at[0]:
		0:
			if left:
				_kinds(at[1])
			else:
				_wishes(at[1], at[2])
		1:
			if left:
				_all_creatures(at[1])
			else:
				_creature(at[1])
		2:
			if left:
				_all_combos(at[1])
			else:
				_combo(at[1])
		3:
			if left:
				_tales(at[1])
			else:
				_tale(at[1], at[2])


func _draw_way_out() -> void:
	_on.draw_circle(WAY_OUT, 30, Color("d4a048"), true, -1.0, true)
	_on.draw_circle(WAY_OUT, 27, Color("1c1030"), true, -1.0, true)
	for way: Vector2 in [Vector2(9, 9), Vector2(9, -9)]:
		_on.draw_line(WAY_OUT - way, WAY_OUT + way, Color("ffd860"), 4.5, true)
	_spots.append([Rect2(WAY_OUT - Vector2(46, 46), Vector2(98, 92)), close])


## A bare page that swings over the spine.
func _draw_turning_page() -> void:
	if _turning <= 0.0 or _turning >= 1.0:
		return
	var part := 1.0 - _turning if _turns_back else _turning
	var wide := cos(part * PI) * LEAF.size.x
	var source := Rect2((LEAF.position - BOOK_AT.position) * 2.0, LEAF.size * 2.0)
	var spot := Rect2(SPINE + minf(wide, 0.0), LEAF.position.y, absf(wide), LEAF.size.y)
	_on.draw_texture_rect_region(BOOK, Rect2(spot.position, Vector2(spot.size.x * (1.0 if wide > 0.0 else -1.0), spot.size.y)), source)
	# It's in its own shade while it stands up.
	_on.draw_rect(spot, Color(0.13, 0.07, 0.03, 0.42 * sin(part * PI)))


func _say(line: String, at: Vector2, tall: int, ink := INK, side := HORIZONTAL_ALIGNMENT_LEFT, wide := -1.0) -> void:
	if _part != 2:
		return
	if side == HORIZONTAL_ALIGNMENT_RIGHT:
		at.x -= _wide(line, tall)
	elif side == HORIZONTAL_ALIGNMENT_CENTER:
		at.x -= _wide(line, tall) / 2.0
	elif wide > 0.0:
		tall = _small_enough(line, tall, wide)
	words.append([Rect2(at.x, at.y - tall * 0.62, _wide(line, tall), tall * 0.62), line])
	_on.draw_string(FONT, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, ink, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, _fine)


static func _wide(line: String, tall: int) -> float:
	return FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x


static func _small_enough(line: String, tall: int, wide: float) -> int:
	while tall > 12 and _wide(line, tall) > wide:
		tall -= 1
	return tall


static func lines(text: String, tall: int, wide: float) -> PackedStringArray:
	var found := PackedStringArray()
	var row := ""
	for word in text.split(" "):
		var longer := word if row == "" else row + " " + word
		if row != "" and _wide(longer, tall) > wide:
			found.append(row)
			row = word
		else:
			row = longer
	found.append(row)
	return found


## Several lines under each other. Returns where the next one would go.
func _tell(text: String, at: Vector2, tall: int, ink: Color, wide: float, step: float) -> float:
	for row in lines(text, tall, wide):
		_say(row, at, tall, ink)
		at.y += step
	return at.y


## The name of a page, a few words across from it, and a line under both.
func _heading(page: Rect2, title: String, about := "") -> void:
	var room := page.size.x - (_wide(about, 28) + 18 if about != "" else 0.0)
	_say(title, page.position + Vector2(0, 44), 52, RED, HORIZONTAL_ALIGNMENT_LEFT, room)
	if about != "":
		_say(about, page.position + Vector2(page.size.x, 44), 28, BROWN, HORIZONTAL_ALIGNMENT_RIGHT)
	if _part == 0:
		var y := page.position.y + 62
		_on.draw_polygon(PackedVector2Array([Vector2(page.position.x, y), Vector2(page.end.x, y), Vector2(page.end.x, y + 2), Vector2(page.position.x, y + 2)]), PackedColorArray([RED, Color(RED, 0.05), Color(RED, 0.05), RED]))


func _cell(spot: Rect2, is_chosen: bool) -> void:
	if _part != 0:
		return
	_on.draw_rect(spot, Color("8a50ff34") if is_chosen else Color("7a552a1f"))
	_on.draw_rect(spot.grow(-1), Color("7a3fe0") if is_chosen else Color("6b4a2a55"), false, 2.5 if is_chosen else 1.0, true)


func _tap(spot: Rect2, action: Callable) -> void:
	if _part == 2 and (_turning >= 1.0 or _turning <= 0.0):
		_spots.append([spot, action])


## A dark disc for a symbol or a wish.
func _orb(at: Vector2, reach: float, ring := Color("8a6428"), fill := Color("241436")) -> void:
	if _part != 0:
		return
	_on.draw_circle(at + Vector2(0, 2), reach + 1.5, Color(0, 0, 0, 0.35), true, -1.0, true)
	_on.draw_circle(at, reach, ring, true, -1.0, true)
	_on.draw_circle(at, reach - 2.5, fill, true, -1.0, true)


func _symbol(picture: Texture2D, at: Vector2, reach: float, seen := 1.0) -> void:
	_orb(at, reach)
	_pixels(picture, Rect2(Vector2.ZERO, picture.get_size()), at, Vector2.ONE * reach * 1.36, 0.5, Color(1, 1, 1, seen))


static func _kind_picture(kind: String) -> Texture2D:
	return _picture("res://assets/book/kind_%s.png" % kind if kind != "" else "res://assets/ui/status_shield.png")


static func _status_picture(status: String) -> Texture2D:
	return _picture("res://assets/ui/status_%s.png" % status)


## Pixel art as big as fits into some room, every pixel the same size if that doesn't make it a
## lot smaller. at is the middle of it, and how high in it: 0.5 for the middle, 1 for the foot.
func _pixels(picture: Texture2D, from: Rect2, at: Vector2, room: Vector2, high := 0.5, tone := Color.WHITE) -> void:
	if _part != 1:
		return
	var most := minf(room.x / from.size.x, room.y / from.size.y) * _fine
	var step := floorf(most) if floorf(most) >= most * 0.74 else most
	var tall := from.size * step / _fine
	var corner := ((at - tall * Vector2(0.5, high)) * _fine).round() / _fine
	_on.draw_texture_rect_region(picture, Rect2(corner, tall), from, tone)


## The part of a cell that isn't empty.
static func _trimmed(path: String, cell: Rect2) -> Rect2:
	var key := "%s %s" % [path, cell]
	if not _cut.has(key):
		var sheet_: Texture2D = _picture(path)
		var inside := sheet_.get_image().get_region(Rect2i(cell)).get_used_rect()
		_cut[key] = Rect2(Vector2(inside.position) + cell.position, inside.size) if inside.has_area() else cell
	return _cut[key]


func _body(id: String, at: Vector2, room: Vector2, is_met: bool) -> void:
	if _part != 1:
		return
	var data: Dictionary = Roster.ENEMIES[id]
	var path: String = data["art"] + "/idle.png"
	_pixels(_picture(path), _trimmed(path, Rect2(Vector2.ZERO, data["cell"])), at, room, 1.0, Color(data.get("tint", "ffffff")) if is_met else Color(0, 0, 0, 0.42))


## What a wish looks like: the thing itself, whoever comes, or the magic when it strikes.
func _wish_picture(id: String, at: Vector2, reach: float) -> void:
	var wish: Dictionary = WishBook.shared().wishes[id]
	_orb(at, reach, RANK_RING[wish["rank"]], Color("3a2c60"))
	var room := Vector2.ONE * reach * 1.42
	var tone := Color(wish["tint"]).lightened(0.2) if wish.get("tint", "") != "" else Color.WHITE
	for folder: String in WishShow.PICTURES:
		var path: String = folder + wish.get("picture", "") + ".png"
		if wish.get("picture", "") != "" and ResourceLoader.exists(path):
			var picture: Texture2D = _picture(path)
			_pixels(picture, _trimmed(path, Rect2(Vector2.ZERO, picture.get_size())), at, room, 0.5, tone)
			return
	if _summons.is_empty():
		_summons = JSON.parse_string(FileAccess.get_file_as_string(WishShow.SUMMONS))
	var who: String = wish.get("actor", "").split(",")[0].strip_edges()
	if _summons.has(who) and ResourceLoader.exists(_summons[who]["art"] + "/idle.png"):
		var path: String = _summons[who]["art"] + "/idle.png"
		_pixels(_picture(path), _trimmed(path, Rect2(0, 0, _summons[who]["w"], _summons[who]["h"])), at, room, 0.5, tone)
		return
	if _part != 0:
		return
	if _effects.is_empty():
		_effects = JSON.parse_string(FileAccess.get_file_as_string("res://assets/effects/effects.json"))
	var info: Dictionary = _effects.get(wish.get("effect", ""), {})
	if info.is_empty():
		return
	var cell := Vector2(info["w"], info["h"])
	var frame := int(info["hit"])
	var path := "res://assets/effects/%s.png" % wish["effect"]
	var from := _trimmed(path, Rect2(Vector2(frame % int(info["cols"]), frame / int(info["cols"])) * cell, cell))
	var tall := from.size * minf(room.x / from.size.x, room.y / from.size.y)
	_on.draw_texture_rect_region(_picture(path), Rect2(at - tall / 2.0, tall), from, tone)


## The nth place in four rows of four.
static func _place(n: int) -> Rect2:
	return Rect2(LEFT.position + Vector2(n % 4 * 111.0, 78 + floorf(n / 4.0) * 109.0), Vector2(102, 100))


# --- Wishes ---

static func kind_name(kind: String) -> String:
	return kind.capitalize() if kind != "" else "Blessings"


func _kinds(at: String) -> void:
	_heading(LEFT, "Wishes", "%d of %d" % [Progress.wishes.filter(func(id: String) -> bool: return WishBook.shared().wishes.has(id)).size(), WishBook.shared().wishes.size()])
	for i in KINDS.size():
		var kind: String = KINDS[i]
		var spot := _place(i)
		var made := _made(kind).size()
		_cell(spot, kind == at)
		_symbol(_kind_picture(kind), spot.position + Vector2(51, 29), 22, 1.0 if made > 0 else 0.4)
		_say(kind_name(kind), spot.position + Vector2(51, 73), 22, INK if made > 0 else Color(BROWN, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
		_say("%d of %d" % [made, _of_kind(kind).size()], spot.position + Vector2(51, 92), 18, BROWN if made > 0 else Color(BROWN, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
		_tap(spot, choose.bind(kind))


func _wishes(kind: String, page: int) -> void:
	var made := _made(kind)
	_heading(RIGHT, kind_name(kind), "%d of %d" % [made.size(), _of_kind(kind).size()])
	if made.is_empty():
		_tell("Nothing is written here yet." if Progress.wishes.is_empty() else "You haven't wished for anything like this yet.", RIGHT.position + Vector2(0, 112), 28, VIOLET, RIGHT.size.x, 32)
		return
	var shown := made.slice(page * ROWS, (page + 1) * ROWS)
	for i in shown.size():
		var id: String = shown[i]
		var rank: int = WishBook.shared().wishes[id]["rank"]
		var top := RIGHT.position + Vector2(0, 78 + i * 67.0)
		# Morrow crosses out a wish that has been granted, and it's clean again in the next run.
		var is_used: bool = Run.active and id in Run.used_wishes
		_wish_picture(id, top + Vector2(29, 29), 29)
		var rarity: String = "Used" if is_used else WishBox.RANKS[rank]
		var room := RIGHT.size.x - 72 - _wide(rarity, 22) - 12
		var title := id.left(1).to_upper() + id.substr(1)
		var tall := _small_enough(title, 30, room)
		_say(title, top + Vector2(72, 27), tall, Color(INK, 0.55) if is_used else INK)
		if is_used and _part == 2:
			_on.draw_line(top + Vector2(68, 19), top + Vector2(76 + _wide(title, tall), 17), Color(RED, 0.85), 2.5, true)
		_say(rarity, top + Vector2(RIGHT.size.x, 27), 22, BROWN if is_used else RANK_INK[rank], HORIZONTAL_ALIGNMENT_RIGHT)
		_say(does(id), top + Vector2(72, 53), 22, BROWN, HORIZONTAL_ALIGNMENT_LEFT, RIGHT.size.x - 72)
	_say("With a full wish bar", Vector2(RIGHT.position.x, 584), 20, BROWN)
	_corner(page, maxi(1, ceili(made.size() / float(ROWS))))


## Which page this is, with an arrow to the next and to the one before.
func _corner(page: int, of: int) -> void:
	if of < 2:
		return
	var middle := Vector2(RIGHT.end.x - 70, 576)
	_say("%d of %d" % [page + 1, of], middle + Vector2(0, 8), 23, BROWN, HORIZONTAL_ALIGNMENT_CENTER)
	for way: int in [-1, 1]:
		var there := page + way >= 0 and page + way < of
		var tip := middle + Vector2(way * 62, 0)
		if _part == 2:
			_on.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-way * 15, -11), tip + Vector2(-way * 15, 11)]), RED if there else Color(BROWN, 0.3))
		_tap(Rect2(tip.x - 45 + way * 14, 546, 72, 60), leaf.bind(way))


# --- Creatures ---

func _all_creatures(at: String) -> void:
	var all := _creatures()
	var met := all.filter(func(id: String) -> bool: return id in Progress.met)
	_heading(LEFT, "Creatures", "%d of %d met" % [met.size(), all.size()])
	for i in all.size():
		var id: String = all[i]
		var spot := _place(i)
		var is_met := id in met
		_cell(spot, id == at)
		_body(id, spot.position + Vector2(51, 73), Vector2(92, 66), is_met)
		var title: String = Roster.ENEMIES[id]["title"].trim_prefix("The ") if is_met else "???"
		_say(title, spot.position + Vector2(51, 92), _small_enough(title, 21, 94), INK if is_met else Color(BROWN, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
		if is_met:
			_tap(spot, choose.bind(id))


func _creature(id: String) -> void:
	if id == "" or id not in Progress.met:
		_heading(RIGHT, "Creatures")
		_tell("You haven't met anyone yet. You will.", RIGHT.position + Vector2(0, 112), 28, VIOLET, RIGHT.size.x, 32)
		return
	var data: Dictionary = Roster.ENEMIES[id]
	_heading(RIGHT, data["title"], "Boss" if id in BOSSES else "")
	_body(id, Vector2(RIGHT.get_center().x, 330), Vector2(360, 184), true)
	var y := 372.0
	var weak: Array = data["weak"]
	_facts("Weak to", y, weak.filter(func(type: String) -> bool: return type in Progress.weaknesses.get(id, [])).map(_kind_picture), weak.size())
	y += 46
	var open_to: Dictionary = data.get("open", {})
	var never := open_to.keys().filter(func(status: String) -> bool: return open_to[status] <= 0.0)
	if not never.is_empty():
		_facts("Immune to", y, never.filter(func(status: String) -> bool: return status in Progress.immunities.get(id, [])).map(_status_picture), never.size())
		y += 46
	_say("Can do", Vector2(RIGHT.position.x, y + 9), 27, BROWN)
	var can: Array = data["moves"].keys().filter(func(move: String) -> bool: return CAN.has(move)).map(func(move: String) -> String: return "vines" if move == "web" and id == "treant" else CAN[move])
	y = _tell(", ".join(can) if not can.is_empty() else "bites", Vector2(RIGHT.position.x + 128, y + 9), 25, INK, RIGHT.size.x - 128, 28)
	var remark: String = REMARKS[id][-1] if _freed(id) else REMARKS[id][0]
	var rows := lines(remark, 27, RIGHT.size.x)
	_tell(remark, Vector2(RIGHT.position.x, maxf(y + 14, 590 - rows.size() * 30.0)), 27, VIOLET, RIGHT.size.x, 30)


## What's been found, as symbols, and "???" if that isn't all of it.
func _facts(title: String, y: float, found: Array, of: int) -> void:
	_say(title, Vector2(RIGHT.position.x, y + 9), 27, BROWN)
	var x := RIGHT.position.x + 128
	for picture: Texture2D in found:
		_symbol(picture, Vector2(x + 19, y), 19)
		x += 48
	if found.size() < of:
		_say("???", Vector2(x + 2, y + 9), 27, Color(BROWN, 0.7))


# --- Combos ---

func _all_combos(at: String) -> void:
	var all := Roster.COMBOS.keys()
	_heading(LEFT, "Combos", "%d of %d" % [all.filter(func(id: String) -> bool: return id in Progress.combos).size(), all.size()])
	for i in all.size():
		var id: String = all[i]
		var spot := Rect2(LEFT.position + Vector2(0, 80 + i * 84.0), Vector2(LEFT.size.x, 74))
		var is_found := id in Progress.combos
		_cell(spot, id == at and is_found)
		if not is_found:
			_say("???", spot.position + Vector2(spot.size.x / 2, 47), 30, Color(BROWN, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
			continue
		_symbol(_status_picture(Roster.COMBOS[id]["needs"]), spot.position + Vector2(40, 37), 24)
		_say("+", spot.position + Vector2(76, 47), 30, BROWN, HORIZONTAL_ALIGNMENT_CENTER)
		_symbol(_kind_picture(Roster.COMBOS[id]["type"]), spot.position + Vector2(112, 37), 24)
		_say(Roster.COMBOS[id]["title"].trim_suffix("!"), spot.position + Vector2(158, 48), 32, INK)
		_tap(spot, choose.bind(id))


func _combo(id: String) -> void:
	if id not in Progress.combos:
		_heading(RIGHT, "Combos")
		_tell("Some kinds of magic do more together. I will write it down when you find out how.", RIGHT.position + Vector2(0, 112), 28, VIOLET, RIGHT.size.x, 32)
		return
	var combo: Dictionary = Roster.COMBOS[id]
	_heading(RIGHT, combo["title"].trim_suffix("!"))
	var middle := RIGHT.get_center().x
	_symbol(_status_picture(combo["needs"]), Vector2(middle - 96, 214), 50)
	_say("+", Vector2(middle, 228), 48, BROWN, HORIZONTAL_ALIGNMENT_CENTER)
	_symbol(_kind_picture(combo["type"]), Vector2(middle + 96, 214), 50)
	_say({"wet": "Wet", "chill": "Chilled", "burn": "Burning", "poison": "Poisoned"}[combo["needs"]], Vector2(middle - 96, 296), 26, BROWN, HORIZONTAL_ALIGNMENT_CENTER)
	_say(kind_name(combo["type"]), Vector2(middle + 96, 296), 26, BROWN, HORIZONTAL_ALIGNMENT_CENTER)
	var y := _tell(combo["say"], Vector2(RIGHT.position.x, 354), 29, VIOLET, RIGHT.size.x, 33) + 16
	for fact in combo_facts(id):
		y = _tell(fact, Vector2(RIGHT.position.x, y), 27, INK, RIGHT.size.x, 31) + 4


static func combo_facts(id: String) -> PackedStringArray:
	var combo: Dictionary = Roster.COMBOS[id]
	var facts := PackedStringArray()
	if combo["boost"] > 1.0:
		facts.append("The blow hits %d%% harder." % roundi((combo["boost"] - 1.0) * 100))
	if combo.has("stun"):
		facts.append("They lose their next turn.")
	if combo.has("spread"):
		facts.append("Every other enemy burns too.")
	if combo.has("blast"):
		facts.append("%d damage to every enemy." % combo["blast"])
	return facts


# --- Story ---

func _tales(at: String) -> void:
	_heading(LEFT, "Story")
	var rows := [["night", "The night it began", Progress.seen_opening]]
	for id: String in BOSSES:
		if id in _creatures():
			rows.append([id, Voices.freed(id).get("who", ""), _freed(id)])
	for i in rows.size():
		var id: String = rows[i][0]
		var spot := Rect2(LEFT.position + Vector2(0, 80 + i * 92.0), Vector2(LEFT.size.x, 82))
		_cell(spot, id == at and rows[i][2])
		var picture := Rect2(spot.position + Vector2(8, 8), Vector2(117, 66))
		if id == "night":
			if _part == 0 and rows[i][2]:
				_on.draw_texture_rect(_picture("res://assets/opening/page_1.jpg"), picture, false)
		else:
			_body(id, Vector2(picture.get_center().x, picture.end.y), picture.size, rows[i][2])
		_say(rows[i][1] if rows[i][2] else "???", spot.position + Vector2(146, 51), 31, INK if rows[i][2] else Color(BROWN, 0.6), HORIZONTAL_ALIGNMENT_LEFT, 276)
		if rows[i][2]:
			_tap(spot, choose.bind(id))
	_say("The other pages are still empty.", Vector2(LEFT.position.x, 584), 22, Color(VIOLET, 0.8))


func _tale(id: String, page: int) -> void:
	if id == "night":
		if not Progress.seen_opening:
			_heading(RIGHT, "Story")
			_tell("Nothing is written here yet.", RIGHT.position + Vector2(0, 112), 28, VIOLET, RIGHT.size.x, 32)
			return
		_heading(RIGHT, "The night it began")
		var picture := Rect2(RIGHT.position + Vector2(0, 80), Vector2(RIGHT.size.x, RIGHT.size.x * 0.5625))
		if _part == 0:
			_on.draw_rect(picture.grow(3), Color("3a2218"))
			_on.draw_texture_rect(_picture("res://assets/opening/page_%d.jpg" % (page + 1)), picture, false)
		_tell(NIGHT[page], Vector2(RIGHT.position.x, picture.end.y + 42), 27, INK, RIGHT.size.x, 32)
		_corner(page, NIGHT.size())
		return
	var freed := Voices.freed(id)
	_heading(RIGHT, freed["who"])
	_body(id, Vector2(RIGHT.get_center().x, 340), Vector2(360, 190), true)
	_say("They called it %s." % Roster.ENEMIES[id]["title"].replace("The ", "the "), Vector2(RIGHT.get_center().x, 384), 25, BROWN, HORIZONTAL_ALIGNMENT_CENTER)
	var y := _tell(REMARKS[id][1], Vector2(RIGHT.position.x, 440), 28, VIOLET, RIGHT.size.x, 32) + 12
	_tell("\u201c%s\u201d" % Voices.all()[id]["freed"]["first"], Vector2(RIGHT.position.x, y), 27, INK, RIGHT.size.x, 31)


## One of the sheets everything is drawn on.
class Layer extends Control:
	var paint: Callable

	func _draw() -> void:
		paint.call(self)
