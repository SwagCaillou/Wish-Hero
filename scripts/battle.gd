class_name Battle
extends Node2D
## One battle: the player acts, then every enemy acts. Run says who to fight and
## remembers what's left afterwards.
## The lists of enemies, spells and items are in roster.gd.

signal player_turn
signal fight_over(won: bool)

const MANA_PER_TURN := 2
const ATTACK_MANA := 3
const ATTACK_DAMAGE := 10
## Defending: what still gets through, the mana it gives, and how much of a wish it's worth
## to brace against a big blow.
const GUARD := 0.5
const GUARD_MANA := 3
const CHARGE_BRACED := 0.2
const WEAK := 1.4
const RESIST := 0.6

## Everything in a battle takes this much longer than it was first drawn, so blows have
## some weight.
const PACE := 1.5

## The wish bar runs from 0 to 1. A wish needs half a bar and uses all of it. At half a
## bar every wish comes out weakened, and about equally strong. Only a full bar brings out
## what the wish can really do, so a legendary one is worth waiting for: two weak wishes do
## less than one good one. Two hits with the staff fill half; spells hit harder but add less. Charge is counted once per action, however many
## enemies it hits, so a normal battle gives about one wish.
const WISH_READY := 0.5
## The least and most each kind of wish does when it's weakened. At full power every wish
## has a range of its own (`hits` in data/wishes.json).
const WEAKENED := {"attack": [11.0, 17.0], "all": [4.0, 7.0], "heal": [11.0, 17.0], "shield": [10.0, 16.0], "stun": [3.0, 6.0], "mana": [9.0, 14.0]}
## Statuses take hold this much less often from a weakened wish.
const WEAK_STATUS := 0.5
## How often a weakened wish to fly dodges a blow. At full power it dodges everything.
const FLY_WEAK := 0.5
## What's left for each enemy when a wish for one hits them all.
const SPREAD := 0.46
const CHARGE_STAFF := 0.25
const CHARGE_HIT := 0.15
const CHARGE_WEAK := 0.2
const CHARGE_NEW_ACTION := 0.02
const CHARGE_HURT := 0.03
const CHARGE_KILL := 0.06

const PRIVATE_BACKDROP := "res://assets/private/backgrounds/forest.png"

const BURN_DAMAGE := 3
const POISON_DAMAGE := 4
const BURN_TURNS := 2
const POISON_TURNS := 3
## What poison costs the wizard each turn, and how long enemy tricks last on them.
const HERO_POISON := 2
const HERO_STATUS_TURNS := 2
## A curse takes this much of the wish bar, and fills it this much slower while it lasts.
static var hex_drain := 0.15
static var hex_slows := 1.0
const WEB_STAFF := 0.5
## How much an enemy's guard stops, on top of a little of its health.
const GUARD_BLOCK := 5
const MAX_POWER := 2
## How often a boss keeps its next move to itself, and how much enemies' health varies.
const HIDDEN_PLAN := 0.3
const HEALTH_VARIES := 0.08
## For each status: over their head, what they're immune to, and in the narration.
const STATUS_WORDS := {"burn": ["Burning", "burning", "is burning"], "poison": ["Poisoned", "poison", "is poisoned"], "stun": ["Stunned", "stuns", "is stunned"]}

var hero: Fighter
var enemies: Array[Fighter] = []
var target: Fighter
var mana := Roster.MAX_MANA
var charge := 0.0
var items: Array[int] = []
## True while anything is happening, so taps can't overlap.
var busy := true

var _book := WishBook.new()
var _last_action := ""
var _cast_before := false
## The combo this action has already named.
var _announced := ""
## News for the end of this action, such as a weakness the player just found, as [words,
## only for the battle log].
var _found: Array = []
## What the player is hitting with, for the best hit of the run.
var _with := ""
var _last_to_act := ""
## What to do once the player has said who it's for, and where to go if they think again.
var _then := Callable()
var _instead := Callable()
## The moments each enemy has spoken up in, in this battle. What they say is in voices.gd.
var _said := {}
var _someone_fell := false
## What the last wish did to each enemy, whether someone has remarked on a wish in this
## battle, and the turn that happened in.
var _wish_hits := {}
var _remarked := false
var _remarked_in := 0
## Wish paths and perks that were open when the battle began, to notice new ones.
var _paths_before: Array = []
var _perks_before: Array = []
## What this action will add to the wish bar: its best hit plus bonuses.
var _hit_charge := 0.0
var _action_charge := 0.0
var _show := WishShow.new()
var _numbers := HitText.new()
var _foes: EnemyShow
var _story := BattleStory.new()
var _log := BattleLog.new()
## What the wizard has lost in this battle, and the best hit: [damage, with what].
var _lost := 0
var _best: Array = [0, ""]
## The circle of runes behind the wizard, which the menu sits on.
var _seal := RuneSeal.new()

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
	_stage.add_child(_seal)
	_stage.move_child(_seal, _backdrop.get_index() + 1)
	_stage.add_child(_numbers)
	_numbers.roof = _hud.roof
	Curtain.open(self)
	_foes = EnemyShow.new(_stage, _show)
	add_child(_foes)
	_hud.setup(_book, _symbols, _story)
	_story.changed.connect(func() -> void: _hud.tell(_story.recent()))
	_hud.chosen.connect(_on_chosen)
	_hud.wish_box.wished.connect(_on_wished)
	_hud.wish_box.misunderstood.connect(func(text: String) -> void: _log.misunderstood(text))
	_hud.went_back.connect(_on_went_back)
	_hud.opened.connect(_on_menu_opened)
	_hud.ring.turning.connect(_seal.spin)
	_hud.free_until = _free_until
	_hud.peek.pressed.connect(func() -> void:
		if not busy:
			_aim(target))
	get_window().size_changed.connect(_layout)
	_start_fight()


func attack() -> void:
	if not _begin("attack"):
		return
	_with = "your staff"
	_story.you("You strike %s" % target.title)
	var blows := [0]
	await _show.staff(hero, target, 1 + ceili(Run.charm("twice")), func(foe: Fighter) -> void:
		blows[0] += 1
		if foe.alive():
			_strike(foe, ATTACK_DAMAGE * (1.0 + Run.charm("staff")) * (WEB_STAFF if hero.web > 0 else 1.0) * (1.0 if blows[0] == 1 else Run.charm("twice")), []))
	_hit_charge = CHARGE_STAFF
	mana = mini(mana + ATTACK_MANA, Run.max_mana())
	_finish_turn()


