class_name Battle
extends Node2D
## One battle: the player acts, then every enemy acts. Run says who to fight and
## remembers what's left afterwards.
## The lists of enemies, spells and items are in roster.gd.

signal player_turn
signal fight_over(won: bool)

const MAX_MANA := Roster.MAX_MANA
const MANA_PER_TURN := 2
const ATTACK_MANA := 3
const ATTACK_DAMAGE := 8
const WEAK := 1.6
const RESIST := 0.6

## The wish bar runs from 0 to 1. A wish needs half a bar and uses all of it;
## a full bar makes the strongest wish. Charge is counted once per action, however
## many enemies it hits, so a normal battle gives about one wish at most.
const WISH_READY := 0.5
const WISH_DAMAGE := 38.0
const WISH_DAMAGE_ALL := 17.0
const CHARGE_HIT := 0.05
const CHARGE_WEAK := 0.09
const CHARGE_NEW_ACTION := 0.02
const CHARGE_HURT := 0.015
const CHARGE_KILL := 0.03
## A wish the book doesn't know gives back all but this much.
const FIZZLE_COST := 0.2

const PRIVATE_BACKDROP := "res://assets/private/backgrounds/forest.png"

const BURN_DAMAGE := 3
const POISON_DAMAGE := 4

var hero: Fighter
var enemies: Array[Fighter] = []
var target: Fighter
var mana := MAX_MANA
var charge := 0.0
var items: Array[int] = []
## True while anything is happening, so taps can't overlap.
var busy := true

var _book := WishBook.new()
var _last_action := ""
var _cast_before := false
## What this action will add to the wish bar: its best hit plus bonuses.
var _hit_charge := 0.0
var _action_charge := 0.0
var _show := WishShow.new()

@onready var _stage: Node2D = $Stage
@onready var _backdrop: Sprite2D = $Stage/Backdrop
@onready var _fighters: Node2D = $Stage/Fighters
@onready var _hud: BattleHud = $Hud


func _ready() -> void:
	# Painted with trees that can't be shared, so only some builds have it.
	if ResourceLoader.exists(PRIVATE_BACKDROP):
		_backdrop.texture = load(PRIVATE_BACKDROP)
	add_child(_show)
	_show.setup(_stage, _backdrop)
	_hud.setup(_book)
	_hud.chosen.connect(_on_chosen)
	_hud.wish_box.wished.connect(wish)
	get_window().size_changed.connect(_layout)
	_start_fight()


func attack() -> void:
	if not _begin("attack"):
		return
	var foe := target
	await _dash(hero, foe.home + Vector2(-foe.body_height - 14, 1), 0.18)
	hero.act("attack")
	Sounds.play("swing")
	await _wait(0.22)
	Effects.play(_stage, "hit-spark", foe.middle())
	Sounds.play("hit")
	_strike(foe, ATTACK_DAMAGE, [])
	await _wait(0.3)
	await _dash(hero, hero.home, 0.2)
	mana = mini(mana + ATTACK_MANA, MAX_MANA)
	_finish_turn()


func cast(index: int) -> void:
	var spell: Dictionary = Roster.SPELLS[index]
	var cost := spell_cost(index)
	if mana < cost or not _begin("spell%d" % index):
		return
	mana -= cost
	_cast_before = true
	_refresh()
	hero.act("cast")
	Effects.play(_stage, "arcane-cast", hero.position + Vector2(36, -58), 0.7)
	await _wait(0.4)
	if spell.has("shield"):
		Sounds.play(spell["sound"])
		Effects.play(_stage, spell["effect"], hero.middle())
		_add_shield(spell["shield"])
		await _wait(0.5)
		_finish_turn()
		return
	var foes := _targets(spell.get("all", false))
	if spell.has("flight"):
		await _shoot(spell["flight"], hero.position + Vector2(44, -52), target.middle())
	Sounds.play(spell["sound"])
	for foe in foes:
		Effects.play(_stage, spell["effect"], foe.position if Effects.stands(spell["effect"]) else foe.middle())
	await _wait(0.25)
	for foe in foes:
		_strike(foe, spell["damage"], spell["types"])
		if foe.alive():
			foe.poison = maxi(foe.poison, spell.get("poison", 0))
			if "fire" in spell["types"]:
				foe.burn = maxi(foe.burn, int(Run.charm("burn")))
			foe.queue_redraw()
	await _wait(0.5)
	_finish_turn()


