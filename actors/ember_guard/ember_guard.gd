class_name EmberGuard
extends Node2D
## A static cutout rig. Bones own the pose and sockets. One sibling list owns paint order.

const ART := preload("res://actors/ember_guard/guard_art.gd")
const POSES := preload("res://actors/ember_guard/guard_stances.gd")
const UPPER_ARM := 23.0
const FOREARM := 22.0
const HAND := 8.0
const THIGH := 26.0
const SHIN := 25.0
const LINKS := [
	[&"root", &"body"], [&"body", &"pelvis"], [&"pelvis", &"torso"],
	[&"torso", &"neck"], [&"neck", &"head"],
	[&"torso", &"near_upper_arm"], [&"near_upper_arm", &"near_forearm"], [&"near_forearm", &"near_hand"],
	[&"torso", &"far_upper_arm"], [&"far_upper_arm", &"far_forearm"], [&"far_forearm", &"far_hand"],
	[&"pelvis", &"near_thigh"], [&"near_thigh", &"near_shin"], [&"near_shin", &"near_foot"],
	[&"pelvis", &"far_thigh"], [&"far_thigh", &"far_shin"], [&"far_shin", &"far_foot"],
]
const DRAW_DEPTHS := {
	&"far_upper_arm": 10, &"far_forearm": 11, &"far_hand": 12,
	&"far_thigh": 20, &"far_shin": 21, &"far_foot": 22,
	&"near_thigh": 25, &"near_shin": 26, &"near_foot": 27,
	&"torso": 35, &"pelvis": 37, &"neck": 40, &"head": 45,
	&"near_upper_arm": 50, &"near_forearm": 51, &"near_hand": 52,
	&"weapon": 55, &"near_fingers": 57,
}

@export_range(0, 4) var starting_stance: int = 0

@onready var _skeleton: Skeleton2D = $Skeleton
@onready var _paint: Node2D = $PaintedParts
@onready var _weapon: Marker2D = $Skeleton/Root/Body/Pelvis/Torso/NearUpperArm/NearForearm/NearHand/WeaponSocket
@onready var _back_mount: Marker2D = $Skeleton/Root/Body/Pelvis/Torso/BackMount
@onready var _front_mount: Marker2D = $Skeleton/Root/Body/Pelvis/Torso/FrontMount

var _bones: Dictionary[StringName, Bone2D] = {}
var _sprites: Dictionary[StringName, Sprite2D] = {}
var _attachments: Dictionary[StringName, RemoteTransform2D] = {}
var _depths: Dictionary = DRAW_DEPTHS.duplicate()
var _contacts: Array[Dictionary] = []
var _stance_index: int
var _weight_center := Vector2.ZERO


func _ready() -> void:
	for bone: Node in _skeleton.find_children("*", "Bone2D", true, false):
		var joint := bone as Bone2D
		_bones[StringName(str(joint.name).to_snake_case())] = joint
		joint.set_autocalculate_length_and_angle(false)
	for id: StringName in ART.PARTS:
		var sprite := Sprite2D.new()
		var spec: Dictionary = ART.PARTS[id]
		sprite.name = id
		sprite.centered = false
		sprite.offset = -spec.pivot_px
		sprite.texture = spec.texture
		_paint.add_child(sprite)
		_sprites[id] = sprite
		var mount := RemoteTransform2D.new()
		mount.name = &"Paint_" + id
		var driver: Node2D = _weapon if id == &"weapon" else _bones[&"near_hand" if id == &"near_fingers" else id]
		driver.add_child(mount)
		mount.remote_path = mount.get_path_to(sprite)
		_attachments[id] = mount
	set_stance(starting_stance)


func stance_count() -> int:
	return POSES.STANCES.size()


func get_part(id: StringName) -> Sprite2D:
	return _sprites.get(id)


func set_part_texture(id: StringName, texture: Texture2D) -> bool:
	# A replacement shares the original module's pixel-space registration.
	var part := get_part(id)
	if part == null or texture == null or texture.get_size() != ART.PARTS[id].texture.get_size():
		return false
	part.texture = texture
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