## Braces until the next turn. Best kept for the blows enemies announce.
func defend() -> void:
	if not _begin("defend"):
		return
	_story.you("You brace for what's coming")
	hero.act("cast")
	hero.guarding = true
	mana = mini(mana + GUARD_MANA, Run.max_mana())
	_story.gain("+%d MP" % GUARD_MANA)
	Sounds.play("shield")
	Effects.play(_stage, "block-guard", hero.middle() + Vector2(12, 0), 1.3)
	_refresh()
	await _wait(0.5)
	_finish_turn()


func cast(index: int) -> void:
	var spell: Dictionary = Roster.SPELLS[index]
	var cost := spell_cost(index)
	if mana < cost or not _begin("spell%d" % index):
		return
	mana -= cost
	_cast_before = true
	_refresh()
	var is_aimed: bool = not spell.get("all", false) and not spell.has("shield")
	var damage: float = spell.get("damage", 0) * Run.force(index)
	_with = spell["title"]
	_story.you("You cast %s%s" % [spell["title"], " at " + target.title if is_aimed else ""])
	await _show.spell(spell, hero, _targets(spell.get("all", false)), func(foe: Fighter) -> void:
		if spell.has("shield"):
			_add_shield(roundi(spell["shield"] * Run.force(index)))
			return
		var combo := _find_combo(foe, spell["types"])
		_strike(foe, damage * float(combo.get("boost", 1.0)), spell["types"])
		_after_hit(foe, spell["types"], combo)
		if not spell.get("all", false):
			_arc(foe, damage, spell["types"])
		if foe.alive():
			if spell.has("burn"):
				_afflict(foe, "burn", spell["burn"])
			if spell.has("poison"):
				_afflict(foe, "poison", 1.0, spell["poison"])
			if "fire" in spell["types"] and Run.charm("burn") > 0:
				_afflict(foe, "burn", 1.0, int(Run.charm("burn"))))
	_finish_turn()


## What a spell costs right now.
func spell_cost(index: int) -> int:
	return 0 if Run.charm("free_spell") > 0 and not _cast_before else int(Roster.SPELLS[index]["cost"]) + int(Run.charm("spell_cost"))


func use_item(index: int) -> void:
	var item: Dictionary = Roster.ITEMS[index]
	if items[index] <= 0 or not _begin("item%d" % index):
		return
	items[index] -= 1
	_story.you(item["use"])
	hero.act("cast")
	Sounds.play(item["sound"])
	await _wait(0.35)
	if item.has("heal"):
		Effects.play(_stage, item["effect"], hero.position)
		_heal_hero(item["heal"] + int(Run.charm("potion")))
	if item.has("mana"):
		Effects.play(_stage, item["effect"], hero.middle())
		_gain_mana(int(item["mana"]))
	if item.has("stun"):
		for foe in _alive():
			_afflict(foe, "stun", 1.0)
	await _wait(0.6)
	_finish_turn()


func wish(text: String) -> void:
	if busy or charge < WISH_READY:
		return
	text = _book.finish(text, Run.used_wishes)
	var idea := _book.read(text, Run.used_wishes, Run.described)
	if not idea["ok"]:
		return
	_hud.wish_box.hide()
	_begin("wish")
	_wish_hits.clear()
	_log.wish(text, idea, wish_fullness(charge))
	Run.used_wishes.append(idea["id"])
	Run.described.append_array(idea["describes"])
	var is_new := Progress.discover_wish(idea["id"])
	Run.tally["new_wishes"] += int(is_new)
	_with = "\"%s\"" % str(idea["title"]).to_lower()
	_story.you("%s: \"%s\"" % ["New wish" if is_new else "You wish", str(idea["title"]).to_lower()])
	var price := int(Run.charm("wish_hp"))
	if price > 0:
		hero.hp = maxi(hero.hp - price, 1)
		_float(hero, "-%d" % price, "ff7a6a")
		_story.note("It costs you %d HP." % price)
	var full := wish_fullness(charge)
	charge = 0.0
	_refresh()
	await _show.build_up(hero, _alive(), idea, full)
	match idea["kind"]:
		"heal":
			await _show.gift(idea, hero)
			_heal_hero(roundi(roll(idea, "heal", full)[0]))
		"mana":
			await _show.gift(idea, hero)
			_gain_mana(roundi(roll(idea, "mana", full)[0]))
		"fly":
			# Half a bar only lifts them so high, and some blows still reach.
			await _show.rise(hero, lerpf(34.0, 60.0, full))
			hero.aloft = lerpf(FLY_WEAK, 1.0, full)
			_float(hero, "Out of reach" if full >= 1.0 else "Hard to reach", "c8f8e8")
			_story.note("Nothing can reach you until your next turn." if full >= 1.0 else "You're hard to reach until your next turn.")
		"shield":
			await _show.gift(idea, hero)
			_add_shield(roundi(roll(idea, "shield", full)[0]))
		"stun":
			Sounds.play("stun")
			for foe in _alive():
				_show.strike_effect(idea["effect"], foe, 1.15)
			await _wait(0.5)
			for foe in _alive():
				_wish_strike(foe, "stun", idea, full)
		"backfire":
			_story.note("Too greedy! It turns on everyone.")
			Effects.play(_stage, idea["effect"], hero.middle())
			await _deliver(idea, full)
			_show.shake(4)
			_hurt_hero(14)
		_:
			await _deliver(idea, full)
	if "holy" in idea["own"] and Run.charm("holy_heal") > 0:
		_heal_hero(int(Run.charm("holy_heal")))
	if idea["enrages"]:
		_enrage()
	_show.calm()
	await _wait(0.6)
	if idea["deed"] != "" and Progress.earn(idea["deed"]):
		await _hud.celebrate(idea["deed"])
		_refresh()
	if _remark(idea):
		# Time to read it before anyone strikes back.
		await _wait(1.8)
	_finish_turn()


## Someone who saw the wish says something about it, once per battle at most. What's special
## always gets a word. The rest gets one now and then, more often from a boss.
func _remark(idea: Dictionary) -> bool:
	if _remarked or not hero.alive() or _alive().is_empty():
		return false
	var who := _alive().filter(func(foe: Fighter) -> bool: return _may_speak(foe, "wish"))
	var fell := _wish_hits.keys().any(func(foe: Fighter) -> bool: return not foe.alive())
	var remark := Voices.about_wish(who, idea, _wish_hits, fell)
	if remark.is_empty() or (not remark[2] and randf() > (0.8 if Run.fight_kind == "boss" else 0.65)):
		return false
	_remarked = true
	_remarked_in = _story.turn
	_say(remark[0], "wish", remark[1])
	return true