## What a spell costs right now.
func spell_cost(index: int) -> int:
	return 0 if Run.charm("free_spell") > 0 and not _cast_before else int(Roster.SPELLS[index]["cost"])


func use_item(index: int) -> void:
	var item: Dictionary = Roster.ITEMS[index]
	if items[index] <= 0 or not _begin("item%d" % index):
		return
	items[index] -= 1
	hero.act("cast")
	Sounds.play(item["sound"])
	await _wait(0.25)
	if item.has("heal"):
		Effects.play(_stage, item["effect"], hero.position)
		_float(hero, "+%d" % hero.heal(item["heal"] + int(Run.charm("potion"))), "8ce87a")
	if item.has("mana"):
		mana = mini(mana + int(item["mana"]), MAX_MANA)
		Effects.play(_stage, item["effect"], hero.middle())
		_float(hero, "+%d MP" % item["mana"], "9cd0fa")
	if item.has("stun"):
		for foe in _alive():
			_stun(foe)
	await _wait(0.6)
	_finish_turn()


func wish(text: String) -> void:
	if busy or charge < WISH_READY:
		return
	text = _book.finish(text, Progress.wishes, Run.used_wishes)
	var idea := _book.read(text, Run.used_wishes)
	if not idea["ok"]:
		if idea["reason"] == "unknown":
			Progress.note_unknown(text)
			_fizzle()
		return
	_hud.wish_box.hide()
	_begin("wish")
	Run.used_wishes.append(idea["id"])
	var is_new := Progress.discover_wish(idea["id"])
	var strength := remap(charge, WISH_READY, 1.0, 0.7, 1.0) * float(idea["power"])
	charge = 0.0
	_refresh()
	_hud.say(("New wish! " if is_new else "") + str(idea["title"]))
	await _show.build_up(hero, _alive(), strength)
	if idea["breath"]:
		_hud.say("")  # Dragons are tall enough to reach the message.
	match idea["kind"]:
		"heal":
			await _show.gift(idea, hero)
			_float(hero, "+%d" % hero.heal(roundi(40 * strength)), "8ce87a")
		"mana":
			await _show.gift(idea, hero)
			mana = MAX_MANA
			_float(hero, "MP full", "9cd0fa")
		"shield":
			await _show.gift(idea, hero)
			_add_shield(roundi(36 * strength))
		"stun":
			Sounds.play("stun")
			for foe in _alive():
				_show.strike_effect(idea["effect"], foe, 1.15)
			await _wait(0.5)
			for foe in _alive():
				_stun(foe)
				_strike(foe, 8 * strength, idea["types"], false)
		"backfire":
			_hud.say("Too greedy! The wish turns on everyone.")
			Effects.play(_stage, idea["effect"], hero.middle())
			await _deliver(idea, strength)
			_hurt_hero(14)
		_:
			await _deliver(idea, strength)
	_show.calm()
	await _wait(0.7)
	_finish_turn()


func _deliver(idea: Dictionary, strength: float) -> void:
	var damage := (WISH_DAMAGE_ALL if idea["all"] else WISH_DAMAGE) * strength
	await _show.deliver(idea, hero, _targets(idea["all"]), func(foe: Fighter) -> void:
		if foe.alive():
			_wish_strike(foe, damage, idea["types"]))


## Tapping an enemy aims at it.
func _unhandled_input(event: InputEvent) -> void:
	if busy or not (event is InputEventMouseButton and event.pressed):
		return
	var at := _stage.to_local(event.position)
	for foe in _alive():
		var half := 46 if foe.data.get("big", false) else 30
		var body := Rect2(foe.position + Vector2(-half, -foe.body_height * 2 - 10), Vector2(half * 2, foe.body_height * 2 + 28))
		if body.has_point(at):
			_aim(foe)
			return


func _on_chosen(action: String, index: int) -> void:
	match action:
		"attack":
			attack()
		"spell":
			cast(index)
		"item":
			use_item(index)


