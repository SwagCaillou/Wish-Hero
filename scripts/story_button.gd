class_name StoryButton
extends Button
## Opens the battle log. Draws its own little scroll.


func _init() -> void:
	custom_minimum_size = Vector2(26, 22)
	focus_mode = FOCUS_NONE


func _draw() -> void:
	var paper := Color("f0dcae")
	var shade := Color("b48a54")
	var ink := Color("6a4426")
	draw_rect(Rect2(9, 6, 9, 10), paper)
	# Rolled up at both ends.
	for roll: Rect2 in [Rect2(7, 4, 13, 3), Rect2(7, 15, 13, 3)]:
		draw_rect(roll, paper)
		draw_rect(Rect2(roll.position + Vector2(0, 2), Vector2(13, 1)), shade)
		draw_rect(Rect2(roll.position, Vector2(1, 3)), shade)
		draw_rect(Rect2(roll.position + Vector2(12, 0), Vector2(1, 3)), shade)
	for line: Rect2 in [Rect2(11, 8, 5, 1), Rect2(11, 10, 4, 1), Rect2(11, 12, 5, 1)]:
		draw_rect(line, ink)