class_name RunMap
extends RefCounted
## Makes a random map for one world: three ways in, paths that split and rejoin,
## a mini boss everyone meets in the middle, and a boss at the end.
##
## Whichever way the wizard goes there are thirteen stops before the boss, and at least nine of
## them are fights, the mini boss included. Every way has a break in each half, one shop near
## the end, so there's gold to spend by then, and a campfire right before the boss.
##
## Every map also has a hidden grove with something special in it. It lies off the road, only
## one path leads there, and an ancient tree bars it. Going there takes the place of one stop.
##
## A stop is {id, col, lane, kind, next, group}. Kinds: start battle elite event camp loot
## shop grove mini boss, and clear in older runs. `next` lists the ids you can walk to. A
## grove also has its prize, and is barred until the tree is gone.

const LANES := 5
const MINI_COL := 7
const REST_COL := 13
const BOSS_COL := 14
## The columns where the second half has its break. The shop comes after them.
const LATE_BREAK := [8, 10]
## What a break from fighting can be, before the mini boss and after it.
const BREAKS := {"event": 5, "loot": 3, "camp": 2}
const LATE_BREAKS := {"camp": 5, "event": 3, "loot": 2}
## Where battles can turn into elites, and how often. There's always a way around one,
## and none in the first stops, when the wizard has little to fight with.
const ELITE_COLS := [5, 6, 9, 10, 11, 12]
const ELITE_CHANCE := 0.8
## Where the grove can be: late enough to have a wish, early enough to be worth it, and never
## in place of the shop. prizes: what can be there, see MapScreen.
const GROVE_COLS := [3, 4, 5, 6, 9, 10]
const PRIZES := ["charm", "spring", "altar", "rune"]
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
	# Now and then there's no room for the grove. Then the next draft will do.
	while stops.is_empty() or not _hide_grove(stops, rng):
		stops = _draft(rng)
	_choose_elites(stops, rng)
	var in_order := stops.duplicate()
	in_order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["col"] < b["col"])
	for stop: Dictionary in in_order:
		var just_met := _met_before(stops, stop["id"], 3)
		stop["group"] = Roster.pick_group(stop["kind"], stop["col"], rng, just_met)
	return stops


## The road without the grove, which waits in the last place but one to be put somewhere.
static func _draft(rng: RandomNumberGenerator) -> Array:
	var stops := []
	_add(stops, 0, 2, "start")
	var last := _half(stops, rng, 0, 1, MINI_COL - 1)
	var middle := _add(stops, MINI_COL, 2, "mini")
	for id: int in last:
		stops[id]["next"].append(middle)
	last = _half(stops, rng, middle, MINI_COL + 1, REST_COL - MINI_COL)
	_add(stops, -1, 0, "grove")
	var boss := _add(stops, BOSS_COL, 2, "boss")
	for id: int in last:
		stops[id]["next"].append(boss)
	_choose_kinds(stops, rng)
	return stops


static func came_from(stops: Array, id: int) -> Array:
	return stops.filter(func(stop: Dictionary) -> bool: return id in stop["next"])


## Who the wizard may have fought in the last few stops on the way to one.
static func _met_before(stops: Array, id: int, steps: int) -> Array:
	var met := []
	for stop: Dictionary in came_from(stops, id) if steps > 0 else []:
		met.append(stop["group"])
		met.append_array(_met_before(stops, stop["id"], steps - 1))
	return met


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
		if stop["kind"] == "":
			stop["kind"] = "camp" if stop["col"] == REST_COL else "battle"
	for part: Array in [[3, MINI_COL - 1, BREAKS], [LATE_BREAK[0], LATE_BREAK[1], LATE_BREAKS]]:
		for stop: Dictionary in _once_each_way(stops, part[0], part[1], rng):
			# Choices at a fork should differ, so skip what the other ways there offer.
			var odds: Dictionary = part[2].duplicate()
			for before: Dictionary in came_from(stops, stop["id"]):
				for id: int in before["next"]:
					if stops[id]["kind"] != "battle" and odds.size() > 1:
						odds.erase(stops[id]["kind"])
			stop["kind"] = _roll(odds, rng)
	for stop: Dictionary in _once_each_way(stops, LATE_BREAK[1] + 1, REST_COL - 1, rng):
		stop["kind"] = "shop"


