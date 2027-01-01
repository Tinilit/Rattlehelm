extends RefCounted
## Each actor keeps its own rescue point and fall clock. The layout and the
## running simulation both use a single rectangle per joined set of tiles.

const TILE := 72.0
const FALL_TIME := 0.46
const RIM := 22.0

var active := false
var safe := Vector2.INF
var _start := Transform2D.IDENTITY
var _sink := Vector2.ZERO
var _elapsed := 0.0


# Called after the burial ground's props, doors, patrol and platforms are
# placed. A band of intact ground remains on both sides of every opening.
static func place(plan) -> void:
	if not plan.cemetery or plan.indoors or plan.has_portal or not plan.pits.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(plan.room_seed, 6543))
	var count := 2 if plan.width > 2500 and rng.randf() < 0.60 else 1
	var available := Rect2(plan.bounds).grow_individual(-280, -90, -270, -68)
	for i in count:
		var width := TILE * rng.randi_range(2, 4)
		for attempt in 60:
			if attempt in [20, 40]:
				width = maxf(2.0 * TILE, width - TILE)
			var x := rng.randi_range(ceili(available.position.x), floori(available.end.x - width))
			var y := rng.randi_range(ceili(available.position.y), floori(available.end.y - TILE))
			var opening := Rect2(x, y, width, TILE)
			if _clear(plan, opening):
				plan.pits.append(opening)
				break


static func _clear(plan, gap: Rect2) -> bool:
	for other: Rect2 in plan.pits:
		if other.grow(195).intersects(gap):
			return false
	for platform: Rect2 in plan.barriers:
		if gap.grow(80).intersects(platform):
			return false
	for point: Vector2 in [plan.house, plan.well, plan.chest_position]:
		if gap.grow(120).has_point(point):
			return false
	for point: Vector2 in plan.props:
		if gap.grow(85).has_point(point):
			return false
	for point: Vector2 in plan.enemies:
		if gap.grow(45).has_point(point):
			return false
	return true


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
