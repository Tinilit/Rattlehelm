extends RefCounted
## One seeded street. Depth zero is a side trip into a house, never a new street.
const Loot := preload("res://actors/ember_guard/guard_loot.gd")
const PORTAL_STREET := 5
const BAY := 344
const ENTRY := Vector2(150, 548)
const NAMES := ["Lantern Row", "Forge Street", "Vesper Lane", "Baker's Row"]
# Each trade has a pair of paintings with the same filename.
const DISTRICTS := [
	{"id": "herbs", "street": "Yarrow Lane", "home": "Herbalist's Hut"},
	{"id": "nets", "street": "Reed Bank", "home": "Fisher's Hut"},
	{"id": "coal", "street": "Cinder Row", "home": "Old Smithy"},
	{"id": "linen", "street": "Linen Lane", "home": "Loom Room"},
	{"id": "ink", "street": "Quill Row", "home": "Scribe's Nook"},
	{"id": "hops", "street": "Hop Lane", "home": "Ale Shed"},
	{"id": "roots", "street": "Turnip Row", "home": "Potting Shed"},
	{"id": "staves", "street": "Stave Alley", "home": "Cooper's Hut"},
	{"id": "fiddle", "street": "Fiddle Row", "home": "Fiddler's Home"},
	{"id": "thicket", "street": "Pine Path", "home": "Hunter's Hut"},
]
const CHEST_CHANCE := 0.36
const CHEST_CLEARANCE := Vector2(106, 38)
const HOUSE_X := 1095
const YARD_HOUSE := Vector2(901, 528)

var number: int
var room_seed: int
var bays := 6
var theme := 0
var scenery: int
var width: int
var bounds: Rect2
var exit: Vector2
var entry: Vector2:
	get: return exit if indoors else ENTRY
var enemies := PackedVector2Array()
# Hazard simulation stays available for isolated fixtures. Streets and homes
# deliberately have continuous floors.
var pits: Array[Rect2] = []
var spikes: Array[Rect2] = []
var props := PackedVector2Array()
var chest_position := Vector2.ZERO
var chest_reward: StringName = &""
var well := Vector2.ZERO
var well_spent := false
var house := Vector2.ZERO
var house_cleared := false
var searches_taken := 0
var merchant := false
var has_portal: bool:
	get: return number == PORTAL_STREET
var merchant_house: bool:
	get: return number % 4 == 2
var indoors: bool:
	get: return number == 0


func location_name() -> String:
	if merchant:
		return "Trader's House"
	if scenery < 0:
		return "Hearth Hall" if indoors else NAMES[theme]
	var district: Dictionary = DISTRICTS[scenery]
	return district.home if indoors else district.street


func _init(index: int, run_seed: int, home_scenery := -1, shop := false) -> void:
	number = index
	merchant = indoors and shop
	# The original street plus ten lanes is an odd cycle. Every second
	# visit to the same lane lands on a depth with an accessible house.
	scenery = home_scenery if indoors else (number - 1) % (DISTRICTS.size() + 1) - 1
	room_seed = hash(Vector2i(run_seed, index))
	var rng := RandomNumberGenerator.new()
	rng.seed = room_seed
	if number > 1 and not has_portal:
		bays = rng.randi_range(7, 9) + mini(2, (index - 2) / 3)
		theme = ((number - 1) % 2) + 2 * rng.randi_range(0, 1)
		if number % 2 == 0:
			house = Vector2(HOUSE_X, 530)
	width = BAY * bays
	bounds = Rect2(94, 472, width - 188, 178)
	exit = Vector2(width * 0.5 if indoors else width - BAY / 2.0, 530)
	if indoors:
		if merchant:
			return
		# Leave the threshold clear. The summoner (second slot) stands
		# behind the guard to the left, with two more enemies to the right.
		for x in [570, 315, 1420, 1810]:
			enemies.append(Vector2(x, rng.randf_range(500, 617)))
		chest_position = Vector2(1620, 558)
		chest_reward = Loot.REWARDS[rng.randi_range(0, Loot.REWARDS.size() - 1)]
		return
	# One well every three streets.
	if (number - 1) % 3 == 0:
		well = Vector2(width - 594, 478)
	if has_portal:
		return

	# Keep both gates and the house approach clear. Breakables alternate
	# between the front and back edges rather than blocking a whole lane.
	props.append(Vector2(325, rng.randi_range(485, 505)))
	props.append(Vector2(456, rng.randi_range(608, 630)))
	for bay in range(1, bays - 1):
		var x := float(bay * BAY)
		if bay > 1 and rng.randf() < 0.42:
			var site := Vector2(x + BAY * 0.5 + rng.randf_range(-23, 23), 501 if bay % 2 else 620)
			if _clear_of_landmarks(site):
				props.append(site)
		var patrol := 574.0 if bay == 1 else x + rng.randf_range(-12, 12)
		var lane := rng.randf_range(497, 616)
		enemies.append(Vector2(patrol, lane))
		if bay > 1 and enemies.size() < 9 and rng.randf() < minf(0.25 + number * 0.04, 0.64):
			enemies.append(Vector2(patrol + 26, 612 if lane < 553 else 498))
	if number == 1 or rng.randf() < CHEST_CHANCE:
		_place_chest(rng)


func _clear_of_landmarks(site: Vector2) -> bool:
	return absf(site.x - well.x) > 205 and absf(site.x - house.x) > 205


func _place_chest(rng: RandomNumberGenerator) -> void:
	var sites := PackedVector2Array()
	for bay in range(1, bays - 1):
		var x := (bay + 0.5) * BAY + rng.randf_range(-24.0, 24.0)
		for lane: float in [523.0, 561.0, 603.0]:
			var site := Vector2(x, lane + rng.randf_range(-5.0, 5.0))
			if _chest_site_clear(site):
				sites.append(site)
	if not sites.is_empty():
		chest_position = sites[rng.randi_range(0, sites.size() - 1)]
		chest_reward = Loot.REWARDS[rng.randi_range(0, Loot.REWARDS.size() - 1)]


func _chest_site_clear(site: Vector2) -> bool:
	var approach := Rect2(site - CHEST_CLEARANCE, CHEST_CLEARANCE * 2)
	if not bounds.encloses(approach) or not _clear_of_landmarks(site):
		return false
	for prop in props:
		if approach.grow(32.0).has_point(prop):
			return false
	for enemy in enemies:
		if approach.grow(24.0).has_point(enemy):
			return false
	return true
