class_name RunMap
extends RefCounted
## Makes a random map for one world: three ways in, paths that split and rejoin,
## a mini boss everyone meets in the middle, and a boss at the end.
##
## A stop is {id, col, lane, kind, next, group}. Kinds: start battle elite event
## camp loot shop blocked clear mini boss. `next` lists the ids you can walk to.

const LANES := 5
const MINI_COL := 4
const REST_COL := 8
const BOSS_COL := 9
## How often each kind turns up in each column.
const KINDS := {
	1: {"battle": 4, "event": 1},
	2: {"battle": 3, "event": 2, "loot": 1},
	3: {"battle": 2, "camp": 2, "elite": 2, "event": 1},
	5: {"battle": 4, "event": 2},
	6: {"battle": 2, "event": 2, "camp": 1, "elite": 1, "loot": 1},
	7: {"battle": 2, "elite": 2, "event": 1, "loot": 1},
	8: {"camp": 3, "loot": 1},
}
## Shops are rare. There's one after the mini boss, and this is the chance of another
## before it.
const EARLY_SHOP := 0.25
const FLYING := [
	"wings", "teleport", "portal", "door", "eagle", "griffin", "raven", "owl", "thunderbird", "wyvern", "unicorn", "djinn", "speed", "bats",
]
const KIND_TO_TREES := [
	"love", "true love", "friend", "family", "hug", "peace", "song of healing", "bard", "band of bards", "tree", "druid", "druid circle",
	"beast master", "walking forest", "forest spirits", "fairy ring", "healing rain", "tree of life", "stag", "flower",
]


static func generate(map_seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	var stops := []
	_add(stops, 0, 2, "start")
	var last := _half(stops, rng, 0, 1, 3)
	var middle := _add(stops, MINI_COL, 2, "mini")
	for id: int in last:
		stops[id]["next"].append(middle)
	last = _half(stops, rng, middle, MINI_COL + 1, 4)
	var boss := _add(stops, BOSS_COL, 2, "boss")
	for id: int in last:
		stops[id]["next"].append(boss)
	_choose_kinds(stops, rng)
	_block_paths(stops, rng)
	_place_shops(stops, rng)
	for stop: Dictionary in stops:
		stop["group"] = Roster.pick_group(stop["kind"], stop["col"], rng)
	return stops


static func came_from(stops: Array, id: int) -> Array:
	return stops.filter(func(stop: Dictionary) -> bool: return id in stop["next"])


## What a wish does to a tree across the path: "fly", "wake", "burn", "chop",
## "break", or "" when it does nothing.
static func clear_way(idea: Dictionary) -> String:
	var types: Array = idea["types"]
	if idea["id"] in FLYING:
		return "fly"
	if idea["id"] in KIND_TO_TREES or "nature" in types:
		return "wake"
	if idea["kind"] != "attack":
		return ""
	for answer: Array in [["burn", ["fire", "lightning"]], ["chop", ["sharp", "heavy", "earth", "loud"]], ["break", ["ice", "water", "wind", "poison", "shadow", "arcane", "holy"]]]:
		if types.any(func(type: String) -> bool: return type in answer[1]):
			return answer[0]
	return ""


static func _add(stops: Array, col: int, lane: int, kind: String) -> int:
	stops.append({"id": stops.size(), "col": col, "lane": lane, "kind": kind, "next": [], "group": []})
	return stops.size() - 1


## Sends five walkers across the columns. Where they meet, paths join. Returns
## the ids of the last column.
static func _half(stops: Array, rng: RandomNumberGenerator, from: int, first_col: int, columns: int) -> Array:
	var ways_in: Array = [[0, 2, 4], [0, 2, 3], [1, 2, 4], [1, 3, 4], [0, 1, 3]][rng.randi() % 5]
	var made := {}
	var steps := {}
	for walker in 5:
		var lane: int = ways_in[walker] if walker < 3 else ways_in[rng.randi() % 3]
		var before := from
		for col in range(first_col, first_col + columns):
			var spot := Vector2i(col, lane)
			if not made.has(spot):
				made[spot] = _add(stops, col, lane, "")
			var id: int = made[spot]
			if id not in stops[before]["next"]:
				stops[before]["next"].append(id)
			before = id
			var step := rng.randi_range(-1, 1)
			if lane + step < 0 or lane + step >= LANES or steps.has([col, lane + step, -step]):
				step = 0  # Paths never cross each other.
			steps[[col, lane, step]] = true
			lane += step
	return made.keys().filter(func(spot: Vector2i) -> bool: return spot.x == first_col + columns - 1).map(func(spot: Vector2i) -> int: return made[spot])


static func _choose_kinds(stops: Array, rng: RandomNumberGenerator) -> void:
	for stop: Dictionary in stops:
		if stop["kind"] != "":
			continue
		var chances: Dictionary = KINDS[stop["col"]]
		var total: int = chances.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0)
		var roll := rng.randi_range(1, total)
		for kind: String in chances:
			roll -= int(chances[kind])
			if roll <= 0:
				stop["kind"] = kind
				break
		# Two of the same treat in a row would be dull.
		if stop["kind"] != "battle" and came_from(stops, stop["id"]).any(func(other: Dictionary) -> bool: return other["kind"] == stop["kind"]):
			stop["kind"] = "battle" if stop["col"] != REST_COL else ("loot" if stop["kind"] == "camp" else "camp")
	# There's always a campfire before the boss.
	var rests := stops.filter(func(stop: Dictionary) -> bool: return stop["col"] == REST_COL)
	if rests.all(func(stop: Dictionary) -> bool: return stop["kind"] != "camp"):
		rests[rng.randi() % rests.size()]["kind"] = "camp"


## Grows an ancient tree across one or two paths, only where everyone who meets
## it has another way to go.
static func _block_paths(stops: Array, rng: RandomNumberGenerator) -> void:
	var wanted := [[6, 7], [2, 3]]
	for columns: Array in wanted:
		if columns[0] == 2 and rng.randf() < 0.4:
			continue
		var choices := stops.filter(func(stop: Dictionary) -> bool:
			return stop["col"] in columns and came_from(stops, stop["id"]).all(func(other: Dictionary) -> bool: return other["next"].size() > 1))
		if not choices.is_empty():
			choices[rng.randi() % choices.size()]["kind"] = "blocked"


## Puts shops where the wizard can get to without clearing a tree, and never instead
## of the only campfire before the boss.
static func _place_shops(stops: Array, rng: RandomNumberGenerator) -> void:
	var open := [0]
	for id: int in open:  # Grows while it's being read.
		for next: int in stops[id]["next"]:
			if next not in open and stops[next]["kind"] != "blocked":
				open.append(next)
	var last_camps := stops.filter(func(stop: Dictionary) -> bool: return stop["col"] == REST_COL and stop["kind"] == "camp")
	for part: Array in [[MINI_COL + 2, REST_COL, 1.0], [MINI_COL - 1, MINI_COL - 1, EARLY_SHOP]]:
		if rng.randf() >= part[2]:
			continue
		var spots := stops.filter(func(stop: Dictionary) -> bool:
			return stop["id"] in open and stop["col"] >= part[0] and stop["col"] <= part[1] and not (last_camps.size() == 1 and stop == last_camps[0]))
		spots[rng.randi() % spots.size()]["kind"] = "shop"