## A reckless wish leaves whoever survives it furious.
func _enrage() -> void:
	for foe in _alive():
		foe.power = MAX_POWER
		_show.strike_effect("power-up-aura", foe, 1.1)
		_float(foe, "Enraged!", "ff9a3c", 10, HitText.WORDS)
	if not _alive().is_empty():
		_story.note("Whoever still stands is furious.")


## How far past the least it needs the bar was: 0 for half a bar, 1 for a full one.
static func wish_fullness(bar: float) -> float:
	return clampf(inverse_lerp(WISH_READY, 1.0, bar), 0.0, 1.0)


## Rolls what a wish does, as [amount, whether it's a great hit]. Each wish has its own
## range and its own chance (`great`) to land in the top third of it. How good a wish is
## only shows with a fuller bar.
static func roll(idea: Dictionary, kind: String, full: float) -> Array:
	var is_great: bool = randf() < idea["great"]
	var at := randf_range(2.0 / 3.0, 1.0) if is_great else randf_range(0.0, 2.0 / 3.0)
	var best: float = lerpf(idea["hits"][0], idea["hits"][1], at) * float(idea["power"])
	# A describing word such as "army of" spreads a wish for one over everyone.
	if kind == "all" and not idea["hits_all"]:
		best *= SPREAD
	var weak: float = minf(lerpf(WEAKENED[kind][0], WEAKENED[kind][1], at), best)
	return [lerpf(weak, best, full), is_great and full >= 1.0]


func _deliver(idea: Dictionary, full: float) -> void:
	await _show.deliver(idea, hero, _targets(idea["all"]), func(foe: Fighter) -> void:
		if foe.alive():
			_wish_strike(foe, "all" if idea["all"] else "attack", idea, full)
			if idea["style"] == "summon" and Run.charm("again") > 0:
				await _wait(0.25)
				if foe.alive():
					_wish_strike(foe, "all" if idea["all"] else "attack", idea, full, Run.charm("again")))


## Tapping an enemy picks it when something needs a target.
func _unhandled_input(event: InputEvent) -> void:
	if busy or not event is InputEventMouse:
		return
	var foe := _enemy_at(_stage.to_local(event.position))
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and foe:
		_aim(foe)
		if _then.is_valid():
			var then := _then
			_forget_question()
			Sounds.play("pick")
			then.call()
	elif event is InputEventMouseMotion:
		for other in enemies:
			other.modulate = Color(1.3, 1.3, 1.3) if other == foe and _then.is_valid() else Color.WHITE


## Who stands at a spot. Where two overlap, whoever's middle is closer.
func _enemy_at(at: Vector2) -> Fighter:
	var found: Fighter = null
	for foe in _alive():
		var half := 46 if foe.data.get("big", false) else 30
		var body := Rect2(foe.position + Vector2(-half, -foe.body_height * 2 - 10), Vector2(half * 2, foe.body_height * 2 + 28))
		if body.has_point(at) and (found == null or at.distance_to(foe.middle()) < at.distance_to(found.middle())):
			found = foe
	return found


func _on_chosen(action: String, index: int) -> void:
	if busy:
		return
	match action:
		"attack":
			_ask_who("Attack", attack, _hud.show_menu, "attack")
		"defend":
			defend()
		"spell":
			var spell: Dictionary = Roster.SPELLS[index]
			if spell.get("all", false) or spell.has("shield"):
				cast(index)
			else:
				_ask_who(spell["title"], cast.bind(index), _hud.show_menu.bind("spells"), "spell", index)
		"item":
			use_item(index)


## Wishes for one enemy ask which one. All the others can start right away.
func _on_wished(text: String) -> void:
	text = _book.finish(text, Run.used_wishes)
	var idea := _book.read(text, Run.used_wishes, Run.described)
	if idea["ok"] and idea["kind"] == "attack" and not idea["all"]:
		_ask_who("\"%s\"" % str(idea["title"]).to_lower(), wish.bind(text), func() -> void:
			_hud.show_menu()
			_hud.wish_box.open()
			_hud.wish_box.set_text(text), "wish")
	else:
		wish(text)


## Asks who something is for, unless only one enemy is left. then: what happens after that.
## instead: where Back leads. action, index: what it is, for BattleHud.ask_target.
func _ask_who(what: String, then: Callable, instead: Callable, action: String, index := 0) -> void:
	if _alive().size() == 1:
		target = _alive()[0]
		then.call()
		return
	_then = then
	_instead = instead
	_hud.ask_target(what, action, index)


func _on_went_back() -> void:
	var instead := _instead
	_forget_question()
	instead.call()


func _forget_question() -> void:
	_then = Callable()
	_instead = Callable()
	for foe in enemies:
		foe.modulate = Color.WHITE


## Everyone's name, and what's known about them, while the player picks a spell or a target.
## With the developer's eye open, for as long as it's the player's turn.
func _on_menu_opened(which: String) -> void:
	_hud.show_tags(_alive() if which in ["spells", "target"] or (which == "main" and Progress.show_weaknesses and not busy) else [], _known)
	for foe in enemies:
		foe.targeted = which == "target" and foe.alive()
	_seal.shine(not busy)


## Where the enemies begin, with the names over their heads. The menu's words end before that.
func _free_until() -> float:
	return _alive().reduce(func(least: float, foe: Fighter) -> float: return minf(least, foe.home.x - 41), get_viewport_rect().size.x)


