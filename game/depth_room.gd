extends RefCounted
## A reproducible plan in floor coordinates. The first arena keeps its
## authored portal, urns and boss. Beyond it, each arch spans one bay.
const Loot := preload("res://actors/ember_guard/guard_loot.gd")
const BAY := 344
const ENTRY := Vector2(150, 548)
const NAMES := ["Ember Walk", "Iron Foundry", "Moonwatch", "Ash Vault"]
const CHEST_CHANCE := 0.36
# Reserve floor past both ends of the chest for the kneeling pickup.
const CHEST_CLEARANCE := Vector2(106, 38)

var number: int
var room_seed: int
var bays := 6
var theme := 0
var width: int
var bounds: Rect2
var exit: Vector2
var enemies := PackedVector2Array()
var pits: Array[Rect2] = []
var spikes: Array[Rect2] = []
var props := PackedVector2Array()
var chest_position := Vector2.ZERO
var chest_reward: StringName = &""


func _init(index: int, run_seed: int) -> void:
	number = index
	room_seed = hash(Vector2i(run_seed, index))
	var rng := RandomNumberGenerator.new()
	rng.seed = room_seed
	if number > 1:
		bays = rng.randi_range(7, 9) + mini(2, (index - 2) / 3)
		theme = ((number - 1) % 2) + 2 * rng.randi_range(0, 1)
	width = BAY * bays
	bounds = Rect2(94, 472, width - 188, 178)
	exit = Vector2(width - BAY / 2.0, 530)
	if number == 1:
		# The original fight stays clear of hazards. Teach jump timing in
		# the stretch between the arch and the new exit.
		spikes.append(Rect2(1290, 540, 138, 62))
		pits.append(Rect2(1556, 478, 138, 75))
		return

	# Keep the first and last bays clear. Patrols occupy the seams between
	# trap stations, so a random layout cannot kill a sleeping foe at spawn.
	var pit_bay := rng.randi_range(2, bays - 2)
	var upper := rng.randf() < 0.5
	for bay in range(1, bays - 1):
		var x := float(bay * BAY)
		if bay > 1:
			var middle := x + BAY * 0.5 + rng.randf_range(-23, 23)
			var y := rng.randf_range(510, 526) if upper else rng.randf_range(593, 608)
			if bay == pit_bay or (bay > 3 and rng.randf() < 0.18):
				var w := rng.randf_range(128, 172)
				pits.append(Rect2(middle - w/2, y - 34, w, 68))
			elif bay == 2 or bay == 3 or rng.randf() < 0.65:
				spikes.append(Rect2(middle - 69, y - 31, 138, 62))
			else:
				props.append(Vector2(middle, y))
			if rng.randf() < 0.75:
				upper = not upper
		if bay == 1:
			props.append(Vector2(325, rng.randi_range(485, 505)))
			props.append(Vector2(456, rng.randi_range(608, 630)))
		var patrol := 574.0 if bay == 1 else x + rng.randf_range(-12, 12)
		var lane := rng.randf_range(497, 616)
		enemies.append(Vector2(patrol, lane))
		if bay > 1 and enemies.size() < 9 and rng.randf() < minf(0.25 + number * 0.04, 0.64):
			enemies.append(Vector2(patrol + 26, 612 if lane < 553 else 498))
	if rng.randf() < CHEST_CHANCE:
		_place_chest(rng)


func _place_chest(rng: RandomNumberGenerator) -> void:
	var sites := PackedVector2Array()
	var hazards := pits + spikes
	for bay in range(1, bays - 1):
		var x := (bay + 0.5) * BAY + rng.randf_range(-24.0, 24.0)
		for lane: float in [523.0, 561.0, 603.0]:
			var site := Vector2(x, lane + rng.randf_range(-5.0, 5.0))
			if _chest_site_clear(site, hazards):
				sites.append(site)
	if not sites.is_empty():
		chest_position = sites[rng.randi_range(0, sites.size() - 1)]
		chest_reward = Loot.REWARDS[rng.randi_range(0, Loot.REWARDS.size() - 1)]


func _chest_site_clear(site: Vector2, hazards: Array[Rect2]) -> bool:
	var approach := Rect2(site - CHEST_CLEARANCE, CHEST_CLEARANCE * 2)
	if not bounds.encloses(approach):
		return false
	for hazard in hazards:
		if approach.intersects(hazard):
			return false
	for prop in props:
		if approach.grow(32.0).has_point(prop):
			return false
	for enemy in enemies:
		if approach.grow(24.0).has_point(enemy):
			return false
	return true
