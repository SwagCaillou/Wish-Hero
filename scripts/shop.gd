class_name Shop
extends RefCounted
## What one shop on the map has for sale. The map shows it; this keeps the rules.

const REROLL_PRICE := 10
## Each new set of wares in the same shop costs this much more.
const REROLL_STEP := 5

var wares: Array = []
var rerolls := 0


func _init() -> void:
	_restock()


## Why the wizard can't buy a ware, or "" when they can.
func refusal(index: int) -> String:
	var ware: Dictionary = wares[index]
	if ware.get("sold", false):
		return "That one is already yours."
	if ware["kind"] == "wish" and Run.charge >= 1.0:
		return "Your wish bar is already full."
	if Run.gold < ware["price"]:
		return "You can't afford that."
	return ""


## Buys a ware and returns what to say. `left_behind` is what makes room for it (see
## Wares.in_the_way). Changes nothing if it can't be bought.
func buy(index: int, left_behind := {}) -> String:
	var why_not := refusal(index)
	if why_not != "":
		return why_not
	Run.pay(wares[index]["price"])
	wares[index]["sold"] = true
	return Wares.give(wares[index], left_behind)


func reroll_price() -> int:
	return REROLL_PRICE + rerolls * REROLL_STEP


## Swaps all the wares for new ones, or returns false if the wizard can't pay.
## Every reroll goes through here, so another way to pay for one belongs here too.
func reroll() -> bool:
	if not Run.pay(reroll_price()):
		return false
	rerolls += 1
	_restock()
	return true


## Two items, a spell, stardust, and either a rare charm or a second spell. The same
## shop always has the same wares, even after closing the game.
func _restock() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Run.map_seed, Run.world, Run.at, rerolls])
	var prices := {"spell": Roster.SPELL_PRICE, "charm": Roster.CHARM_PRICE}
	var rare := "charm" if rng.randf() < Roster.CHARM_CHANCE["shop"] and not Wares.choices("charm").is_empty() else "spell"
	wares.clear()
	for kind: String in ["item", "item", "spell", rare]:
		var ids := Wares.choices(kind).filter(func(id: Variant) -> bool:
			return not wares.any(func(ware: Dictionary) -> bool: return ware["kind"] == kind and ware["id"] == id))
		var id: Variant = ids[rng.randi() % ids.size()]
		wares.append({"kind": kind, "id": id, "price": Roster.ITEMS[id]["price"] if kind == "item" else prices[kind]})
	wares.append({"kind": "wish", "amount": Roster.STARDUST, "price": Roster.STARDUST_PRICE})
