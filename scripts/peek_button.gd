class_name PeekButton
extends Button
## For the developer only: shows every enemy's weaknesses while testing. An open eye
## means it's on. Progress.DEVELOPER removes it from the game.


func _init() -> void:
	custom_minimum_size = Vector2(26, 22)
	focus_mode = FOCUS_NONE
	visible = Progress.DEVELOPER
	pressed.connect(func() -> void:
		Progress.set_show_weaknesses(not Progress.show_weaknesses)
		Sounds.play("tap")
		queue_redraw())


func _draw() -> void:
	var on := Progress.show_weaknesses
	var ink := Color("ffd83c") if on else Color("d8d0ea")
	for part: Rect2 in [Rect2(10, 7, 6, 1), Rect2(8, 8, 2, 1), Rect2(16, 8, 2, 1), Rect2(7, 9, 1, 2), Rect2(18, 9, 1, 2), Rect2(6, 10, 1, 1), Rect2(19, 10, 1, 1), Rect2(8, 11, 2, 1), Rect2(16, 11, 2, 1), Rect2(10, 12, 6, 1)]:
		draw_rect(part, ink)
	if on:
		draw_rect(Rect2(11, 8, 4, 4), ink)
		draw_rect(Rect2(12, 9, 2, 2), Color("2a1c4a"))
	else:
		for i in 10:
			draw_rect(Rect2(8 + i, 14 - i, 1, 1), Color("ff7a6a"))
