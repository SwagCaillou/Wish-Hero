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
const GOBLIN_CELL := Vector2(128, 104)
const GOBLIN_FEET := Vector2(64, 92)
const BEAST_ANIMS := {"idle": 8.0, "attack": 10.0, "hit": 14.0, "death": 10.0, "walk": 24.0}
const ENEMY_ANIMS := {"idle": 5.0, "attack": 8.0, "hit": 8.0, "death": 7.0}
const BOSS_ANIMS := {"idle": 7.0, "attack": 13.0, "hit": 13.0, "death": 7.0}

## The worlds there are so far. A run goes through them in order.
const WORLDS := ["The Old Forest"]

const MAX_MANA := 30

## How hard the whole game is: every enemy's health and damage below is multiplied by these.
## Tougher enemies make longer battles, fiercer ones make shorter runs.
static var tough := 1.4
static var fierce := 0.8

const HERO := {
	"title": "Wizard", "hp": 60, "art": "res://assets/characters/hero", "cell": Vector2(112, 104),
	"feet": Vector2(47, 98), "height": 70,
	"anims": {"idle": 5.0, "cast": 11.0, "attack": 12.0, "hurt": 9.0, "defeat": 6.0, "wish": 8.0},
}

## What enemies can do. They choose at random, and `moves` says how likely each one is for
## them. plan: the symbol that hints at it a turn ahead. damage: compared to a plain attack.
## status: what it leaves on the wizard, and leaves: how that's told. does: how the move is
## told, after the enemy's name; most enemies have words of their own.
const MOVES := {
	"attack": {"plan": "attack", "does": "attacks"},
	"double": {"plan": "attack", "damage": 0.6, "hits": 2, "does": "strikes twice"},
	"slam": {"plan": "slam", "does": "strikes with all its might"},
	"guard": {"plan": "guard", "does": "raises its guard"},
	"heal": {"plan": "trick", "does": "recovers"},
	"venom": {"plan": "trick", "damage": 0.6, "status": "poison", "does": "poisons you", "leaves": "You're poisoned."},
	"web": {"plan": "trick", "damage": 0.4, "status": "web", "does": "tangles you up", "leaves": "Your staff hits 50% weaker."},
	"hex": {"plan": "trick", "status": "hex", "does": "curses your wishes"},
	"rally": {"plan": "trick", "does": "stirs up a rage"},
}

