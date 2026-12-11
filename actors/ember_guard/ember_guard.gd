class_name EmberGuard
extends Node2D
## Bones own the pose and sockets. One sibling list owns paint order.

const ART := preload("res://actors/ember_guard/guard_art.gd")
const POSES := preload("res://actors/ember_guard/guard_stances.gd")
const POLISH := preload("res://actors/ember_guard/guard_polish_poses.gd")
const UPPER_ARM := 23.0
const FOREARM := 22.0
const HAND := 8.0
const LEG := Vector2(26.0, 25.0)
const KNEE_FLEXION_LIMIT := 135.0
const ELBOW_FLEXION_LIMIT := 150.0
const SIDES: Array[StringName] = [&"near", &"far"]
const LINKS := [
	[&"root", &"body"], [&"body", &"pelvis"], [&"pelvis", &"torso"],
	[&"torso", &"neck"], [&"neck", &"head"], [&"neck", &"scarf_tail"],
	[&"torso", &"near_upper_arm"], [&"near_upper_arm", &"near_forearm"], [&"near_forearm", &"near_hand"],
	[&"torso", &"far_upper_arm"], [&"far_upper_arm", &"far_forearm"], [&"far_forearm", &"far_hand"],
	[&"pelvis", &"near_thigh"], [&"near_thigh", &"near_shin"], [&"near_shin", &"near_foot"],
	[&"pelvis", &"far_thigh"], [&"far_thigh", &"far_shin"], [&"far_shin", &"far_foot"],
]
const DRAW_DEPTHS := {
	&"back_gear": 0, &"scarf_tail": 5, &"far_upper_arm": 10,
	&"far_thigh": 20, &"far_shin": 21, &"far_foot": 22,
	&"near_thigh": 30, &"near_shin": 31, &"near_foot": 32,
	&"pelvis": 40, &"torso": 50, &"belt": 55, &"neck": 60, &"head": 65, &"helmet": 66,
	&"far_forearm": 80, &"far_bracer": 81, &"far_hand": 82, &"near_upper_arm": 90, &"near_pauldron": 91,
	&"near_forearm": 100, &"near_bracer": 101, &"near_hand": 110,
	&"weapon": 120, &"near_fingers": 130, &"front_gear": 140,
}
const DETACHABLE: Array[StringName] = [&"belt", &"near_pauldron", &"near_bracer", &"far_bracer", &"scarf_tail"]

@export_range(0, 4) var starting_stance: int = 0
@export_range(0, 2) var starting_variant: int = 1
@export var show_ground_shadow: bool = false

@onready var _skeleton: Skeleton2D = $Skeleton
@onready var _paint: Node2D = $PaintedParts
@onready var _ground_shadow: Polygon2D = $GroundShadow
@onready var _weapon: Marker2D = $Skeleton/Root/Body/Pelvis/Torso/NearUpperArm/NearForearm/NearHand/WeaponSocket
@onready var _grip: Marker2D = _weapon.get_node(^"GripPoint")
@onready var _back_mount: Marker2D = $Skeleton/Root/Body/Pelvis/Torso/BackMount
@onready var _front_mount: Marker2D = $Skeleton/Root/Body/Pelvis/Torso/FrontMount
@onready var _helmet_mount: Marker2D = $Skeleton/Root/Body/Pelvis/Torso/Neck/Head/HelmetMount

var _bones: Dictionary[StringName, Bone2D] = {}
var _sprites: Dictionary[StringName, Sprite2D] = {}
var _attachments: Dictionary[StringName, RemoteTransform2D] = {}
var _swapped: Dictionary[StringName, Texture2D] = {}
var _depths: Dictionary = DRAW_DEPTHS.duplicate()
var _contacts: Array[Dictionary] = []
var _knees: Dictionary[StringName, float] = {}
var _pose: Dictionary = {}
var _variant_index: int
var _parts: Dictionary = ART.PARTS
var _profile_parts := ART.PARTS.merged(ART.PROFILE_PARTS, true)
var _leg := LEG
var _weight_center := Vector2.ZERO


