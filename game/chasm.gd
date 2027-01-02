extends RefCounted
## Connected rows double as the fall geometry. No hidden damage rectangles
## between bends or repeated physics checks per decorative stone.

const TILE := 52.0
const ROW := 54.0
const Plunge := preload("res://game/chasm_plunge.gd")
const FALL_TIME := 0.62
const RIM := 22.0
# Each row is a single connected run. The wide lobes take a double jump,
# while the two-tile necks are reachable on foot with one running jump.
const RIFTS := [
	# Diagonal faults and doglegs.
	["###......", "####.....", "..##.....", "...###...", ".....##..", ".....####", "......###"],
	["##......", ".###....", "..####..", "....####", ".....##.", "...###..", "..###..."],
	["....####", "....###.", ".....##.", "..####..", ".##.....", "####....", ".###...."],
	["..##...", ".###...", "####...", "..###..", "....##.", "...####", "....###"],
	# Hooks, double bends and broad basins with a narrow crossing.
	["###....", "..##...", "..####.", "...####", "..##...", "####...", "##....."],
	["..####", "...##.", ".###..", "###...", ".##...", ".####.", "...###"],
	["..##..", ".####.", "####..", ".####.", "...###", "...##.", "..###."],
	[".####", "..###", "..##.", ".##..", "####.", "###..", ".###."],
	["..##.", "..##.", ".####", "####.", ".###.", ".##..", "###.."],
	["####", "###.", "##..", "###.", "####", "..##", ".###"],
]
const HOLLOWS := [
	["###.....", ".####...", "...##...", "....####", ".....###"],
	["...###.", "..####.", "###....", ".##....", ".####..", "...####"],
	["##.....", ".####..", "...####", "....##.", "..###.."],
	[".##...", "####..", "..##..", "...###", "..####", "...##."],
	["...##.", ".####.", "###...", ".####.", "...###"],
	["..##.", ".####", "####.", ".###.", "..##."],
	["###..", ".###.", "..###", ".####", "##..."],
	[".##..", "####.", "..###", "...##"],
	[".##.", "####", "####", "###.", ".##."],
	["###.", "####", "..##", ".###"],
]
var active := false
var safe := Vector2.INF
var _plunge: Plunge
var _elapsed := 0.0


static func place(plan) -> void:
	if not plan.cemetery or plan.number < 2 or not plan.pits.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(plan.room_seed, 6543))
	# Leave a walk around the early hollows. Later, some faults run from
	# curb to curb, forcing a leap. Both banks stay clear for the run-up.
	var full: bool = plan.number >= 3 and (plan.number % 4 == 0 or rng.randf() < 0.42)
	if full:
		_place_shape(plan, rng, RIFTS)
	if plan.pits.is_empty() or (plan.width > 2600 and rng.randf() < 0.55):
		_place_shape(plan, rng, HOLLOWS)
	# A crowded entrance can have just one unobstructed strip along the
	# front of the street. Preserve a proper crossing even in that case.
	if plan.pits.is_empty():
		_find_site(plan, rng, ["##.", "###", "###", ".##"])
	if plan.pits.is_empty():
		_find_site(plan, rng, ["##", "##", "##"])


static func _place_shape(plan, rng: RandomNumberGenerator, shapes: Array) -> void:
	var start := rng.randi_range(0, shapes.size() - 1)
	var previous: int = plan.pits.size()
	for i in shapes.size():
		var pattern: Array = shapes[(start + i) % shapes.size()].duplicate()
		if rng.randf() < 0.5:
			pattern.reverse()
		_find_site(plan, rng, pattern)
		if plan.pits.size() > previous:
			return


static func _find_site(plan, rng: RandomNumberGenerator, pattern: Array) -> void:
	var width: float = pattern[0].length() * TILE
	var height := pattern.size() * ROW
	var left := 565
	var right := floori(plan.bounds.end.x - width - 300)
	var y: float = plan.bounds.get_center().y - height * 0.5
	if width <= TILE * 3:
		y = plan.bounds.end.y - height - 24
	elif pattern.size() < 7:
		var margin: int = floori(plan.bounds.size.y - height)
		var inset := rng.randi_range(9, margin / 2)
		if rng.randf() < 0.5:
			inset = margin - inset
		y = plan.bounds.position.y + inset
	var span := right - left
	if span <= 0:
		return
	var start := rng.randi_range(0, span)
	var flipped := rng.randf() < 0.5
	var best := Vector2.INF
	var conflicts := INF
	for step in range(0, span, 14):
		var x := left + (start + step) % span
		var area := Rect2(x, y, width, height)
		if not _clear(plan, area):
			continue
		var crowded := 0
		for point: Vector2 in plan.enemies:
			if area.grow(45).has_point(point):
				crowded += 1
		if crowded < conflicts:
			conflicts = crowded
			best = area.position
			if crowded == 0:
				break
	if not best.is_finite():
		return
	plan.pits.append_array(_tiles(pattern, best, flipped))
	if conflicts > 0:
		_move_posts(plan, Rect2(best, Vector2(width, height)))


