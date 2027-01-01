extends RefCounted
## Swept blade contact in the same world canvas used by the painted parts.

const FLIGHT := preload("res://game/ranged_trajectory.gd")
# Centers and radii in each painted torso, head and pelvis rectangle. These
# conservative regions do not count loose cloth, hair tips or equipment.
const GUARD_REGIONS := {
	&"head": Vector4(0.55, 0.53, 0.36, 0.38),
	&"torso": Vector4(0.52, 0.53, 0.41, 0.43),
	&"pelvis": Vector4(0.51, 0.60, 0.39, 0.35),
}
const FACE := Vector4(0.52, 0.53, 0.43, 0.43)


static func circle_intersects(center: Vector2, radius: float, previous: PackedVector2Array,
		current: PackedVector2Array) -> bool:
	if previous.size() != 2 or current.size() != 2:
		return false
	# Test the two blade positions plus the quadrilateral between them.
	var sweep := PackedVector2Array([previous[0], previous[1], current[1], current[0]])
	if Geometry2D.is_point_in_polygon(center, sweep):
		return true
	for edge in range(4):
		var point := Geometry2D.get_closest_point_to_segment(center, sweep[edge], sweep[(edge + 1) % 4])
		if point.distance_squared_to(center) <= radius * radius:
			return true
	return false


static func circle_contact(center: Vector2, radius: float, segment: PackedVector2Array) -> Vector2:
	var nearest := Geometry2D.get_closest_point_to_segment(center, segment[0], segment[1])
	return center + (nearest - center).limit_length(radius)


static func guard_contact(guard: EmberGuard, previous: PackedVector2Array, current: PackedVector2Array) -> Vector2:
	if previous.size() != 2 or current.size() != 2:
		return Vector2.INF
	var contact := Vector2.INF
	var first_distance := INF
	for id: StringName in GUARD_REGIONS:
		var paint := guard.get_part(id)
		var ellipse := _guard_ellipse(paint, GUARD_REGIONS[id])
		var a := _normalized_segment(paint, ellipse, previous)
		var b := _normalized_segment(paint, ellipse, current)
		if not circle_intersects(Vector2.ZERO, 1.0, a, b):
			continue
		var point := paint.to_global(ellipse.position + circle_contact(Vector2.ZERO, 1.0, b) * ellipse.size)
		var distance := point.distance_squared_to(current[0])
		if distance < first_distance:
			first_distance = distance
			contact = point
	return contact


static func guard_outlines(guard: EmberGuard) -> Array[PackedVector2Array]:
	var outlines: Array[PackedVector2Array] = []
	for id: StringName in GUARD_REGIONS:
		var paint := guard.get_part(id)
		var ellipse := _guard_ellipse(paint, GUARD_REGIONS[id])
		var points := PackedVector2Array()
		for index in range(33):
			var axis := Vector2.from_angle(TAU * float(index) / 32.0)
			points.append(paint.to_global(ellipse.position + axis * ellipse.size))
		outlines.append(points)
	return outlines


static func lightning_contact(rig: EmberGuard, cursor: Vector2) -> Vector2:
	for id: StringName in GUARD_REGIONS:
		var paint := rig.get_part(id)
		var ellipse := _guard_ellipse(paint, GUARD_REGIONS[id])
		var local := (paint.to_local(cursor) - ellipse.position) / ellipse.size
		var nearest := paint.to_global(ellipse.position + local.limit_length() * ellipse.size)
		if nearest.distance_squared_to(cursor) <= 36.0:
			return nearest
	for side: StringName in EmberGuard.SIDES:
		var hip := rig.get_part(side + "_thigh").global_position
		var art := rig.leg_registration(side)
		var layer := rig.get_lower_leg(side).get_parent() as Node2D
		var knee := layer.to_global(rig.lower_leg_point(side, art.pivot_px))
		var foot := layer.to_global(rig.lower_leg_point(side, art.sole_px))
		var thigh := Geometry2D.get_closest_point_to_segment(cursor, hip, knee)
		var shin := Geometry2D.get_closest_point_to_segment(cursor, knee, foot)
		var axis := thigh if cursor.distance_squared_to(thigh) < cursor.distance_squared_to(shin) else shin
		var radius := absf(rig.scale.y) * 13.0
		if cursor.distance_to(axis) <= radius + 5.0:
			return axis + (cursor - axis).limit_length(radius)
	return Vector2.INF


static func spell_fraction(guard: EmberGuard, start: Vector2, end: Vector2,
		radius: float, height: float, depth: float, firearm := false) -> float:
	# A bullet's vertical aim can pass through a different part of the
	# silhouette from its muzzle height. Spells still travel in a floor lane.
	var span := Vector2(0, 1) if firearm else FLIGHT.depth_span(start, end, height, guard.global_position.y, depth)
	if span.x > span.y:
		return INF
	var entered := start.lerp(end, span.x)
	var departed := start.lerp(end, span.y)
	var first := INF
	for id: StringName in GUARD_REGIONS:
		var paint := guard.get_part(id)
		var ellipse := _guard_ellipse(paint, FACE if firearm and id == &"head" else GUARD_REGIONS[id])
		# Express the swept radius in the painted region's local coordinates.
		var scale := paint.global_transform.get_scale().abs()
		var expanded := ellipse.size + Vector2(radius, radius) / scale
		var a := (paint.to_local(entered) - ellipse.position) / expanded
		var b := (paint.to_local(departed) - ellipse.position) / expanded
		first = minf(first, circle_fraction(Vector2.ZERO, 1.0, a, b))
	if firearm and first > 0.0:
		first = minf(first, _legs_fraction(guard, start, end, radius))
	return lerpf(span.x, span.y, first) if is_finite(first) else INF


