class_name Roster
extends RefCounted
## Everyone and everything in a battle, as plain data. Tune the game here.
##
## Types: fire ice water lightning nature earth wind holy shadow poison arcane
## sharp heavy loud shiny.

const FOREST := "res://assets/characters/enemies/"
## Edited from packs that can't be shared, so these exist only on the
## developer's PC. Fights that need them are skipped when they're missing.
const PRIVATE := "res://assets/private/enemies/"
const BEAST_ANIMS := {"idle": 8.0, "attack": 10.0, "hit": 14.0, "death": 10.0}
const ENEMY_ANIMS := {"idle": 5.0, "attack": 8.0, "hit": 8.0, "death": 7.0}
const BOSS_ANIMS := {"idle": 7.0, "attack": 13.0, "hit": 13.0, "death": 7.0}

## The worlds there are so far. A run goes through them in order.
const WORLDS := ["The Old Forest"]

const MAX_MANA := 30

const HERO := {
	"title": "Wizard", "hp": 60, "art": "res://assets/characters/hero", "cell": Vector2(112, 104),
	"feet": Vector2(47, 98), "height": 70,
	"anims": {"idle": 5.0, "cast": 11.0, "attack": 12.0, "hurt": 9.0, "defeat": 6.0, "wish": 8.0},
}

## slam: a stronger hit that's announced a turn early (tell). ranged: attacks from
## where they stand. wish_rate: how much faster the wish bar fills against them.
## big: takes up a lot of room, so others stand in front. map: a smaller version of a
## boss for the map, whose art is in a folder called map.
const ENEMIES := {
	"slime": {"title": "Dewdrop", "sound": "slime", "impact": "splat", "hp": 22, "damage": 4, "weak": ["lightning", "ice"], "resist": ["water", "heavy"],
		"art": FOREST + "slime", "cell": Vector2(96, 80), "feet": Vector2(48, 71), "height": 42, "anims": ENEMY_ANIMS},
	"mossling": {"title": "Mossling", "sound": "growl", "impact": "hurt", "hp": 27, "damage": 4, "weak": ["fire", "sharp"], "resist": ["water", "nature", "poison"],
		"art": FOREST + "mossling", "cell": Vector2(96, 80), "feet": Vector2(48, 71), "height": 46, "anims": ENEMY_ANIMS},
	"treant": {"title": "Old Bramble", "sound": "creak", "impact": "smash", "hp": 100, "damage": 6, "slam": 14, "wish_rate": 2.0, "tell": "raises its heavy arms!", "weak": ["fire", "sharp"], "resist": ["water", "nature", "earth", "wind"],
		"art": FOREST + "treant", "cell": Vector2(212, 168), "feet": Vector2(118, 158), "height": 142, "anims": BOSS_ANIMS, "big": true, "map": {"cell": Vector2(120, 104), "feet": Vector2(62, 95)}},
	"widow": {"title": "The Pale Widow", "sound": "hiss", "impact": "sharp", "hp": 88, "damage": 6, "slam": 14, "wish_rate": 2.0, "tell": "rears up, fangs dripping!", "weak": ["loud", "ice"], "resist": ["poison", "nature", "shadow"],
		"art": FOREST + "widow", "cell": Vector2(212, 130), "feet": Vector2(112, 118), "height": 84, "anims": BOSS_ANIMS, "big": true, "map": {"cell": Vector2(128, 78), "feet": Vector2(66, 70)}},
	"warchief": {"title": "The Warchief", "sound": "ogre", "impact": "smash", "hp": 82, "damage": 6, "slam": 13, "wish_rate": 2.0, "tell": "lifts his cleaver high!", "weak": ["lightning", "shiny"], "resist": ["sharp", "poison"],
		"art": PRIVATE + "warchief", "cell": Vector2(176, 176), "feet": Vector2(87, 132), "height": 88, "anims": ENEMY_ANIMS},
	"weaver": {"title": "Weaver", "sound": "hiss", "impact": "sharp", "hp": 20, "damage": 4, "weak": ["fire", "heavy"], "resist": ["poison", "shadow"],
		"art": FOREST + "weaver", "cell": Vector2(96, 56), "feet": Vector2(50, 50), "height": 40, "anims": BOSS_ANIMS},
	"goblin": {"title": "Goblin", "sound": "goblin", "impact": "sharp", "hp": 22, "damage": 4, "weak": ["loud", "shiny", "lightning"], "resist": ["poison"],
		"art": PRIVATE + "goblin", "cell": Vector2(96, 96), "feet": Vector2(48, 77), "height": 56, "anims": ENEMY_ANIMS},
	"hexer": {"title": "Hexer", "sound": "arcane", "impact": "shadow", "hp": 24, "damage": 4, "ranged": true, "weak": ["holy", "loud"], "resist": ["shadow", "arcane"],
		"art": PRIVATE + "hexer", "cell": Vector2(160, 160), "feet": Vector2(80, 116), "height": 67, "anims": ENEMY_ANIMS},
	"brute": {"title": "Brute", "sound": "ogre", "impact": "smash", "hp": 44, "damage": 5, "slam": 11, "tell": "winds up a huge swing!", "weak": ["poison", "arcane", "shiny"], "resist": ["sharp", "heavy"],
		"art": PRIVATE + "brute", "cell": Vector2(144, 144), "feet": Vector2(72, 114), "height": 74, "anims": ENEMY_ANIMS},
	"wolf": {"title": "Wolf", "sound": "growl", "impact": "bite", "hp": 24, "damage": 5, "weak": ["fire", "loud", "shiny"], "resist": ["ice", "wind"],
		"art": PRIVATE + "wolf", "cell": Vector2(88, 88), "feet": Vector2(44, 71), "height": 55, "anims": BEAST_ANIMS},
	"alpha": {"title": "Pack Leader", "sound": "roar", "impact": "bite", "hp": 36, "damage": 6, "slam": 12, "tell": "crouches, ready to pounce!", "tint": "ffb8a0", "weak": ["fire", "loud", "shiny"], "resist": ["ice", "wind"],
		"art": PRIVATE + "wolf", "cell": Vector2(88, 88), "feet": Vector2(44, 71), "height": 55, "anims": BEAST_ANIMS},
	"boar": {"title": "Tusker", "sound": "growl", "impact": "hit", "hp": 32, "damage": 4, "slam": 9, "tell": "paws at the ground!", "weak": ["sharp", "ice", "poison"], "resist": ["heavy", "earth"],
		"art": PRIVATE + "boar", "cell": Vector2(144, 144), "feet": Vector2(72, 98), "height": 54, "anims": BEAST_ANIMS},
	"elder": {"title": "Elder Mossling", "sound": "growl", "impact": "smash", "hp": 46, "damage": 5, "slam": 12, "tell": "swells up with spores!", "tint": "b0c8ff", "weak": ["fire", "sharp"], "resist": ["water", "nature", "poison"],
		"art": FOREST + "mossling", "cell": Vector2(96, 80), "feet": Vector2(48, 71), "height": 46, "anims": ENEMY_ANIMS},
}