func _start_fight() -> void:
	busy = true
	if Run.fight.is_empty():
		Run.start()
		Run.fight = ["slime"]
	# Every kind of battle has its own music. A boss's starts when it roars.
	var level := Roster.level_of(Run.fight_kind, Run.here()["col"])
	Sounds.music({"boss": "", "easy": "battle", "early": "battle"}.get(level, level))
	_paths_before = Progress.open_paths()
	_perks_before = Progress.open_perks()
	hero = Fighter.new()
	hero.is_hero = true
	hero.setup("hero", Roster.HERO)
	hero.max_hp = Run.max_hp()
	hero.hp = maxi(Run.hp - int(Run.charm("battle_hp")), 1)
	hero.block = int(Run.charm("shield"))
	_fighters.add_child(hero)
	mana = Run.mana
	charge = minf(Run.charge + Run.charm("charge"), 1.0)
	items.assign(Run.items)
	for id: String in Run.fight:
		var foe := Fighter.new()
		foe.setup(id, Roster.ENEMIES[id])
		foe.max_hp = roundi(foe.max_hp * Roster.tough * randf_range(1.0 - HEALTH_VARIES, 1.0 + HEALTH_VARIES))
		foe.hp = foe.max_hp
		_fighters.add_child(foe)
		enemies.append(foe)
	Progress.meet(Run.fight)
	for foe in enemies:
		_make_plan(foe)
	_log.start(self)
	_layout()
	_refresh()
	_hud.hide_menu()
	if Run.fight_kind == "boss":
		_hud.hide()
		var entrance := BossEntrance.new(_stage, _show)
		add_child(entrance)
		await entrance.play(hero, enemies)
		entrance.queue_free()
		_hud.arrive()
	else:
		_hud.say({"elite": "An elite foe!", "mini": "%s blocks the river crossing" % enemies[0].title}.get(Run.fight_kind, "Battle!"))
		Sounds.play(enemies[0].data["sound"])
		for foe in enemies:
			foe.position.x += 200
			_dash(foe, foe.home, 0.5)
		await _wait(0.9)
	# Bosses always have something to say. Others only now and then.
	var talkers := enemies.filter(func(foe: Fighter) -> bool: return _has_words(foe, "meet"))
	if not talkers.is_empty():
		_speak(talkers[0] if Run.fight_kind == "boss" else talkers.pick_random(), "meet", 1.0 if Run.fight_kind in ["boss", "mini"] else 0.45)
	_start_player_turn()


## again: the last wish came to nothing, so it's still the same turn.
func _start_player_turn() -> void:
	if hero.aloft > 0.0:
		hero.aloft = 0.0
		await _show.come_down(hero)
	_story.turn += 1
	await _raise_guards()
	if target == null or not is_instance_valid(target) or not target.alive():
		target = _alive()[0]
	hero.guarding = false
	busy = false
	_refresh()
	_hud.show_menu()
	_hud.tell(_story.recent())
	for foe in _alive():
		if foe.plan == "slam" and not foe.plan_hidden and not foe.stunned:
			_story.news("%s %s" % [foe.title, foe.data["tell"]], BattleStory.DANGER)
	_log.turn(self)
	_offer_tip()
	player_turn.emit()


## Whoever means to guard this turn does it before the player acts. Otherwise there would be
## nothing to guard against, and nothing the player could do about it.
func _raise_guards() -> void:
	for foe in _alive():
		if foe.plan == "guard" and not foe.stunned and not foe.on_guard:
			foe.on_guard = true
			foe.plan_hidden = false
			_story.foe("%s %s" % [foe.title, foe.does("guard")])
			foe.block = GUARD_BLOCK + int(foe.max_hp * 0.06)
			_story.gain("+%d shield" % foe.block)
			Sounds.play("shield")
			Effects.play(_stage, "block-guard", foe.middle(), 1.2)
			await _wait(0.5)


## At most one a turn, the first time something new comes up.
func _offer_tip() -> void:
	if _story.turn == 1:
		_hud.tip.offer("weakness")
	if _alive().any(func(foe: Fighter) -> bool: return foe.plan == "slam" and not foe.plan_hidden and not foe.stunned):
		_hud.tip.offer("slam")
	if charge >= 1.0:
		_hud.tip.offer("full_wish")
	elif charge >= WISH_READY:
		_hud.tip.offer("weak_wish")
	if _story.turn > 1:
		_hud.tip.offer("hint")
		if mana < Run.spells.map(spell_cost).min():
			_hud.tip.offer("mana")


func _has_words(foe: Fighter, when: String) -> bool:
	return not Voices.lines(foe.id, when).is_empty()


## Never for the same reason twice, and nobody talks too much: ordinary ones say two things at
## most, a boss one when they meet, one during the battle and one at the end.
func _may_speak(foe: Fighter, when: String) -> bool:
	var said: Array = _said.get(foe, [])
	if when in said:
		return false
	if Run.fight_kind in ["boss", "mini"]:
		return when in ["meet", "last"] or said.all(func(before: String) -> bool: return before == "meet")
	return said.size() < 2


## An enemy says something, if it can speak and has a reason to: when they meet, when it's the
## last one left ("alone"), at half health, when the wizard is nearly beaten ("winning") and
## with its last breath. A boss that remembers the wizard has other words when they meet.
func _speak(foe: Fighter, when: String, chance := 1.0) -> bool:
	if not _may_speak(foe, when) or randf() > chance:
		return false
	var line := Voices.reunion(foe.id) if when == "meet" and Run.fight_kind == "boss" else ""
	if line == "":
		line = Voices.pick(foe.id, when)
	if line == "":
		return false
	_say(foe, when, line)
	return true


func _say(foe: Fighter, when: String, line: String) -> void:
	_said.get_or_add(foe, []).append(when)
	Run.said.append(line)
	_hud.speak(foe, line)
	Sounds.play(foe.data["sound"], -9.0, 0.85)


## Starts the player's action, or returns false if they can't act now.
func _begin(action: String) -> bool:
	if busy or _alive().is_empty():
		return false
	busy = true
	_hud.hide_menu()
	_hud.tip.leave()
	_announced = ""
	_action_charge = CHARGE_NEW_ACTION if action not in [_last_action, "wish"] else 0.0
	_last_action = action
	_log.act(self, action)
	return true


func _finish_turn() -> void:
	for news: Array in _found:
		_story.news(news[0], BattleStory.NEWS, news[1])
	_found.clear()
	_fill_bar(_hit_charge + _action_charge)
	_hit_charge = 0.0
	_action_charge = 0.0
	_refresh()
	if await _check_end():
		return
	if _someone_fell and _alive().size() == 1 and _remarked_in != _story.turn and _speak(_alive()[0], "alone", 0.6):
		await _wait(0.6)
	_someone_fell = false
	if hero.web > 0 and hero.grip > 0:
		_log.add("vines")
		_story.news("The vines tighten", BattleStory.FOE)
		_hurt_hero(hero.grip, "nature", true)
		await _wait(0.5)
		if await _check_end():
			return
	hero.web = maxi(hero.web - 1, 0)
	hero.hex = maxi(hero.hex - 1, 0)
	if hero.poison > 0:
		hero.poison -= 1
		hero.hp = maxi(hero.hp - HERO_POISON, 0)
		_lost += HERO_POISON
		_log.add("poison")
		_story.news("The poison burns", BattleStory.FOE)
		_story.hit(hero, HERO_POISON)
		_float(hero, str(HERO_POISON), "b8e070")
		Sounds.play("poison", -6.0)
		_refresh()
		await _wait(0.5)
		if hero.hp <= 0:
			hero.act("defeat")
		if await _check_end():
			return
	for foe in _alive():
		await _enemy_turn(foe)
		if await _check_end():
			return
	mana = mini(mana + MANA_PER_TURN, Run.max_mana())
	_start_player_turn()