## slam: a big blow, announced with words of its own (tell). way: how it attacks, see
## EnemyShow. does: how each move is told. reach: how far from the wizard a big one stops.
## open: how easily each status takes hold, compared to the usual 1. At 0 they're immune.
## big: takes up a lot of room, so others stand in front.
## crown: how much of the height is over the face. hint: where the symbol for the next move
## goes on someone too tall to have it over the head, seen from the feet. Long messages
## reach down to about 90 over them on a phone.
## blows: how hard a move is, where it's not as in MOVES. leaves: the same for what it says.
## grip: how much its vines take every turn.
## voice: the glow of what it says, where that's not its eye_light. See SpeechBubble.
## entrance, eyes, eye_spot, eye_light, roar_frame: see BossEntrance.
const ENEMIES := {
	"slime": {"title": "Dewdrop", "sound": "slime", "impact": "splat", "hp": 25, "damage": 5, "weak": ["lightning", "ice"], "resist": ["water", "heavy"], "open": {"burn": 0.0, "poison": 0.5, "stun": 1.3}, "moves": {"attack": 5, "guard": 2, "heal": 2},
		"way": "leap", "does": {"attack": "leaps on you", "guard": "hardens its skin", "heal": "drinks the dew"},
		"art": FOREST + "slime", "cell": Vector2(96, 80), "feet": Vector2(48, 71), "height": 42, "anims": ENEMY_ANIMS},
	"mossling": {"title": "Mossling", "sound": "growl", "impact": "hurt", "hp": 29, "damage": 5, "weak": ["fire", "sharp"], "resist": ["water", "nature", "poison"], "open": {"burn": 1.4, "poison": 0.0}, "moves": {"attack": 4, "venom": 3, "guard": 1},
		"way": "butt", "does": {"attack": "rams you with its cap", "venom": "puffs out spores", "guard": "hides under its cap"},
		"art": FOREST + "mossling", "cell": Vector2(96, 80), "feet": Vector2(48, 71), "height": 46, "anims": ENEMY_ANIMS},
	"treant": {"title": "Old Bramble", "sound": "creak", "impact": "smash", "hp": 95, "damage": 7, "slam": 16, "tell": "raises its heavy arms!", "weak": ["fire", "sharp"], "resist": ["water", "nature", "earth", "wind"], "open": {"burn": 1.4, "poison": 0.0, "stun": 0.5}, "moves": {"attack": 3, "slam": 3, "web": 2, "heal": 1, "guard": 1},
		"way": "roots", "blows": {"web": 0.85}, "grip": 3, "leaves": {"web": "The vines hold you."}, "does": {"attack": "strikes with its roots", "slam": "splits the ground open", "web": "snares you in vines", "heal": "draws on the earth", "guard": "closes its bark"},
		"art": FOREST + "treant", "cell": Vector2(212, 168), "feet": Vector2(118, 158), "height": 142, "anims": BOSS_ANIMS, "big": true, "crown": 32, "hint": Vector2(-68, -86),
		"entrance": "wake", "eyes": Rect2(84, 70, 37, 34), "eye_spot": Vector2(103, 76), "eye_light": "ffa030", "roar_frame": 2,
		"private": {"art": PRIVATE + "treant", "cell": Vector2(236, 176), "feet": Vector2(118, 164), "eyes": Rect2(90, 64, 24, 18), "eye_spot": Vector2(103, 71)}},
	"widow": {"title": "The Pale Widow", "sound": "hiss", "impact": "sharp", "hp": 86, "damage": 7, "slam": 16, "tell": "rears up, fangs dripping!", "reach": 104, "weak": ["loud", "ice"], "resist": ["poison", "nature", "shadow"], "open": {"poison": 0.0, "stun": 0.5}, "moves": {"attack": 3, "venom": 3, "slam": 2, "web": 2},
		"way": "spider", "does": {"attack": "slashes with her claws", "venom": "spits venom", "slam": "drops on you from above", "web": "binds you in silk"},
		"art": FOREST + "widow", "cell": Vector2(212, 130), "feet": Vector2(112, 118), "height": 84, "anims": {"idle": 7.0, "attack": 13.0, "hit": 13.0, "death": 7.0, "walk": 20.0, "rear": 11.0, "fall": 8.0}, "big": true, "crown": 10, "hint": Vector2(-76, -84),
		"entrance": "drop", "eyes": Rect2(60, 53, 34, 32), "eye_spot": Vector2(82, 75), "eye_light": "ff3020", "roar_frame": 2},
	"warchief": {"title": "The Warchief", "sound": "ogre", "impact": "sharp", "hp": 87, "damage": 7, "slam": 16, "tell": "raises both blades high!", "weak": ["lightning", "shiny"], "resist": ["sharp", "poison"], "open": {"poison": 0.5, "stun": 0.5}, "moves": {"attack": 2, "double": 3, "slam": 2, "rally": 2, "guard": 2},
		"way": "blades", "does": {"attack": "slashes at you", "double": "cuts left and right", "slam": "leaps with both blades", "rally": "roars for war", "guard": "crosses both blades"},
		"art": PRIVATE + "warchief", "cell": Vector2(236, 150), "feet": Vector2(100, 138), "height": 100, "anims": {"idle": 8.0, "attack": 15.0, "hit": 13.0, "death": 8.0, "walk": 17.0, "leap": 10.0}, "hint": Vector2(-38, -92),
		"entrance": "walk", "eyes": Rect2(84, 47, 14, 12), "eye_spot": Vector2(92, 53), "eye_light": "ff3020", "roar_frame": 5},
	"weaver": {"title": "Weaver", "sound": "hiss", "impact": "sharp", "hp": 23, "damage": 5, "weak": ["fire", "heavy"], "resist": ["poison", "shadow"], "open": {"burn": 1.4, "poison": 0.0}, "moves": {"attack": 4, "web": 3, "double": 2},
		"way": "spider", "does": {"attack": "bites you", "double": "bites twice", "web": "spits sticky silk"},
		"art": FOREST + "weaver", "cell": Vector2(96, 56), "feet": Vector2(50, 50), "height": 40, "anims": {"idle": 7.0, "attack": 14.0, "hit": 13.0, "death": 7.0, "walk": 26.0, "rear": 13.0}},
	"goblin": {"voice": "f0c828", "title": "Goblin", "sound": "goblin", "impact": "sharp", "hp": 26, "damage": 5, "weak": ["loud", "shiny", "lightning"], "resist": ["poison"], "open": {"poison": 0.6}, "moves": {"attack": 4, "guard": 3, "double": 2},
		"way": "spear", "does": {"attack": "lunges with its spear", "double": "thrusts twice", "guard": "hides behind its shield"},
		"art": PRIVATE + "goblin", "cell": GOBLIN_CELL, "feet": GOBLIN_FEET, "height": 57, "anims": {"idle": 6.0, "attack": 8.0, "hit": 10.0, "death": 8.0}},
	"cutthroat": {"voice": "f0c828", "title": "Cutthroat", "sound": "goblin", "impact": "sharp", "hp": 23, "damage": 5, "weak": ["loud", "holy", "ice"], "resist": ["shadow"], "moves": {"attack": 3, "double": 4, "guard": 1},
		"way": "daggers", "does": {"attack": "spins with its daggers", "double": "stabs from behind", "guard": "slips into the shadows"},
		"art": PRIVATE + "cutthroat", "cell": GOBLIN_CELL, "feet": GOBLIN_FEET, "height": 57, "anims": {"idle": 6.0, "attack": 14.0, "hit": 10.0, "death": 8.0}},
	"poisoner": {"voice": "f0c828", "title": "Poisoner", "sound": "goblin", "impact": "sharp", "hp": 25, "damage": 5, "weak": ["fire", "holy", "wind"], "resist": ["poison", "nature"], "open": {"poison": 0.0, "burn": 1.3}, "moves": {"venom": 4, "attack": 2, "guard": 1},
		"way": "vial", "does": {"attack": "cuts with a wet blade", "venom": "throws a vial of poison", "guard": "wraps up in its cloak"},
		"art": PRIVATE + "poisoner", "cell": GOBLIN_CELL, "feet": GOBLIN_FEET, "height": 57, "anims": {"idle": 6.0, "attack": 14.0, "hit": 10.0, "death": 8.0}},
	"archer": {"voice": "f0c828", "title": "Goblin Archer", "sound": "goblin", "impact": "sharp", "hp": 22, "damage": 5, "slam": 9, "tell": "takes careful aim!", "weak": ["heavy", "loud", "fire"], "resist": ["wind"], "moves": {"attack": 4, "slam": 2, "double": 2},
		"way": "bow", "does": {"attack": "shoots an arrow", "double": "shoots two arrows", "slam": "looses a deadly arrow"},
		"art": PRIVATE + "archer", "cell": GOBLIN_CELL, "feet": GOBLIN_FEET, "height": 57, "anims": {"idle": 6.0, "attack": 12.0, "hit": 10.0, "death": 8.0}},
	"hexer": {"voice": "78e428", "title": "Hexer", "sound": "arcane", "impact": "shadow", "hp": 27, "damage": 5, "weak": ["holy", "loud"], "resist": ["shadow", "arcane"], "open": {"stun": 0.6}, "moves": {"attack": 3, "hex": 3, "rally": 1},
		"way": "staff", "does": {"attack": "hurls green fire", "hex": "curses your wishes", "rally": "chants a war song"},
		"art": PRIVATE + "hexer", "cell": Vector2(160, 160), "feet": Vector2(80, 116), "height": 67, "anims": {"idle": 5.0, "attack": 8.0, "hit": 8.0, "death": 7.0, "cast": 7.0}},
	"brute": {"voice": "ff4a20", "title": "Brute", "sound": "ogre", "impact": "smash", "hp": 55, "damage": 6, "slam": 13, "tell": "winds up a huge swing!", "weak": ["poison", "arcane", "shiny"], "resist": ["sharp", "heavy"], "open": {"poison": 1.4, "stun": 0.6}, "moves": {"attack": 3, "slam": 3, "guard": 2},
		"way": "club", "does": {"attack": "swings its club", "slam": "brings its club crashing down", "guard": "braces itself"},
		"art": PRIVATE + "brute", "cell": Vector2(144, 144), "feet": Vector2(72, 114), "height": 74, "anims": {"idle": 5.0, "attack": 8.0, "hit": 8.0, "death": 7.0, "walk": 6.0, "swing": 8.0}},
	"wolf": {"title": "Wolf", "sound": "growl", "impact": "bite", "hp": 27, "damage": 5, "weak": ["fire", "loud", "shiny"], "resist": ["ice", "wind"], "open": {"burn": 1.4}, "moves": {"attack": 4, "double": 3, "rally": 1},
		"way": "pounce", "does": {"attack": "pounces and bites", "double": "bites twice", "rally": "howls"},
		"art": PRIVATE + "wolf", "cell": Vector2(88, 88), "feet": Vector2(44, 71), "height": 55, "anims": BEAST_ANIMS},
	"alpha": {"title": "Pack Leader", "sound": "roar", "impact": "bite", "hp": 43, "damage": 6, "slam": 13, "tell": "crouches, ready to pounce!", "tint": "ffb8a0", "weak": ["fire", "loud", "shiny"], "resist": ["ice", "wind"], "open": {"burn": 1.4, "stun": 0.6}, "moves": {"attack": 3, "slam": 2, "rally": 2},
		"way": "pounce", "does": {"attack": "pounces and bites", "slam": "falls on you from the dark", "rally": "howls for blood"},
		"art": PRIVATE + "wolf", "cell": Vector2(88, 88), "feet": Vector2(44, 71), "height": 55, "anims": BEAST_ANIMS},
	"boar": {"title": "Tusker", "sound": "growl", "impact": "hit", "hp": 36, "damage": 5, "slam": 10, "tell": "paws at the ground!", "weak": ["sharp", "ice", "poison"], "resist": ["heavy", "earth"], "open": {"burn": 0.6, "poison": 1.4, "stun": 0.0}, "moves": {"attack": 3, "slam": 3, "rally": 1},
		"way": "charge", "does": {"attack": "gores you", "slam": "runs you over", "rally": "snorts with rage"},
		"art": PRIVATE + "boar", "cell": Vector2(144, 144), "feet": Vector2(72, 98), "height": 54, "anims": {"idle": 8.0, "attack": 10.0, "hit": 14.0, "death": 10.0, "walk": 14.0, "leap": 10.0}},
	"elder": {"title": "Elder Mossling", "sound": "growl", "impact": "smash", "hp": 52, "damage": 6, "slam": 13, "tell": "swells up with spores!", "tint": "b0c8ff", "weak": ["fire", "sharp"], "resist": ["water", "nature", "poison"], "open": {"burn": 1.4, "poison": 0.0, "stun": 0.6}, "moves": {"attack": 3, "slam": 2, "venom": 2, "heal": 1},
		"way": "butt", "does": {"attack": "rams you with its cap", "slam": "bursts in a cloud of spores", "venom": "puffs out spores", "heal": "soaks up the damp"},
		"art": FOREST + "mossling", "cell": Vector2(96, 80), "feet": Vector2(48, 71), "height": 46, "anims": ENEMY_ANIMS},
}

