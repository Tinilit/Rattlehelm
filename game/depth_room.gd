extends RefCounted
## One seeded street. Depth zero is a side trip into a house, never a new street.
const Loot := preload("res://actors/ember_guard/guard_loot.gd")
const PORTAL_STREET := 5
const SECOND_PORTAL := 10
# Keep the live patrol within the original portal's rig budget. Late streets
# refill vacant posts as the party fights its way through the entire roster.
const PATROL_LIMIT := 15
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
const WATCHMAN_DISTRICT := 9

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
var amulet_sold := false
var herbalist := false
var watchman := false
var smithy := false
var stand_items: Array[StringName] = []
var _special_plan: RefCounted
var has_portal: bool:
	get: return number == PORTAL_STREET or number == SECOND_PORTAL
var allows_elite_patrol: bool:
	get: return number >= 3
var boss_count: int:
	get: return 0 if has_portal else maxi(0, number / 5 - 1)
var brute_count: int:
	get: return (number + 2) / 5 if allows_elite_patrol and not has_portal else 0
var summoner_count: int:
	get:
		if has_portal:
			return 0
		return (number + 1) / 5 if number > PORTAL_STREET else int(allows_elite_patrol)
var patrol_size: int:
	get:
		if number <= PORTAL_STREET or has_portal:
			return enemies.size()
		return boss_count + brute_count + summoner_count + 4 + mini(2, number % 5)
var merchant_house: bool:
	get: return number % 4 == 2
var watchman_house: bool:
	# The opening rack belongs to the guild. Keep later visits on 9, 17, ...
	get: return number > 1 and number % 8 == 1
var smithy_house: bool:
	get: return number % 8 == 3
var herbalist_house: bool:
	get: return number == PORTAL_STREET
var special_house: bool:
	# Extra doors on odd streets preserve the trader and patrol visits.
	get: return watchman_house or smithy_house or herbalist_house
var indoors: bool:
	get: return number == 0
var combat_floor: bool:
	get: return not indoors or not (merchant or herbalist or watchman or smithy)
var barriers: Array[Rect2] = []
const COMBAT_DEPTH := 382.0


func special_plan() -> RefCounted:
	# The street owns the display and search history across visits.
	assert(special_house)
	if _special_plan == null:
		var kind := &"herbalist"
		var district := 0
		if watchman_house:
			kind = &"watchman"
			district = WATCHMAN_DISTRICT
		elif smithy_house:
			kind = &"smithy"
			district = 2
		_special_plan = get_script().new(0, room_seed, district, false, kind)
	return _special_plan


func location_name() -> String:
	if merchant:
		return "Trader's House"
	if herbalist:
		return "Wise Woman's House"
	if watchman:
		return "Watchman's Hut"
	if smithy:
		return "Smithy"
	if scenery < 0:
		return "Hearth Hall" if indoors else NAMES[theme]
	var district: Dictionary = DISTRICTS[scenery]
	return district.home if indoors else district.street


func _init(index: int, run_seed: int, home_scenery := -1, shop := false, kind: StringName = &"",
		advanced_gear := false) -> void:
	number = index
	merchant = indoors and shop
	herbalist = indoors and not shop and kind == &"herbalist"
	watchman = indoors and not shop and kind == &"watchman"
	smithy = indoors and not shop and kind == &"smithy"
	# The original street plus ten lanes is an odd cycle. Every second
	# visit to the same lane lands on a depth with an accessible house.
	scenery = home_scenery if indoors else (number - 1) % (DISTRICTS.size() + 1) - 1
	room_seed = hash(Vector2i(run_seed, index))
	var rng := RandomNumberGenerator.new()
	rng.seed = room_seed
	if indoors:
		bays = 3
	elif has_portal:
		# Separate the threshold from the boss chest landing in the centre.
		house = Vector2(1410, 530)
	elif number == 1:
		# Keep the Lantern Row entrance clear of the first well.
		house = Vector2(1008, 530)
	elif number > 1 and not has_portal:
		bays = rng.randi_range(7, 9) + mini(2, (index - 2) / 3)
		if number > PORTAL_STREET:
			bays = maxi(bays, 2 + ceili(mini(PATROL_LIMIT, patrol_size) * 0.5))
		theme = ((number - 1) % 2) + 2 * rng.randi_range(0, 1)
		if number % 2 == 0 or special_house:
			house = Vector2(HOUSE_X, 530)
			if scenery < 0:
				# Alternate the original bakery with the forge on later visits.
				theme |= 1
	width = BAY * bays
	var margin := 47 if indoors else 94
	bounds = Rect2(margin, 472, width - 2 * margin, COMBAT_DEPTH if combat_floor else 178.0)
	exit = Vector2(width * 0.5 if indoors else width - BAY / 2.0, 530)
	if indoors:
		if merchant:
			return
		if herbalist:
			var staves := EmberGuard.STAFFS.keys()
			stand_items.append(staves[rng.randi_range(0, staves.size() - 1)])
			return
		if watchman:
			stand_items.assign([&"oak_buckler", &"falchion", &"pistol"])
			return
		if smithy:
			# One family denotes the entire outfit. Fit it to the party on entry.
			stand_items.append(&"hauberk")
			return
		# The second sentry (a summoner on later streets) stands behind the guard on the left.
		# The other pair flank the chest outside its pickup area.
		for x in [285, 145, 670, 940]:
			enemies.append(Vector2(x, rng.randf_range(500, 617)))
		chest_position = Vector2(805, 558)
		chest_reward = Loot.reward(rng, advanced_gear)
		_layout_floor()
		return
	# One well every three streets.
	if (number - 1) % 3 == 0:
		# Keep the well out of the trader's doorway in the second portal square.
		well = Vector2(480 if number == SECOND_PORTAL else width - 594, 478)
	if has_portal:
		_layout_floor()
		return

	# Keep both gates and the house approach clear. Breakables alternate
	# between the front and back edges rather than blocking a whole lane.
	props.append(Vector2(325, rng.randi_range(485, 505)))
	props.append(Vector2(456, rng.randi_range(608, 630)))
	var posts := mini(PATROL_LIMIT, patrol_size)
	var pairs := maxi(0, posts - (bays - 2))
	for bay in range(1, bays - 1):
		var x := float(bay * BAY)
		if bay > 1 and rng.randf() < 0.42:
			var site := Vector2(x + BAY * 0.5 + rng.randf_range(-23, 23), 501 if bay % 2 else 620)
			if _clear_of_landmarks(site):
				props.append(site)
		var patrol := 574.0 if bay == 1 else x + rng.randf_range(-12, 12)
		var lane := rng.randf_range(497, 616)
		if number > PORTAL_STREET:
			# Spread pairs across the street, on opposite depth lanes.
			if enemies.size() < posts:
				enemies.append(Vector2(patrol, lane))
				if bay * pairs / (bays - 2) > (bay - 1) * pairs / (bays - 2):
					enemies.append(Vector2(patrol + 26, 612 if lane < 553 else 498))
			continue
		enemies.append(Vector2(patrol, lane))
		if bay > 1 and enemies.size() < 9 and rng.randf() < minf(0.25 + number * 0.04, 0.64):
			enemies.append(Vector2(patrol + 26, 612 if lane < 553 else 498))
	if number == 1 or rng.randf() < CHEST_CHANCE:
		_place_chest(rng)
	_layout_floor()


