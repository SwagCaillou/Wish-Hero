class_name WishBox
extends Control
## Where the player types a wish, in battle and on the map. It only lets through
## wishes that can be tried; the screen that opened it decides what happens.

signal wished(text: String)
## The player asked for something with a word the book doesn't know.
signal misunderstood(text: String)
signal closed

const NOT_HERE := "There is no such thing in this world."
const USED := "You already wished for that this run."
const HELP := "Name one thing, with one word to describe it. Each works once per run."
const UNKNOWN := "The magic doesn't know the word \"%s\"."
const CROWDED := "Only one word can describe a wish. Choose \"%s\" or \"%s\"."
const BARE := "\"%s\" only describes something. Name a thing too."
const RANKS := ["", "Common", "Rare", "Epic", "Legendary"]
const SPENT := "You already described a wish that way this run, so \"%s\" adds nothing."
const POWER := ["Your bar isn't full, so this wish will be weakened.", "Your bar is full. This wish will have all its power!"]
const ROW_HEIGHT := 26

var input := WishInput.new()
var hint := Label.new()
## Offers one word when the player types something close to it that the book doesn't have.
var similar := Button.new()

## How full the wish bar is.
var charge := 0.0

var _book: WishBook
var _power := Label.new()
var _column := VBoxContainer.new()


func _init(book: WishBook) -> void:
	_book = book
	set_anchors_preset(PRESET_FULL_RECT)
	hide()
	# Nearly solid behind the words, so what's on the screen doesn't run through them.
	var night := Gradient.new()
	night.offsets = [0.0, 0.42, 0.62]
	night.colors = [Color(0.04, 0.02, 0.1, 0.96), Color(0.04, 0.02, 0.1, 0.94), Color(0.04, 0.02, 0.1, 0.62)]
	var shades := GradientTexture2D.new()
	shades.gradient = night
	shades.width = 1
	shades.height = 280
	shades.fill_to = Vector2(0, 1)
	var dim := TextureRect.new()
	dim.texture = shades
	dim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dim.mouse_filter = MOUSE_FILTER_STOP
	dim.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dim)

	var title := Label.new()
	title.text = "What do you wish for?"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("ffd83c"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.placeholder_text = "type a wish..."
	input.max_length = 40
	input.keep_editing_on_text_submit = true
	input.size_flags_horizontal = SIZE_EXPAND_FILL
	input.custom_minimum_size.y = ROW_HEIGHT
	input.text_submitted.connect(submit)
	input.text_changed.connect(func(text: String) -> void:
		Sounds.play("type")
		_look_at(text))
	input.ghost_tapped.connect(func() -> void:
		Sounds.play("pick")
		set_text(_book.finish(input.text, Run.used_wishes) + " "))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.add_child(input)
	row.add_child(_button("Wish!", &"GoldButton", func() -> void: submit(input.text)))
	row.add_child(_button("Cancel", &"", close))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	similar.theme_type_variation = &"WordButton"
	similar.custom_minimum_size = Vector2(64, 24)
	similar.focus_mode = FOCUS_NONE
	similar.pressed.connect(func() -> void:
		Sounds.play("pick")
		set_text(_book.swap(input.text, _book.similar(input.text, Run.used_wishes))))
	var middle := CenterContainer.new()
	middle.custom_minimum_size.y = 24
	middle.add_child(similar)
	middle.add_child(_power)
	for part: Control in [title, row, middle, hint]:
		_column.add_child(part)
	# At the top, because the phone's keyboard covers the bottom half.
	_column.set_anchors_preset(PRESET_TOP_WIDE)
	_column.offset_top = 6
	_column.add_theme_constant_override("separation", 4)
	add_child(_column)


func open() -> void:
	var side: float = ScreenScale.safe_margin().x + 30
	_column.offset_left = side
	_column.offset_right = -side
	_power.text = POWER[int(charge >= 1.0)]
	_power.add_theme_color_override("font_color", Color("ffd85a") if charge >= 1.0 else Color("e8a070"))
	show()
	Sounds.play("book")
	input.edit()
	set_text("")


func close() -> void:
	input.release_focus()
	hide()
	closed.emit()


func set_text(text: String) -> void:
	input.text = text
	input.caret_column = text.length()
	# The phone's keyboard keeps its own copy of the text.
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		var place := Rect2(input.get_screen_position(), input.size * get_window().content_scale_factor)
		DisplayServer.virtual_keyboard_show(text, place, DisplayServer.KEYBOARD_TYPE_DEFAULT, input.max_length, text.length(), text.length())
	_look_at(text)


## Lets a wish through, or keeps the box open and says why not.
func submit(text: String) -> void:
	text = _book.finish(text, Run.used_wishes)
	var idea := _book.read(text, Run.used_wishes, Run.described)
	match idea.get("reason", ""):
		"empty":
			refuse("Type what you wish for.")
		"not_here":
			refuse(NOT_HERE)
		"used":
			refuse(USED)
		"crowded":
			refuse(CROWDED % idea["words"].slice(0, 2), false)
		"bare":
			refuse(BARE % idea["words"][0], false)
		"unknown":
			var word: String = idea["words"][0]
			Progress.note_unknown(word)
			misunderstood.emit(text)
			refuse(UNKNOWN % _short(word), false)
			# Ready to be typed over, without losing the rest of the wish.
			var at := input.text.to_lower().find(word)
			if at >= 0:
				input.select(at, at + word.length())
				input.caret_column = at + word.length()
		_:
			close()
			wished.emit(text)


## afresh: whether the next letter starts the wish over.
func refuse(why: String, afresh := true) -> void:
	_say(why, true)
	Sounds.play("refuse")
	input.edit()
	if afresh:
		input.select_all()


## Colors the words the magic understands and offers a nearly typed word's last letters.
func _look_at(text: String) -> void:
	input.show_marks(_book.marks(text, Run.used_wishes, Run.described), _book.ghost(text, Run.used_wishes))
	var word := _book.similar(text, Run.used_wishes)
	similar.visible = word != ""
	similar.text = word + "?"
	_power.visible = not similar.visible
	var idea := _book.read(text, Run.used_wishes, Run.described)
	var problem: String = {"not_here": NOT_HERE, "used": USED}.get(idea.get("reason", ""), "")
	if idea.get("reason", "") == "crowded":
		problem = CROWDED % idea["words"].slice(0, 2)
	elif _book.stranger(text) != "" and problem == "":
		problem = UNKNOWN % _short(_book.stranger(text))
	_power.text = POWER[int(charge >= 1.0)]
	if problem == "" and not idea.get("spent", []).is_empty():
		problem = SPENT % idea["spent"][0]
	_say(problem if problem != "" else HELP, problem != "")


func _short(word: String) -> String:
	return word if word.length() < 22 else word.left(20) + ".."


func _say(text: String, is_problem: bool) -> void:
	hint.text = text
	hint.add_theme_color_override("font_color", Color("ff9a8a") if is_problem else Color("a89cc0"))


func _button(text: String, look: StringName, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = look
	button.custom_minimum_size = Vector2(56, ROW_HEIGHT)
	# Taking the focus would close the phone's keyboard.
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(action)
	return button