func _ready() -> void:
	_ground_shadow.visible = show_ground_shadow
	for node: Node in _skeleton.find_children("*", "Bone2D", true, false):
		_bones[StringName(str(node.name).to_snake_case())] = node as Bone2D
	for id: StringName in ART.PARTS:
		_add_paint(id, _paint_driver(id))
	if starting_stance == 0:
		set_polish_variant(starting_variant)
	else:
		set_stance(starting_stance)


func stance_count() -> int:
	return POSES.STANCES.size()


func polish_variant_count() -> int:
	return POLISH.FITTINGS.size()


func diagnostic_pose_count() -> int:
	return POLISH.DIAGNOSTICS.size()


func knee_study_count() -> int:
	return POLISH.KNEE_STUDIES.size()


func set_stance(index: int) -> void:
	_variant_index = 0
	_set_pose(POSES.STANCES[clampi(index, 0, stance_count() - 1)], {})


func set_polish_variant(index: int) -> void:
	_variant_index = clampi(index, 0, polish_variant_count() - 1)
	var variant: Dictionary = POLISH.FITTINGS[_variant_index]
	_set_pose(variant, variant)


func set_diagnostic_pose(index: int) -> void:
	var variant: Dictionary = POLISH.FITTINGS[_variant_index]
	var selected := clampi(index, 0, diagnostic_pose_count() - 1)
	var pose := variant.merged(POLISH.DIAGNOSTICS[selected], true)
	pose[&"fit_standing_knees"] = selected == 0
	if selected != 0 and _variant_index != 1 and not pose.get(&"ground_on_art", false):
		# Transfer a Compact-authored study to another fitting without moving a planted sole.
		var rise := Vector2(0.0, (variant.pelvis as Vector2).y - (POLISH.FITTINGS[1].pelvis as Vector2).y)
		pose.pelvis += rise
		for side: StringName in SIDES:
			pose[_side_id(side, "grip")] += rise
			if not pose.get(_side_id(side, "planted"), true):
				pose[_side_id(side, "sole")] += rise * 0.5
	_set_pose(pose, variant)


func set_knee_study(index: int) -> void:
	_variant_index = 0
	var variant: Dictionary = POLISH.FITTINGS[0]
	var study: Dictionary = POLISH.KNEE_STUDIES[clampi(index, 0, knee_study_count() - 1)]
	_set_pose(variant.merged(study, true), variant)


func get_part(id: StringName) -> Sprite2D:
	return _sprites.get(id)


func module_spec(id: StringName) -> Dictionary:
	return (_parts.get(id, {}) as Dictionary).duplicate(true)


func set_part_texture(id: StringName, texture: Texture2D) -> bool:
	# A replacement shares the chosen module's pixel-space registration.
	var part := get_part(id)
	if part == null or not _parts.has(id) or texture == null or texture.get_size() != _parts[id].texture.get_size():
		return false
	_swapped[id] = texture
	part.texture = texture
	return true


func set_equipment_visible(id: StringName, equipped: bool) -> bool:
	if id not in DETACHABLE or not _sprites.has(id):
		return false
	_sprites[id].visible = equipped
	return true


func mount_equipment(slot: StringName, texture: Texture2D, pivot: Vector2, reference_scale: float = 1.0) -> bool:
	var socket: Marker2D
	match slot:
		&"back_gear": socket = _back_mount
		&"front_gear": socket = _front_mount
		&"helmet": socket = _helmet_mount
	if socket == null or reference_scale <= 0.0:
		return false
	if texture == null:
		if _sprites.has(slot):
			_sprites[slot].hide()
		return true
	if not _sprites.has(slot):
		_add_paint(slot, socket)
	var sprite := _sprites[slot]
	sprite.texture = texture
	sprite.offset = -pivot
	sprite.show()
	_fit_art(slot, 0.0, reference_scale)
	_sort_paint()
	return true