func _start_fight() -> void:
	busy = true
	Sounds.music(Run.fight_kind if Run.fight_kind in ["elite", "mini", "boss"] else "battle")
	if Run.fight.is_empty():
		Run.start()
		Run.fight = ["slime"]
	hero = Fighter.new()
	hero.is_hero = true
	hero.setup("hero", Roster.HERO)
	hero.hp = Run.hp
	hero.block = int(Run.charm("shield"))
	_fighters.add_child(hero)
	mana = Run.mana
	charge = minf(Run.charge + Run.charm("charge"), 1.0)
	items.assign(Run.items)
	for id: String in Run.fight:
		var foe := Fighter.new()
		foe.setup(id, Roster.ENEMIES[id])
		_fighters.add_child(foe)
		enemies.append(foe)
	_layout()
	_refresh()
	_hud.show_menu()
	_hud.hide_menu()
	_hud.say({"elite": "An elite foe!", "mini": "%s blocks the river crossing" % enemies[0].title, "boss": enemies[0].title}.get(Run.fight_kind, "Battle!"))
	Sounds.play(enemies[0].data["sound"])
	for foe in enemies:
		foe.position.x += 200
		_dash(foe, foe.home, 0.5)
	await _wait(0.9)
	_start_player_turn()


func _start_player_turn() -> void:
	if target == null or not is_instance_valid(target) or not target.alive():
		target = _alive()[0]
	busy = false
	_refresh()
	_hud.show_menu()
	_aim(target)
	player_turn.emit()


## Starts the player's action, or returns false if they can't act now.
func _begin(action: String) -> bool:
	if busy or _alive().is_empty():
		return false
	busy = true
	_hud.hide_menu()
	_hud.say("")
	_action_charge = CHARGE_NEW_ACTION if action not in [_last_action, "wish"] else 0.0
	_last_action = action
	return true


func _finish_turn() -> void:
	var rate := 1.0
	for foe in enemies:
		rate = maxf(rate, foe.data.get("wish_rate", 1.0))
	charge = minf(charge + (_hit_charge + _action_charge) * rate, 1.0)
	_hit_charge = 0.0
	_action_charge = 0.0
	_refresh()
	if await _check_end():
		return
	for foe in _alive():
		await _enemy_turn(foe)
		if await _check_end():
			return
	mana = mini(mana + MANA_PER_TURN, MAX_MANA)
	_start_player_turn()


func _enemy_turn(foe: Fighter) -> void:
	if foe.burn > 0 or foe.poison > 0:
		var pain := (BURN_DAMAGE if foe.burn > 0 else 0) + (POISON_DAMAGE if foe.poison > 0 else 0)
		foe.burn = maxi(foe.burn - 1, 0)
		foe.poison = maxi(foe.poison - 1, 0)
		_float(foe, str(pain), "c4e070")
		foe.take_hit(pain)
		await _wait(0.45)
		if not foe.alive():
			return
	if foe.stunned:
		foe.stunned = false
		foe.winding_up = false
		foe.queue_redraw()
		_hud.say("%s can't move." % foe.title)
		await _wait(0.6)
		_hud.say("")
		return

	foe.turns += 1
	if foe.data.has("slam") and not foe.winding_up and foe.turns % 3 == 2:
		foe.winding_up = true
		_hud.say("%s %s" % [foe.title, foe.data["tell"]])
		await _wait(1.0)
		_hud.say("")
		return
	var damage: float = foe.data["slam"] if foe.winding_up else float(foe.damage)
	var is_slam := foe.winding_up
	foe.winding_up = false
	Sounds.play(foe.data["sound"])
	var stays: bool = foe.data.get("ranged", false) or foe.data.has("strike")
	if foe.data.has("strike"):
		foe.act("attack")
		await _wait(0.32)
		Effects.play(_stage, foe.data["strike"], hero.position)
		Sounds.play("earth")
		await _wait(0.12)
	elif stays:
		foe.act("attack")
		await _wait(0.35)
		await _shoot("arcane-bolt-flight", foe.middle() + Vector2(-20, 0), hero.middle())
	else:
		await _dash(foe, hero.home + Vector2(foe.data.get("reach", foe.body_height + 18), 1), 0.2)
		foe.act("attack")
		await _wait(0.3)
	if is_slam:
		Effects.play(_stage, "ground-slam", hero.position)
		Sounds.play("heavy")
		_show.shake(6)
	_hurt_hero(roundi(damage * randf_range(0.85, 1.15)), "smash" if is_slam else str(foe.data.get("impact", "hurt")))
	await _wait(0.35)
	if not stays:
		if Run.charm("thorns") > 0:
			_float(foe, str(foe.take_hit(int(Run.charm("thorns")))), "c4e070")
			if not foe.alive():
				Effects.play(_stage, "death-poof", foe.middle())
				Sounds.play("enemy_down")
		await _dash(foe, foe.home, 0.2)


