class_name BookButton
extends Button
## Opens the Wizard Book, see Morrow. Draws its own little book.


func _init() -> void:
	custom_minimum_size = Vector2(26, 22)
	focus_mode = FOCUS_NONE


func _draw() -> void:
	var cover := Color("a03428")
	var paper := Color("f0dcae")
	# Closed, seen from the front: pages at the bottom, the spine on the left, a gold clasp.
	draw_rect(Rect2(7, 4, 13, 14), Color("5a1512"))
	draw_rect(Rect2(9, 4, 11, 11), cover)
	draw_rect(Rect2(8, 15, 11, 2), paper)
	draw_rect(Rect2(8, 16, 11, 1), Color("b48a54"))
	for part: Rect2 in [Rect2(13, 6, 3, 7), Rect2(11, 8, 7, 3)]:
		draw_rect(part, Color("ffd860"))
	draw_rect(Rect2(14, 9, 1, 1), cover)
