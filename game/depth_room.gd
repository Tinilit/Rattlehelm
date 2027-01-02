extends RefCounted
## One seeded street. Depth zero is a side trip into a house, never a new street.
const Loot := preload("res://actors/ember_guard/guard_loot.gd")
const Pack := preload("res://game/guard_backpack.gd")
const Chasm := preload("res://game/chasm.gd")
const Book := preload("res://game/spell_book.gd")
# Allow room for a hit on the edge of a knight's painted shield or helmet.
const LICH_GUARD_GAP := Book.BLAST_RADIUS + 75.0
const NECROPOLIS := [
	"Raven Hill", "Ivy Hollow", "Willow Graves", "Angel's Rest",
	"Autumn Graves", "Lantern Walk", "Pale Roses", "The Last Watch",
	"Lantern Hollow", "Fallen Leaves", "Bramble Acre", "Yew Grove",
	"Heather Ridge", "Silver Birches", "Thorn Watch", "The Last Hill",
	"Keeper's Lodge", "Watch Post", "Sanctuary", "Infirmary",
]
const LAST_VAULT := 16
# Patrol counts include the knights and lich. Climbers are counted separately so
# they can arrive gradually without overcrowding the entrance.
const VAULT_PATROLS := [4, 4, 7, 8, 9]
# Each cemetery starts with its own vista. Group adjoining views by
# lighting so the sky stays consistent across the walk. Panel 6 belongs
# to the village church, so Lantern Walk uses 21.
const BURIAL_WALLS := [
	[1, 2, 3, 9], [2, 3, 9, 1], [3, 9, 2, 12], [4, 13, 14, 7],
	[5, 21, 10, 11], [21, 11, 5, 10], [7, 13, 4, 14], [8, 15, 7, 13],
	[9, 12, 1, 3], [10, 5, 11, 21], [11, 21, 10, 5], [12, 2, 3, 9],
	[13, 4, 7, 14], [14, 12, 3, 2], [15, 8, 7, 13], [16, 8, 15, 7],
]
# The gate sprite and its marker share one world-space anchor. Preserve
# the original approaches so the surrounding props and rifts stay clear.
const SANCTUARY := 19
const REFUGES := {
	2: {"centre": 0.315, "interior": 17},
	6: {"centre": 0.500, "interior": SANCTUARY},
	10: {"centre": 0.507, "interior": 18},
	14: {"centre": 0.397, "interior": 20},
}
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
# Outdoor sprite numbers in the two-tier concept sheets. Each corresponding
# indoor piece is the very next sprite in the same row.
const WORKSHOPS := {
	"linen": 21, "roots": 23, "thicket": 25, "hops": 27, "nets": 29,
	"staves": 31, "coal": 33, "herbs": 35, "ink": 37, "fiddle": 39,
}
# Each trade has a few extra freestanding props, such as the overturned
# boat by the fish market or the loom's carpets on Linen Lane.
const SINGLES := {
	21: [6, 11], 22: [2, 6], 23: [1, 4, 14, 17], 24: [1, 14],
	25: [3, 4, 9], 26: [2, 3], 27: [11, 13, 14], 28: [2, 13, 14],
	29: [8, 10, 16, 19], 30: [10, 19], 31: [3, 10, 12], 32: [3, 12],
	33: [7, 15, 18], 34: [12, 15], 35: [5, 9, 17], 36: [2, 14],
	37: [2, 11], 38: [2, 12], 39: [2, 20], 40: [2, 20],
}
# The landing area follows the painted top in both ground axes.
const DECK_DEPTH := 46.0
const LOW_STEP := 40.0
const SINGLE_DECK := 74.0
const UPPER_DECK := 105.0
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
# The second contract uses the same depth and collision coordinates.
var cemetery := false
var painting_id := 0
var burial_panels := PackedInt32Array()
var finale: bool:
	get: return number == (LAST_VAULT if cemetery else SECOND_PORTAL)
var through_passage: bool:
	get: return not indoors and not finale
var pits: Array[Rect2] = []
var monuments: Array[Rect2] = []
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
var church := false
var amulet_sold := false
var herbalist := false
var watchman := false
var smithy := false
var stand_items: Array[StringName] = []
var _special_plan: RefCounted
var has_portal: bool:
	get: return not cemetery and number in [PORTAL_STREET, SECOND_PORTAL]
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
var knight_count: int:
	get:
		if not cemetery or number < 3:
			return 0
		return 2 if has_lich or number >= 5 else 1
var has_lich: bool:
	# Stable on re-entry without advancing the room's scenery or loot RNG.
	get: return cemetery and number >= 3 and posmod(room_seed, 8) < 3
