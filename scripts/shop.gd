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


## Buys a ware. Returns what to say, and changes nothing if it can't be bought.
func buy(index: int) -> String:
	var ware: Dictionary = wares[index]
	if ware.get("sold", false):
		return "That one is already yours."
	if ware["kind"] == "wish" and Run.charge >= 1.0:
		return "Your star is already full."
	if not Run.pay(ware["price"]):
		return "You can't afford that."
	ware["sold"] = true
	return Wares.give(ware)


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


## The same shop always has the same wares, even after closing the game.
func _restock() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Run.map_seed, Run.at, rerolls])
	wares.clear()
	for kind: String in ["item", "item", "spell", "charm"]:
		var ids := Wares.choices(kind).filter(func(id: Variant) -> bool:
			return not wares.any(func(ware: Dictionary) -> bool: return ware["kind"] == kind and ware["id"] == id))
		if ids.is_empty():
			continue
		var id: Variant = ids[rng.randi() % ids.size()]
		var price: int = Roster.ITEMS[id]["price"] if kind == "item" else {"spell": Roster.SPELL_PRICE, "charm": Roster.CHARM_PRICE}[kind]
		wares.append({"kind": kind, "id": id, "price": price})
	wares.append({"kind": "wish", "amount": Roster.STARDUST, "price": Roster.STARDUST_PRICE})
