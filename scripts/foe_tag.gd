class_name FoeTag
extends PanelContainer
## An enemy's name and what's known about it, over its head while the player chooses a spell
## or a target.

const WIDTH := 82.0

var foe: Fighter
## Someone tall to the right of them, with a symbol beside the head that shouldn't be covered.
var beside: Fighter
## Answers how far down the messages and buttons reach, where there are any.
var roof := func(_left: float, _right: float) -> float: return 1.0


func _init(who: Fighter, known: String) -> void:
	foe = who
	mouse_filter = MOUSE_FILTER_IGNORE
	modulate.a = 0.94
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	for line: Array in [[foe.title, "ffffff"], [known, "ffd83c" if "Weak" in known or "Immune" in known else "a898c8"]]:
		var label := Label.new()
		label.text = FitText.lines(line[0], WIDTH)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", Color(line[1]))
		column.add_child(label)
	add_child(column)


func _process(_delta: float) -> void:
	if not is_instance_valid(foe) or not foe.alive():
		queue_free()
		return
	# It follows the enemy, and stays on the screen even over a very tall one.
	var head := foe.get_global_transform_with_canvas() * Vector2(0, -foe.body_height * 2 - 17)
	var view := get_viewport_rect().size
	var edge: float = ScreenScale.safe_margin().x + 2
	var right := view.x - edge
	if is_instance_valid(beside) and beside.alive():
		right = minf(right, (beside.get_global_transform_with_canvas() * beside.hint_spot()).x - 3)
	var x := clampf(head.x - size.x / 2, edge, right - size.x)
	position = Vector2(x, maxf(head.y - size.y, roof.call(x, x + size.x) + 2)).round()
	queue_redraw()


## An arrow under it while the player picks a target. It's part of the tag, so it can be seen
## even over someone who is as tall as the screen.
func _draw() -> void:
	if is_instance_valid(foe) and foe.targeted:
		var tip := Vector2(clampf(roundf(foe.get_global_transform_with_canvas().origin.x - position.x), 8, size.x - 8), size.y + 5)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-6, -1), tip + Vector2(6, -1), tip + Vector2(0, 7)]), Color("1a0e1c"))
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-4, 0), tip + Vector2(4, 0), tip + Vector2(0, 5)]), Color("ffd83c"))