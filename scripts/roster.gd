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

const MAX_MANA := 30

const HERO := {
	"title": "Wizard", "hp": 60, "art": "res://assets/characters/hero", "cell": Vector2(112, 104),
	"feet": Vector2(47, 98), "height": 70,
	"anims": {"idle": 5.0, "cast": 11.0, "attack": 12.0, "hurt": 9.0, "defeat": 6.0, "wish": 8.0},
}

## slam: a stronger hit that's announced a turn early (tell). ranged: attacks from
## where they stand. wish_rate: how much faster the wish bar fills against them.
const ENEMIES := {
	"slime": {"title": "Dewdrop", "sound": "slime", "impact": "splat", "hp": 24, "damage": 4, "weak": ["lightning", "ice"], "resist": ["water", "heavy"],
		"art": FOREST + "slime", "cell": Vector2(96, 80), "feet": Vector2(48, 71), "height": 42, "anims": ENEMY_ANIMS},
	"mossling": {"title": "Mossling", "sound": "growl", "impact": "hurt", "hp": 30, "damage": 5, "weak": ["fire", "sharp"], "resist": ["water", "nature", "poison"],
		"art": FOREST + "mossling", "cell": Vector2(96, 80), "feet": Vector2(48, 71), "height": 46, "anims": ENEMY_ANIMS},
	"treant": {"title": "Old Bramble", "sound": "creak", "impact": "smash", "hp": 104, "damage": 7, "slam": 15, "wish_rate": 2.0, "tell": "raises its heavy arms!", "weak": ["fire", "sharp"], "resist": ["water", "nature", "earth", "wind"],
		"art": FOREST + "treant", "cell": Vector2(128, 112), "feet": Vector2(64, 103), "height": 86, "anims": ENEMY_ANIMS},
	"goblin": {"title": "Goblin", "sound": "goblin", "impact": "sharp", "hp": 24, "damage": 4, "weak": ["loud", "shiny", "lightning"], "resist": ["poison"],
		"art": PRIVATE + "goblin", "cell": Vector2(96, 96), "feet": Vector2(48, 77), "height": 56, "anims": ENEMY_ANIMS},
	"hexer": {"title": "Hexer", "sound": "arcane", "impact": "shadow", "hp": 26, "damage": 5, "ranged": true, "weak": ["holy", "loud"], "resist": ["shadow", "arcane"],
		"art": PRIVATE + "hexer", "cell": Vector2(160, 160), "feet": Vector2(80, 116), "height": 67, "anims": ENEMY_ANIMS},
	"brute": {"title": "Brute", "sound": "ogre", "impact": "smash", "hp": 48, "damage": 5, "slam": 12, "tell": "winds up a huge swing!", "weak": ["poison", "arcane", "shiny"], "resist": ["sharp", "heavy"],
		"art": PRIVATE + "brute", "cell": Vector2(144, 144), "feet": Vector2(72, 114), "height": 74, "anims": ENEMY_ANIMS},
	"wolf": {"title": "Wolf", "sound": "growl", "impact": "bite", "hp": 26, "damage": 6, "weak": ["fire", "loud", "shiny"], "resist": ["ice", "wind"],
		"art": PRIVATE + "wolf", "cell": Vector2(88, 88), "feet": Vector2(44, 71), "height": 55, "anims": BEAST_ANIMS},
	"alpha": {"title": "Pack Leader", "sound": "roar", "impact": "bite", "hp": 40, "damage": 7, "slam": 13, "tell": "crouches, ready to pounce!", "tint": "ffb8a0", "weak": ["fire", "loud", "shiny"], "resist": ["ice", "wind"],
		"art": PRIVATE + "wolf", "cell": Vector2(88, 88), "feet": Vector2(44, 71), "height": 55, "anims": BEAST_ANIMS},
	"boar": {"title": "Tusker", "sound": "growl", "impact": "hit", "hp": 36, "damage": 5, "slam": 10, "tell": "paws at the ground!", "weak": ["sharp", "ice", "poison"], "resist": ["heavy", "earth"],
		"art": PRIVATE + "boar", "cell": Vector2(144, 144), "feet": Vector2(72, 98), "height": 54, "anims": BEAST_ANIMS},
	"elder": {"title": "Elder Mossling", "sound": "growl", "impact": "smash", "hp": 50, "damage": 6, "slam": 13, "tell": "swells up with spores!", "tint": "b0c8ff", "weak": ["fire", "sharp"], "resist": ["water", "nature", "poison"],
		"art": FOREST + "mossling", "cell": Vector2(96, 80), "feet": Vector2(48, 71), "height": 46, "anims": ENEMY_ANIMS},
}

