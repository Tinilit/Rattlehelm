extends Node2D
## Snapshot the painted pose once. A portal slot can return to play while
## the old costume is still tumbling, even with a different face and scale.

const Toss := preload("res://game/execution_remains.gd").Toss
const REST := 1.35
const FADE := 0.22
# Landing offsets in the direction of the blast, and upward speed. Heavy
# pieces fall first. The hands travel with the arms, the weapons separately.
const THROWS := {
	&"body": Vector3(42, 9, 165), &"head": Vector3(153, -16, 336),
	&"near_arm": Vector3(217, 23, 301), &"far_arm": Vector3(-91, -27, 333),
	&"near_leg": Vector3(-34, 36, 252), &"far_leg": Vector3(90, -44, 244),
	&"near_item": Vector3(122, 44, 186), &"far_item": Vector3(-151, 8, 215),
}

var settled := false
var _pieces: Array[Toss] = []
var _time := 0.0
var _rest := 0.0


func launch(rig: EmberGuard, origin: Vector2, bounds: Rect2) -> void:
	position = rig.position
	y_sort_enabled = true
	var side := signf(position.x - origin.x)
	if side == 0.0:
		side = -signf(rig.transform.x.x)
	var layers := {}
	# The live order also accounts for crossing the arms or changing facing.
	for source: Node2D in rig.get_node(^"PaintedParts").get_children():
		if not source.visible or source.texture == null:
			continue
		var group := _group(source.name)
		if not layers.has(group):
			layers[group] = []
		layers[group].append(source)
	for group: StringName in layers:
		_throw(rig, group, layers[group], bounds, side)
	reset_physics_interpolation()


func _group(id: StringName) -> StringName:
	match id:
		&"head", &"beard", &"moustache", &"helmet", &"helmet_rear", &"hair_front", &"hair_rear":
			return &"head"
		&"near_item", &"far_item":
			return id
		&"near_thigh", &"near_lower_leg":
			return &"near_leg"
		&"far_thigh", &"far_lower_leg":
			return &"far_leg"
	if id.begins_with("near_"):
		return &"near_arm"
	if id.begins_with("far_"):
		return &"far_arm"
	return &"body"


func _rest_angle(rig: EmberGuard, group: StringName, side: float) -> float:
	var axis: Vector2
	if group == &"head":
		return side * 1.18
	if group == &"body":
		axis = rig.get_part(&"torso").global_transform.y
	elif group.ends_with("_item"):
		var item := rig.get_part(group)
		var size := item.get_rect().size
		axis = item.global_transform.y if size.y > size.x else item.global_transform.x
	else:
		var near := group.begins_with("near_")
		if group.ends_with("_arm"):
			axis = rig.get_part(&"near_hand" if near else &"far_hand").global_position \
				- rig.get_part(&"near_upper_arm" if near else &"far_upper_arm").global_position
		else:
			var boot := rig.get_lower_leg(&"near" if near else &"far")
			var hip := rig.get_part(&"near_thigh" if near else &"far_thigh").global_position
			axis = rig.to_global(boot.painted_bounds().get_center()) - hip
	return wrapf(-axis.angle(), -PI * 0.5, PI * 0.5)


func _throw(rig: EmberGuard, group: StringName, layers: Array, bounds: Rect2, side: float) -> void:
	var impulse: Vector3 = THROWS[group]
	var direction := signf(impulse.x) * side
	# Vary a crowd's trajectories without consuming gameplay random rolls.
	var scatter := sin(position.x * 0.075 + position.y * 0.093 + impulse.x)
	var angle := _rest_angle(rig, group, direction)
	if not group.ends_with("_item"):
		angle += scatter * 0.22
	# In the resting orientation, measure the painted cluster to find its
	# support point and centre of rotation, including a bent knee or elbow.
	var frame := Transform2D(angle, Vector2.ZERO) * global_transform.affine_inverse()
	var extent := Rect2()
	for source: Node2D in layers:
		var local := frame * source.global_transform
		var part: Rect2
		if source is Sprite2D:
			# Rounded silhouettes have transparent corners. Project an ellipse
			# so a tilted head or elbow actually comes to rest on the ground.
			var rect: Rect2 = source.get_rect()
			var x := local.x * rect.size.x
			var y := local.y * rect.size.y
			var size := Vector2(Vector2(x.x, y.x).length(), Vector2(x.y, y.y).length())
			part = Rect2(local * rect.get_center() - size * 0.5, size)
		else:
			var vertices: PackedVector2Array = local * source.polygon
			part = Rect2(vertices[0], Vector2.ZERO)
			for point in vertices:
				part = part.expand(point)
		extent = extent.merge(part) if extent.has_area() else part
	var center := extent.get_center().rotated(-angle)
	var half := extent.size * 0.5
	var end := Vector2(impulse.x * side * (1.0 + scatter * 0.15), impulse.y + scatter * 11.0)
	var margin := minf(half.x, bounds.size.x * 0.5)
	var left := bounds.position.x + margin - position.x
	var right := bounds.end.x - margin - position.x
	if end.x < left or end.x > right:
		end.x = clampf(2.0 * clampf(end.x, left, right) - end.x, left, right)
	end.y = clampf(position.y + end.y, bounds.position.y, bounds.end.y - 1.0) - position.y
	var piece := Toss.new()
	piece.name = group
	add_child(piece)
	_pieces.append(piece)
	var spin := PI if group == &"body" else TAU
	piece.launch(center, end, impulse.z + 35.0 * scatter, half.y * 0.87, angle + direction * spin, half.x * 0.76)
	for source: Node2D in layers:
		var copy := _freeze(source)
		piece.paint.add_child(copy)
		copy.global_transform = source.global_transform


func _freeze(source: Node2D) -> Node2D:
	if source is Sprite2D:
		# Only copy the rendered fields. Duplicating entire hand subtrees for
		# several simultaneous kills would also copy their interaction props.
		var sprite := Sprite2D.new()
		sprite.name = source.name
		sprite.texture = source.texture
		sprite.centered = source.centered
		sprite.offset = source.offset
		sprite.self_modulate = source.self_modulate
		sprite.material = source.material
		sprite.use_parent_material = source.use_parent_material
		# The live grip shader samples the torso, now a separate piece.
		if sprite.material is ShaderMaterial and sprite.material.shader == EmberGuard.TWO_HANDED_GRIP_OCCLUSION:
			sprite.material = null
			sprite.use_parent_material = true
		return sprite
	# Shin vertices are streamed into the rig's mesh on every stride. Snapshot
	# the current bend, sharing just the texture and immutable registration.
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = source.polygon
	arrays[Mesh.ARRAY_INDEX] = source.indices
	arrays[Mesh.ARRAY_TEX_UV] = source.normalized_uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	var boot := MeshInstance2D.new()
	boot.name = source.name
	boot.mesh = mesh
	boot.texture = source.texture
	boot.use_parent_material = true
	return boot


func advance(delta: float) -> bool:
	if not settled:
		_time += delta
		settled = true
		for piece in _pieces:
			settled = piece.sample(_time) and settled
		return false
	_rest += delta
	if _rest > REST:
		modulate.a = 1.0 - smoothstep(REST, REST + FADE, _rest)
	return _rest >= REST + FADE
