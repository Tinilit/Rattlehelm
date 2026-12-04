extends Node2D

const ATLAS := preload("res://actors/ironpass/ironpass_atlas.png")
const ART := preload("res://actors/ironpass/ironpass_art.gd")
const GAIT := preload("res://actors/ironpass/gait_solver.gd")
const SCALE := 0.90
const OFFHAND_SWORD_ANGLE := 17.0
const ROTATING_PARTS := [
	&"torso", &"head", &"arm_screen_left", &"arm_screen_right",
	&"leg_screen_left", &"leg_screen_right",
]

static var _leather_sole := PackedVector2Array(GAIT.SOLE_OUTLINE)
static var _default_outlines: Dictionary[StringName, PackedVector2Array]

var _pivots: Dictionary[StringName, Node2D]
var _sprites: Dictionary[StringName, Sprite2D]
var _outline_overrides: Dictionary[StringName, PackedVector2Array]
var _helmet_pivot: Node2D
var _helmet_outline: PackedVector2Array
var _offhand_socket: Marker2D
var _offhand_sword: Node2D
var _offhand_retargeted := false


func _ready() -> void:
	position.y = -GAIT.FLOOR_Y * SCALE
	scale = Vector2.ONE * SCALE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if _default_outlines.is_empty():
		for id: StringName in ART.OUTLINES:
			_default_outlines[id] = PackedVector2Array(ART.OUTLINES[id])
		_default_outlines[&"leg_screen_left"] = _default_outlines[&"leg_screen_right"]

	# Tree order keeps the whole actor together in the room's Y sort.
	var torso := _make_pivot(&"torso", self)
	var sword_arm := _make_part(&"arm_screen_right", torso)
	_make_part(&"weapon", sword_arm)
	_make_part(&"grip_fingers", sword_arm)
	_make_part(&"leg_screen_right", torso)
	_make_part(&"leg_screen_left", torso)
	_add_art(&"torso", torso)
	_make_part(&"head", torso)
	var free_arm := _make_pivot(&"arm_screen_left", torso)
	_make_offhand(free_arm)
	_add_art(&"arm_screen_left", free_arm)
	_make_part(&"shield", torso)
	_mount_shield()
	show_offhand(&"")


func get_part(id: StringName) -> Sprite2D:
	return _sprites.get(id)


func part_ids() -> Array[StringName]:
	return _sprites.keys()


func pivot_for(id: StringName) -> Node2D:
	return _pivots.get(id)


func set_part_outline(id: StringName, outline: PackedVector2Array) -> void:
	if outline.is_empty():
		_outline_overrides.erase(id)
	else:
		_outline_overrides[id] = outline


func set_helmet_outline(pivot: Node2D, outline: PackedVector2Array) -> void:
	_helmet_pivot = pivot
	_helmet_outline = outline


func offhand_socket() -> Marker2D:
	return _offhand_socket


func offhand_sword_pivot() -> Node2D:
	return _offhand_sword


func show_offhand(equipment: StringName) -> void:
	get_part(&"shield").visible = equipment == &"shield"
	_offhand_sword.visible = equipment == &"sword"


func apply_pose(pose: Dictionary, fallen: bool, plant_rear_boot := false, offhand_strike := false) -> void:
	var torso := _pivots[&"torso"]
	if _offhand_retargeted:
		_reset_sword_mounts()
		if not offhand_strike:
			torso.move_child(_pivots[&"arm_screen_right"], 0)
	torso.position = pose.get(&"shift", Vector2.ZERO)
	for id: StringName in ROTATING_PARTS:
		_pivots[id].rotation_degrees = pose.get(id, 0.0)
	_place_leg(&"leg_screen_left", pose.get(&"left_base", Vector2.ZERO), pose.get(&"left_shift", Vector2.ZERO))
	_place_leg(&"leg_screen_right", pose.get(&"right_base", Vector2.ZERO), pose.get(&"right_shift", Vector2.ZERO))
	_mount_shield()

	var support := lowest_visible_point() if fallen else maxf(
		_bottom_of(_pivots[&"leg_screen_left"], _sole_outline(&"leg_screen_left")),
		_bottom_of(_pivots[&"leg_screen_right"], _sole_outline(&"leg_screen_right"))
	)
	torso.position.y += GAIT.FLOOR_Y - support - float(pose.get(&"height", 0.0))
	if plant_rear_boot:
		_plant_rear_boot(torso, pose.get(&"left_base", Vector2.ZERO))
	if offhand_strike:
		use_offhand_strike()