var rift_size: int:
	get:
		if not cemetery or number < 2 or number == 3:
			return 0
		return 5 if number == 2 else 10
var patrol_size: int:
	get:
		if cemetery and not indoors and number <= VAULT_PATROLS.size():
			return VAULT_PATROLS[number - 1]
		if number <= PORTAL_STREET or has_portal:
			return enemies.size()
		return boss_count + brute_count + summoner_count + 4 + mini(2, number % 5)
var merchant_house: bool:
	get: return REFUGES.has(painting_id) if cemetery else number % 4 == 2
var church_house: bool:
	get: return painting_id == 6 if cemetery else number == 7
var watchman_house: bool:
	# The opening rack belongs to the guild. Keep later visits on 9, 17, ...
	get: return not cemetery and number > 1 and number % 8 == 1
var smithy_house: bool:
	get: return not cemetery and number % 8 == 3
var herbalist_house: bool:
	get: return not cemetery and number == PORTAL_STREET
var special_house: bool:
	# Extra doors on odd streets preserve the trader and patrol visits.
	get: return watchman_house or smithy_house or herbalist_house or church_house
var indoors: bool:
	get: return number == 0
var combat_floor: bool:
	get: return not indoors or not (merchant or herbalist or watchman or smithy)
var platform_id := 0
var platform_heights := PackedFloat32Array()
var barriers: Array[Rect2] = []
const COMBAT_DEPTH := 382.0


func special_plan() -> RefCounted:
	# The street owns the display and search history across visits.
	assert(special_house)
	if _special_plan == null:
		var kind := &"herbalist"
		var district := 0
		if church_house:
			kind = &"church"
		elif watchman_house:
			kind = &"watchman"
			district = WATCHMAN_DISTRICT
		elif smithy_house:
			kind = &"smithy"
			district = 2
		var refuge: int = REFUGES[painting_id].interior if cemetery else 0
		_special_plan = get_script().new(0, room_seed, district, false, kind, false, refuge)
	return _special_plan


func location_name() -> String:
	if church:
		return "Church"
	if cemetery:
		return NECROPOLIS[painting_id - 1]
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
		advanced_gear := false, burial_site := 0) -> void:
	number = index
	cemetery = burial_site > 0
	painting_id = burial_site
	church = indoors and kind == &"church"
	merchant = indoors and (shop or church)
	herbalist = indoors and not shop and kind == &"herbalist"
	watchman = indoors and not shop and kind == &"watchman"
	smithy = indoors and not shop and kind == &"smithy"
	# Keep Lantern Row first. Rotate the trades between adventures so even
	# the last district and its workshop can appear before the final portal.
	scenery = home_scenery if indoors else (number - 1) % (DISTRICTS.size() + 1) - 1
	if not indoors and scenery >= 0:
		scenery = posmod(scenery + run_seed, DISTRICTS.size())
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
		if not cemetery:
			house = Vector2(1008, 530)
	elif number > 1 and not has_portal:
		bays = rng.randi_range(7, 9) + mini(2, (index - 2) / 3)
		if number > PORTAL_STREET:
			bays = maxi(bays, 2 + ceili(mini(PATROL_LIMIT, patrol_size) * 0.5))
		theme = ((number - 1) % 2) + 2 * rng.randi_range(0, 1)
		if not cemetery and (number % 2 == 0 or special_house):
			house = Vector2(HOUSE_X, 530)
			if scenery < 0:
				# Alternate the original bakery with the forge on later visits.
				theme |= 1
	width = BAY * bays
	if cemetery and not indoors:
		_layout_burial_wall()
	var margin := 47 if indoors else 94
	bounds = Rect2(margin, 472, width - 2 * margin, COMBAT_DEPTH if combat_floor else 178.0)
	exit = Vector2(width * 0.5 if indoors else width - BAY / 2.0, 530)
	if indoors:
		if merchant:
			if church:
				stand_items.append(Pack.HOLY_WATER)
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
		if cemetery or number > PORTAL_STREET:
			# A short patrol still covers the walk to the exit.
			if posts < bays - 2 and bay != 1 + roundi(enemies.size() * (bays - 3.0) / (posts - 1)):
				continue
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


func _layout_burial_wall() -> void:
	var count := maxi(2, roundi(width / 855.0))
	var walls: Array = BURIAL_WALLS[painting_id - 1]
	for i in count:
		burial_panels.append(walls[i % walls.size()])
	if merchant_house:
		var refuge: Dictionary = REFUGES[painting_id]
		var span := float(width) / count
		house = Vector2(span + (span + 1.0) * refuge.centre, 530)


