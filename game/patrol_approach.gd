extends RefCounted
## The first swordsman closes directly. The other three approach from
## different depths or cut across the hero's direction of travel.
const SHOULDER := 56.0
const ARC_DEPTH := 142.0
const TURN_DISTANCE := 185.0
const LEAD_SECONDS := 0.42

var entry_side := 0.0
var last_target := Vector2.INF
var flanking := false
var waypoint := Vector2.ZERO
var routed_toward := Vector2.ZERO
var route_until := 0


func destination(order: int, origin: Vector2, target: Vector2, velocity: Vector2, room: Rect2,
		cover: Array[Rect2] = []) -> Vector2:
	var dx := origin.x - target.x
	var near_side := 1.0 if dx >= 0.0 else -1.0
	if entry_side == 0.0 or absf(dx) > TURN_DISTANCE or absf(last_target.x - target.x) > TURN_DISTANCE:
		entry_side = near_side
	last_target = target
	flanking = false
	var shoulder := target + Vector2(near_side * SHOULDER, 0.0)
	if absf(clampf(shoulder.x, room.position.x, room.end.x) - target.x) < 25.0:
		shoulder.x = target.x - near_side * SHOULDER
	match order % 4:
		0:
			return shoulder
		2:
			# Don't lead at point blank or a reversal will keep the hero
			# just inside the blind spot between the two hand sockets.
			var weight := smoothstep(78.0, 275.0, origin.distance_to(target))
			return shoulder + velocity.limit_length(240.0) * (LEAD_SECONDS * weight)
	# Keep the original side while crossing the hero's X to avoid repeatedly
	# switching shoulders. Step in once past the hero, or when a wall rules
	# out a rear attack. The normal attack check always takes precedence.
	var across := clampf(target.x - entry_side * SHOULDER, room.position.x, room.end.x)
	if absf(across - target.x) < 25.0:
		return shoulder
	var advance := dx * entry_side
	if advance <= 0:
		return Vector2(across, target.y)
	var turn := 1.0 if order % 4 == 1 else -1.0
	var edge := room.end.y if turn > 0.0 else room.position.y
	if absf(edge - target.y) < 50.0:
		turn *= -1.0
	var depth := lerpf(58.0, ARC_DEPTH, smoothstep(0.0, TURN_DISTANCE, advance))
	var lane := clampf(target.y + turn * depth, room.position.y, room.end.y)
	# Reserve room to make the final turn. Testing the entire arc keeps
	# the decision stable when the hero stands flush against an island.
	var arc := Rect2(target - Vector2(SHOULDER, 0), Vector2(2.0 * SHOULDER, turn * ARC_DEPTH)).abs()
	for solid in cover:
		if solid.intersects(arc):
			return shoulder
	flanking = advance < TURN_DISTANCE
	if flanking:
		if advance > 90.0 and (origin.y - target.y) * turn < 40.0:
			return Vector2(target.x + entry_side * 82.0, lane)
		return Vector2(across, lane)
	# Aim partway along the route so even far-off pursuers split early.
	return Vector2(target.x + entry_side * maxf(108.0, advance - 270.0), lane)
