class_name GearButton
extends Button
## Opens the pause menu. Draws its own little gear.


func _init() -> void:
	custom_minimum_size = Vector2(26, 22)
	focus_mode = FOCUS_NONE


func _draw() -> void:
	var ink := Color("e8e0f8")
	for part: Rect2 in [Rect2(12, 4, 3, 13), Rect2(7, 9, 13, 3), Rect2(9, 6, 9, 9), Rect2(8, 5, 2, 2), Rect2(17, 5, 2, 2), Rect2(8, 14, 2, 2), Rect2(17, 14, 2, 2)]:
		draw_rect(part, ink)
	draw_rect(Rect2(12, 9, 3, 3), Color("4a2f86"))