class_name Purse
extends Control
## The wizard's gold and bag, for wherever gold can be spent: a coin with the amount, and
## below it a small box for each item the bag can hold.

const SLOT := 18


func _init() -> void:
	custom_minimum_size = Vector2(Run.MAX_ITEMS * (SLOT + 2) - 2, 14 + SLOT)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var coin: Texture2D = load(WareCard.GOLD)
	var amount := str(Run.gold)
	var from := roundf((size.x - coin.get_width() - 3 - FitText.width(amount)) / 2)
	draw_texture(coin, Vector2(from, 0))
	for ink: Array in [[Vector2.ONE, Color("1a0e1c")], [Vector2.ZERO, Color("ffd83c")]]:
		draw_string(get_theme_default_font(), Vector2(from + coin.get_width() + 3, 9) + ink[0], amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ink[1])
	var held := []
	for i in Run.items.size():
		for n in Run.items[i]:
			held.append(i)
	for i in Run.MAX_ITEMS:
		var box := Rect2(i * (SLOT + 2), 14, SLOT, SLOT)
		draw_rect(box, Color("0f0a16"))
		draw_rect(box.grow(-1), Color("3a2c5c"))
		if i < held.size():
			var picture := Wares.icon({"kind": "item", "id": held[i]})
			draw_texture(picture, (box.get_center() - picture.get_size() / 2).floor())
