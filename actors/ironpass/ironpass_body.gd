extends Node2D

const ATLAS := preload("res://actors/ironpass/ironpass_atlas.png")
const ART := preload("res://actors/ironpass/ironpass_art.gd")
const GAIT := preload("res://actors/ironpass/gait_solver.gd")
const SCALE := 0.90
const ROTATING_PARTS := [
	&"torso", &"head", &"arm_screen_left", &"arm_screen_right",
	&"leg_screen_left", &"leg_screen_right",
]

var _pivots: Dictionary[StringName, Node2D]
var _sprites: Dictionary[StringName, Sprite2D]


func _ready() -> void:
	position.y = -GAIT.FLOOR_Y * SCALE
	scale = Vector2.ONE * SCALE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	# Tree order keeps the whole actor together in the room's Y sort.
	var torso := _make_pivot(&"torso", self)
	var sword_arm := _make_part(&"arm_screen_right", torso)
	_make_part(&"weapon", sword_arm)
	_make_part(&"grip_fingers", sword_arm)
	_make_part(&"leg_screen_right", torso)
	_make_part(&"leg_screen_left", torso)
	_add_art(&"torso", torso)
	var free_arm := _make_part(&"arm_screen_left", torso)
	_make_part(&"shield", free_arm)
	get_part(&"shield").hide()
	_make_part(&"head", torso)


func get_part(id: StringName) -> Sprite2D:
	return _sprites.get(id)


func part_ids() -> Array[StringName]:
	return _sprites.keys()


func pivot_for(id: StringName) -> Node2D:
	return _pivots.get(id)


func apply_pose(pose: Dictionary, fallen: bool, plant_rear_boot := false) -> void:
	var torso := _pivots[&"torso"]
	torso.position = pose.get(&"shift", Vector2.ZERO)
	for id: StringName in ROTATING_PARTS:
		_pivots[id].rotation_degrees = pose.get(id, 0.0)
	_place_leg(&"leg_screen_left", pose.get(&"left_base", Vector2.ZERO), pose.get(&"left_shift", Vector2.ZERO))
	_place_leg(&"leg_screen_right", pose.get(&"right_base", Vector2.ZERO), pose.get(&"right_shift", Vector2.ZERO))

	var support := lowest_visible_point() if fallen else maxf(
		_bottom(&"leg_screen_left", GAIT.SOLE_OUTLINE), _bottom(&"leg_screen_right", GAIT.SOLE_OUTLINE)
	)
	torso.position.y += GAIT.FLOOR_Y - support - float(pose.get(&"height", 0.0))
	if plant_rear_boot:
		_plant_rear_boot(torso, pose.get(&"left_base", Vector2.ZERO))


func lowest_visible_point() -> float:
	var bottom := _bottom(&"leg_screen_left", GAIT.SOLE_OUTLINE)
	for id: StringName in ART.OUTLINES:
		if _sprites[id].visible:
			bottom = maxf(bottom, _bottom(id, ART.OUTLINES[id]))
	return bottom


func keep_above_floor(world_point: Vector2) -> void:
	var below := to_local(world_point).y - GAIT.FLOOR_Y
	_pivots[&"torso"].position.y -= maxf(0.0, below)


func _place_leg(id: StringName, rest_offset: Vector2, shift: Vector2) -> void:
	var rest: Vector2 = ART.PARTS[id][3]
	_pivots[id].position = rest + rest_offset + shift.limit_length(GAIT.HIP_SHIFT_LIMIT)


func _plant_rear_boot(torso: Node2D, rest_offset: Vector2) -> void:
	var clearance := GAIT.FLOOR_Y - _bottom(&"leg_screen_left", GAIT.SOLE_OUTLINE)
	if clearance <= 0.001:
		return

	var leg := _pivots[&"leg_screen_left"]
	var down := Vector2.DOWN.rotated(-torso.rotation)
	var hip := GAIT.LEFT_HIP + rest_offset
	var shift := leg.position - hip
	var vertical := shift.dot(down)
	var sideways := shift - down * vertical
	var available := sqrt(maxf(0.0, GAIT.HIP_SHIFT_LIMIT ** 2 - sideways.length_squared()))
	var descent := minf(clearance, maxf(0.0, available - vertical))
	# Keep the torso and blade on their authored path while lowering the rear hip.
	leg.position += down * descent
	if clearance - descent <= 0.001:
		return

	# Use the smallest whole-boot turn that brings an opaque toe or heel to the floor.
	var height := GAIT.FLOOR_Y - (torso.transform * leg.position).y
	var angle := torso.rotation + leg.rotation
	var turn := INF
	for point: Vector2 in GAIT.SOLE_OUTLINE:
		var radius := point.length()
		if absf(height) > radius:
			continue
		var contact := asin(height / radius)
		for target: float in [contact - point.angle(), PI - contact - point.angle()]:
			var candidate := angle_difference(angle, target)
			if absf(candidate) < absf(turn):
				turn = candidate
	if is_finite(turn):
		leg.rotation += turn


func _bottom(id: StringName, outline: Array) -> float:
	var from_pivot := global_transform.affine_inverse() * _pivots[id].global_transform
	var bottom := -INF
	for point: Vector2 in outline:
		bottom = maxf(bottom, (from_pivot * point).y)
	return bottom


func _make_part(id: StringName, parent: Node2D) -> Node2D:
	var pivot := _make_pivot(id, parent)
	_add_art(id, pivot)
	return pivot


func _make_pivot(id: StringName, parent: Node2D) -> Node2D:
	var pivot := Node2D.new()
	pivot.name = id
	pivot.position = ART.PARTS[id][3]
	parent.add_child(pivot)
	_pivots[id] = pivot
	return pivot


func _add_art(id: StringName, parent: Node2D) -> void:
	var calibration: Array = ART.PARTS[id]
	var art := AtlasTexture.new()
	art.atlas = ATLAS
	art.region = calibration[0]
	art.filter_clip = true
	var sprite := Sprite2D.new()
	sprite.name = &"Art"
	sprite.texture = art
	sprite.centered = false
	sprite.position = -(calibration[2] as Vector2)
	sprite.scale = (calibration[1] as Vector2) / art.region.size
	parent.add_child(sprite)
	_sprites[id] = sprite
