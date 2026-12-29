class_name SoundButton
extends Button
## Turns all sound on or off. Draws its own little speaker.


func _init() -> void:
	custom_minimum_size = Vector2(26, 22)
	focus_mode = FOCUS_NONE
	pressed.connect(func() -> void:
		Sounds.toggle()
		Sounds.play("tap")
		queue_redraw())


func _draw() -> void:
	var on := Progress.sound_on
	var ink := Color.WHITE if on else Color("8c84a0")
	draw_rect(Rect2(7, 9, 3, 4), ink)
	for i in 3:
		draw_rect(Rect2(10 + i, 8 - i, 1, 6 + i * 2), ink)
	if on:
		draw_rect(Rect2(15, 9, 1, 4), ink)
		draw_rect(Rect2(17, 7, 1, 8), ink)
	else:
		for i in 4:
			draw_rect(Rect2(15 + i, 9 + i, 1, 1), Color("ff7a6a"))
			draw_rect(Rect2(18 - i, 9 + i, 1, 1), Color("ff7a6a"))