## Decides what an enemy will do on its next turn. It's a roll of the dice, but nobody does
## the same thing three times in a row, opens with their biggest blow, or heals when they're
## fine. A boss that's losing gets reckless.
func _make_plan(foe: Fighter) -> void:
	var odds: Dictionary = foe.data.get("moves", {"attack": 1}).duplicate()
	var last: String = foe.past[0] if not foe.past.is_empty() else ""
	if last not in ["attack", "double"] or (foe.past.size() > 1 and foe.past[1] == last):
		odds.erase(last)
	if foe.past.is_empty():
		odds.erase("slam")
	if foe.hp > foe.max_hp * 0.7:
		odds.erase("heal")
	if foe.power >= MAX_POWER:
		odds.erase("rally")
	for move: String in ["web", "hex"]:
		if hero.get(move) > 0:
			odds.erase(move)
	if Run.fight_kind == "boss" and foe == enemies[0] and foe.hp < foe.max_hp * 0.5:
		odds.erase("guard")
		if odds.has("slam"):
			odds["slam"] *= 2
	if odds.is_empty():
		odds = {"attack": 1}
	var roll_ := randi_range(1, odds.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0))
	for move: String in odds:
		roll_ -= int(odds[move])
		if roll_ <= 0:
			foe.plan = move
			break
	foe.plan_hidden = Run.fight_kind == "boss" and foe == enemies[0] and randf() < HIDDEN_PLAN


func _enemy_turn(foe: Fighter) -> void:
	foe.wet = maxi(foe.wet - 1, 0)
	foe.chill = maxi(foe.chill - 1, 0)
	foe.block = 0
	foe.on_guard = false
	# A breath between one turn and the next.
	await _wait(0.2)
	if foe.burn > 0 or foe.poison > 0:
		_story.foe("%s %s" % [foe.title, " and ".join(["burn", "poison"].filter(func(status: String) -> bool: return foe.get(status) > 0).map(func(status: String) -> String: return STATUS_WORDS[status][2]))])
		var pain := (BURN_DAMAGE + int(Run.charm("burn_more")) if foe.burn > 0 else 0) + (POISON_DAMAGE if foe.poison > 0 else 0)
		foe.burn = maxi(foe.burn - 1, 0)
		foe.poison = maxi(foe.poison - 1, 0)
		_log.enemy(foe, "burn or poison")
		_float(foe, str(pain), "c4e070")
		_story.hit(foe, foe.take_hit(pain))
		await _wait(0.55)
		if not foe.alive():
			_story.note("%s falls." % foe.title)
			return
	if foe.stunned:
		foe.stunned = false
		_log.enemy(foe, "can't move")
		_story.foe("%s is stunned and can't move" % foe.title)
		await _wait(0.75)
		_make_plan(foe)
		return

	if foe.hp < foe.max_hp * 0.5 and _remarked_in != _story.turn and _speak(foe, "half"):
		await _wait(0.9)
	var move := foe.plan
	foe.plan = ""
	foe.past.push_front(move)
	_log.enemy(foe, move)
	if move == "guard":
		# That was its whole turn: the shield went up before the player acted.
		_story.foe("%s lowers its guard" % foe.title)
		await _wait(0.55)
		_make_plan(foe)
		return
	_last_to_act = foe.title
	_story.foe("%s %s" % [foe.title, foe.does(move)])
	if move in ["heal", "rally", "hex"]:
		await _enemy_trick(foe, move)
	else:
		await _enemy_blow(foe, move)
	if foe.alive():
		_make_plan(foe)


## Moves that don't touch the wizard.
func _enemy_trick(foe: Fighter, move: String) -> void:
	Sounds.play(foe.data["sound"])
	match move:
		"heal":
			await _wait(0.2)
			var healed := foe.heal(maxi(5, int(foe.max_hp * 0.12)))
			_float(foe, "+%d" % healed, "8ce87a")
			_story.gain("+%d HP" % healed)
			Sounds.play("heal")
			Effects.play(_stage, "bloom-heal", foe.middle())
		"rally":
			foe.act("attack")
			Effects.play(_stage, "boss-roar-wave", foe.middle() + Vector2(-foe.body_height * 0.5, -foe.body_height * 0.4), 0.8)
			await _wait(0.3)
			for friend in _alive():
				friend.power = mini(friend.power + 1, MAX_POWER)
				_show.strike_effect("power-up-aura", friend, 1.1)
			_story.note("Its side hits harder." if _alive().size() > 1 else "It hits harder.")
			_show.shake(3)
		"hex":
			foe.act("cast" if foe.has_move("cast") else "attack")
			await _wait(0.4)
			Effects.play(_stage, "curse", hero.position + Vector2(0, -hero.body_height), 0.8)
			Sounds.play("shadow")
			await _wait(0.45)
			if _dodges():
				_float(hero, "Missed", "d8d0ea")
				_story.miss()
			else:
				hero.hex = HERO_STATUS_TURNS
				charge = maxf(charge - hex_drain, 0.0)
				_story.note("Your wish bar loses %d%% and won't fill for %d turns." % [roundi(hex_drain * 100), HERO_STATUS_TURNS])
				_float(hero, "Cursed", "b8f070", 10, HitText.WORDS)
				_refresh()
	await _wait(0.85)