static func shield_fraction(guard: EmberGuard, start: Vector2, end: Vector2, radius: float) -> float:
	# Trace the raised heater shield itself, including its pointed lower half.
	# Use the actual painted transform even during the transition to one knee.
	var shield := guard.get_part(&"near_item")
	var rect := shield.get_rect().grow(radius / shield.global_transform.x.length())
	var a := (shield.to_local(start) - rect.position) / rect.size
	var b := (shield.to_local(end) - rect.position) / rect.size
	var rim := PackedVector2Array([Vector2(0.50, 0.01), Vector2(0.98, 0.12), Vector2(0.93, 0.52),
		Vector2(0.76, 0.79), Vector2(0.5, 0.99), Vector2(0.24, 0.79), Vector2(0.07, 0.52), Vector2(0.02, 0.12)])
	if Geometry2D.is_point_in_polygon(a, rim):
		return 0.0
	var first := INF
	for i in rim.size():
		var point = Geometry2D.segment_intersects_segment(a, b, rim[i-1], rim[i])
		if point != null:
			first = minf(first, a.distance_squared_to(point))
	return sqrt(first / a.distance_squared_to(b)) if first < INF and a != b else INF


static func _legs_fraction(guard: EmberGuard, start: Vector2, end: Vector2, radius: float) -> float:
	# Follow each thigh, shin and boot independently, including a lifted
	# foot or a knocked-down rig. Leave the gap between the legs open.
	var scale := guard.global_transform.y.length()
	var first := INF
	for side: StringName in EmberGuard.SIDES:
		var hip := guard.get_part(side + "_thigh").global_position
		# Skip mesh samples for shots wholly above or beyond the leg.
		var closest := Geometry2D.get_closest_point_to_segment(hip, start, end)
		if hip.distance_to(closest) > 75.0 * scale + radius:
			continue
		var art := guard.leg_registration(side)
		var layer := guard.get_lower_leg(side).get_parent() as Node2D
		var knee := layer.to_global(guard.lower_leg_point(side, art.pivot_px))
		var ankle := layer.to_global(guard.lower_leg_point(side, art.end_px))
		# Move off the tread to the middle of the boot in texture space.
		var inset := Vector2.UP * (6.0 / float(art.units_per_px))
		var heel := layer.to_global(guard.lower_leg_point(side, art.heel_px + inset))
		var toe := layer.to_global(guard.lower_leg_point(side, art.toe_px + inset))
		first = minf(first, _capsule_fraction(start, end, hip, knee, radius + 13.0 * scale))
		first = minf(first, _capsule_fraction(start, end, knee, ankle, radius + 10.0 * scale))
		first = minf(first, _capsule_fraction(start, end, heel, toe, radius + 6.5 * scale))
	return first


static func _capsule_fraction(start: Vector2, end: Vector2, a: Vector2, b: Vector2, radius: float) -> float:
	if a.is_equal_approx(b):
		return circle_fraction(a, radius, start, end)
	var axis := a.direction_to(b)
	var offset := axis.cross(start - a)
	var change := axis.cross(end - start)
	if absf(offset) <= radius or not is_zero_approx(change):
		var t := 0.0 if absf(offset) <= radius else (signf(offset) * radius - offset) / change
		if t >= 0.0 and t <= 1.0:
			var along := axis.dot(start.lerp(end, t) - a)
			if along >= 0.0 and along <= a.distance_to(b):
				return t
	return minf(circle_fraction(a, radius, start, end), circle_fraction(b, radius, start, end))


static func circle_fraction(center: Vector2, radius: float, start: Vector2, end: Vector2) -> float:
	var offset := start - center
	var outside := offset.length_squared() - radius * radius
	if outside <= 0.0:
		return 0.0
	var ray := end - start
	var length_squared := ray.length_squared()
	var along := -offset.dot(ray)
	var discriminant := along * along - length_squared * outside
	if length_squared <= 0.0 or along < 0.0 or discriminant < 0.0:
		return INF
	var fraction := (along - sqrt(discriminant)) / length_squared
	return fraction if fraction <= 1.0 else INF


static func _guard_ellipse(paint: Sprite2D, region: Vector4) -> Rect2:
	var canvas := paint.get_rect()
	return Rect2(canvas.position + canvas.size * Vector2(region.x, region.y),
		canvas.size * Vector2(region.z, region.w))


static func _normalized_segment(paint: Sprite2D, ellipse: Rect2,
		world: PackedVector2Array) -> PackedVector2Array:
	return PackedVector2Array([
		(paint.to_local(world[0]) - ellipse.position) / ellipse.size,
		(paint.to_local(world[1]) - ellipse.position) / ellipse.size,
	])