## Who you can meet at each kind of stop, never more than two at once. "easy" is
## the first two columns, "early" the rest of the first half, "late" the second half.
const GROUPS := {
	"easy": [["slime"], ["mossling"], ["goblin"], ["cutthroat"]],
	"early": [["mossling", "slime"], ["goblin", "slime"], ["archer", "slime"], ["poisoner"], ["wolf"], ["slime", "slime"], ["boar"], ["weaver"]],
	"late": [["goblin", "hexer"], ["goblin", "archer"], ["cutthroat", "poisoner"], ["wolf", "wolf"], ["boar", "mossling"], ["mossling", "mossling"], ["hexer", "slime"], ["wolf", "goblin"], ["weaver", "weaver"], ["weaver", "mossling"]],
	"elite": [["alpha", "wolf"], ["elder"], ["hexer", "boar"]],
	"mini": [["brute"], ["elder"]],
	"boss": [["treant"], ["widow"], ["warchief"]],
}
## Who might stand beside each boss.
const HELPERS := {"treant": ["slime", "mossling"], "widow": ["weaver"], "warchief": ["goblin", "archer", "cutthroat"]}

## The wizard starts every run with one spell and learns the others on the way.
## poison: turns of poison. shield: protects instead of hurting.
const SPELLS := [
	{"title": "Fire Bolt", "icon": "fire", "cost": 5, "damage": 11, "types": ["fire"], "burn": 0.25, "note": "May set it alight.", "sound": "fire_small", "flight": "fireball-flight", "effect": "fireball-impact"},
	{"title": "Ice Shard", "icon": "frost", "cost": 6, "damage": 9, "types": ["ice"], "note": "Chills them.", "sound": "ice", "flight": "ice-shard-flight", "effect": "ice-shard-impact"},
	{"title": "Thunder", "icon": "storm", "cost": 9, "damage": 8, "types": ["lightning"], "all": true, "sound": "lightning", "effect": "lightning-strike"},
	{"title": "Rune Bolt", "icon": "rune", "cost": 5, "damage": 11, "types": ["arcane"], "sound": "arcane", "flight": "arcane-bolt-flight", "effect": "arcane-burst"},
	{"title": "Thorns", "icon": "thorns", "cost": 6, "damage": 11, "types": ["sharp", "nature"], "sound": "nature", "effect": "thorn-wall"},
	{"title": "Venom", "icon": "venom", "cost": 9, "damage": 4, "types": ["poison"], "poison": 2, "all": true, "sound": "poison", "effect": "poison-cloud"},
	{"title": "Sunray", "icon": "sunray", "cost": 7, "damage": 11, "types": ["holy", "shiny"], "sound": "holy", "effect": "divine-beam"},
	{"title": "Echo", "icon": "echo", "cost": 8, "damage": 7, "types": ["loud"], "all": true, "sound": "loud", "effect": "sonic-boom"},
	{"title": "Ward", "icon": "ward", "cost": 8, "shield": 8, "types": [], "sound": "shield", "effect": "aegis-ward"},
	{"title": "Splash", "icon": "splash", "cost": 5, "damage": 8, "types": ["water"], "note": "Soaks them.", "sound": "water", "flight": "water-bolt-flight", "effect": "water-splash"},
	{"title": "Gust", "icon": "gust", "cost": 7, "damage": 7, "types": ["wind"], "all": true, "sound": "wind", "effect": "air-burst"},
	{"title": "Boulder", "icon": "boulder", "cost": 8, "damage": 14, "types": ["heavy", "earth"], "sound": "heavy", "effect": "crater-impact"},
]
const FIRST_SPELLS := [0]

