class_name Wares
extends RefCounted
## Things the wizard can win or buy. A ware is {kind, id, amount, price, sold}:
## item and spell have a place in Roster's lists as id, charm has its name, and
## gold, heal and wish have an amount. Paths and perks are shown the same way.

const ICONS := "res://assets/wares/"


## Three different things to choose from after a win. The first win of a run always
## offers spells, because the wizard starts with only one.
static func rewards(fight_kind: String) -> Array:
	if Run.spells.size() <= Roster.FIRST_SPELLS.size():
		var spells := choices("spell")
		spells.shuffle()
		return spells.slice(0, 3).map(func(id: int) -> Dictionary: return {"kind": "spell", "id": id})
	var odds := Roster.REWARDS.duplicate()
	if Run.hp >= Run.max_hp():
		odds.erase("heal")
	var found := []
	if randf() < Roster.CHARM_CHANCE[fight_kind] and not choices("charm").is_empty():
		found.append({"kind": "charm", "id": choices("charm").pick_random()})
	while found.size() < 3:
		var kind := _roll(odds)
		odds.erase(kind)
		match kind:
			"gold":
				found.append({"kind": "gold", "amount": Roster.PURSE[fight_kind]})
			"heal":
				found.append({"kind": "heal", "amount": Roster.HERBS})
			_:
				found.append({"kind": kind, "id": choices(kind).pick_random()})
	return found


## Which items, spells or charms could be offered: spells and charms only if the
## wizard doesn't have them yet.
static func choices(kind: String) -> Array:
	match kind:
		"item":
			return range(Roster.ITEMS.size())
		"spell":
			return range(Roster.SPELLS.size()).filter(func(i: int) -> bool: return i not in Run.spells)
		"charm":
			return Roster.CHARMS.keys().filter(func(id: String) -> bool: return id not in Run.charms) if Run.charms.size() < Run.MAX_CHARMS else []
	return []


## A random item, potions most often.
static func any_item() -> Dictionary:
	return {"kind": "item", "id": [0, 0, 1, 2].pick_random()}


## What the wizard would have to leave behind, one of these, to take a ware. Empty
## when there's still room.
static func in_the_way(ware: Dictionary) -> Array:
	if ware["kind"] == "item" and Run.item_count() >= Run.MAX_ITEMS:
		# Swapping an item for another of its kind only makes sense when there's nothing else.
		var held := range(Run.items.size()).filter(func(i: int) -> bool: return Run.items[i] > 0)
		var others := held.filter(func(i: int) -> bool: return i != ware["id"])
		return (held if others.is_empty() else others).map(func(i: int) -> Dictionary: return {"kind": "item", "id": i})
	if ware["kind"] == "spell" and Run.spells.size() >= Run.MAX_SPELLS:
		return Run.spells.map(func(i: int) -> Dictionary: return {"kind": "spell", "id": i})
	return []


## Hands a ware to the wizard, who leaves another one behind if there's no room.
## Returns a sentence about it.
static func give(ware: Dictionary, left_behind := {}) -> String:
	match ware["kind"]:
		"gold":
			Run.gold += ware["amount"]
			return "You take the purse: +%d gold." % ware["amount"]
		"heal":
			return "The herbs ease the pain: +%d HP." % Run.heal(ware["amount"])
		"wish":
			Run.charge = minf(Run.charge + ware["amount"], 1.0)
			return "The dust swirls into your book. Your wish bar fills."
		"item":
			if not left_behind.is_empty():
				Run.items[left_behind["id"]] -= 1
			Run.items[ware["id"]] += 1
			return "You pack away a %s." % title(ware)
		"spell":
			if left_behind.is_empty():
				Run.spells.append(ware["id"])
				return "You learned %s!" % title(ware)
			Run.spells[Run.spells.find(left_behind["id"])] = ware["id"]
			Run.sharpened.erase(left_behind["id"])
			return "You learned %s, and let go of %s." % [title(ware), title(left_behind)]
		"charm":
			Run.charms.append(ware["id"])
			return "The %s is yours." % title(ware)
	return ""


static func title(ware: Dictionary) -> String:
	match ware["kind"]:
		"item":
			return Roster.ITEMS[ware["id"]]["title"]
		"spell":
			return Roster.SPELLS[ware["id"]]["title"]
		"charm":
			return Roster.CHARMS[ware["id"]]["title"]
		"perk":
			return Roster.PERKS[ware["id"]]["title"]
		"path":
			return "Path of " + str(Roster.PATHS[ware["id"]]["title"])
	return {"gold": "Heavy Purse", "heal": "Healing Herbs", "wish": "Stardust"}[ware["kind"]]


## The small word beside the picture.
static func label(ware: Dictionary) -> String:
	if ware["kind"] == "path" and ware["id"] == Progress.favorite:
		return "Favorite"
	return {"item": "Item", "spell": "Spell", "charm": "Charm"}.get(ware["kind"], "")


static func say(ware: Dictionary) -> String:
	match ware["kind"]:
		"gold":
			return "%d more gold." % ware["amount"]
		"heal":
			return "Heal %d HP now." % ware["amount"]
		"wish":
			return "Fills 50% of your wish bar." if ware["amount"] == 0.5 else "Fills %d%% of your wish bar." % roundi(ware["amount"] * 100)
		"item":
			return Roster.ITEMS[ware["id"]]["say"]
		"charm":
			return Roster.CHARMS[ware["id"]]["say"]
		"perk":
			return Roster.PERKS[ware["id"]]["say"]
		"path":
			return Roster.PATHS[ware["id"]]["say"]
	return "%d MP. %s" % [Roster.SPELLS[ware["id"]]["cost"], does(ware)]


## The same, without what a spell costs.
static func does(ware: Dictionary) -> String:
	if ware["kind"] != "spell":
		return say(ware)
	var spell: Dictionary = Roster.SPELLS[ware["id"]]
	var force := Run.force(ware["id"])
	if spell.has("shield"):
		return "Shields you from %d damage." % roundi(spell["shield"] * force)
	var damage := roundi(spell["damage"] * force)
	if spell.has("poison"):
		return "%d damage to all, then poison." % damage
	return "%d %s damage%s." % [damage, " and ".join(spell["types"]), " to everyone" if spell.get("all", false) else ""] + (" " + spell["note"] if spell.has("note") else "")


static func icon(ware: Dictionary) -> Texture2D:
	var picture: String = {"gold": "purse", "heal": "herbs", "wish": "stardust"}.get(ware["kind"], "")
	match ware["kind"]:
		"item":
			picture = Roster.ITEMS[ware["id"]]["icon"]
		"spell":
			picture = Roster.SPELLS[ware["id"]]["icon"]
		"charm":
			picture = ware["id"]
		"perk":
			picture = "perk_" + str(ware["id"])
		"path":
			picture = "path_" + str(ware["id"])
	return load(ICONS + picture + ".png")


static func _roll(odds: Dictionary) -> String:
	var roll: int = randi_range(1, odds.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0))
	for kind: String in odds:
		roll -= int(odds[kind])
		if roll <= 0:
			return kind
	return odds.keys()[0]