func set_stance(index: int) -> void:
	_stance_index = clampi(index, 0, stance_count() - 1)
	var pose: Dictionary = POSES.STANCES[_stance_index]
	_depths = DRAW_DEPTHS.duplicate()
	_depths.merge(pose.get(&"layers", {}), true)
	_contacts.clear()

	var pelvis_turn := deg_to_rad(pose.pelvis_deg)
	var torso_turn := deg_to_rad(pose.torso_deg)
	var neck_turn := deg_to_rad(pose.neck_deg)
	var head_turn := deg_to_rad(pose.head_deg)
	var near_boot := _boot_target(&"near_foot", pose.near_sole, deg_to_rad(pose.get(&"near_foot_deg", 0.0)))
	var far_boot := _boot_target(&"far_foot", pose.far_sole, deg_to_rad(pose.get(&"far_foot_deg", 0.0)))
	var pelvis: Vector2 = pose.pelvis
	# Move the body slightly if a target would force a knee past full extension.
	pelvis = _reachable_pelvis(pelvis, _socket_offset(&"pelvis", &"near_hip").rotated(pelvis_turn), near_boot)
	pelvis = _reachable_pelvis(pelvis, _socket_offset(&"pelvis", &"far_hip").rotated(pelvis_turn), far_boot)
	var waist := pelvis + _end_offset(&"pelvis").rotated(pelvis_turn)
	var collar := waist + _socket_offset(&"torso", &"neck").rotated(torso_turn)
	var skull := collar + _end_offset(&"neck").rotated(neck_turn)

	_set_bone(&"body", Vector2(pelvis.x, 0.0), 0.0)
	_set_module(&"pelvis", pelvis, pelvis_turn)
	_set_module(&"torso", waist, torso_turn)
	_set_module(&"neck", collar, neck_turn)
	_set_module(&"head", skull, head_turn)
	_place_leg(&"near", pelvis, pelvis_turn, near_boot, pose)
	_place_leg(&"far", pelvis, pelvis_turn, far_boot, pose)
	_place_arm(&"near", waist, torso_turn, pose)
	_place_arm(&"far", waist, torso_turn, pose)

	var weapon_angle := deg_to_rad(pose.weapon_deg)
	_weapon.rotation = weapon_angle - _bone_rotation(&"near_hand")
	var weapon_axis := _axis(&"weapon")
	_fit_art(&"weapon", -weapon_axis.angle(), _scale(&"weapon"))
	_weight_center = pelvis * 0.66 + waist * 0.24 + skull * 0.10
	_sort_paint()


func _fit_chain(origin: Vector2, target: Vector2, a: float, b: float, bend: float) -> PackedVector2Array:
	var line := target - origin
	var direction := line.normalized() if line.length_squared() > 0.0001 else Vector2.DOWN
	var span := clampf(line.length(), absf(a - b) + 0.1, a + b - 0.02)
	var along := (a * a - b * b + span * span) / (2.0 * span)
	var across := sqrt(maxf(0.0, a * a - along * along))
	var normal := Vector2(-direction.y, direction.x) * bend
	return PackedVector2Array([origin + direction * along + normal * across, origin + direction * span])


func _reachable_pelvis(pelvis: Vector2, hip_offset: Vector2, ankle: Vector2) -> Vector2:
	const REACH := THIGH + SHIN - 0.2
	var horizontal := ankle.x - (pelvis.x + hip_offset.x)
	var drop := sqrt(maxf(0.0, REACH * REACH - horizontal * horizontal))
	return Vector2(pelvis.x, maxf(pelvis.y, ankle.y - drop - hip_offset.y))


