class_name GuardWalkableArea
extends RefCounted
## Resolves actor ground footprints in their shared parent coordinate system.

const EPSILON := 0.000001
const GROUND_PROJECTION := Vector2(1.0, 0.58)
const NO_COLLISION := Vector3(1.0, 0.0, 0.0)
const LANDING_INSET := 4.0
# A stationary Smith spans 68px from heel to toe. A deck projects 12px
# past the solid box on each side. Keep both boots inside that overhang.
const SIDE_INSET := 24.0

var _centers: Rect2
var _half_extent: Vector2
var _obstacles: Array[Rect2] = []
var _decks: Dictionary[Rect2, float] = {}


func _init(world_rect: Rect2, solid_footprints: Array[Rect2] = [],
		actor_half_extent: Vector2 = Vector2(15.0, 7.0)) -> void:
	var room := world_rect.abs()
	_half_extent = actor_half_extent.abs().min(room.size * 0.5)
	_centers = Rect2(room.position + _half_extent, room.size - 2.0 * _half_extent)
	set_solid_footprints(solid_footprints)


func set_solid_footprints(rectangles: Array[Rect2]) -> void:
	_obstacles.clear()
	for rectangle: Rect2 in rectangles:
		var solid := rectangle.abs()
		if solid.has_area():
			_obstacles.append(Rect2(solid.position - _half_extent, solid.size + 2.0 * _half_extent))


# Only these landmarks have accessible tops. Their footprints also stay
# in the normal obstacle list for ground movement, pathfinding and NPCs.
func set_platforms(boxes: Array[Rect2], heights: PackedFloat32Array) -> void:
	_decks.clear()
	for i in boxes.size():
		var box := boxes[i]
		_decks[Rect2(box.position - _half_extent, box.size + 2.0 * _half_extent)] = heights[i]


# A boot can catch the rim in flight. A planted stance has to fit both
# boots above the lid, including the narrower rear edge of its trapezoid.
func landing_at(feet: Vector2, height: float, inset := LANDING_INSET) -> Vector3:
	for deck in _decks:
		if _decks[deck] > height or not _inside(feet, deck):
			continue
		var center := deck.get_center()
		var half := deck.size * 0.5 - _half_extent
		var y := clampf(feet.y, center.y - half.y + 9 + inset, center.y + half.y - 6 - inset)
		var taper := 1.0 - smoothstep(center.y - half.y + 9, center.y + half.y, y)
		# Small stools still have a stable patch in the middle.
		var dx := maxf(5, half.x - SIDE_INSET - taper * half.x * 0.2) - inset
		return Vector3(clampf(feet.x, center.x - dx, center.x + dx), y, _decks[deck])
	return Vector3(feet.x, feet.y, 0.0)


func support_at(feet: Vector2, height: float) -> float:
	var landing := landing_at(feet, height, 0.0)
	return landing.z if feet == Vector2(landing.x, landing.y) else 0.0


# Choose the side the stance left, even when the front or back edge is
# closer to the hero's centre. That keeps a sideways step in its own lane.
func deck_exit(feet: Vector2, height: float) -> Vector2:
	var support := landing_at(feet, height, 0.0)
	if support.z == 0.0:
		return Vector2.ZERO
	var outside := feet - Vector2(support.x, support.y)
	for deck in _decks:
		if not _inside(feet, deck):
			continue
		var axis := outside.abs().max_axis_index()
		var exit := Vector2.ZERO
		exit[axis] = (deck.end[axis] if outside[axis] > 0 else deck.position[axis]) - feet[axis]
		return exit
	return Vector2.ZERO


# Update one slot in a shared movement pass. An empty footprint temporarily
# excludes its owner while leaving every other obstacle in the same order.
func update_footprint(index: int, solid: Rect2 = Rect2()) -> void:
	_obstacles[index] = Rect2(solid.position - _half_extent, solid.size + 2.0 * _half_extent) \
		if solid.has_area() else Rect2()


