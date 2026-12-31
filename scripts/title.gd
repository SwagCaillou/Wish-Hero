extends Control
## The title screen.

@onready var _backdrop: TextureRect = $Backdrop
@onready var _found: Label = $Column/Found
var _leaving := false


func _ready() -> void:
	Sounds.music("title")
	if ResourceLoader.exists(Battle.PRIVATE_BACKDROP):
		_backdrop.texture = load(Battle.PRIVATE_BACKDROP)
	$Gear.position.x -= ScreenScale.safe_margin().x
	var menu := PauseMenu.new("title")
	add_child(menu)
	$Gear.pressed.connect(menu.open)
	menu.opening_asked.connect(_tell_story_again)
	var achievements := Achievements.new()
	add_child(achievements)
	$Column/More/Achievements.pressed.connect(achievements.open)
	var morrow := Morrow.new()
	add_child(morrow)
	$Column/More/Book.pressed.connect(func() -> void: morrow.open())
	var sanctum := Sanctum.new()
	add_child(sanctum)
	$Column/More/Sanctum.pressed.connect(sanctum.open)
	# A run saved by an older version can't be continued.
	var saved := Run.load_run()
	$Column/Continue.visible = saved
	$Column/Play.text = "New run" if saved else "Play"
	$Column/Continue.pressed.connect(_open_map.bind(false))
	$Column/Play.pressed.connect(_open_map.bind(true))
	_found.text = "Wishes discovered: %d of %d" % [Progress.wishes.size(), WishBook.new().wishes.size()]
	var hero := Fighter.new()
	hero.is_hero = true
	hero.setup("hero", Roster.HERO)
	_backdrop.add_child(hero)
	sanctum.closed.connect(hero.dress)
	hero.position = Vector2(_backdrop.size.x / 2 - 170, 214)


func _open_map(fresh: bool) -> void:
	if _leaving:
		return
	_leaving = true
	Sounds.play("book")
	await Curtain.close(self)
	if fresh and not Progress.seen_opening:
		await _tell_story()
	if fresh or not Run.load_run():
		Run.start()
	get_tree().change_scene_to_file("res://scenes/map.tscn")


## How it all begins. Leaves the screen black, behind the closed curtain.
func _tell_story() -> void:
	var opening := Opening.new()
	add_child(opening)
	await opening.play()
	Progress.see_opening()
	opening.queue_free()


## For those who want to see it once more.
func _tell_story_again() -> void:
	if _leaving:
		return
	_leaving = true
	var curtain := await Curtain.close(self)
	await _tell_story()
	Sounds.music("title")
	curtain.queue_free()
	Curtain.open(self)
	_leaving = false
