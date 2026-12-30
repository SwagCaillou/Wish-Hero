class_name FitText
extends RefCounted
## Text that's too long for one line goes on two, or more, instead of running past its box
## or the edge of the screen. Use it for anything whose length can change.


## Breaks text into as few lines as fit in this width, all about equally long.
static func lines(text: String, widest: float, size := 10) -> String:
	var done: Array[String] = []
	for part in text.split("\n"):
		var broken := _break(part, widest, size)
		var narrower := widest
		while narrower > 24 and broken.size() > 1:
			narrower -= 4
			var tighter := _break(part, narrower, size)
			if tighter.size() > broken.size():
				break
			broken = tighter
		done.append_array(broken)
	return "\n".join(done)


## How wide the longest line of a text is.
static func width(text: String, size := 10) -> float:
	var font := ThemeDB.get_project_theme().default_font
	var widest := 0.0
	for line in text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	return widest


static func _break(text: String, widest: float, size: int) -> Array[String]:
	var found: Array[String] = [""]
	for word in text.split(" "):
		var longer := word if found[-1] == "" else found[-1] + " " + word
		if found[-1] != "" and width(longer, size) > widest:
			found.append(word)
		else:
			found[-1] = longer
	return found