func _clears(obstacle: Rect2, height: float) -> bool:
	return height > 0 and _decks.has(obstacle) and height >= _decks[obstacle]


func contains(center: Vector2, height := 0.0) -> bool:
	if center != _bounded(center):
		return false
	for obstacle: Rect2 in _obstacles:
		if obstacle.has_point(center) and _inside(center, obstacle):
			if _clears(obstacle, height):
				continue
			return false
	return true


func move(start: Vector2, displacement: Vector2, height := 0.0) -> Vector2:
	var center := _bounded(start)
	for obstacle: Rect2 in _obstacles:
		if obstacle.has_point(center) and _inside(center, obstacle):
			if _clears(obstacle, height):
				continue
			center = _clear_overlap(center, obstacle, height)
	var remaining := _bounded(center + displacement) - center
	# Each contact can remove a remaining axis. The next sweep preserves wall sliding.
	for sweep in 2:
		if remaining.length_squared() <= EPSILON * EPSILON:
			break
		var hit := NO_COLLISION
		# Reject distant bodies before the slab test. Include its entry
		# tolerance and a rounding margin even for a horizontal/vertical sweep.
		var swept := Rect2(center, remaining).abs().grow(0.001 + remaining.length() * EPSILON)
		for obstacle: Rect2 in _obstacles:
			if not swept.intersects(obstacle):
				continue
			if _clears(obstacle, height):
				continue
			var candidate := _contact(center, remaining, obstacle)
			if candidate.x < hit.x:
				hit = candidate
		center += remaining * hit.x
		remaining *= (1.0 - hit.x) * Vector2(1.0 - hit.y, 1.0 - hit.z)
	return _bounded(center)


func wall_x(direction: int) -> float:
	return _centers.end.x + _half_extent.x if direction > 0 else _centers.position.x - _half_extent.x


func world_rect() -> Rect2:
	return Rect2(_centers.position - _half_extent, _centers.size + 2.0 * _half_extent)


func _bounded(point: Vector2) -> Vector2:
	return point.clamp(_centers.position, _centers.end)


func _inside(point: Vector2, rectangle: Rect2) -> bool:
	return point.x > rectangle.position.x + EPSILON and point.x < rectangle.end.x - EPSILON \
		and point.y > rectangle.position.y + EPSILON and point.y < rectangle.end.y - EPSILON


func _clear_overlap(center: Vector2, obstacle: Rect2, height: float) -> Vector2:
	var closest := center
	var best := INF
	for point: Vector2 in [Vector2(obstacle.position.x, center.y), Vector2(obstacle.end.x, center.y),
			Vector2(center.x, obstacle.position.y), Vector2(center.x, obstacle.end.y)]:
		var candidate := _bounded(point)
		var distance := center.distance_squared_to(candidate)
		if distance < best and contains(candidate, height):
			closest = candidate
			best = distance
	return closest


func _contact(start: Vector2, travel: Vector2, obstacle: Rect2) -> Vector3:
	var entry := -INF
	var exit := INF
	var axes := Vector2.ZERO
	for axis in 2:
		var offset: float = travel[axis]
		var near_edge: float = obstacle.position[axis]
		var far_edge: float = obstacle.end[axis]
		var origin: float = start[axis]
		if absf(offset) <= EPSILON:
			if origin <= near_edge + EPSILON or origin >= far_edge - EPSILON:
				return NO_COLLISION
			continue
		var first := (near_edge - origin) / offset
		var last := (far_edge - origin) / offset
		var incoming := minf(first, last)
		exit = minf(exit, maxf(first, last))
		if incoming > entry + EPSILON:
			entry = incoming
			axes = Vector2.ZERO
			axes[axis] = 1.0
		elif absf(incoming - entry) <= EPSILON:
			axes[axis] = 1.0
	if entry < -EPSILON or entry >= 1.0 or exit <= entry + EPSILON:
		return NO_COLLISION
	return Vector3(maxf(entry, 0.0), axes.x, axes.y)