func set_layer(id: StringName, depth: int) -> bool:
	if not _sprites.has(id):
		return false
	_depths[id] = depth
	_sort_paint()
	return true


func set_silhouette(enabled: bool) -> void:
	for sprite: Sprite2D in _sprites.values():
		sprite.self_modulate = Color.BLACK if enabled else Color.WHITE


func _add_paint(id: StringName, driver: Node2D) -> void:
	var sprite := Sprite2D.new()
	sprite.name = id
	sprite.centered = false
	_paint.add_child(sprite)
	_sprites[id] = sprite
	var mount := RemoteTransform2D.new()
	mount.name = &"Paint_" + id
	driver.add_child(mount)
	mount.remote_path = mount.get_path_to(sprite)
	_attachments[id] = mount


func _paint_driver(id: StringName) -> Node2D:
	match id:
		&"weapon": return _grip
		&"near_fingers": return _bones[&"near_hand"]
		&"near_pauldron": return _bones[&"near_upper_arm"]
		&"near_bracer": return _bones[&"near_forearm"]
		&"far_bracer": return _bones[&"far_forearm"]
		&"belt": return _bones[&"pelvis"]
	return _bones[id]


func _register_view(profile: bool) -> void:
	_parts = _profile_parts if profile else ART.PARTS
	for id: StringName in _parts:
		var spec: Dictionary = _parts[id]
		var sprite := _sprites[id]
		var replacement: Texture2D = _swapped.get(id)
		sprite.texture = replacement if replacement != null and replacement.get_size() == spec.texture.get_size() else spec.texture
		sprite.offset = -spec.pivot_px


func _set_pose(pose: Dictionary, variant: Dictionary) -> void:
	_pose = pose
	_leg = LEG * float(variant.get(&"leg_scale", 1.0))
	_skeleton.transform = Transform2D.IDENTITY
	_register_view(bool(variant.get(&"profile", false)))
	_depths = DRAW_DEPTHS.duplicate()
	_depths.merge(pose.get(&"layers", {}), true)
	_contacts.clear()
	_knees.clear()

	var pelvis_turn := deg_to_rad(pose.pelvis_deg)
	var torso_turn := deg_to_rad(pose.torso_deg)
	var neck_turn := deg_to_rad(pose.neck_deg)
	var head_turn := deg_to_rad(pose.head_deg)
	var ankles: Dictionary[StringName, Vector2] = {}
	var hip_offsets: Dictionary[StringName, Vector2] = {}
	for side: StringName in SIDES:
		ankles[side] = _boot_target(_side_id(side, "foot"), pose[_side_id(side, "sole")],
			deg_to_rad(pose.get(_side_id(side, "foot_deg"), 0.0)))
		hip_offsets[side] = _socket_offset(&"pelvis", _side_id(side, "hip")).rotated(pelvis_turn)
	var pelvis: Vector2 = pose.pelvis
	if not pose.get(&"ground_on_art", false):
		pelvis = _fit_pelvis(pelvis, hip_offsets, ankles, pose)
	var waist := pelvis + _end_offset(&"pelvis").rotated(pelvis_turn)
	var collar := waist + _socket_offset(&"torso", &"neck").rotated(torso_turn)
	var skull := collar + _end_offset(&"neck").rotated(neck_turn)

	_set_bone(&"body", Vector2(pelvis.x, 0.0), 0.0)
	_set_module(&"pelvis", pelvis, pelvis_turn)
	_set_module(&"torso", waist, torso_turn)
	_set_module(&"neck", collar, neck_turn)
	_set_module(&"head", skull, head_turn)
	if _parts.has(&"belt"):
		_fit_art(&"belt", 0.0, _scale(&"belt"))
	if _parts.has(&"scarf_tail"):
		var knot := collar + _socket_offset(&"neck", &"scarf_tail").rotated(neck_turn)
		_set_module(&"scarf_tail", knot, neck_turn + deg_to_rad(pose.get(&"scarf_tail_deg", 0.0)))
	for side: StringName in SIDES:
		_place_leg(side, pelvis + hip_offsets[side], ankles[side], pose)
		_place_arm(side, waist, torso_turn, pose)

	var weapon_angle := deg_to_rad(pose.weapon_deg)
	_weapon.rotation = weapon_angle - _bone_rotation(&"near_hand")
	_fit_art(&"weapon", -_axis(&"weapon").angle(), _scale(&"weapon"))
	_weight_center = pelvis * 0.66 + waist * 0.24 + skull * 0.10
	_apply_body_roll(pelvis, pose)
	_sort_paint()