## Moves that hurt: how hard, how often, and what they leave behind.
func _enemy_blow(foe: Fighter, move: String) -> void:
	var how: Dictionary = Roster.MOVES[move]
	var is_slam := move == "slam"
	var damage: float = float(foe.data["slam"]) if is_slam else foe.damage * float(foe.data.get("blows", {}).get(move, how.get("damage", 1.0)))
	damage = damage * Roster.fierce + foe.power * (1.0 if how.has("hits") else 1.5)
	var misses := _dodges()
	var told := [false]
	await _foes.blow(foe, move, hero, misses, func() -> bool:
		if misses:
			if not told[0]:
				_float(hero, "Missed", "d8d0ea")
			told[0] = true
			_story.miss()
			return false
		_hurt_hero(roundi(damage * randf_range(0.85, 1.15)), "smash" if is_slam else str(foe.data.get("impact", "hurt")))
		return true)
	if hero.alive() and not misses:
		if how.has("status"):
			hero.set(how["status"], HERO_STATUS_TURNS)
			_story.note(foe.data.get("leaves", {}).get(move, how["leaves"]))
			if how["status"] == "web":
				hero.grip = int(foe.data.get("grip", 0))
			if how["status"] == "poison":
				_float(hero, "Poisoned", "b8e070", 10, HitText.WORDS)
				Effects.play(_stage, "poison-cloud", hero.middle())
		if is_slam and hero.guarding:
			_fill_bar(CHARGE_BRACED)
			_float(hero, "Braced!", "ffe27a", 10, HitText.WORDS)
			_story.note("Braced: +%d%% wish bar." % roundi(CHARGE_BRACED * 100 * (1.0 - Run.charm("slow_bar"))) if hero.hex == 0 else "Braced, but your wish bar is cursed.")
			_refresh()
		if Run.charm("thorns") > 0 and _foes.came_close():
			var pricked := foe.take_hit(int(Run.charm("thorns")))
			_float(foe, str(pricked), "c4e070")
			_story.note("Your brooch pricks it for %d." % pricked)
			_mourn(foe)
	await _wait(0.1)
	await _foes.leave()
	if hero.alive() and foe.alive() and hero.hp < hero.max_hp * 0.25:
		_speak(foe, "winning", 0.6)


## Adds to the wish bar, unless a curse is on it.
func _fill_bar(much: float) -> void:
	charge = minf(charge + much * (1.0 - Run.charm("slow_bar")) * (1.0 - hex_slows if hero.hex > 0 else 1.0), 1.0)


## Whether a blow goes under the wizard, who may be in the air.
func _dodges() -> bool:
	return hero.aloft > 0.0 and randf() < hero.aloft


## What it looks like when an enemy falls, if it just did.
func _mourn(foe: Fighter) -> void:
	if not foe.alive():
		_someone_fell = true
		Effects.play(_stage, "death-poof", foe.middle())
		Sounds.play("enemy_down")
		_story.note("%s falls." % foe.title)

## Returns true when the fight has ended either way.
func _check_end() -> bool:
	if hero.alive() and not _alive().is_empty():
		return false
	busy = true
	_hud.hide_menu()
	if hero.aloft > 0.0:
		hero.aloft = 0.0
		_show.come_down(hero)
	Run.hp = hero.hp
	Run.mana = mana
	Run.charge = charge
	Run.items.assign(items)
	Run.tally["turns"] += _story.turn
	Run.tally["beaten"] += enemies.size() - _alive().size()
	if not hero.alive():
		Run.tally["by"] = _last_to_act
	_log.finish(self)
	# A boss is set free instead, and says who it was.
	if hero.alive() and Run.fight_kind == "mini" and _speak(enemies[0], "last"):
		await _wait(1.2)
	if hero.alive() and Run.fight_kind == "boss":
		await _set_free(enemies[0])
	await _wait(0.6 if hero.alive() else 1.3)
	_hud.say("")
	Sounds.music("")
	if hero.alive():
		await _celebrate()
	else:
		Sounds.play("defeat")
	if Run.fight_kind == "boss":
		Progress.meet_boss(enemies[0].id, hero.alive())
	if hero.alive() and Run.fight_kind == "boss":
		Progress.count_win()
	var opened := Progress.open_paths().filter(func(id: String) -> bool: return id not in _paths_before)
	var earned := Progress.open_perks().filter(func(id: String) -> bool: return id not in _perks_before)
	for found: Array in [["New wish path", opened, "path"], ["New perk", earned, "perk"]]:
		if found[1].is_empty():
			continue
		_hud.say("%s: %s!" % [found[0], ", ".join(found[1].map(func(id: String) -> String: return Wares.title({"kind": found[2], "id": id})))])
		Sounds.play("discover")
		await _wait(1.8)
		_hud.say("")
	fight_over.emit(hero.alive())
	# A run that's over has a screen of its own: see run_end.gd.
	if hero.alive() and Run.fight_kind != "boss":
		await _give_rewards()
	if Run.live:
		await Curtain.close(self)
	Run.finish_fight(hero.alive())
	return true


