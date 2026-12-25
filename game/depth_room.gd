extends RefCounted
## A reproducible plan in floor coordinates. The first arena keeps its
## authored portal, urns and boss. Beyond it, each arch spans one bay.
const BAY := 344
const ENTRY := Vector2(150, 548)
const NAMES := ["Ember Walk", "Iron Foundry", "Moonwatch", "Ash Vault"]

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