static func _roll(chances: Dictionary, rng: RandomNumberGenerator) -> String:
	var roll := rng.randi_range(1, chances.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0))
	for kind: String in chances:
		roll -= int(chances[kind])
		if roll <= 0:
			return kind
	return chances.keys()[0]


## Picks stops between two columns so that every way through them passes exactly one.
static func _once_each_way(stops: Array, first_col: int, last_col: int, rng: RandomNumberGenerator) -> Array:
	var picked := []
	var had := {}  # Stops with a picked one on the way to them, or picked themselves.
	for col in range(first_col, last_col + 1):
		var column := stops.filter(func(stop: Dictionary) -> bool: return stop["col"] == col)
		for stop: Dictionary in column:
			if col > first_col and came_from(stops, stop["id"]).all(func(other: Dictionary) -> bool: return had.has(other["id"])):
				had[stop["id"]] = true
		while not column.is_empty():
			# Ways that meet in the next column have to agree by then.
			var together: Array = [column.pop_back()]
			for stop: Dictionary in together:  # Grows while it's being read.
				for other: Dictionary in column.duplicate():
					if other["next"].any(func(id: int) -> bool: return id in stop["next"]):
						together.append(other)
						column.erase(other)
			var without := together.filter(func(stop: Dictionary) -> bool: return not had.has(stop["id"]))
			if without.size() < together.size() or col == last_col or rng.randf() < 1.0 / (last_col - col + 1):
				for stop: Dictionary in without:
					had[stop["id"]] = true
					picked.append(stop)
	return picked


## Puts the grove over the highest stop of a column. The highest stop of the column before
## leads there, and from there it goes on to the highest of the next, so no paths cross. The
## tree on the way in is tall: there has to be room for it, and nothing may be behind it.
## Returns false when there's no such place.
static func _hide_grove(stops: Array, rng: RandomNumberGenerator) -> bool:
	var top := {}
	for stop: Dictionary in stops:
		if not top.has(stop["col"]) or stop["lane"] < top[stop["col"]]["lane"]:
			top[stop["col"]] = stop
	var places := GROVE_COLS.filter(func(col: int) -> bool:
		var lane: int = top[col]["lane"]
		return lane > 0 and top[col - 1]["lane"] > 0 and top[col - 1]["lane"] in [lane, lane - 1])
	if places.is_empty():
		return false
	var col: int = places[rng.randi() % places.size()]
	var grove: Dictionary = top[-1]
	grove.merge({"col": col, "lane": top[col]["lane"] - 1, "next": [top[col + 1]["id"]], "barred": true, "prize": PRIZES[rng.randi() % PRIZES.size()]}, true)
	top[col - 1]["next"].append(grove["id"])
	return true


static func _choose_elites(stops: Array, rng: RandomNumberGenerator) -> void:
	for stop: Dictionary in stops:
		if stop["kind"] != "battle" or stop["col"] not in ELITE_COLS or rng.randf() >= ELITE_CHANCE:
			continue
		if _has_way_around(stops, stop) and came_from(stops, stop["id"]).all(func(other: Dictionary) -> bool: return other["kind"] != "elite"):
			stop["kind"] = "elite"


static func _has_way_around(stops: Array, stop: Dictionary) -> bool:
	return came_from(stops, stop["id"]).all(func(other: Dictionary) -> bool:
		return other["next"].any(func(id: int) -> bool: return id != stop["id"] and stops[id]["kind"] not in ["grove", "elite"]))