## Every boss is someone whose wish turned on them. When it falls, a light rises from where it
## stood, and for a moment that one speaks.
func _set_free(boss: Fighter) -> void:
	var words := Voices.freed(boss.id)
	if words.is_empty():
		return
	await _wait(0.4)
	var light := WishArt.soft_light(Color("ffe6b0"), 60)
	light.position = boss.home + Vector2(0, -22)
	light.modulate.a = 0.0
	_stage.add_child(light)
	Sounds.play("holy", -13.0, 0.7)
	var rise := create_tween().set_parallel()
	rise.tween_property(light, "modulate:a", 0.75, 0.9)
	rise.tween_property(light, "position:y", light.position.y - 26, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _wait(0.5)
	_hud.speak(boss, words["line"], words["who"], Color("ffe6b0"))
	await _wait(2.4)
	var fade := create_tween()
	fade.tween_property(light, "modulate:a", 0.0, 0.8)
	fade.tween_callback(light.queue_free)
	await _wait(0.4)


## The moment of victory, with a line about how this battle went.
func _celebrate() -> void:
	var boss: String = enemies[0].id if Run.fight_kind == "boss" else ""
	var lines := [VictoryShow.say({"kind": Run.fight_kind, "boss": boss, "hp": hero.hp / float(hero.max_hp), "hurt": _lost, "turns": _story.turn, "by_wish": _last_action == "wish"})]
	lines.append("%d turn%s%s" % [_story.turn, "" if _story.turn == 1 else "s", ". Best hit: %d with %s" % _best if _best[0] > 0 else ""])
	var show := VictoryShow.new(_stage, _show)
	add_child(show)
	await show.play(hero, lines, boss)
	show.queue_free()


## Gold for every win, and one thing to choose. Health and mana don't come back.
func _give_rewards() -> void:
	var gold := Run.win_gold()
	Sounds.play("coin")
	var wares := Wares.rewards(Run.fight_kind)
	var box := _hud.choice_box
	while true:
		var picked: int = await box.ask("Your reward", "You find %d gold. Choose one more thing to take with you." % gold, ["See the map", "Take nothing"], wares)
		if picked == wares.size():
			await _look_at_map()
			continue
		if picked > wares.size():
			return
		var left_behind: Variant = await box.make_room(wares[picked])
		if left_behind != null:
			Run.news = Wares.give(wares[picked], left_behind)
			return


## What lies ahead, to choose a reward by. Nothing can be done there but look.
func _look_at_map() -> void:
	var above := CanvasLayer.new()
	above.layer = 10
	var map: MapScreen = load("res://scenes/map.tscn").instantiate()
	map.looking = true
	above.add_child(map)
	add_child(above)
	await map.looked
	above.queue_free()


## Heals the wizard by this much, or by whatever their charms make of it.
func _heal_hero(amount: int) -> void:
	var healed := hero.heal(_healing(amount))
	_float(hero, "+%d" % healed, "8ce87a")
	_story.gain("+%d HP" % healed)
	_refresh()


func _gain_mana(amount: int) -> void:
	var gained := mini(amount, Run.max_mana() - mana)
	mana += gained
	_float(hero, "+%d MP" % gained, "9cd0fa")
	_story.gain("+%d MP" % gained)
	_refresh()


func _add_shield(amount: int) -> void:
	hero.block += amount
	_story.gain("+%d shield" % amount)
	_float(hero, "+%d shield" % amount, "ffe07a")
	_refresh()


## Hits one enemy and returns the damage. Wishes don't charge the bar.
func _strike(foe: Fighter, base: float, types: Array, charges := true, is_great := false) -> int:
	var factor := 1.0
	var weak_to := ""
	for type: String in types:
		if type in foe.weak:
			weak_to = type
			factor = WEAK + Run.charm("weak")
			break
	if weak_to == "" and not types.is_empty() and types.all(func(type: String) -> bool: return type in foe.resist):
		factor = RESIST
	factor *= 1.0 + Run.charm("damage")
	var dealt := foe.take_hit(maxi(1, roundi(base * factor * (randf_range(0.9, 1.1) if charges else 1.0))))
	_story.hit(foe, dealt, weak_to != "")
	Run.note_hit(dealt, _with)
	if dealt > _best[0]:
		_best = [dealt, _with]
	if dealt == 0:
		_float(foe, "Blocked", "9cc8ff")
	elif weak_to != "":
		_float(foe, "%d!" % dealt, "ffd83c", 30 if is_great else 20)
		Sounds.play("hit_weak")
		if Progress.discover_weakness(foe.id, weak_to):
			# Said over its head, so the story stays about who does what.
			_float(foe, "Weak to %s!" % weak_to, "ffd83c", 10, HitText.WORDS)
			_found.append(["%s is weak to %s." % [foe.title, weak_to], true])
	else:
		_float(foe, str(dealt), ("fff0a0" if is_great else "ffffff") if factor == 1.0 else "a8a0b8", 10 if factor < 1.0 else (30 if is_great else 20))
	if charges:
		_hit_charge = maxf(_hit_charge, CHARGE_WEAK if weak_to != "" else CHARGE_HIT)
		if not foe.alive():
			_action_charge += CHARGE_KILL
	_mourn(foe)
	return dealt


## steady: nothing makes it more or less, except a shield.
func _hurt_hero(amount: int, impact := "hurt", steady := false) -> void:
	if not steady:
		amount = roundi(amount * (1.0 + Run.charm("hurt")))
	if hero.guarding and not steady:
		amount = ceili(amount * GUARD)
	var dealt := hero.take_hit(amount)
	_lost += dealt
	_story.hit(hero, dealt)
	_float(hero, str(dealt) if dealt > 0 else "Blocked", "ff7a6a" if dealt > 0 else "ffe07a")
	Sounds.play(impact if dealt > 0 else "block")
	if dealt > 0:
		_fill_bar(CHARGE_HURT)
	_refresh()


## share: how much of its usual strength this blow has.
func _wish_strike(foe: Fighter, kind: String, idea: Dictionary, full: float, share := 1.0) -> void:
	var own: Array = idea["own"]
	if Run.charm("great") > 0 and ("sharp" in own or "heavy" in own):
		idea = idea.merged({"great": minf(idea["great"] * (1.0 + Run.charm("great")), 0.9)}, true)
	var rolled := roll(idea, kind, full)
	if rolled[1]:
		_log.add("great hit")
	var damage: float = rolled[0] * share * (1.0 + Run.charm("wish") + Run.charm("weak_wish") * (1.0 - full) + (Run.charm("shadow") if "shadow" in own else 0.0))
	var combo := _find_combo(foe, own)
	_wish_hits[foe] = _wish_hits.get(foe, 0) + _strike(foe, damage * float(combo.get("boost", 1.0)), idea["types"], false, rolled[1])
	_after_hit(foe, own, combo)
	if kind == "attack":
		_arc(foe, damage, own)
	if foe.alive():
		for status: String in idea["inflicts"]:
			_afflict(foe, status, minf(float(idea["inflicts"][status]) * lerpf(WEAK_STATUS, 1.0, full), 0.95))


## The combo a kind of magic would set off on an enemy, or nothing.
func _find_combo(foe: Fighter, types: Array) -> Dictionary:
	for id: String in Roster.COMBOS:
		var combo: Dictionary = Roster.COMBOS[id]
		if combo["type"] in types and foe.get(combo["needs"]) > 0:
			return combo.merged({"id": id, "boost": combo["boost"] + Run.charm("combo")}, true)
	return {}


## The Path of Storm: lightning and wind meant for one enemy reach the others too.
func _arc(from: Fighter, damage: float, types: Array) -> void:
	if Run.charm("arc") <= 0 or not ("lightning" in types or "wind" in types):
		return
	for other in _alive():
		if other != from:
			Effects.play(_stage, "arc-discharge" if "lightning" in types else "air-burst", other.middle())
			_strike(other, damage * Run.charm("arc"), types, false)


## Healing, with whatever makes it better or worse.
func _healing(amount: int) -> int:
	return maxi(1, roundi(amount * (1.0 + Run.charm("heal"))))


## Plays out a combo, then leaves behind what water and ice leave.
func _after_hit(foe: Fighter, types: Array, combo: Dictionary) -> void:
	if not combo.is_empty():
		if combo["needs"] != "burn":
			foe.set(combo["needs"], 0)
		# Hitting several enemies at once still announces it once.
		if _announced != combo["id"]:
			_announced = combo["id"]
			_float(foe, combo["title"], combo["color"], 20, HitText.TITLE)
			_story.note(combo["title"])
			if Progress.discover_combo(combo["id"]):
				_found.append(["New combo: %s %s" % [combo["title"], combo["say"]], false])
		Effects.play(_stage, combo["effect"], foe.position if Effects.stands(combo["effect"]) else foe.middle(), 1.25)
		Sounds.play(combo["sound"], 1.0)
		_show.shake(4)
		if combo.has("stun") and foe.alive():
			var openness: float = foe.data.get("open", {}).get("stun", 1.0)
			if randf() < openness * pow(0.5, foe.frozen):
				foe.frozen += 1
				_stun(foe)
			elif openness <= 0.0:
				_afflict(foe, "stun", 1.0)  # Says they're immune.
		if combo.has("spread"):
			for other in _alive():
				if other != foe:
					_afflict(other, "burn", 1.0)
		if combo.has("blast"):
			for other in _alive():
				var dealt := other.take_hit(combo["blast"])
				_float(other, str(dealt), combo["color"])
				_story.hit(other, dealt)
				_mourn(other)
	if foe.alive():
		for type: String in types:
			if Roster.LEAVES.has(type):
				foe.set(Roster.LEAVES[type], Roster.MARK_TURNS + int(Run.charm("mark")))


## Tries to burn, poison or stun an enemy. How well it works depends on the enemy too.
## A chance of 1 always works, unless they're immune.
func _afflict(foe: Fighter, status: String, chance: float, turns := 0) -> void:
	var openness: float = foe.data.get("open", {}).get(status, 1.0)
	if openness <= 0.0:
		_float(foe, "Immune", "c8c0d8", 10, HitText.WORDS)
		_story.note("%s is immune to %s." % [foe.title, STATUS_WORDS[status][1]])
		Progress.discover_immunity(foe.id, status)
		return
	if chance < 1.0 and randf() >= chance * (1.0 + Run.charm("status")) * openness:
		return
	match status:
		"burn":
			foe.burn = maxi(foe.burn, turns if turns > 0 else BURN_TURNS)
		"poison":
			foe.poison = maxi(foe.poison, (turns if turns > 0 else POISON_TURNS) + int(Run.charm("poison_turns")))
		"stun":
			_stun(foe)
	_story.note("%s %s." % [foe.title, STATUS_WORDS[status][2]])
	_float(foe, STATUS_WORDS[status][0], {"burn": "ffb060", "poison": "b8e070", "stun": "ffe27a"}[status], 10, HitText.WORDS)


func _stun(foe: Fighter) -> void:
	foe.stunned = true
	foe.queue_redraw()
	Effects.play(_stage, "stun-stars", foe.position + Vector2(0, foe.brow()), 1.0, 1.4)


func _dash(who: Fighter, to: Vector2, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(who, "position", to, seconds * PACE).set_trans(Tween.TRANS_QUAD)
	await tween.finished


## A number or a few words over someone. See HitText for where they go.
func _float(who: Fighter, text: String, color: String, size := 10, place := HitText.NUMBER) -> void:
	_log.saw(who, text)
	_numbers.add(who, text, Color(color), size, place)


## Looks at an enemy: the next thing meant for one of them goes there, unless the player
## picks another.
func _aim(foe: Fighter) -> void:
	target = foe
	if not _then.is_valid():
		_on_menu_opened(_hud.open_menu())


## What the player has found out about an enemy, such as "Weak to fire. Immune to poison".
func _known(foe: Fighter) -> String:
	var weak: Array = foe.weak if Progress.show_weaknesses else Progress.weaknesses.get(foe.id, [])
	var open: Dictionary = foe.data.get("open", {})
	var immune: Array = Progress.immunities.get(foe.id, [])
	if Progress.show_weaknesses:
		immune = open.keys().filter(func(status: String) -> bool: return open[status] <= 0.0)
	return ("Weak to " + ", ".join(weak) if not weak.is_empty() else "Weakness unknown") + ("" if immune.is_empty() else ". Immune to " + ", ".join(immune.map(func(status: String) -> String: return STATUS_WORDS[status][1])))


func _alive() -> Array[Fighter]:
	return enemies.filter(func(foe: Fighter) -> bool: return foe.alive())


## The small symbols beside everyone, for the words that explain them.
func _symbols() -> Array:
	var found := hero.symbols() if hero else []
	for foe in _alive():
		found.append_array(foe.symbols())
	return found


func _targets(everyone: bool) -> Array[Fighter]:
	if everyone:
		return _alive()
	return [target]


func _refresh() -> void:
	var costs := {}
	for i in Run.spells:
		costs[i] = spell_cost(i)
	var blow := ATTACK_DAMAGE * (1.0 + Run.charm("staff")) * (WEB_STAFF if hero.web > 0 else 1.0) * (1.0 + Run.charm("damage"))
	_hud.set_state({
		"attack": "%d%s damage" % [roundi(blow), " + %d" % roundi(blow * Run.charm("twice")) if Run.charm("twice") > 0 else ""],
		"hp": hero.hp, "max_hp": hero.max_hp, "block": hero.block, "mana": mana, "max_mana": Run.max_mana(),
		"charge": charge, "cursed": hero.hex > 0, "wish_ready": WISH_READY, "items": items, "spells": costs,
	})


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds * PACE, false).timeout


## Puts everyone in place for this screen's size.
func _layout() -> void:
	var view := get_viewport_rect().size
	var margin: Vector2 = ScreenScale.safe_margin()
	# The wizard stands in the magic circle, and everyone else on the same ground.
	var circle := RuneRing.middle(view)
	var ground := circle.y + 55
	_seal.position = circle
	# The forest always reaches the top and the bottom, with a little to spare for when it shakes.
	_backdrop.position = Vector2(floorf((view.x - _backdrop.texture.get_width()) / 2), clampf(ground - 196, minf(view.y - _backdrop.texture.get_height() + 5, -5), -5))
	if hero:
		_place(hero, circle + Vector2(6, 64))
	# Fewer enemies stand further in and further apart.
	var count := enemies.size()
	var gap := 68 if count > 2 else 84
	var right := view.x - margin.x - 48 + minf(margin.x, 4) - maxi(3 - count, 0) * 22
	for i in count:
		_place(enemies[i], Vector2(right - (count - 1 - i) * gap, ground + (17 if i % 2 == 0 else 8)))
	# A big boss stands at the back, with whoever came along in front of it.
	if count == 2 and enemies[0].data.get("big", false):
		_place(enemies[0], Vector2(right, ground + 10))
		_place(enemies[1], Vector2(right - gap - 8, ground + 18))


func _place(who: Fighter, at: Vector2) -> void:
	who.home = at.round()
	who.position = who.home