## Who you can meet at each kind of stop, never more than two at once. "easy" is
## the first column, "early" the rest of the first half, "late" the second half.
const GROUPS := {
	"easy": [["slime"], ["mossling"], ["goblin"]],
	"early": [["mossling", "slime"], ["goblin", "slime"], ["wolf"], ["slime", "slime"], ["boar"], ["weaver"]],
	"late": [["goblin", "hexer"], ["wolf", "wolf"], ["boar", "mossling"], ["mossling", "mossling"], ["hexer", "slime"], ["wolf", "goblin"], ["weaver", "weaver"], ["weaver", "mossling"]],
	"elite": [["alpha", "wolf"], ["elder"], ["hexer", "boar"]],
	"mini": [["brute"], ["elder", "slime"]],
	"boss": [["treant", "slime"], ["widow", "weaver"], ["warchief", "goblin"]],
}

## The wizard starts every run with one spell and learns the others on the way.
## poison: turns of poison. shield: protects instead of hurting.
const SPELLS := [
	{"title": "Fire Bolt", "icon": "fire", "cost": 5, "damage": 11, "types": ["fire"], "sound": "fire_small", "flight": "fireball-flight", "effect": "fireball-impact"},
	{"title": "Ice Shard", "icon": "frost", "cost": 6, "damage": 9, "types": ["ice"], "sound": "ice", "flight": "ice-shard-flight", "effect": "ice-shard-impact"},
	{"title": "Thunder", "icon": "storm", "cost": 9, "damage": 8, "types": ["lightning"], "all": true, "sound": "lightning", "effect": "lightning-strike"},
	{"title": "Rune Bolt", "icon": "rune", "cost": 5, "damage": 11, "types": ["arcane"], "sound": "arcane", "flight": "arcane-bolt-flight", "effect": "arcane-burst"},
	{"title": "Thorns", "icon": "thorns", "cost": 6, "damage": 11, "types": ["sharp", "nature"], "sound": "nature", "effect": "thorn-wall"},
	{"title": "Venom", "icon": "venom", "cost": 9, "damage": 4, "types": ["poison"], "poison": 2, "all": true, "sound": "poison", "effect": "poison-cloud"},
	{"title": "Sunray", "icon": "sunray", "cost": 7, "damage": 11, "types": ["holy", "shiny"], "sound": "holy", "effect": "divine-beam"},
	{"title": "Echo", "icon": "echo", "cost": 8, "damage": 7, "types": ["loud"], "all": true, "sound": "loud", "effect": "sonic-boom"},
	{"title": "Ward", "icon": "ward", "cost": 7, "shield": 10, "types": [], "sound": "shield", "effect": "aegis-ward"},
]
const FIRST_SPELLS := [0]