# Lay out the ground after rolling loot. Returning through a doorway must
# restore the same cover, independently of kills, drops and broken crates.
func _layout_floor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(room_seed, 847))
	if indoors:
		barriers.append(Rect2(rng.randi_range(363, 485), 667, 186, 62))
	elif has_portal:
		# Keep the portal, both waves' landing area and the reward clear.
		_forecourt(350, 218, 143)
		_forecourt(width - 557, 260, 164)
		return
	else:
		var layout := rng.randi_range(0, 2)
		var bend := rng.randi_range(614, 639)
		var east := width - rng.randi_range(713, 766)
		match layout:
			0: # A free-standing island with a route on either side.
				_island(bend, 217)
				_forecourt(east, 272, 161)
			1: # Cross the street at a bend between opposite projections.
				_back_wall(bend, 125)
				_forecourt(east, 288, 205)
			2: # Enter the wide court between two narrower approaches.
				_forecourt(bend - 32, 234, 186)
				_island(east, 182)
		if width > 2700:
			# Beyond the painted shopfronts there are no more search sites.
			if layout == 2 and width >= 3096:
				_back_wall(1840, 166)
			else:
				_island(1260 + rng.randi_range(0, 100), 226)
	_spread_patrol(rng)


func _island(x: float, span: float) -> void:
	barriers.append(Rect2(x, 672, span, 68))


func _forecourt(x: float, span: float, depth: float) -> void:
	# Leave room to open a chest and to circle a barrel at its far edge.
	var face := bounds.end.y - depth
	for prop in props:
		if prop.x > x - 80 and prop.x < x + span + 80:
			face = maxf(face, prop.y + 62)
	if absf(chest_position.x - (x + span * 0.5)) < span * 0.5 + CHEST_CLEARANCE.x:
		face = maxf(face, chest_position.y + 82)
	barriers.append(Rect2(x, face, span, bounds.end.y - face))


func _back_wall(x: float, span: float) -> void:
	var block := Rect2(x, bounds.position.y, span, 175)
	for point in [chest_position, house, well]:
		if block.grow(116).has_point(point):
			_island(x, span + 46)
			return
	for prop in props:
		if block.grow(78).has_point(prop):
			_island(x, span + 46)
			return
	barriers.append(block)


func _spread_patrol(rng: RandomNumberGenerator) -> void:
	# Preserve the patrol's order, roles and X positions. Split pairs and
	# move anyone displaced by a wall into an open lane in the same bay.
	for i in enemies.size():
		var pos := enemies[i]
		if i % 2 == 0 and _post_clear(pos, i):
			continue
		for y in [rng.randi_range(745, 819), 821, 758, 686, 628, 562, 500]:
			var target := Vector2(pos.x, y)
			if _post_clear(target, i):
				enemies[i] = target
				break


func _post_clear(site: Vector2, index: int) -> bool:
	for block in barriers:
		if block.grow(18).has_point(site):
			return false
	var approach := Rect2(chest_position - CHEST_CLEARANCE, CHEST_CLEARANCE * 2)
	if approach.grow(24).has_point(site):
		return false
	for prop in props:
		if absf(site.x - prop.x) < 52 and absf(site.y - prop.y) < 27:
			return false
	for i in index:
		if absf(site.x - enemies[i].x) < 38 and absf(site.y - enemies[i].y) < 29:
			return false
	return true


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
	if number == 1 and sites.is_empty():
		# A narrow front-lane gap between the house door and the
		# well remains clear even when patrols block every random site.
		var fallback := Vector2(1220, 603)
		if _chest_site_clear(fallback):
			sites.append(fallback)
	if not sites.is_empty():
		chest_position = sites[rng.randi_range(0, sites.size() - 1)]
		chest_reward = Loot.reward(rng, number > PORTAL_STREET)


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
