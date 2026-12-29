class_name Wares
extends RefCounted
## Things the wizard can win or buy. A ware is {kind, id, amount, price, sold}:
## item and spell have a place in Roster's lists as id, charm has its name, and
## gold, heal and wish have an amount.

const ICONS := "res://assets/wares/"


## Three different things to choose from after a win.
static func rewards(fight_kind: String) -> Array:
	var odds: Dictionary = Roster.REWARDS[fight_kind].duplicate()
	var found := []
	while found.size() < 3 and not odds.is_empty():
		var kind := _roll(odds)
		odds.erase(kind)
		var ware := {}
		match kind:
			"gold":
				ware = {"kind": "gold", "amount": Roster.PURSE[fight_kind]}
			"heal":
				if Run.hp < Roster.HERO["hp"]:
					ware = {"kind": "heal", "amount": Roster.HERBS}
			_:
				var ids := choices(kind)
				if not ids.is_empty():
					ware = {"kind": kind, "id": ids.pick_random()}
		if not ware.is_empty():
			found.append(ware)
	return found


## Which items, spells or charms the wizard has room for and doesn't have yet.
static func choices(kind: String) -> Array:
	match kind:
		"item":
			return range(Roster.ITEMS.size()).filter(func(i: int) -> bool: return Run.items[i] < Run.MAX_ITEMS)
		"spell":
			return range(Roster.SPELLS.size()).filter(func(i: int) -> bool: return i not in Run.spells) if Run.spells.size() < Run.MAX_SPELLS else []
		"charm":
			return Roster.CHARMS.keys().filter(func(id: String) -> bool: return id not in Run.charms) if Run.charms.size() < Run.MAX_CHARMS else []
	return []


## Hands a ware to the wizard. Returns a sentence about it.
static func give(ware: Dictionary) -> String:
	match ware["kind"]:
		"gold":
			Run.gold += ware["amount"]
			return "You take the purse: +%d gold." % ware["amount"]
		"heal":
			return "The herbs ease the pain: +%d HP." % Run.heal(ware["amount"])
		"wish":
			Run.charge = minf(Run.charge + ware["amount"], 1.0)
			return "The dust sinks into your star."
		"item":
			return "You pack away a %s." % Run.gain_item(ware["id"])
		"spell":
			Run.spells.append(ware["id"])
			return "You learned %s!" % title(ware)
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
	return {"gold": "Heavy Purse", "heal": "Healing Herbs", "wish": "Stardust"}[ware["kind"]]


## The small words beside the picture.
static func label(ware: Dictionary) -> String:
	if ware["kind"] == "spell":
		return "Spell"
	return {"item": "Item", "charm": "Charm"}.get(ware["kind"], "")


static func say(ware: Dictionary) -> String:
	match ware["kind"]:
		"gold":
			return "%d more gold." % ware["amount"]
		"heal":
			return "Heal %d HP now." % ware["amount"]
		"wish":
			return "Adds %d%% to your wish." % roundi(ware["amount"] * 100)
		"item":
			return Roster.ITEMS[ware["id"]]["say"]
		"charm":
			return Roster.CHARMS[ware["id"]]["say"]
	var spell: Dictionary = Roster.SPELLS[ware["id"]]
	if spell.has("shield"):
		return "%d MP. Shields you from %d damage." % [spell["cost"], spell["shield"]]
	if spell.has("poison"):
		return "%d MP. %d damage to everyone, then poison." % [spell["cost"], spell["damage"]]
	return "%d MP. %d %s damage%s." % [spell["cost"], spell["damage"], " and ".join(spell["types"]), " to everyone" if spell.get("all", false) else ""]


static func icon(ware: Dictionary) -> Texture2D:
	var picture: String = {"gold": "purse", "heal": "herbs", "wish": "stardust"}.get(ware["kind"], "")
	match ware["kind"]:
		"item":
			picture = Roster.ITEMS[ware["id"]]["icon"]
		"spell":
			picture = Roster.SPELLS[ware["id"]]["icon"]
		"charm":
			picture = ware["id"]
	return load(ICONS + picture + ".png")


static func _roll(odds: Dictionary) -> String:
	var roll: int = randi_range(1, odds.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0))
	for kind: String in odds:
		roll -= int(odds[kind])
		if roll <= 0:
			return kind
	return odds.keys()[0]