## Water and ice leave something behind on an enemy, for MARK_TURNS of its turns, and some
## kinds of magic and statuses set each other off. needs: what the enemy has to have. type:
## what has to hit it then. boost: how much harder that hit is. stun, spread, blast: what
## else happens. Only what a wish or spell is by itself counts, never how it's described.
const LEAVES := {"water": "wet", "ice": "chill"}
const MARK_TURNS := 3
const COMBOS := {
	"overload": {"title": "Overload!", "needs": "wet", "type": "lightning", "boost": 1.5, "color": "ffe868", "effect": "lightning-explosion", "sound": "lightning", "say": "Lightning surges through the wet."},
	"deep_freeze": {"title": "Deep freeze!", "needs": "wet", "type": "ice", "boost": 1.15, "stun": true, "color": "a8ecff", "effect": "freeze-encase", "sound": "ice", "say": "Ice locks the wet in place."},
	"shatter": {"title": "Shatter!", "needs": "chill", "type": "heavy", "boost": 1.6, "color": "d8f4ff", "effect": "ice-shatter", "sound": "heavy", "say": "A heavy blow breaks the chilled."},
	"firestorm": {"title": "Firestorm!", "needs": "burn", "type": "wind", "boost": 1.3, "spread": true, "color": "ff9a4a", "effect": "fire-nova", "sound": "fire", "say": "Wind carries the flames to everyone."},
	"toxic_blast": {"title": "Toxic blast!", "needs": "poison", "type": "fire", "boost": 1.0, "blast": 12, "color": "b8f050", "effect": "toxic-explosion", "sound": "explosion", "say": "Fire sets off the poison."},
}

