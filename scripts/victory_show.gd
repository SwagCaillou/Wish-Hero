class_name VictoryShow
extends Node
## The moment after a battle is won, before the rewards. The wizard raises the staff in a burst
## of light, VICTORY lands above the field, and a line tells how it went. After a boss, its name
## breaks to pieces first. A tap moves on.

## What's said about a battle. Whatever fits best comes first; only one is said.
const SAYS := {
	"treant": ["The old roots let go. The forest breathes out."],
	"widow": ["Her threads fall slack, one after another."],
	"warchief": ["The clan has no chief now, and it knows who took him."],
	"mini": ["The river crossing is yours."],
	"close": ["You are still standing. Barely.", "That was close. Too close.", "One more blow would have ended it."],
	"untouched": ["They never laid a hand on you.", "Not a scratch on you."],
	"wish": ["The forest will remember that wish.", "Your wish had the last word."],
	"elite": ["Few walk away from a fight like that.", "That one had never lost before."],
	"quick": ["Over before it began."],
	"any": ["The forest falls quiet.", "Nothing moves anymore.", "You catch your breath.", "The path lies open again.", "Somewhere, a bird dares to sing again."],
}
const WORDS := Color("f4ecff")
const NUMBERS := Color("c0aee4")

var _stage: Node2D
var _show: WishShow
var _hurried := false
var _words := Node2D.new()
var _lines: Array = []
var _seen := 0.0:
	set(value):
		_seen = value
		_words.queue_redraw()


func _init(stage: Node2D, show: WishShow) -> void:
	_stage = stage
	_show = show
	_words.z_index = 36
	_words.draw.connect(_draw_words)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_hurried = true


## The line for a battle. how: {"kind", "boss", "hp" (as a part of all of it), "hurt", "turns", "by_wish"}.
static func say(how: Dictionary) -> String:
	var fits := "any"
	if SAYS.has(how["boss"]):
		fits = how["boss"]
	elif how["hp"] <= 0.25:
		fits = "close"
	elif how["kind"] == "mini":
		fits = "mini"
	elif how["hurt"] == 0:
		fits = "untouched"
	elif how["by_wish"] and randf() < 0.6:
		fits = "wish"
	elif how["kind"] == "elite":
		fits = "elite"
	elif how["turns"] <= 2:
		fits = "quick"
	return SAYS[fits].pick_random()


## lines: what's written under it. boss: whose name breaks first, or "".
func play(hero: Fighter, lines: Array, boss: String) -> void:
	var view := _stage.get_viewport_rect().size
	var tone := Color("ffd45a")
	_lines = lines
	_show.darken(0.62, 0.35)
	var spot := Vector2(roundf(view.x / 2), 71)
	if boss != "":
		var fallen := BigName.new(boss, BossCard.TONES.get(boss, tone))
		fallen.position = spot
		_stage.add_child(fallen)
		fallen.slam()
		Sounds.play("boom", -9.0, 0.7)
		await _wait(0.95)
		fallen.shatter()
		Sounds.play("earth", -2.0, 0.8)
		Sounds.play("boom", -4.0, 0.6)
		_show.shake(6.0)
		_show.blink(0.2, tone)
		await _wait(0.6)

	# The staff goes up, and light runs into it and bursts.
	var staff := hero.position + Vector2(26, -74)
	var light := WishLight.new(tone)
	light.gather_at = staff
	light.ground = hero.position
	_stage.add_child(light)
	light.pull = 0.6 if boss != "" else 0.35
	if hero.alive():
		hero.act("wish")
		_show.hold_staff_up(hero)
	await _wait(0.42)
	light.pull = 0.0
	light.splash(staff, 96.0 if boss != "" else 66.0, 70 if boss != "" else 36, Vector2.ZERO, tone)

	var word := BigName.new("victory", tone)
	word.position = spot
	_stage.add_child(word)
	word.slam()
	Sounds.play("arcane", -9.0, 0.8)
	await _wait(BigName.LEAD)
	Sounds.play("victory")
	Sounds.play("boom", -8.0 if boss != "" else -14.0, 0.9)
	_show.blink(0.26 if boss != "" else 0.14, tone)
	_show.shake(7.0 if boss != "" else 3.0)
	_words.position = spot + Vector2(0, 71)
	_stage.add_child(_words)
	create_tween().tween_property(self, "_seen", 1.0, 0.35).set_delay(0.3)
	await _wait(0.9)
	if boss != "":
		# Once isn't enough for a boss.
		for burst: Vector2 in [Vector2(0.34, 0.2), Vector2(0.68, 0.16), Vector2(0.5, 0.3)]:
			light.splash((view * burst).round(), 58.0, 26, Vector2.ZERO, [tone, Color("b46cff"), Color("6cb0ff")].pick_random())
			Sounds.play("arcane", -10.0, randf_range(0.9, 1.2))
			await _wait(0.26)
	await _wait(1.5 if boss != "" else 1.05)

	word.leave()
	_show.calm()
	create_tween().tween_property(self, "_seen", 0.0, 0.25)
	if hero.alive():
		hero.act("idle")
	await _wait(0.35, true)
	_words.queue_free()
	light.queue_free()


func _draw_words() -> void:
	for i in _lines.size():
		RuneArt.say(_words, _lines[i], Vector2(0, i * 14), WORDS if i == 0 else NUMBERS, _seen, 1)


## surely: even after a tap.
func _wait(seconds: float, surely := false) -> void:
	while seconds > 0.0 and (surely or not _hurried) and is_inside_tree():
		await get_tree().process_frame
		seconds -= get_process_delta_time()