static func _tiles(pattern: Array, origin: Vector2, flipped: bool) -> Array[Rect2]:
	var rows: Array[Rect2] = []
	for i in pattern.size():
		var row: String = pattern[i]
		var count := row.count("#")
		var col := row.length() - row.find("#") - count if flipped else row.find("#")
		rows.append(Rect2(origin + Vector2(col * TILE, i * ROW), Vector2(count * TILE, ROW)))
	return rows


# A live cast has to respect everyone's current position, including downed
# allies. Keep two banks for climbers and a walking lane around the mouth.
static func conjure(plan, caster: Vector2, target: Vector2, feet: PackedVector2Array,
		solids: Array[Rect2]) -> Array[Rect2]:
	var focus := caster + (target - caster).limit_length(290.0)
	var best := Vector2.INF
	var score := INF
	var picked: Array = []
	var left := maxi(355, ceili(caster.x - 700.0))
	var back := ceili(plan.bounds.position.y + 24.0)
	for pattern in [["##.", "###", ".##"], ["##", "##", "##"]]:
		var size := Vector2(TILE * pattern[0].length(), ROW * pattern.size())
		var right := floori(minf(caster.x + 700.0, plan.exit.x - 180.0) - size.x)
		var front := floori(plan.bounds.end.y - size.y - 16.0)
		# Prefer a bend unless a compact opening fits closer to the fight.
		var penalty := 96.0 if size.x == TILE * 2 else 0.0
		for x in range(left, right, 24):
			for y in range(back, front, 24):
				var area := Rect2(Vector2(x, y), size)
				var distance := area.get_center().distance_to(focus) + penalty
				if distance >= score or not _clear(plan, area, 135.0) or not _vacant(area, feet, solids):
					continue
				best = area.position
				score = distance
				picked = pattern
	if not best.is_finite():
		return []
	return _tiles(picked, best, target.x < caster.x)


static func _vacant(area: Rect2, feet: PackedVector2Array, solids: Array[Rect2]) -> bool:
	var banks := area.grow_individual(75, 36, 75, 36)
	for box in solids:
		if banks.intersects(box):
			return false
	var margin := area.grow(43)
	for point in feet:
		if margin.has_point(point):
			return false
	return true


static func _clear(plan, box: Rect2, separation := 235.0) -> bool:
	for other: Rect2 in plan.pits:
		if other.grow(separation).intersects(box):
			return false
	for deck: Rect2 in plan.barriers:
		if deck.grow(96).intersects(box):
			return false
	for point: Vector2 in [plan.house, plan.well, plan.chest_position]:
		if box.grow_individual(152, 63, 152, 63).has_point(point):
			return false
	for point: Vector2 in plan.props:
		if box.grow_individual(97, 54, 97, 54).has_point(point):
			return false
	return true


# In dense patrols a winding fault may replace a spawn post. Slide it to
# the nearest bank without reducing the number or changing the enemy type.
static func _move_posts(plan, area: Rect2) -> void:
	for i in plan.enemies.size():
		var point: Vector2 = plan.enemies[i]
		if not area.grow(45).has_point(point):
			continue
		var x := area.position.x - 55 if point.x < area.get_center().x else area.end.x + 55
		for offset in [0, 44, -44, 88, -88, 132, -132, 176, -176, 220, -220]:
			var site := Vector2(x, point.y + offset)
			if not plan.bounds.grow(-19).has_point(site) or not plan._post_clear(site, i):
				continue
			var free := true
			for j in range(i + 1, plan.enemies.size()):
				if site.distance_to(plan.enemies[j]) < 38:
					free = false
					break
			if free:
				plan.enemies[i] = site
				break


func enter(actor: EmberGuard, gap: Rect2, rows: Array[Rect2]) -> void:
	active = true
	_elapsed = 0.0
	_plunge = Plunge.new()
	actor.add_child(_plunge)
	_plunge.start(actor, gap, rows)


func advance(actor: EmberGuard, delta: float) -> bool:
	_elapsed += delta
	_plunge.present(actor, minf(_elapsed / FALL_TIME, 1.0))
	return _elapsed >= FALL_TIME


func restore(actor: EmberGuard) -> void:
	if active:
		active = false
		_plunge.finish(actor)
		_plunge = null
	safe = Vector2.INF