## Returns true when the fight has ended either way.
func _check_end() -> bool:
	if hero.alive() and not _alive().is_empty():
		return false
	busy = true
	_hud.hide_menu()
	_hud.say("")
	Run.hp = hero.hp
	Run.mana = mana
	Run.charge = charge
	Run.items.assign(items)
	await _wait(1.2)
	Sounds.music("")
	Sounds.play("victory" if hero.alive() else "defeat")
	fight_over.emit(hero.alive())
	var made := "Wishes this run: %d\nWishes discovered: %d of %d" % [Run.used_wishes.size(), Progress.wishes.size(), _book.wishes.size()]
	if not hero.alive():
		await _hud.choice_box.ask("The run ends here", made + "\nYour discoveries are kept.", ["Continue"])
	elif Run.fight_kind == "boss":
		await _hud.choice_box.ask("%s is safe!" % Roster.WORLDS[Run.world - 1], "You finished World %d%s\n%s" % [Run.world, "." if Run.world < Roster.WORLDS.size() else ". The road goes no further yet.", made], ["Continue"])
	else:
		await _give_rewards()
	Run.finish_fight(hero.alive())
	return true


## Gold for every win, and one thing to choose. Health and mana don't come back.
func _give_rewards() -> void:
	var gold := Run.win_gold()
	Sounds.play("coin")
	var wares := Wares.rewards(Run.fight_kind)
	var box := _hud.choice_box
	while true:
		var picked: int = await box.ask("Victory!", "You find %d gold. Choose one more thing to take with you." % gold, ["Take nothing"], wares)
		if picked == wares.size():
			return
		var left_behind: Variant = await box.make_room(wares[picked])
		if left_behind != null:
			Run.news = Wares.give(wares[picked], left_behind)
			return


func _add_shield(amount: int) -> void:
	hero.block += amount
	_float(hero, "+%d shield" % amount, "ffe07a")
	_refresh()


## Hits one enemy and returns the damage. Wishes don't charge the bar.
func _strike(foe: Fighter, base: float, types: Array, charges := true) -> int:
	var factor := 1.0
	var weak_to := ""
	for type: String in types:
		if type in foe.weak:
			weak_to = type
			factor = WEAK + Run.charm("weak")
			break
	if weak_to == "" and not types.is_empty() and types.all(func(type: String) -> bool: return type in foe.resist):
		factor = RESIST
	var dealt := foe.take_hit(maxi(1, roundi(base * factor * randf_range(0.9, 1.1))))
	if weak_to != "":
		_float(foe, "%d!" % dealt, "ffd83c", 20)
		Sounds.play("hit_weak")
		if Progress.discover_weakness(foe.id, weak_to):
			_hud.say("Discovered: %s is weak to %s!" % [foe.title, weak_to])
	else:
		_float(foe, str(dealt), "ffffff" if factor == 1.0 else "a8a0b8", 10 if factor < 1.0 else 20)
	if charges:
		_hit_charge = maxf(_hit_charge, CHARGE_WEAK if weak_to != "" else CHARGE_HIT)
		if not foe.alive():
			_action_charge += CHARGE_KILL
	if not foe.alive():
		Effects.play(_stage, "death-poof", foe.middle())
		Sounds.play("enemy_down")
	return dealt