## Who you can meet at each kind of stop, never more than two at once. "easy" is
## the first column, "early" the rest of the first half, "late" the second half.
const GROUPS := {
	"easy": [["slime"], ["mossling"], ["goblin"]],
	"early": [["mossling", "slime"], ["goblin", "slime"], ["wolf"], ["slime", "slime"], ["boar"]],
	"late": [["goblin", "hexer"], ["wolf", "wolf"], ["boar", "mossling"], ["mossling", "mossling"], ["hexer", "slime"], ["wolf", "goblin"]],
	"elite": [["alpha", "wolf"], ["elder"], ["hexer", "boar"]],
	"mini": [["brute"], ["elder", "slime"]],
	"boss": [["treant", "slime"]],
}

## The wizard knows the first three from the start and can learn the rest during a
## run. poison: turns of poison. shield: protects instead of hurting.
const SPELLS := [
	{"title": "Fire Bolt", "cost": 5, "damage": 11, "types": ["fire"], "sound": "fire_small", "flight": "fireball-flight", "effect": "fireball-impact"},
	{"title": "Ice Shard", "cost": 6, "damage": 9, "types": ["ice"], "sound": "ice", "flight": "ice-shard-flight", "effect": "ice-shard-impact"},
	{"title": "Thunder", "cost": 9, "damage": 8, "types": ["lightning"], "all": true, "sound": "lightning", "effect": "lightning-strike"},
	{"title": "Rune Bolt", "icon": "rune", "cost": 5, "damage": 11, "types": ["arcane"], "sound": "arcane", "flight": "arcane-bolt-flight", "effect": "arcane-burst"},
	{"title": "Thorns", "icon": "thorns", "cost": 6, "damage": 11, "types": ["sharp", "nature"], "sound": "nature", "effect": "thorn-wall"},
	{"title": "Venom", "icon": "venom", "cost": 9, "damage": 4, "types": ["poison"], "poison": 2, "all": true, "sound": "poison", "effect": "poison-cloud"},
	{"title": "Sunray", "icon": "sunray", "cost": 7, "damage": 11, "types": ["holy", "shiny"], "sound": "holy", "effect": "divine-beam"},
	{"title": "Echo", "icon": "echo", "cost": 8, "damage": 7, "types": ["loud"], "all": true, "sound": "loud", "effect": "sonic-boom"},
	{"title": "Ward", "icon": "ward", "cost": 7, "shield": 10, "types": [], "sound": "shield", "effect": "aegis-ward"},
]
const FIRST_SPELLS := [0, 1, 2]

const ITEMS := [
	{"title": "Potion", "icon": "potion", "count": 2, "price": 22, "say": "Drink it to heal 28 HP.", "heal": 28, "sound": "drink", "effect": "holy-heal"},
	{"title": "Mana Tea", "icon": "tea", "count": 1, "price": 16, "say": "Drink it for 14 MP.", "mana": 14, "sound": "drink", "effect": "mana-pickup"},
	{"title": "Smoke Bomb", "icon": "smoke", "count": 1, "price": 18, "say": "Every enemy loses a turn.", "stun": true, "sound": "stun", "effect": "stun-stars"},
]

## Small lasting helpers for one run. The last number in each is what it does; Run
## adds them up (see Run.charm) and battle.gd uses them.
const CHARMS := {
	"oak": {"title": "Oak Acorn", "say": "Start each battle with a shield of 4.", "shield": 4},
	"briar": {"title": "Briar Brooch", "say": "Enemies that touch you take 2 damage.", "thorns": 2},
	"eye": {"title": "Hunter's Eye", "say": "Weaknesses hurt even more.", "weak": 0.2},
	"quill": {"title": "Raven Quill", "say": "Your first spell each battle is free.", "free_spell": 1},
	"ember": {"title": "Ember Heart", "say": "Fire spells leave enemies burning.", "burn": 2},
	"star": {"title": "Fallen Star", "say": "Each battle adds 5% to your wish.", "charge": 0.05},
	"root": {"title": "Mandrake Root", "say": "Potions heal 8 more.", "potion": 8},
	"crown": {"title": "Crown Coin", "say": "Half again more gold from battles.", "gold": 0.5},
}

## Least and most gold from each kind of battle.
const GOLD := {"easy": [9, 12], "early": [11, 15], "late": [14, 19], "elite": [26, 32], "mini": [34, 40]}
## What you can choose from after a win, and how often each turns up.
const REWARDS := {
	"battle": {"gold": 3, "item": 4, "heal": 3, "spell": 2, "charm": 2},
	"elite": {"gold": 1, "item": 2, "heal": 1, "spell": 5, "charm": 8},
	"mini": {"gold": 1, "item": 2, "heal": 1, "spell": 5, "charm": 8},
}
const PURSE := {"battle": 16, "elite": 35, "mini": 35}
const HERBS := 15
const SPELL_PRICE := 40
const CHARM_PRICE := 50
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