func _fit_pelvis(pelvis: Vector2, hips: Dictionary, ankles: Dictionary, pose: Dictionary) -> Vector2:
	var highest := -INF
	var lowest := INF
	var planted_stance := bool(pose.get(&"fit_standing_knees", false)) and not pose.has(&"target_near_knee_deg")
	for side: StringName in SIDES:
		if not pose.get(_side_id(side, "planted"), true):
			continue
		var hip: Vector2 = hips[side]
		var ankle: Vector2 = ankles[side]
		var dx := ankle.x - pelvis.x - hip.x
		var outer := _knee_span(10.0) if planted_stance else _leg.x + _leg.y - 0.04
		highest = maxf(highest, ankle.y - hip.y - sqrt(maxf(0.0, outer * outer - dx * dx)))
		if planted_stance:
			var inner := _knee_span(30.0)
			lowest = minf(lowest, ankle.y - hip.y - sqrt(maxf(0.0, inner * inner - dx * dx)))
	if pose.has(&"target_near_knee_deg"):
		var reach := _knee_span(float(pose.target_near_knee_deg))
		var hip: Vector2 = hips[&"near"]
		var ankle: Vector2 = ankles[&"near"]
		var dx := ankle.x - pelvis.x - hip.x
		pelvis.y = ankle.y - hip.y - sqrt(maxf(0.0, reach * reach - dx * dx))
	pelvis.y = clampf(pelvis.y, highest, maxf(highest, lowest))
	return pelvis


func _knee_span(degrees: float) -> float:
	return _span_at_flexion(_leg, degrees)


func _span_at_flexion(lengths: Vector2, degrees: float) -> float:
	return sqrt(lengths.length_squared() + 2.0 * lengths.x * lengths.y * cos(deg_to_rad(degrees)))


func _fit_chain(origin: Vector2, target: Vector2, lengths: Vector2, bend: float, limit: float) -> PackedVector2Array:
	var line := target - origin
	var direction := line.normalized() if line.length_squared() > 0.0001 else Vector2.DOWN
	var span := clampf(line.length(), _span_at_flexion(lengths, limit), lengths.x + lengths.y - 0.02)
	var along := (lengths.x * lengths.x - lengths.y * lengths.y + span * span) / (2.0 * span)
	var across := sqrt(maxf(0.0, lengths.x * lengths.x - along * along))
	var normal := Vector2(-direction.y, direction.x) * bend
	return PackedVector2Array([origin + direction * along + normal * across, origin + direction * span])


func _boot_target(id: StringName, sole: Vector2, pitch: float) -> Vector2:
	var spec: Dictionary = _parts[id]
	var scale_factor := _scale(id)
	var bottom := -INF
	for pixel: Vector2 in spec.sole_outline_px:
		bottom = maxf(bottom, (pixel - (spec.pivot_px as Vector2)).rotated(pitch).y * scale_factor)
	var center := ((spec.sole_px as Vector2) - (spec.pivot_px as Vector2)).rotated(pitch) * scale_factor
	return sole - Vector2(center.x, bottom)