func _hurt_hero(amount: int, impact := "hurt") -> void:
	var dealt := hero.take_hit(amount)
	_float(hero, str(dealt) if dealt > 0 else "Blocked", "ff7a6a" if dealt > 0 else "ffe07a")
	Sounds.play(impact if dealt > 0 else "block")
	if dealt > 0:
		charge = minf(charge + CHARGE_HURT, 1.0)
		_show.shake(2)
	_refresh()


func _wish_strike(foe: Fighter, damage: float, types: Array) -> void:
	_strike(foe, damage, types, false)
	if not foe.alive():
		return
	if "fire" in types:
		foe.burn = 2
	if "poison" in types:
		foe.poison = 3
	if "ice" in types:
		_stun(foe)
	foe.queue_redraw()


func _fizzle() -> void:
	busy = true
	_hud.hide_menu()
	charge -= FIZZLE_COST
	_refresh()
	_hud.say("The magic slips through your fingers.")
	await _show.fizzle(hero)
	await _wait(1.0)
	# The turn isn't used up.
	_start_player_turn()

func _stun(foe: Fighter) -> void:
	foe.stunned = true
	foe.queue_redraw()
	Effects.play(_stage, "stun-stars", foe.position + Vector2(0, -foe.body_height * 2), 1.0, 1.4)


func _shoot(effect: String, from: Vector2, to: Vector2) -> void:
	var bolt := Effects.play(_stage, effect, from, 1.0, 5.0)
	bolt.rotation = (to - from).angle()
	bolt.flip_v = to.x < from.x
	var flight := create_tween()
	flight.tween_property(bolt, "position", to, from.distance_to(to) / 620.0)
	await flight.finished
	bolt.queue_free()


func _dash(who: Fighter, to: Vector2, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(who, "position", to, seconds).set_trans(Tween.TRANS_QUAD)
	await tween.finished


func _float(who: Fighter, text: String, color: String, size := 10) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(color))
	label.z_index = 30
	_stage.add_child(label)
	label.position = (who.position + Vector2(-label.get_minimum_size().x / 2, -who.body_height * 2 - 12)).round()
	var tween := create_tween()
	tween.tween_property(label, "position:y", label.position.y - 18, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(label, "modulate:a", 0.0, 0.25)
	tween.tween_callback(label.queue_free)


func _aim(foe: Fighter) -> void:
	target = foe
	for other in enemies:
		other.targeted = other == foe
	var known: Array = Progress.weaknesses.get(foe.id, [])
	_hud.say("%s: %s" % [foe.title, "weak to " + ", ".join(known) if not known.is_empty() else "weakness unknown"])


func _alive() -> Array[Fighter]:
	return enemies.filter(func(foe: Fighter) -> bool: return foe.alive())


func _targets(everyone: bool) -> Array[Fighter]:
	if everyone:
		return _alive()
	return [target]


func _refresh() -> void:
	var costs := {}
	for i in Run.spells:
		costs[i] = spell_cost(i)
	_hud.set_state({
		"hp": hero.hp, "max_hp": hero.max_hp, "block": hero.block, "mana": mana, "max_mana": MAX_MANA,
		"charge": charge, "wish_ready": WISH_READY, "items": items, "spells": costs,
	})


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Puts everyone in place for this screen's size.
func _layout() -> void:
	var view := get_viewport_rect().size
	var margin: Vector2 = ScreenScale.safe_margin()
	var ground := floorf(view.y - margin.y - 84)
	_backdrop.position = Vector2(floorf((view.x - _backdrop.texture.get_width()) / 2), ground - 196)
	if hero:
		_place(hero, Vector2(margin.x + 58, ground + 17))
	# Fewer enemies stand further in and further apart.
	var count := enemies.size()
	var gap := 68 if count > 2 else 84
	var right := view.x - margin.x - 48 - maxi(3 - count, 0) * 22
	for i in count:
		_place(enemies[i], Vector2(right - (count - 1 - i) * gap, ground + (17 if i % 2 == 0 else 8)))
	# A big boss stands at the back, with whoever came along in front of it.
	if count == 2 and enemies[0].data.get("big", false):
		_place(enemies[0], Vector2(right, ground + 10))
		_place(enemies[1], Vector2(right - gap - 8, ground + 18))


func _place(who: Fighter, at: Vector2) -> void:
	who.home = at.round()
	who.position = who.home