func _boot_target(id: StringName, sole: Vector2, pitch: float) -> Vector2:
	var spec: Dictionary = ART.PARTS[id]
	var scale_factor := _scale(id)
	var bottom := -INF
	for pixel: Vector2 in spec.sole_outline_px:
		bottom = maxf(bottom, (pixel - (spec.pivot_px as Vector2)).rotated(pitch).y * scale_factor)
	var center := ((spec.sole_px as Vector2) - (spec.pivot_px as Vector2)).rotated(pitch) * scale_factor
	return sole - Vector2(center.x, bottom)


func _place_leg(side: StringName, pelvis: Vector2, turn: float, ankle: Vector2, pose: Dictionary) -> void:
	var key := str(side)
	var thigh := StringName(key + "_thigh")
	var shin := StringName(key + "_shin")
	var foot := StringName(key + "_foot")
	var hip := pelvis + _socket_offset(&"pelvis", StringName(key + "_hip")).rotated(turn)
	var chain := _fit_chain(hip, ankle, THIGH, SHIN, -1.0)
	_place_link(thigh, hip, chain[0], THIGH)
	_place_link(shin, chain[0], chain[1], SHIN)
	var pitch := deg_to_rad(pose.get(StringName(key + "_foot_deg"), 0.0))
	_set_module(foot, chain[1], pitch)
	var sole: Vector2 = pose[StringName(key + "_sole")]
	_contacts.append({&"side": side, &"point": sole + chain[1] - ankle, &"planted": true})


func _place_arm(side: StringName, waist: Vector2, turn: float, pose: Dictionary) -> void:
	var key := str(side)
	var upper := StringName(key + "_upper_arm")
	var lower := StringName(key + "_forearm")
	var hand := StringName(key + "_hand")
	var shoulder := waist + _socket_offset(&"torso", StringName(key + "_shoulder")).rotated(turn)
	var hand_angle := deg_to_rad(pose[StringName(key + "_hand_deg")])
	var hand_offset := Vector2.from_angle(hand_angle) * HAND
	var grip: Vector2 = pose[StringName(key + "_grip")]
	var chain := _fit_chain(shoulder, grip - hand_offset, UPPER_ARM, FOREARM, 1.0)
	_place_link(upper, shoulder, chain[0], UPPER_ARM)
	_place_link(lower, chain[0], chain[1], FOREARM)
	_place_link(hand, chain[1], chain[1] + hand_offset, HAND)
	if side == &"near":
		var axis := _axis(hand)
		_fit_art(&"near_fingers", -axis.angle(), HAND / axis.length())


func _place_link(id: StringName, at: Vector2, end: Vector2, length: float) -> void:
	var axis := _axis(id)
	var rotation := (end - at).angle()
	_set_bone(id, at, rotation)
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


func _axis(id: StringName) -> Vector2:
	var spec: Dictionary = ART.PARTS[id]
	return spec.end_px - spec.pivot_px


func _end_offset(id: StringName) -> Vector2:
	return _axis(id) * _scale(id)


func _socket_offset(id: StringName, name: StringName) -> Vector2:
	var spec: Dictionary = ART.PARTS[id]
	var point: Vector2 = spec.sockets_px[name]
	return (point - (spec.pivot_px as Vector2)) * _scale(id)


func _scale(id: StringName) -> float:
	return ART.PARTS[id].units_per_px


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
		var extent := sprite.transform * sprite.get_rect()
		bounds = extent if layers.is_empty() else bounds.merge(extent)
		layers.append({&"id": sprite.name, &"z": _depths[sprite.name], &"position": sprite.position})
	var pose: Dictionary = POSES.STANCES[_stance_index]
	var grip := to_local(_weapon.global_position)
	return {
		&"name": pose.name, &"reason": pose.reason, &"support": pose.support,
		&"joints": joints, &"bones": LINKS, &"layers": layers, &"contacts": _contacts.duplicate(true),
		&"sockets": {&"weapon": _sprites[&"weapon"].position, &"grip": grip,
			&"back": to_local(_back_mount.global_position), &"front": to_local(_front_mount.global_position)},
		&"weight_center": _weight_center, &"floor_y": 0.0, &"art_bounds": bounds,
	}