## Used up when you use them. count: how many a run starts with.
const ITEMS := [
	{"title": "Potion", "icon": "potion", "count": 1, "price": 22, "say": "Drink it to heal 28 HP.", "use": "You drink a Potion", "heal": 28, "sound": "drink", "effect": "holy-heal"},
	{"title": "Mana Tea", "icon": "tea", "count": 0, "price": 16, "say": "Drink it for 14 MP.", "use": "You drink Mana Tea", "mana": 14, "sound": "drink", "effect": "mana-pickup"},
	{"title": "Smoke Bomb", "icon": "smoke", "count": 0, "price": 18, "say": "Every enemy loses a turn.", "use": "You throw a Smoke Bomb", "stun": true, "sound": "stun", "effect": "stun-stars"},
]

## Rare helpers that last for the whole run. The last number in each is what it does;
## Run adds them up (see Run.charm) and battle.gd uses them.
const CHARMS := {
	"oak": {"title": "Oak Acorn", "say": "Start each battle with a shield of 4.", "shield": 4},
	"briar": {"title": "Briar Brooch", "say": "Enemies that touch you take 2 damage.", "thorns": 2},
	"eye": {"title": "Hunter's Eye", "say": "Hits on a weakness do 60% more damage instead of 40%.", "weak": 0.2},
	"quill": {"title": "Raven Quill", "say": "Your first spell each battle is free.", "free_spell": 1},
	"ember": {"title": "Ember Heart", "say": "Fire spells leave enemies burning.", "burn": 2},
	"star": {"title": "Fallen Star", "say": "Each battle fills 15% of your wish bar.", "charge": 0.15},
	"root": {"title": "Mandrake Root", "say": "Potions heal 8 more.", "potion": 8},
	"crown": {"title": "Crown Coin", "say": "Battles give 25% more gold.", "gold": 0.25},
	# The strong ones, each with a price.
	"cracked": {"title": "Cracked Staff", "say": "Your staff hits again for 50%, but your wish bar fills 25% slower.", "twice": 0.5, "slow_bar": 0.25},
	"ruby": {"title": "Blood Ruby", "say": "Wishes hit 30% harder, but each costs you 4 HP.", "wish": 0.3, "wish_hp": 4},
	"glass": {"title": "Glass Heart", "say": "You deal 25% more damage, but take 25% more too.", "damage": 0.25, "hurt": 0.25},
	"candle": {"title": "Witch's Candle", "say": "Statuses take hold 60% more often, but your staff hits 33% weaker.", "status": 0.6, "staff": -0.33},
	"hourglass": {"title": "Cursed Hourglass", "say": "Each battle fills 40% of your wish bar, but costs 4 HP.", "charge": 0.4, "battle_hp": 4},
	"bark": {"title": "Iron Bark", "say": "Start each battle with a shield of 10, but heal 50% less.", "shield": 10, "heal": -0.5},
}