# Lay out the ground after rolling loot. Returning through a doorway must
# restore the same cover, independently of kills, drops and broken crates.
func _layout_floor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(room_seed, 847))
	if cemetery:
		_spread_patrol(rng)
		if not indoors:
			Chasm.place(self)
			if has_lich:
				_rank_lich_patrol()
			_place_monuments(rng)
		return
	if scenery >= 0:
		platform_id = WORKSHOPS[DISTRICTS[scenery].id] + int(indoors)
	elif indoors:
		platform_id = 26 # Hearth Hall has a woodpile.
	else:
		platform_id = 33 if theme % 2 else rng.randi_range(0, 1) * 2 + 25
	# The free lane behind the furniture leaves all doorways, breakables,
	# portal spawns and chest approaches accessible without jumping.
	var roll := rng.randi_range(0, 99)
	if roll >= 20:
		var center := rng.randi_range(630, width - 535) if not indoors else rng.randi_range(345, 554)
		if has_portal:
			center = 470 if rng.randi() % 2 else width - 475
		var y := rng.randi_range(701, 753)
		# Spools, drums and upright barrels are narrower than the carts
		# and tables. Their visible rim overhangs the footing on both sides.
		var low := 62 if platform_id in [22, 28, 32, 35, 37, 38, 39, 40] else 84
		var high := 118 if platform_id in [23, 24, 28, 31, 33, 35, 36] else 140
		if roll < 60 and rng.randf() < 0.5:
			var pool: Array = SINGLES[platform_id]
			platform_id = pool[rng.randi_range(0, pool.size() - 1)]
			if platform_id <= 8:
				_step_at(center, y, 138 if platform_id in [7, 8] else 111, LOW_STEP)
			else:
				_step_at(center, y, 120 if platform_id in [9, 10, 13, 14, 15, 19] else 158, SINGLE_DECK)
		elif roll < 40:
			_step_at(center, y, low, LOW_STEP)
		elif roll < 60:
			_step_at(center, y, high - 26, SINGLE_DECK)
		else:
			# The low support resets both jumps. Leave one boot width
			# between the two sprites after allowing for the rim.
			_step_at(center - high * 0.5 - 19, y, low, LOW_STEP)
			_step_at(center + low * 0.5 + 19, y, high, UPPER_DECK)
	_spread_patrol(rng)


func _place_monuments(rng: RandomNumberGenerator) -> void:
	# Leave the middle lane and the first stretch of searchable wall open.
	# Scan both sides of the street after the last patrol has moved off the pits.
	var count := 2 if bays >= 9 and rng.randf() < 0.45 else 1
	var left := 220
	var span := width - 360 - left
	var start := rng.randi_range(590 - left, span - 1)
	var front := rng.randf() < 0.5
	for offset in range(0, span, 42):
		var x := left + (start + offset) % span
		if not _clear_of_landmarks(Vector2(x, 0)) or absf(x - chest_position.x) < 160:
			continue
		if not monuments.is_empty() and absf(x - monuments[0].get_center().x) < 870:
			continue
		for near_side in [front, not front]:
			if not near_side and x < 930:
				continue
			var y := rng.randi_range(740, 790) if near_side else rng.randi_range(534, 562)
			var base := Rect2(x - 34, y - 14, 68, 28)
			if not _monument_clear(base):
				continue
			monuments.append(base)
			if monuments.size() == count:
				return
			front = not near_side
			break


func _monument_clear(base: Rect2) -> bool:
	# Allow room for the whole carving, the run-up and the climbers on both banks.
	for pit in pits:
		if base.grow(152).intersects(pit):
			return false
	for site in props:
		if base.grow_individual(90, 190, 90, 95).has_point(site):
			return false
	for enemy in enemies:
		if base.grow_individual(64, 156, 64, 156).has_point(enemy):
			return false
	return true


func _step_at(x: float, y: float, span: float, height: float) -> void:
	barriers.append(Rect2(x - span * 0.5, y - DECK_DEPTH * 0.5, span, DECK_DEPTH))
	platform_heights.append(height)


func _rank_lich_patrol() -> void:
	# Moving a pair away from a chasm can leave all three in the same bay.
	# Trade posts with a shambler so both guards start on the party's side.
	var minimum := maxf(enemies[0].x, enemies[1].x) + LICH_GUARD_GAP
	for i in range(2, enemies.size()):
		if enemies[i].x >= minimum:
			var point := enemies[2]
			enemies[2] = enemies[i]
			enemies[i] = point
			break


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
