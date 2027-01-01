extends RefCounted
## Connected rows double as the fall geometry. No hidden damage rectangles
## between bends or repeated physics checks per decorative stone.

const TILE := 52.0
const ROW := 54.0
const FALL_TIME := 0.46
const RIM := 22.0
# Each character is one tile. Every row has a clear horizontal crossing
# shorter than a running jump. Adjacent rows share at least one full edge.
const RIFTS := [
	["##...", ".##..", "..##.", "...##", "...#.", "..##.", ".##.."],
	["..#.", ".##.", ".#..", "##..", ".##.", "..##", "...#"],
	[".#..", "##..", ".##.", "..##", "..#.", ".##.", ".#.."],
	[".#...", ".##..", "..##.", "...##", "...#.", "..##.", "..#.."],
	["#..", "##.", ".##", "..#", ".##", "##.", ".#."],
]
const HOLLOWS := [
	["#..", "##.", ".##", "..#"],
	["..#", ".##", "##.", ".##"],
	[".#.", ".##", ".#.", "##.", "#.."],
	[".#.", "##.", ".##"],
]
var active := false
var safe := Vector2.INF
var _start := Transform2D.IDENTITY
var _sink := Vector2.ZERO
var _elapsed := 0.0


static func place(plan) -> void:
	if not plan.cemetery or plan.indoors or not plan.pits.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(plan.room_seed, 6543))
	# Leave a walk around the early hollows. Later, some faults run from
	# curb to curb, forcing a leap. Both banks stay clear for the run-up.
	var full: bool = plan.number >= 3 and (plan.number % 4 == 0 or rng.randf() < 0.42)
	if full:
		_find_site(plan, rng, RIFTS[rng.randi_range(0, RIFTS.size() - 1)])
	if plan.pits.is_empty() or (plan.width > 2600 and rng.randf() < 0.55):
		_find_site(plan, rng, HOLLOWS[rng.randi_range(0, HOLLOWS.size() - 1)])
	if plan.pits.is_empty():
		_find_site(plan, rng, ["#.", "##", ".#"])


static func _find_site(plan, rng: RandomNumberGenerator, pattern: Array) -> void:
	var width: float = pattern[0].length() * TILE
	var height := pattern.size() * ROW
	var left := 565
	var right := floori(plan.bounds.end.x - width - 300)
	var y: float = plan.bounds.get_center().y - height * 0.5
	if width == TILE * 2:
		y = plan.bounds.end.y - height - 24
	elif pattern.size() < 6:
		y += rng.randi_range(-38, 38)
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
	for i in pattern.size():
		var row: String = pattern[i]
		var count := row.count("#")
		var col := row.length() - row.find("#") - count if flipped else row.find("#")
		plan.pits.append(Rect2(best + Vector2(col * TILE, i * ROW), Vector2(count * TILE, ROW)))
	if conflicts > 0:
		_move_posts(plan, Rect2(best, Vector2(width, height)))


static func _clear(plan, box: Rect2) -> bool:
	for other: Rect2 in plan.pits:
		if other.grow(235).intersects(box):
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


func enter(actor: EmberGuard, gap: Rect2) -> void:
	active = true
	_elapsed = 0.0
	_start = actor.transform
	# A wide opening can be several tiles long. Sink at the point of
	# entry instead of sliding sideways along the full length of the gap.
	var x := clampf(actor.position.x, gap.position.x + RIM, gap.end.x - RIM)
	_sink = Vector2(x, gap.get_center().y + 14)


func advance(actor: EmberGuard, delta: float) -> bool:
	_elapsed += delta
	var t := smoothstep(0.0, FALL_TIME, _elapsed)
	# Preserve left-facing rigs' reflected X basis.
	actor.transform = _start.scaled_local(Vector2.ONE * (1.0 - 0.87 * t))
	actor.position = _start.origin.lerp(_sink, t)
	actor.modulate.a = 1.0 - t * t
	return _elapsed >= FALL_TIME


func restore(actor: EmberGuard) -> void:
	if active:
		active = false
		actor.transform = _start
		actor.modulate.a = 1
	safe = Vector2.INF