func _place_leg(side: StringName, hip: Vector2, ankle: Vector2, pose: Dictionary) -> void:
	var thigh := _side_id(side, "thigh")
	var shin := _side_id(side, "shin")
	var foot := _side_id(side, "foot")
	var chain := _fit_chain(hip, ankle, _leg, pose.get(_side_id(side, "leg_bend"), -1.0), KNEE_FLEXION_LIMIT)
	_place_link(thigh, hip, chain[0], _leg.x)
	_place_link(shin, chain[0], chain[1], _leg.y)
	var pitch := deg_to_rad(pose.get(_side_id(side, "foot_deg"), 0.0))
	_set_module(foot, chain[1], pitch)
	_knees[side] = absf(rad_to_deg((chain[0] - hip).angle_to(chain[1] - chain[0])))
	var sole: Vector2 = pose[_side_id(side, "sole")]
	var spec: Dictionary = _parts[foot]
	var heel: Vector2 = spec.get(&"heel_px", spec.sole_outline_px.front())
	var toe: Vector2 = spec.get(&"toe_px", spec.sole_outline_px.back())
	var support := _painted_point(foot, spec.sole_px)
	for sample: Vector2 in spec.sole_outline_px:
		var edge := _painted_point(foot, sample)
		if edge.y > support.y + 0.001:
			support = edge
	var floor_y := float(pose.get(_side_id(side, "floor_y"), 0.0 if side == &"near" else -2.2))
	_contacts.append({&"side": side, &"point": sole + chain[1] - ankle, &"floor_y": floor_y,
		&"heel": _painted_point(foot, heel), &"toe": _painted_point(foot, toe),
		&"support_point": support,
		&"planted": pose.get(_side_id(side, "planted"), true)})


func _place_arm(side: StringName, waist: Vector2, turn: float, pose: Dictionary) -> void:
	var upper := _side_id(side, "upper_arm")
	var lower := _side_id(side, "forearm")
	var hand := _side_id(side, "hand")
	var shoulder := waist + _socket_offset(&"torso", _side_id(side, "shoulder")).rotated(turn)
	var hand_angle := deg_to_rad(pose[_side_id(side, "hand_deg")])
	if side == &"near":
		hand_angle = deg_to_rad(float(pose.weapon_deg) - float(_parts[hand].get(&"grip_axis_offset_deg", -81.8)))
	var hand_offset := Vector2.from_angle(hand_angle) * HAND
	var grip: Vector2 = pose[_side_id(side, "grip")]
	var chain := _fit_chain(shoulder, grip - hand_offset, Vector2(UPPER_ARM, FOREARM),
		pose.get(_side_id(side, "arm_bend"), 1.0), ELBOW_FLEXION_LIMIT)
	_place_link(upper, shoulder, chain[0], UPPER_ARM)
	_place_link(lower, chain[0], chain[1], FOREARM)
	_place_link(hand, chain[1], chain[1] + hand_offset, HAND)
	var bracer := _side_id(side, "bracer")
	if _parts.has(bracer):
		_fit_art(bracer, -_axis(lower).angle(), FOREARM / _axis(lower).length())
	if side == &"near":
		_fit_art(&"near_fingers", -_axis(hand).angle(), HAND / _axis(hand).length())
		if _parts.has(&"near_pauldron"):
			_fit_art(&"near_pauldron", -_axis(upper).angle(), UPPER_ARM / _axis(upper).length())


func _apply_body_roll(pivot: Vector2, pose: Dictionary) -> void:
	var roll := deg_to_rad(pose.get(&"body_roll_deg", 0.0))
	if is_zero_approx(roll) and not pose.get(&"ground_on_art", false):
		return
	var frame := Transform2D(roll, pivot - pivot.rotated(roll))
	if pose.get(&"ground_on_art", false):
		var lowest := -INF
		for id: StringName in [&"head", &"neck", &"torso", &"pelvis", &"near_foot", &"far_foot"]:
			var spec: Dictionary = _parts[id]
			for pixel: Vector2 in spec.get(&"contact_outline_px", [spec.pivot_px]):
				lowest = maxf(lowest, (frame * _painted_point(id, pixel)).y)
		frame.origin.y -= lowest
	_skeleton.transform = frame
	for id: StringName in _sprites:
		_sprites[id].global_transform = _attachments[id].global_transform
	for contact: Dictionary in _contacts:
		contact.point = frame * (contact.point as Vector2)
		contact.heel = frame * (contact.heel as Vector2)
		contact.toe = frame * (contact.toe as Vector2)
		contact.support_point = frame * (contact.support_point as Vector2)
		contact.floor_y = 0.0
	_weight_center = frame * _weight_center