## Used up when you use them. count: how many a run starts with.
const ITEMS := [
	{"title": "Potion", "icon": "potion", "count": 1, "price": 22, "say": "Drink it to heal 28 HP.", "heal": 28, "sound": "drink", "effect": "holy-heal"},
	{"title": "Mana Tea", "icon": "tea", "count": 1, "price": 16, "say": "Drink it for 14 MP.", "mana": 14, "sound": "drink", "effect": "mana-pickup"},
	{"title": "Smoke Bomb", "icon": "smoke", "count": 0, "price": 18, "say": "Every enemy loses a turn.", "stun": true, "sound": "stun", "effect": "stun-stars"},
]

## Rare helpers that last for the whole run. The last number in each is what it does;
## Run adds them up (see Run.charm) and battle.gd uses them.
const CHARMS := {
	"oak": {"title": "Oak Acorn", "say": "Start each battle with a shield of 4.", "shield": 4},
	"briar": {"title": "Briar Brooch", "say": "Enemies that touch you take 2 damage.", "thorns": 2},
	"eye": {"title": "Hunter's Eye", "say": "Weaknesses hurt even more.", "weak": 0.2},
	"quill": {"title": "Raven Quill", "say": "Your first spell each battle is free.", "free_spell": 1},
	"ember": {"title": "Ember Heart", "say": "Fire spells leave enemies burning.", "burn": 2},
	"star": {"title": "Fallen Star", "say": "Each battle adds 5% to your wish.", "charge": 0.05},
	"root": {"title": "Mandrake Root", "say": "Potions heal 8 more.", "potion": 8},
	"crown": {"title": "Crown Coin", "say": "Battles give 50% more gold.", "gold": 0.5},
}

## Least and most gold from each kind of battle.
const GOLD := {"easy": [11, 14], "early": [13, 17], "late": [16, 21], "elite": [30, 36], "mini": [40, 46]}
## What you can choose from after a win, and how often each turns up.
const REWARDS := {"spell": 5, "item": 4, "gold": 3, "heal": 3}
## Charms are rare: this is the chance that one is among the choices.
const CHARM_CHANCE := {"battle": 0.0, "elite": 0.5, "mini": 1.0, "shop": 0.5}
const PURSE := {"battle": 16, "elite": 35, "mini": 35}
const HERBS := 15
const SPELL_PRICE := 40
const CHARM_PRICE := 90
const STARDUST := 0.25
const STARDUST_PRICE := 28


## How hard a battle is: "easy", "early" or "late" for normal ones, else its kind.
static func level_of(kind: String, col: int) -> String:
	if kind != "battle":
		return kind
	return "easy" if col == 1 else ("early" if col < RunMap.MINI_COL else "late")


## Picks who stands at a stop, from the enemies whose art is in this build.
static func pick_group(kind: String, col: int, rng: RandomNumberGenerator) -> Array:
	if kind not in ["battle", "elite", "mini", "boss"]:
		return []
	var ready_ones: Array = GROUPS[level_of(kind, col)].filter(func(group: Array) -> bool:
		return group.all(func(enemy: String) -> bool: return ResourceLoader.exists(ENEMIES[enemy]["art"] + "/idle.png")))
	if kind == "mini":
		return ready_ones[0]
	return ready_ones[rng.randi() % ready_ones.size()]
