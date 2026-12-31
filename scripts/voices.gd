class_name Voices
extends RefCounted
## Picks what enemies say, from data/voices.json. battle.gd decides when someone speaks.
##
## "clan" holds what every goblin can say on top of its own lines. "wish" is about a wish that
## just landed, sorted by what it was. "again" is what a boss says when you've met before, and
## "freed" what's left of it when it falls. Nobody says a line that was said in the same run.
## No line gives away a weakness or a combo.

## Wishes that get a remark of their own, whatever they do. fire_again is the third fire wish
## of a run.
const ABOUT := {
	"death": ["grim reaper"],
	"goblins": ["goblin", "goblin gang"],
	"huge": ["giant", "titan", "frost giant", "fire giant", "ogre", "troll", "stone golem"],
	"spiders": ["spider", "spider queen"],
	"love": ["family", "love", "true love", "hug", "friend", "love potion"],
	"crown": ["king", "queen", "crown", "royal guard"],
	"axe": ["axe", "throwing axe", "fire axe", "lumberjack"],
	"plants": ["tree", "walking forest", "giant roots", "beanstalk", "vines", "thorns", "tree of life", "poison ivy", "carnivorous plant"],
	"gold": ["gold", "treasure", "treasure hoard", "gem", "midas touch", "ruby", "emerald", "pearl"],
	"arrows": ["bow", "crossbow", "flaming arrows", "frost arrows", "poison arrows", "arrow storm"],
	"curse": ["curse", "cursed blade", "cursed ring", "nightmare"],
	"ghosts": ["ghost", "ghost knight", "poltergeist", "banshee", "zombie horde", "lich", "death knight", "mummy", "grave"],
	"harmless": ["tea", "starlight tea", "bread", "soup", "milk", "honey", "fruit", "roast", "hug", "broom", "haircut", "door", "ladder", "laughter", "hot bath"],
	"fire_again": [],
}
const STORMS := ["lightning", "chain lightning", "thunder", "storm", "storm of the century"]
const BOOKS := ["book of spells", "library", "word of power", "spell of ages"]
## A describing word such as "giant" makes something this much bigger.
const HUGE := 1.3
## What counts as a hard hit and as a poor one, on whoever took the most.
const HARD := 30
const POOR := 13
const TIMES := ["", "Once", "Twice", "Three times", "Four times", "Five times", "Six times", "Seven times", "Eight times", "Nine times", "Ten times"]

static var _all := {}


static func all() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://data/voices.json"))
	return _all


## Everything someone can say in one kind of moment.
static func lines(id: String, when: String) -> Array:
	var own: Array = all().get(id, {}).get(when, [])
	return own + all()["clan"].get(when, []) if id in all()["clan"]["who"] else own


## One of those lines that wasn't said yet in this run, or "".
static func pick(id: String, when: String) -> String:
	return _fresh(lines(id, when))


static func _fresh(some: Array) -> String:
	var left := some.filter(func(line: String) -> bool: return line not in Run.said)
	return "" if left.is_empty() else str(left.pick_random())


## What there is to say about a wish, as two lists: what it was, which always deserves a
## remark, and how it went. hits: what it did to each enemy. fell: whether it beat someone.
static func reasons(idea: Dictionary, hits: Dictionary, fell: bool) -> Array:
	var id: String = idea["id"]
	var types: Array = idea["types"]
	var summoned: bool = idea["style"] == "summon"
	var special := ABOUT.keys().filter(func(about: String) -> bool: return id in ABOUT[about])
	if summoned and idea["size"] >= HUGE and "huge" not in special:
		special.append("huge")
	if "poison" in idea["own"]:
		special.append("poison")
	if "arcane" in idea["own"] or id in BOOKS:
		special.append("magic")
	if "fire" in types and _fires() >= 3:
		special.append("fire_again")
	var usual := []
	for type: String in ["fire", "ice"]:
		if type in types:
			usual.append(type)
	if id in STORMS:
		usual.append("storm")
	if "holy" in idea["own"] and not summoned:
		usual.append("holy")
	if summoned:
		usual.append("alive")
	if idea["kind"] in ["shield", "heal"]:
		usual.append("safe")
	if not hits.is_empty():
		var most: int = hits.values().max()
		if fell or most >= HARD:
			usual.append("hard")
		elif most <= POOR:
			usual.append("weak")
	return [special, usual]


## How many wishes of this run had fire in them.
static func _fires() -> int:
	var book := WishBook.shared().wishes
	return Run.used_wishes.filter(func(id: String) -> bool: return "fire" in book.get(id, {}).get("types", [])).size()


## Who says something about a wish, and what: [enemy, line, whether it's about something
## special]. Empty if nobody has anything to say.
static func about_wish(foes: Array, idea: Dictionary, hits: Dictionary, fell: bool) -> Array:
	var why := reasons(idea, hits, fell)
	for kind in why.size():
		var found := []
		for foe: Fighter in foes:
			for reason: String in why[kind]:
				var own := _fresh(all().get(foe.id, {}).get("wish", {}).get(reason, []))
				if own == "" and foe.id in all()["clan"]["who"]:
					own = _fresh(all()["clan"]["wish"].get(reason, []))
				if own != "":
					found.append([foe, own, kind == 0])
		if not found.is_empty():
			return found.pick_random()
	return []


## What a boss says to someone it remembers, or "" if you've never met. Only what really
## happened: see Progress.bosses.
static func reunion(id: String) -> String:
	var past: Dictionary = Progress.bosses.get(id, {})
	var words: Dictionary = all().get(id, {}).get("again", {})
	if past.is_empty() or words.is_empty():
		return ""
	var lost := int(past["lost"])
	var won := int(past["won"])
	if past["last"] == "won":
		return words["won" if won == 1 else "won_often"]
	# "Twice you came" is only true if you never got past it.
	if lost < 2 or (won > 0 and words["lost_often"].count("{times}") > 1):
		return words["lost"]
	return words["lost_often"].replace("{times}", TIMES[lost] if lost < TIMES.size() else "Many times")


## What's left of a boss when it falls: who it was, and what that one says.
static func freed(id: String) -> Dictionary:
	var words: Dictionary = all().get(id, {}).get("freed", {})
	if words.is_empty():
		return {}
	return {"who": words["who"], "line": words["later" if int(Progress.bosses.get(id, {}).get("won", 0)) > 0 else "first"]}