func _side_id(side: StringName, suffix: String) -> StringName:
	return StringName(str(side) + "_" + suffix)


func _place_link(id: StringName, at: Vector2, end: Vector2, length: float) -> void:
	var axis := _axis(id)
	_set_bone(id, at, (end - at).angle())
	_fit_art(id, -axis.angle(), length / axis.length())
	_bones[id].set_length(length)
	_bones[id].set_bone_angle(0.0)


func _set_module(id: StringName, at: Vector2, rotation: float) -> void:
	_set_bone(id, at, rotation)
	_fit_art(id, 0.0, _scale(id))
	_bones[id].set_length(_end_offset(id).length())
	_bones[id].set_bone_angle(_axis(id).angle())


func _set_bone(id: StringName, at: Vector2, rotation: float) -> void:
	_bones[id].global_transform = global_transform * Transform2D(rotation, at)


func _bone_rotation(id: StringName) -> float:
	return (global_transform.affine_inverse() * _bones[id].global_transform).get_rotation()


func _fit_art(id: StringName, rotation: float, amount: float) -> void:
	var mount := _attachments[id]
	mount.rotation = rotation
	mount.scale = Vector2.ONE * amount
	_sprites[id].global_transform = mount.global_transform


func _painted_point(id: StringName, pixel: Vector2) -> Vector2:
	var sprite := _sprites[id]
	return sprite.transform * (sprite.offset + pixel)


func _axis(id: StringName) -> Vector2:
	var spec: Dictionary = _parts[id]
	return spec.end_px - spec.pivot_px


func _end_offset(id: StringName) -> Vector2:
	return _axis(id) * _scale(id)


func _socket_offset(id: StringName, name: StringName) -> Vector2:
	var spec: Dictionary = _parts[id]
	var point: Vector2 = spec.sockets_px[name]
	return (point - (spec.pivot_px as Vector2)) * _scale(id)


func _scale(id: StringName) -> float:
	return _parts[id].units_per_px


func _sort_paint() -> void:
	var ids := _sprites.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		if _depths[a] == _depths[b]:
			return DRAW_DEPTHS[a] < DRAW_DEPTHS[b]
		return _depths[a] < _depths[b]
	)
	for index: int in ids.size():
		_paint.move_child(_sprites[ids[index]], index)


func diagnostics() -> Dictionary:
	var joints: Dictionary[StringName, Vector2] = {}
	var layers: Array[Dictionary] = []
	var bounds := Rect2()
	for id: StringName in _bones:
		joints[id] = to_local(_bones[id].global_position)
	for child: Node in _paint.get_children():
		var sprite := child as Sprite2D
		if not sprite.visible:
			continue
		var extent := sprite.transform * sprite.get_rect()
		bounds = extent if layers.is_empty() else bounds.merge(extent)
		layers.append({&"id": sprite.name, &"z": _depths[sprite.name], &"position": sprite.position})
	var grip := to_local(_grip.global_position)
	return {
		&"name": _pose.name, &"reason": _pose.reason, &"support": _pose.support,
		&"variant": POLISH.FITTINGS[_variant_index].name, &"knees": _knees.duplicate(), &"legs": _leg,
		&"joints": joints, &"bones": LINKS, &"layers": layers, &"contacts": _contacts.duplicate(true),
		&"sockets": {&"weapon": _sprites[&"weapon"].position, &"grip": grip,
			&"back": to_local(_back_mount.global_position), &"front": to_local(_front_mount.global_position),
			&"helmet": to_local(_helmet_mount.global_position)},
		&"weight_center": _weight_center, &"floor_y": 0.0, &"art_bounds": bounds,
	}