## Small helpers for a whole run, chosen at the start. None are there at first: each has to be
## unlocked for good, and none should ever decide a run. The numbers work like the charms'.
## spell: what the wizard starts with instead of Fire Bolt. needs: what unlocks it: a count of
## different wishes made of some types, of creatures, or of any wishes. (It can also be worlds
## won: {"wins": 1}. No path needs that now.)
const PATHS := {
	"blades": {"title": "Blades", "say": "Sharp and heavy wishes land great hits 25% more often.", "great": 0.25, "spell": 4, "needs": {"types": ["sharp", "heavy"], "count": 12}, "how": "Make 12 different sharp or heavy wishes"},
	"storm": {"title": "the Storm", "say": "Lightning and wind that hit one enemy also reach the others for 15%.", "arc": 0.15, "spell": 2, "needs": {"types": ["lightning", "wind"], "count": 8}, "how": "Make 8 different lightning or wind wishes"},
	"tide": {"title": "the Tide", "say": "Wet and chilled last a turn longer, and combos hit 10% harder.", "mark": 1, "combo": 0.1, "spell": 1, "needs": {"types": ["water", "ice"], "count": 8}, "how": "Make 8 different water or ice wishes"},
	"pack": {"title": "the Pack", "say": "Creatures you wish for strike a second time, for 15%.", "again": 0.15, "needs": {"creatures": true, "count": 10}, "how": "Wish for 10 different creatures"},
	"embers": {"title": "Embers", "say": "Burning hurts 1 more each turn.", "burn_more": 1, "needs": {"types": ["fire"], "count": 12}, "how": "Make 12 different fire wishes"},
	"venom": {"title": "Venom", "say": "Poison lasts a turn longer.", "poison_turns": 1, "spell": 5, "needs": {"types": ["poison"], "count": 8}, "how": "Make 8 different poison wishes"},
	"shadows": {"title": "Shadows", "say": "Shadow wishes hit 10% harder.", "shadow": 0.1, "spell": 3, "needs": {"types": ["shadow"], "count": 12}, "how": "Make 12 different shadow wishes"},
	"light": {"title": "Light", "say": "Healing works 10% better, and holy wishes heal you for 2.", "heal": 0.1, "holy_heal": 2, "spell": 6, "needs": {"types": ["holy"], "count": 10}, "how": "Make 10 different holy wishes"},
	"dreamer": {"title": "the Dreamer", "say": "Weak wishes hit 15% harder.", "weak_wish": 0.15, "needs": {"count": 60}, "how": "Discover 60 wishes"},
}
## What the wizard can carry. There's only one so far.
const WEAPONS := {
	"staff": {"title": "Old Staff", "say": "Costs no MP, and two hits fill half your wish bar."},
}
## Robes only change how the wizard looks. dye: the color, see robes.gdshader. Without one
## they're as they were painted.
const ROBES := {
	"midnight": {"title": "Midnight", "say": "The robes you woke in."},
	"crimson": {"title": "Crimson", "say": "Dyed a long time ago. Nobody says with what.", "dye": [0.985, 1.05, 0.95]},
	"moss": {"title": "Moss", "say": "The forest hardly notices you.", "dye": [0.31, 0.75, 0.8]},
	"ash": {"title": "Ash", "say": "Grey as a fire that has gone out.", "dye": [0.08, 0.16, 1.05]},
	"raven": {"title": "Raven", "say": "For those who walk at night.", "dye": [0.7, 0.4, 0.6]},
}
## Small helps the player equips in the Sanctum before a run, MAX_PERKS at most. needs: what
## opens them, see Progress.perk_progress, and how: the same in words. The strong ones have a
## price. purse: gold to start with. camp: more health from resting. Others work as charms do.
const MAX_PERKS := 3
const PERKS := {
	"coin": {"title": "Traveler's Coin", "say": "Start each run with 25 gold.", "purse": 25, "needs": {"met": 4}, "how": "Meet 4 different creatures"},
	"embers": {"title": "Warm Embers", "say": "Resting at a campfire heals 6 more HP.", "camp": 6, "needs": {"wishes": 20}, "how": "Discover 20 wishes"},
	"robes": {"title": "Thick Robes", "say": "+10 to your maximum HP, but your wish bar fills 15% slower.", "max_hp": 10, "slow_bar": 0.15, "needs": {"combos": 2}, "how": "Discover 2 combos"},
	"well": {"title": "Deep Well", "say": "+6 to your maximum MP, but 8 less maximum HP.", "max_mana": 6, "max_hp": -8, "needs": {"bosses": 1}, "how": "Defeat a boss"},
}
## Things done once and remembered for good. Each gives every later run a small gift.
## how: what it took. mana: more of it, at most. secret: until it's done, the list of
## achievements only shows that there is one.
const DEEDS := {
	"leeroy": {"title": "Charge First, Think Later", "how": "Wish for the knight who never waits.", "say": "+1 to your maximum MP, for good.", "mana": 1, "secret": true},
}

