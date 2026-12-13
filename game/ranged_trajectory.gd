extends RefCounted
## Ground coordinates are already foreshortened by the arena camera.
## Paint the shot above the same ground point throughout its flight.

const AREA := preload("res://actors/ember_guard/guard_walkable_area.gd")
const EPS := 0.00001


static func velocity(direction: Vector2, speed: float) -> Vector2:
	return (direction / AREA.GROUND_PROJECTION).normalized() * speed * AREA.GROUND_PROJECTION


static func ray_exit(origin: Vector2, axis: Vector2, room: Rect2, obstacles: Array[Rect2]) -> float:
	var horizon := ray_interval(origin, axis, room).y
	for obstacle: Rect2 in obstacles:
		var span := ray_interval(origin, axis, obstacle)
		# A contact behind the origin or one the ray is leaving cannot block it.
		if span.y > EPS:
			horizon = minf(horizon, maxf(0.0, span.x))
	return maxf(0.0, horizon)


static func ray_interval(origin: Vector2, axis: Vector2, rect: Rect2) -> Vector2:
	var enter := -INF
	var leave := INF
	for i in 2:
		if absf(axis[i]) < EPS:
			if origin[i] < rect.position[i] or origin[i] > rect.end[i]:
				return Vector2(INF, -INF)
			continue
		var a := (rect.position[i] - origin[i]) / axis[i]
		var b := (rect.end[i] - origin[i]) / axis[i]
		enter = maxf(enter, minf(a, b))
		leave = minf(leave, maxf(a, b))
	return Vector2(enter, leave) if enter <= leave else Vector2(INF, -INF)


static func depth_span(start: Vector2, end: Vector2, height: float, lane: float, tolerance: float) -> Vector2:
	var from := start.y + height
	var delta := end.y - start.y
	if absf(delta) < EPS:
		return Vector2(0.0, 1.0) if absf(from - lane) <= tolerance else Vector2(INF, -INF)
	var a := (lane - tolerance - from) / delta
	var b := (lane + tolerance - from) / delta
	return Vector2(maxf(0.0, minf(a, b)), minf(1.0, maxf(a, b)))