func use_offhand_strike() -> void:
	var torso := _pivots[&"torso"]
	var torso_inverse := torso.global_transform.affine_inverse()
	var primary := _pivots[&"weapon"]
	var sword_arm := _pivots[&"arm_screen_right"]
	var free_arm := _pivots[&"arm_screen_left"]
	var head := _pivots[&"head"]
	var strike := primary.global_transform
	var guard := _offhand_sword.global_transform
	var forward_shoulder := sword_arm.position
	var rear_shoulder := free_arm.position

	# Each complete arm is seated at its own distance from the shared grip.
	# The alternate shoulder seating keeps the hand attached without stretching the arm.
	_align_arm(free_arm, _offhand_socket.position, forward_shoulder, torso_inverse * strike.origin)
	_align_arm(sword_arm, primary.position, rear_shoulder, torso_inverse * guard.origin)
	_offhand_sword.global_transform = strike
	primary.global_transform = guard
	_pivots[&"grip_fingers"].global_transform = guard
	# The guard now occupies the near shoulder, above its opening in the torso art.
	if sword_arm.get_index() < head.get_index():
		torso.move_child(sword_arm, head.get_index())
	_offhand_retargeted = true


func _align_arm(arm: Node2D, palm_offset: Vector2, shoulder: Vector2, grip: Vector2) -> void:
	var angle := palm_offset.angle_to(grip - shoulder)
	arm.transform = Transform2D(angle, grip - palm_offset.rotated(angle))


func _reset_sword_mounts() -> void:
	for id: StringName in [&"arm_screen_left", &"arm_screen_right"]:
		_pivots[id].position = ART.PARTS[id][3]
	for id: StringName in [&"weapon", &"grip_fingers"]:
		_pivots[id].transform = Transform2D(0.0, ART.PARTS[id][3])
	_offhand_sword.transform = Transform2D(deg_to_rad(OFFHAND_SWORD_ANGLE), Vector2.ZERO)
	_offhand_retargeted = false


func lowest_visible_point() -> float:
	var bottom := -INF
	for id: StringName in _default_outlines:
		if _sprites[id].visible:
			bottom = maxf(bottom, _bottom(id))
	if _offhand_sword.visible:
		bottom = maxf(bottom, _bottom_of(_offhand_sword, _default_outlines[&"weapon"]))
	if is_instance_valid(_helmet_pivot) and _helmet_pivot.is_visible_in_tree():
		bottom = maxf(bottom, _bottom_of(_helmet_pivot, _helmet_outline))
	return bottom


func keep_above_floor(world_point: Vector2) -> void:
	var below := to_local(world_point).y - GAIT.FLOOR_Y
	_pivots[&"torso"].position.y -= maxf(0.0, below)


func _place_leg(id: StringName, rest_offset: Vector2, shift: Vector2) -> void:
	var rest: Vector2 = ART.PARTS[id][3]
	_pivots[id].position = rest + rest_offset + shift.limit_length(GAIT.HIP_SHIFT_LIMIT)


func _plant_rear_boot(torso: Node2D, rest_offset: Vector2) -> void:
	var rear_outline := _sole_outline(&"leg_screen_left")
	var leg := _pivots[&"leg_screen_left"]
	var clearance := GAIT.FLOOR_Y - _bottom_of(leg, rear_outline)
	if clearance <= 0.001:
		return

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
	for point: Vector2 in rear_outline:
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


func _part_outline(id: StringName) -> PackedVector2Array:
	return _outline_overrides.get(id, _default_outlines[id])


func _sole_outline(id: StringName) -> PackedVector2Array:
	return _outline_overrides.get(id, _leather_sole)


func _bottom(id: StringName) -> float:
	return _bottom_of(_pivots[id], _part_outline(id))


func _bottom_of(pivot: Node2D, outline: PackedVector2Array) -> float:
	var from_pivot := global_transform.affine_inverse() * pivot.global_transform
	var bottom := -INF
	for point: Vector2 in outline:
		bottom = maxf(bottom, (from_pivot * point).y)
	return bottom


func _make_offhand(free_arm: Node2D) -> void:
	_offhand_socket = Marker2D.new()
	_offhand_socket.name = &"OffHandSocket"
	_offhand_socket.position = ART.PARTS[&"shield"][3]
	free_arm.add_child(_offhand_socket)

	_offhand_sword = Node2D.new()
	_offhand_sword.name = &"Sword"
	_offhand_sword.rotation_degrees = OFFHAND_SWORD_ANGLE
	_offhand_socket.add_child(_offhand_sword)
	var sword := _art_sprite(&"weapon")
	sword.name = &"Weapon"
	_offhand_sword.add_child(sword)


func _mount_shield() -> void:
	# Draw above the head while inheriting the pose of the hand below it.
	var attachment := _pivots[&"arm_screen_left"].transform * _offhand_socket.transform
	attachment.x *= -ART.SHIELD_FRONT_SCALE
	_pivots[&"shield"].transform = attachment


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
	var sprite := _art_sprite(id)
	parent.add_child(sprite)
	_sprites[id] = sprite


func _art_sprite(id: StringName) -> Sprite2D:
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
	return sprite
