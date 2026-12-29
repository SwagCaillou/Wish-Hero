extends Control
## The title screen.

@onready var _backdrop: TextureRect = $Backdrop
@onready var _found: Label = $Column/Found


func _ready() -> void:
	Sounds.music("title")
	if ResourceLoader.exists(Battle.PRIVATE_BACKDROP):
		_backdrop.texture = load(Battle.PRIVATE_BACKDROP)
	$Sound.position.x -= ScreenScale.safe_margin().x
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
	hero.position = Vector2(_backdrop.size.x / 2 - 170, 214)


func _open_map(fresh: bool) -> void:
	Sounds.play("book")
	if fresh or not Run.load_run():
		Run.start()
	get_tree().change_scene_to_file("res://scenes/map.tscn")
