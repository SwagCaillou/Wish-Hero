class_name WishBox
extends Control
## Where the player types a wish, in battle and on the map. It only lets through
## wishes that can be tried; the screen that opened it decides what happens.

signal wished(text: String)
signal closed

const NOT_HERE := "There is no such thing in this world."
const USED := "You already wished for that this run."
const HELP := "Blue words hold power. Each wish works once per run."
const ROW_HEIGHT := 26

var input := WishInput.new()
var hint := Label.new()
var suggestions := HBoxContainer.new()

var _book: WishBook
var _column := VBoxContainer.new()


func _init(book: WishBook) -> void:
	_book = book
	set_anchors_preset(PRESET_FULL_RECT)
	hide()
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.02, 0.1, 0.62)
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
		set_text(_book.finish(input.text, Progress.wishes, Run.used_wishes) + " "))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.add_child(input)
	row.add_child(_button("Wish!", &"GoldButton", func() -> void: submit(input.text)))
	row.add_child(_button("Cancel", &"", close))
	suggestions.alignment = BoxContainer.ALIGNMENT_CENTER
	suggestions.custom_minimum_size.y = 24
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for part: Control in [title, row, suggestions, hint]:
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
	text = _book.finish(text, Progress.wishes, Run.used_wishes)
	var idea := _book.read(text, Run.used_wishes)
	match idea.get("reason", ""):
		"empty":
			refuse("Type what you wish for.")
		"not_here":
			refuse(NOT_HERE)
		"used":
			refuse(USED)
		_:
			close()
			wished.emit(text)


func refuse(why: String) -> void:
	_say(why, true)
	Sounds.play("refuse")
	input.edit()
	input.select_all()


## Colors the words the magic understands and offers the rest of the word.
func _look_at(text: String) -> void:
	var words := _book.suggest(text, Progress.wishes, Run.used_wishes)
	var ghost := _book.ghost(text, words)
	if ghost != "":
		words.remove_at(0)
	input.show_marks(_book.marks(text, Run.used_wishes), ghost)
	var problem: String = {"not_here": NOT_HERE, "used": USED}.get(_book.read(text, Run.used_wishes).get("reason", ""), "")
	_say(problem if problem != "" else HELP, problem != "")
	for button in suggestions.get_children():
		suggestions.remove_child(button)
		button.queue_free()
	for word in words.slice(0, 3):
		var button := _button(word, &"WordButton", func() -> void:
			Sounds.play("pick")
			set_text(_book.complete(input.text, word)))
		button.custom_minimum_size = Vector2(64, 24)
		suggestions.add_child(button)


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