## Least and most gold from each kind of battle.
const GOLD := {"easy": [11, 14], "early": [13, 17], "late": [16, 21], "elite": [30, 36], "mini": [40, 46]}
## What you can choose from after a win, and how often each turns up.
const REWARDS := {"spell": 5, "item": 4, "gold": 3, "heal": 1}
## Charms are rare: this is the chance that one is among the choices.
const CHARM_CHANCE := {"battle": 0.0, "elite": 0.5, "mini": 1.0, "shop": 0.5}
const PURSE := {"battle": 16, "elite": 35, "mini": 35}
const HERBS := 10
const SPELL_PRICE := 40
const CHARM_PRICE := 90
const STARDUST := 0.5
const STARDUST_PRICE := 28


## How hard a battle is: "easy", "early" or "late" for normal ones, else its kind.
static func level_of(kind: String, col: int) -> String:
	if kind != "battle":
		return kind
	return "easy" if col <= 2 else ("early" if col < RunMap.MINI_COL else "late")


## Picks who stands at a stop, from the enemies whose art is in this build. just_met:
## groups from the stops before it, which are skipped so fights don't repeat.
static func pick_group(kind: String, col: int, rng: RandomNumberGenerator, just_met := []) -> Array:
	if kind not in ["battle", "elite", "mini", "boss"]:
		return []
	var ready_ones: Array = GROUPS[level_of(kind, col)].filter(func(group: Array) -> bool:
		return group.all(func(enemy: String) -> bool: return ResourceLoader.exists(ENEMIES[enemy]["art"] + "/idle.png")))
	if kind == "mini":
		return ready_ones[0]
	var fresh := ready_ones.filter(func(group: Array) -> bool: return group not in just_met)
	if not fresh.is_empty():
		ready_ones = fresh
	var group: Array = ready_ones[rng.randi() % ready_ones.size()]
	if HELPERS.has(group[0]):
		var helpers: Array = HELPERS[group[0]].filter(func(enemy: String) -> bool: return ResourceLoader.exists(ENEMIES[enemy]["art"] + "/idle.png"))
		return group + [helpers[rng.randi() % helpers.size()]]
	return group
