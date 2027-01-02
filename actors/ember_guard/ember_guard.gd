class_name EmberGuard
extends Node2D
## Bones own the pose and sockets. One sibling list owns paint order.

signal mana_multiplier_changed(previous: int)
signal body_changed

const ART := preload("res://actors/ember_guard/guard_art.gd")
const PAINT_EDGES := preload("res://actors/ember_guard/guard_paint_edges.gd")
const UNDEAD := preload("res://actors/undead/undead_rig.gd")
const SMITH := preload("res://actors/ember_guard/smith_rig.gd")
const SMITH_HANDS := preload("res://actors/ember_guard/smith_hands.gd")
const GORGET := preload("res://actors/ember_guard/art/center/gorget.svg")
const POSES := preload("res://actors/ember_guard/guard_stances.gd")
const POLISH := preload("res://actors/ember_guard/guard_polish_poses.gd")
const GRIP_ART := preload("res://actors/ember_guard/guard_grip_art.gd")
const TWO_HANDED := preload("res://actors/ember_guard/guard_two_handed.gd")
const PISTOL := preload("res://actors/ember_guard/guard_pistol.gd")
const DRINK := preload("res://actors/ember_guard/guard_drink.gd")
const STAKE := preload("res://actors/ember_guard/guard_stake.gd")
const CRAFT := preload("res://actors/ember_guard/guard_craft.gd")
const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const TWO_HANDED_GRIP_OCCLUSION := preload("res://actors/ember_guard/art/center/two-handed-grip-occlusion.gdshader")
const FAR_GRIP_OVERLAYS: Array[StringName] = [&"far_fingers", &"far_thumb"]
const GRIP_POSES := preload("res://actors/ember_guard/guard_grip_poses.gd")
const LOWER_LEG_PAINT := preload("res://actors/ember_guard/guard_lower_leg.gd")
const LEG_EQUIPMENT := preload("res://actors/ember_guard/guard_leg_equipment.gd")
const HEAD_EQUIPMENT := preload("res://actors/ember_guard/guard_head_equipment.gd")
const FACIAL_HAIR := preload("res://actors/ember_guard/guard_facial_hair.gd")
const ARMOR_EQUIPMENT := preload("res://actors/ember_guard/guard_armor_equipment.gd")
const WAIST_ARMOR := ARMOR_EQUIPMENT.WAIST
const HELMET_EQUIPMENT := preload("res://actors/ember_guard/guard_helmet_equipment.gd")
const UPPER_ARM := 23.0
const FOREARM := 22.0
const HAND := 8.0
const LEG := Vector2(26.0, 25.0)
const KNEE_FLEXION_LIMIT := 135.0
const ELBOW_FLEXION_LIMIT := 150.0
const SUPPORT_ROCK_LIMIT := 18.0
const SIDES: Array[StringName] = [&"near", &"far"]
const ANATOMICAL_HANDS := {&"near": &"right", &"far": &"left"}
const GRIP_STYLE := &"weapon_grip"
const RITUAL_STAFF := &"ritual_staff"
const RUBY_STAFF := &"ruby_staff"
const CRYSTAL_STAFF := &"crystal_staff"
const EMERALD_STAFF := &"emerald_staff"
const SHIELD_ARMOR := 20
const SHIELD_BLOCK := 30
const SET_ARMOR := 5
const EMBER_GUARD_ONLY := [&"leather", &"chainmail", &"plate"]
# Percentage points per piece, in torso / legs / helmet order.
const ARMOR_PROTECTION := {
	&"ember_guard": Vector3i(0, 0, 2),
	&"leather": Vector3i(10, 3, 3),
	&"grove": Vector3i(13, 4, 4),
	&"bone": Vector3i(17, 5, 5),
	&"hauberk": Vector3i(18, 6, 6),
	&"chainmail": Vector3i(20, 6, 6),
	&"scale": Vector3i(22, 6, 6),
	&"frostfang": Vector3i(23, 7, 7),
	&"blacksteel": Vector3i(26, 8, 8),
	&"forge": Vector3i(27, 9, 9),
	&"plate": Vector3i(30, 10, 10),
}
const MANA_AMULET := &"mana_amulet"
const CRIT_MEDALLION := &"crit_medallion"
const BASE_CRIT := 0.05
const MEDALLION_CRIT := 0.25
const STAFFS := {RUBY_STAFF: &"fire_breath", CRYSTAL_STAFF: &"lightning", EMERALD_STAFF: &"renewal"}
const CLOSED_STYLE := &"closed"
const ITEM_PROFILES: Array[StringName] = [&"sword", &"short", &"heavy", &"blunt", &"none"]
const THUMB_BEHIND := &"behind_item"
const THUMB_IN_FRONT := &"in_front_of_item"
const GRIP_PALM_IN_FRONT: Array[StringName] = [&"thumb", &"item", &"hand", &"fingers"]
const GRIP_THUMB_BEHIND: Array[StringName] = [&"hand", &"thumb", &"item", &"fingers"]
const GRIP_THUMB_IN_FRONT: Array[StringName] = [&"hand", &"item", &"fingers", &"thumb"]
const LINKS := [
	[&"root", &"body"], [&"body", &"pelvis"], [&"pelvis", &"torso"],
	[&"torso", &"neck"], [&"neck", &"head"], [&"neck", &"scarf_tail"],
	[&"torso", &"near_upper_arm"], [&"near_upper_arm", &"near_forearm"], [&"near_forearm", &"near_hand"],
	[&"torso", &"far_upper_arm"], [&"far_upper_arm", &"far_forearm"], [&"far_forearm", &"far_hand"],
	[&"pelvis", &"near_thigh"], [&"near_thigh", &"near_shin"], [&"near_shin", &"near_foot"],
	[&"pelvis", &"far_thigh"], [&"far_thigh", &"far_shin"], [&"far_shin", &"far_foot"],
]
const DRAW_DEPTHS := {
	&"back_gear": 0, &"scarf_tail": 5, &"far_upper_arm": 10, &"far_pauldron": 11,
	&"far_thigh": 20, &"far_lower_leg": 21,
	&"pelvis": 24,
	&"near_thigh": 30, &"near_lower_leg": 31,
	&"torso": 50, &"belt": 55, &"hair_rear": 59, &"neck": 60,
	&"helmet_rear": 62, &"head": 65, &"beard": 66, &"moustache": 67, &"hair_front": 68, &"helmet": 69,
	&"far_forearm": 80, &"far_bracer": 81, &"far_hand": 82, &"far_item": 83, &"far_fingers": 84, &"far_thumb": 85,
	&"near_upper_arm": 90, &"near_pauldron": 91,
	&"near_forearm": 100, &"near_bracer": 101, &"near_hand": 110,
	&"near_thumb": 111, &"near_item": 112, &"near_fingers": 113, &"front_gear": 140,
}
const FAR_CARRY_DEPTHS := {&"far_pauldron": 10, &"far_upper_arm": 11,
	&"far_forearm": 12, &"far_bracer": 13, &"far_hand": 15}
const FAR_RESERVE_DEPTHS := {&"far_pauldron": 10, &"far_upper_arm": 11,
	&"far_forearm": 42, &"far_bracer": 43, &"far_hand": 45}
const FAR_CARRY_DEPTH_ALIGNMENT := 0.02
const DETACHABLE: Array[StringName] = [
	&"belt", &"near_pauldron", &"far_pauldron", &"near_bracer", &"far_bracer", &"scarf_tail",
]

@export_range(0, 4) var starting_stance: int = 0
@export_range(0, 2) var starting_variant: int = 1
@export var show_ground_shadow: bool = false
@export var show_scarf := true

@onready var _skeleton: Skeleton2D = $Skeleton
const INK := preload("res://actors/ember_guard/art/ink.tres")
const UNDEAD_INK := preload("res://actors/undead/ink.tres")
const SHADOW := preload("res://actors/ember_guard/art/shadow.tres")
const WEAPON_INK := preload("res://actors/ember_guard/art/weapon.tres")

@onready var _paint: Node2D = $PaintedParts
@onready var _ground_shadow: Node2D = $GroundShadow
@onready var _back_mount: Marker2D = $Skeleton/Root/Body/Pelvis/Torso/BackMount
@onready var _front_mount: Marker2D = $Skeleton/Root/Body/Pelvis/Torso/FrontMount
@onready var _helmet_mount: Marker2D = $Skeleton/Root/Body/Pelvis/Torso/Neck/Head/HelmetMount

# All rigs use the same finite set of socket, layer and pose keys.
static var _side_keys := {&"near": {}, &"far": {}}

var _bones: Dictionary[StringName, Bone2D] = {}
var _player_shadow := false
var _original_rig: Skeleton2D
var _original_bones: Dictionary[StringName, Bone2D]
var undead: UNDEAD
var _smith_rig: SMITH
var _smith := false
var _smith_costume := {}
var _costume_items := {}
var _arm := Vector2(UPPER_ARM, FOREARM)
var _sprites: Dictionary[StringName, Sprite2D] = {}
var _lower_legs: Dictionary[StringName, LOWER_LEG_PAINT] = {}
var _attachments: Dictionary[StringName, RemoteTransform2D] = {}
var _swapped: Dictionary[StringName, Dictionary] = {}
var _depths: Dictionary = DRAW_DEPTHS.duplicate()
var _sorted_depths: Dictionary = {}
var _registered_view: Dictionary = {}
var _guard_template: Dictionary = {}
var _painted_hands: Dictionary[StringName, Dictionary] = {}
var _painted_items: Dictionary[StringName, StringName] = {}
var _contacts: Array[Dictionary] = []
var _knees: Dictionary[StringName, float] = {}
var _pose: Dictionary = {}
var _variant_index: int
var _facing := 1
var _parts: Dictionary = ART.PARTS
var _profile_parts := ART.PARTS.merged(ART.PROFILE_PARTS, true)
var _leg_set := LEG_EQUIPMENT.DEFAULT_ID
var _leg_textures: Dictionary = LEG_EQUIPMENT.ORIGINAL
var _armor := ARMOR_EQUIPMENT.DEFAULT_ID
var _armor_textures: Dictionary = ARMOR_EQUIPMENT.ORIGINAL
var _costume: Dictionary = {}
var _costume_offsets: Dictionary = {}
var _costume_scales: Dictionary = {}
var _costume_layers: Dictionary = {}
var _profile_costume: Dictionary = {}
var _hidden_armor: Dictionary[StringName, bool] = {}
# Players wear the base clothing without its detachable guards until
# they find a cuirass. Other character rigs retain their existing costume.
var plain_clothes := false:
	set(enabled):
		if plain_clothes == enabled:
			return
		plain_clothes = enabled
		if is_node_ready():
			for id in ARMOR_EQUIPMENT.OVERLAYS:
				_register_texture(id, _part_spec(id))
var _leg := LEG
var _weight_center := Vector2.ZERO
var _floor_anchor := Vector2.INF
var _expression := &"neutral"
var _exhale: Sprite2D
const EXHALE := preload("res://actors/ember_guard/art/center/expressions/exhale.svg")
var _head_id := HEAD_EQUIPMENT.DEFAULT_HEAD
var _helmet_id := &""
var _amulet_id := &""
var _hairstyle_id := HEAD_EQUIPMENT.DEFAULT_HAIR
var _hair_color_id := HEAD_EQUIPMENT.DEFAULT_COLOR
var _beard_id := &""
var _moustache_id := &""
var _facial_anchor_overrides: Dictionary[StringName, Vector2] = {}
var _hand_sockets: Dictionary[StringName, Marker2D] = {}
var _grip_points: Dictionary[StringName, Marker2D] = {}
var _held_items: Dictionary[StringName, StringName] = {&"near": &"falchion", &"far": &""}
var _empty_styles: Dictionary[StringName, StringName] = {&"near": CLOSED_STYLE, &"far": CLOSED_STYLE}
var _held_styles: Dictionary[StringName, StringName] = {&"near": GRIP_STYLE, &"far": GRIP_STYLE}
var _hand_styles: Dictionary = GRIP_ART.HANDS.duplicate(true)
var _item_specs: Dictionary = {&"falchion": ART.FALCHION}.merged(GRIP_ART.ITEMS).merged(TWO_HANDED.ITEMS) \
	.merged(GUNS.ITEMS).merged(GRIP_ART.SHIELDS)
var _potion: DRINK
var _stake: STAKE
var _workpiece := CRAFT.Workpiece.new()
var _active_grip_specs: Dictionary = {}
var _grip_depths: Dictionary[StringName, int] = {}
var _far_grip_masks: Dictionary[StringName, ShaderMaterial] = {}


# Only players need the stronger landing marker. Leave the lighter
# silhouettes on enemies, training dummies and inventory previews.
func enable_player_shadow() -> void:
	_player_shadow = true
	_ground_shadow.self_modulate = Color("07040bf2")
	_ground_shadow.modulate.a = 0.81
	_ground_shadow.scale = Vector2(1.13, 1.50)


func set_shadow_height(height: float, airborne := false) -> void:
	_ground_shadow.position.y = -height
	if _player_shadow:
		_ground_shadow.modulate.a = 1.0 if airborne else 0.81


func _draw_ground_shadow() -> void:
	# A single filtered radial falloff stays smooth at every camera scale.
	_ground_shadow.draw_texture_rect(SHADOW, Rect2(-48, -10, 96, 20), false)


func _ready() -> void:
	_paint.material = INK
	_paint.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ground_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_ground_shadow.draw.connect(_draw_ground_shadow)
	_ground_shadow.visible = show_ground_shadow
	for node: Node in _skeleton.find_children("*", "Bone2D", true, false):
		_bones[StringName(str(node.name).to_snake_case())] = node as Bone2D
	_original_rig = _skeleton
	_original_bones = _bones
	for id: StringName in ART.PARTS:
		if id in [&"near_lower_leg", &"far_lower_leg"]:
			var paint := LOWER_LEG_PAINT.new()
			paint.name = id
			paint.use_parent_material = true
			_paint.add_child(paint)
			_lower_legs[id] = paint
		else:
			_add_paint(id, _paint_driver(id))
	_sprites[&"scarf_tail"].visible = show_scarf
	_add_paint(&"far_pauldron", _bones[&"far_upper_arm"])
	_add_paint(&"hair_rear", _bones[&"head"])
	_add_paint(&"hair_front", _bones[&"head"])
	for layer: StringName in FACIAL_HAIR.SLOTS:
		_add_paint(layer, _bones[&"head"])
	for layer: StringName in HELMET_EQUIPMENT.LAYERS:
		_add_paint(layer, _helmet_mount)
	_register_helmet()
	_refresh_hair_color()
	for side: StringName in SIDES:
		var hand := _bones[_side_id(side, "hand")]
		var socket := hand.get_node(^"WeaponSocket") as Marker2D
		_hand_sockets[side] = socket
		_grip_points[side] = socket.get_node(^"GripPoint") as Marker2D
		_add_paint(_side_id(side, "hand"), hand)
		_add_paint(_side_id(side, "thumb"), hand)
		_add_paint(_side_id(side, "item"), _grip_points[side])
		_add_paint(_side_id(side, "fingers"), hand)
	_sprites[&"far_hand"].add_child(_workpiece)
	if starting_stance == 0:
		if starting_variant == 1:
			_variant_index = starting_variant
			var fitting: Dictionary = POLISH.FITTINGS[_variant_index]
			_set_pose(fitting.merged(GRIP_POSES.STANCES[0], true), fitting)
		else:
			set_polish_variant(starting_variant)
	else:
		set_stance(starting_stance)


func is_undead() -> bool:
	return undead != null


func body_type() -> StringName:
	if undead:
		return undead.kind
	return &"smith" if _smith else &"ember_guard"


func can_wear(id: StringName) -> bool:
	if not _smith:
		return true
	return id not in EMBER_GUARD_ONLY and HELMET_EQUIPMENT.ARMOR_MATCHES.find_key(id) not in EMBER_GUARD_ONLY


func set_body_type(id: StringName) -> bool:
	if id == body_type():
		return true
	if id not in [&"smith", &"ember_guard"] or not is_node_ready():
		return false
	if not _smith_rig:
		_smith_rig = SMITH.new(LINKS)
		add_child(_smith_rig)
	_smith = id == &"smith"
	_smith_costume = {}
	_costume_items = {}
	# Resolve all three slots before repainting or notifying the backpack.
	# A mixed outfit keeps each compatible piece and its protection.
	if not can_wear(_armor):
		_armor = ARMOR_EQUIPMENT.DEFAULT_ID
		_armor_textures = ARMOR_EQUIPMENT.ORIGINAL
	if not can_wear(_leg_set):
		_leg_set = LEG_EQUIPMENT.DEFAULT_ID
		_leg_textures = LEG_EQUIPMENT.ORIGINAL
	if not can_wear(_helmet_id):
		_helmet_id = &""
	var next: Skeleton2D = _smith_rig if _smith else _original_rig
	var joints := _smith_rig.bones if _smith else _original_bones
	_mount_skeleton(next, joints)
	_arm = SMITH.ARM if _smith else Vector2(UPPER_ARM, FOREARM)
	_registered_view = {}
	_painted_hands.clear()
	_sprites[&"scarf_tail"].visible = show_scarf and not _smith
	_sprites[&"neck"].visible = true
	# Smith's native cutouts already include their ink.
	_paint.material = null if _smith else INK
	_refresh_outfit()
	reset_physics_interpolation()
	body_changed.emit()
	return true


func _mount_skeleton(next: Skeleton2D, joints: Dictionary[StringName, Bone2D]) -> void:
	# Move only mounts, including the existing weapon and its grip points.
	# Retain both independent bind poses and the active action's timeline.
	for key: StringName in _bones:
		for child: Node in _bones[key].get_children():
			if not child is Bone2D:
				child.reparent(joints[key], false)
	for child: Node in _skeleton.get_children():
		if child is RemoteTransform2D:
			child.reparent(next, false)
	_skeleton.hide()
	if _skeleton == _original_rig:
		_skeleton.name = "EmberGuardSkeleton"
	else:
		_skeleton.name = "SmithSkeleton" if _skeleton == _smith_rig else "RetiredSkeleton"
	_skeleton = next
	_skeleton.name = "Skeleton"
	_skeleton.show()
	_bones = joints
	if _smith_rig:
		_smith_rig.pauldrons.clear()
	for side in SIDES:
		var cap := _attachments[_side_id(side, "pauldron")]
		cap.reparent(_bones[&"torso" if _smith else _side_id(side, "upper_arm")], false)
		cap.transform = Transform2D.IDENTITY
	for key: StringName in _attachments:
		var mount := _attachments[key]
		mount.remote_path = mount.get_path_to(_sprites[key])
		mount.force_update_cache()


# Patrol slots are pooled across contracts. Release the old joint tree after
# moving all the gameplay sockets, even when switching between two undead.
func set_undead(id: StringName) -> void:
	if (undead == null and id.is_empty()) or (undead and undead.kind == id):
		return
	var previous := undead
	undead = null if id.is_empty() else UNDEAD.new(id, LINKS)
	# The smaller chain links and torn hems shimmer with the usual sharpening.
	_paint.material = UNDEAD_INK if undead else INK
	if undead:
		add_child(undead)
		_mount_skeleton(undead, undead.bones)
		_parts = undead.parts
		_arm = undead.fit.arm
	else:
		_mount_skeleton(_original_rig, _original_bones)
		_parts = ART.PARTS
		_arm = Vector2(UPPER_ARM, FOREARM)
	if previous:
		if previous.raven:
			previous.raven.free()
		previous.queue_free()
	_registered_view = {}
	_painted_hands.clear()
	_guard_template.clear()
	_sprites[&"scarf_tail"].hide()
	_sprites[&"belt"].visible = undead == null
	_sprites[&"neck"].visible = undead == null
	for id_part in [&"far_upper_arm", &"far_forearm", &"far_pauldron", &"far_hand", &"far_thigh", &"far_lower_leg"]:
		get_painted_part(id_part).self_modulate = Color("c6bec8") if undead else Color.WHITE
	_set_pose(motion_base_pose(), POLISH.FITTINGS[_variant_index])
	reset_physics_interpolation()


# Closed NPC armor uses its own paint on the original Smith joints. Keep
# costume weapons local to this actor so inventory items stay unchanged.
func set_smith_costume(parts: Dictionary) -> void:
	assert(_smith and not parts.is_empty())
	_smith_costume = parts
	_smith_rig.pauldrons.clear()
	_refresh_outfit()


func set_costume_items(items: Dictionary) -> void:
	_costume_items = items
	_painted_items.clear()
	for side: StringName in SIDES:
		_refresh_hand(side)


func _smith_helm() -> bool:
	return _smith and (_helmet_id == &"forge_helmet" or not _smith_costume.is_empty())


func _smith_face_scale() -> float:
	# Forge replaces the whole head with a closed helm painted at body scale.
	return SMITH.FACE_SCALE if _smith_helm() else _scale(&"head")


func _refresh_outfit() -> void:
	if _smith:
		_parts = SMITH.outfit(_armor, _leg_set, _helmet_id) if _smith_costume.is_empty() else _smith_costume
	# The smaller exposed head keeps the same scalp, beard and helmet anchors.
	_helmet_mount.position = HELMET_EQUIPMENT.MOUNT * (_smith_face_scale() / HELMET_EQUIPMENT.HEAD_SCALE if _smith else 1.0)
	_register_helmet()
	_set_pose(_pose, POLISH.FITTINGS[_variant_index])


func stance_count() -> int:
	return POSES.STANCES.size()


func polish_variant_count() -> int:
	return POLISH.FITTINGS.size()


func diagnostic_pose_count() -> int:
	return POLISH.DIAGNOSTICS.size()


func knee_study_count() -> int:
	return POLISH.KNEE_STUDIES.size()


func grip_pose_count() -> int:
	return GRIP_POSES.STANCES.size()


func set_grip_pose(index: int) -> void:
	_guard_template = {}
	var fitting: Dictionary = POLISH.FITTINGS[1]
	var choice: Dictionary = GRIP_POSES.STANCES[clampi(index, 0, grip_pose_count() - 1)]
	_variant_index = 1
	_grip_depths.clear()
	for side: StringName in SIDES:
		_held_items[side] = choice.get(_side_id(side, "item"), &"")
		_empty_styles[side] = choice.get(_side_id(side, "hand_pose"), CLOSED_STYLE)
		_held_styles[side] = choice.get(_side_id(side, "grip_style"), GRIP_STYLE)
	_set_pose(fitting.merged(choice, true), fitting)


func register_held_item(id: StringName, texture: Texture2D, grip: Vector2, tip: Vector2,
		reference_scale: float, profile: StringName = &"sword",
		hit_from: Vector2 = Vector2.INF, hit_to: Vector2 = Vector2.INF) -> bool:
	if id.is_empty() or _item_specs.has(id) or texture == null or not is_finite(reference_scale) \
		or reference_scale <= 0.0 or profile not in ITEM_PROFILES:
		return false
	var canvas := Rect2(Vector2.ZERO, texture.get_size())
	if not canvas.has_point(grip) or not canvas.has_point(tip) or grip.distance_squared_to(tip) < 1.0:
		return false
	hit_from = grip if hit_from == Vector2.INF else hit_from
	hit_to = tip if hit_to == Vector2.INF else hit_to
	if profile != &"none" and (not canvas.has_point(hit_from) or not canvas.has_point(hit_to)
		or hit_from.distance_squared_to(hit_to) < 1.0):
		return false
	_item_specs[id] = {&"texture": texture, &"pivot_px": grip, &"end_px": tip,
		&"units_per_px": reference_scale, &"profile": profile, &"hit_from_px": hit_from, &"hit_to_px": hit_to}
	return true


func register_hand_pose(side: StringName, id: StringName, palm: Dictionary, fingers: Dictionary = {},
		thumb: Dictionary = {}, thumb_order: StringName = &"") -> bool:
	if side not in SIDES or id.is_empty() or _hand_styles[side].has(id):
		return false
	if not _valid_hand_art(side, palm):
		return false
	if not fingers.is_empty() and not _registered_hand_layer(side, palm, fingers):
		return false
	if not thumb.is_empty():
		if fingers.is_empty() or thumb_order not in [THUMB_BEHIND, THUMB_IN_FRONT] or not _registered_hand_layer(side, palm, thumb):
			return false
		if thumb.has(&"thumb_tip_px"):
			var tip: Variant = thumb.thumb_tip_px
			if not tip is Vector2 or not Rect2(Vector2.ZERO, thumb.texture.get_size()).has_point(tip):
				return false
	_hand_styles[side][id] = {
		&"palm": palm.duplicate(true), &"fingers": fingers.duplicate(true),
		&"thumb": thumb.duplicate(true), &"thumb_order": thumb_order,
	}
	return true


func _registered_hand_layer(side: StringName, palm: Dictionary, layer: Dictionary) -> bool:
	return _valid_hand_art(side, layer) and palm.texture.get_size() == layer.texture.get_size() \
		and palm.pivot_px == layer.pivot_px and palm.grip_px == layer.grip_px \
		and palm.palm_center_px == layer.palm_center_px and palm.thumb_side == layer.thumb_side \
		and palm.grip_axis_offset_deg == layer.grip_axis_offset_deg


func _valid_hand_art(side: StringName, spec: Dictionary) -> bool:
	if not spec.has_all([&"texture", &"pivot_px", &"end_px", &"grip_px", &"palm_center_px",
			&"anatomical_hand", &"thumb_side", &"grip_axis_offset_deg", &"units_per_px"]):
		return false
	if not spec.texture is Texture2D or spec.anatomical_hand != ANATOMICAL_HANDS[side]:
		return false
	if typeof(spec.grip_axis_offset_deg) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(spec.grip_axis_offset_deg):
		return false
	if typeof(spec.units_per_px) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(spec.units_per_px) or spec.units_per_px <= 0.0:
		return false
	if not (spec.pivot_px is Vector2 and spec.grip_px is Vector2 and spec.palm_center_px is Vector2):
		return false
	var canvas := Rect2(Vector2.ZERO, spec.texture.get_size())
	return canvas.has_point(spec.pivot_px) and canvas.has_point(spec.grip_px) and canvas.has_point(spec.palm_center_px) \
		and spec.end_px == spec.grip_px and spec.pivot_px.distance_squared_to(spec.grip_px) >= 1.0


## Slot compatibility is independent of the current loadout. A two-handed
## weapon temporarily reserves the off hand when actually equipping.
func item_fits_hand(side: StringName, item_id: StringName) -> bool:
	if side not in SIDES or (not item_id.is_empty() and not _item_specs.has(item_id)):
		return false
	if side == &"near":
		return item_id not in STAFFS
	return not GRIP_ART.SHIELDS.has(item_id) and not _item_specs.get(item_id, {}).has(&"grip_px")


func equip_hand(side: StringName, item_id: StringName, grip_style: StringName = GRIP_STYLE) -> bool:
	if not item_fits_hand(side, item_id):
		return false
	if side == &"far" and not two_handed_item().is_empty():
		return item_id.is_empty()
	var shared_before := not two_handed_item().is_empty()
	var shield_changed := side == &"near" and (has_shield() or GRIP_ART.SHIELDS.has(item_id))
	var firearm_changed := is_firearm(side) or GUNS.ITEMS.has(item_id)
	if not item_id.is_empty():
		var style: Dictionary = _hand_styles[side].get(grip_style, {})
		if style.get(&"fingers", {}).is_empty():
			return false
		_held_styles[side] = grip_style
	_guard_template = {}
	_held_items[side] = item_id
	if not two_handed_item().is_empty():
		_held_items[&"far"] = &""
	if not _pose.is_empty() and (shared_before or not two_handed_item().is_empty() or firearm_changed or shield_changed):
		_set_pose(_pose, POLISH.FITTINGS[_variant_index])
		return true
	_refresh_hand(side)
	return true


func set_hand_pose(side: StringName, style: StringName) -> bool:
	if side not in SIDES or not _hand_styles[side].has(style):
		return false
	if not _hand_styles[side][style].get(&"fingers", {}).is_empty():
		return false
	_empty_styles[side] = style
	_guard_template = {}
	if _held_items[side].is_empty() and two_handed_item().is_empty():
		_refresh_hand(side)
	return true


func capture_hand_targets(pose: Dictionary) -> void:
	# The final IK solution includes shared sockets and aim offsets absent from the base pose.
	for side: StringName in SIDES:
		var wrist := to_local(_bones[_side_id(side, "hand")].global_position)
		var palm := to_local(_grip_points[side].global_position)
		pose[_side_id(side, "grip")] = palm
		pose[_side_id(side, "hand_deg")] = rad_to_deg((palm - wrist).angle())


func get_grip_point(side: StringName) -> Marker2D:
	return _grip_points.get(side)


func held_item(side: StringName) -> StringName:
	return _held_items.get(side, &"")


func primary_weapon_hand() -> StringName:
	return &"far" if held_profile(&"near") == &"none" else &"near"


func staff_hand() -> StringName:
	return &"far" if held_item(&"far") in STAFFS else &""


func staff_spell() -> StringName:
	return STAFFS.get(held_item(&"far"), &"")


func two_handed_item() -> StringName:
	var main := held_item(&"near")
	return main if _item_specs.get(main, {}).has(&"grip_px") else &""


func two_hand_socket(side: StringName) -> Vector2:
	var held := two_handed_item()
	if held.is_empty() or side not in SIDES or _pose.has(&"hands_free"):
		return Vector2.INF
	var sprite := _sprites[&"near_item"]
	var item := _part_spec(&"near_item")
	var pixel: Vector2 = item.grip_px[side]
	if GUNS.is_long_gun(held) and side == &"far" and _pose.get(&"near_item") == held:
		pixel = _pose.get(&"long_gun_support_px", pixel)
	return sprite.to_global(sprite.offset + pixel)


func held_item_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_item_specs.keys())
	return ids


func held_item_info(id: StringName) -> Dictionary:
	var spec: Dictionary = _item_specs.get(id, {})
	if spec.is_empty():
		return {}
	return {
		&"label": spec.get(&"label", str(id).capitalize()),
		&"icon": spec.texture,
		&"profile": spec.profile,
		&"impact_scale": spec.get(&"impact_scale", 1.0),
		&"two_handed": spec.has(&"grip_px"),
		&"shield": GRIP_ART.SHIELDS.has(id),
		&"firearm": GUNS.ITEMS.has(id),
	}


func held_profile(side: StringName) -> StringName:
	return _item_specs.get(held_item(side), {}).get(&"profile", &"none")


func held_tempo(side: StringName) -> float:
	return _item_specs.get(held_item(side), {}).get(&"tempo", 1.0)


func held_impact_scale(side: StringName) -> float:
	return _item_specs.get(held_item(side), {}).get(&"impact_scale", 1.0)


func held_strike_pause(side: StringName) -> float:
	return _item_specs.get(held_item(side), {}).get(&"strike_pause", 0.045)


func held_swing_sound(side: StringName, attack: StringName = &"") -> AudioStream:
	var heavy := held_profile(side) in [&"heavy", &"blunt"] and two_handed_item() != &"greatsword"
	return GRIP_ART.BLUNT_SWING if attack == &"kick" or heavy else GRIP_ART.SWORD_SWING


func weapon_segment(side: StringName, attack: StringName = &"") -> PackedVector2Array:
	if _pose.has(&"hands_free") or is_firearm(side) or held_profile(side) == &"none":
		return PackedVector2Array()
	var id := _side_id(side, "item")
	var sprite: Sprite2D = _sprites.get(id)
	if sprite == null:
		return PackedVector2Array()
	var spec := _part_spec(id)
	var from: Vector2 = spec.get(&"hit_from_px", spec.pivot_px)
	var to: Vector2 = spec.get(&"hit_to_px", spec.end_px)
	if attack == &"thrust":
		from = spec.get(&"thrust_from_px", from)
		to = spec.get(&"thrust_to_px", to)
	elif attack == &"reverse":
		from = spec.get(&"reverse_from_px", from)
		to = spec.get(&"reverse_to_px", to)
	return PackedVector2Array([sprite.to_global(sprite.offset + from), sprite.to_global(sprite.offset + to)])


func kick_entry() -> Dictionary:
	# The next kick or takeoff is solved on this surface. Undo its lift
	# on the input contacts, keeping world-space diagnostics unchanged.
	var offset := Vector2.DOWN * float(_pose.get(&"platform_lift", 0.0))
	var entry := {&"pelvis": to_local(_bones[&"pelvis"].global_position) + offset}
	for sole: Dictionary in _foot_contacts():
		var foot := sole
		if offset.y > 0.0:
			foot = sole.duplicate()
			for key: StringName in [&"point", &"heel", &"toe", &"support_point"]:
				foot[key] += offset
		entry[sole.side] = foot
	return entry


func kick_segment(side: StringName) -> PackedVector2Array:
	for sole: Dictionary in _contacts:
		if sole.side == side:
			return PackedVector2Array([to_global(sole.heel), to_global(sole.toe)])
	return PackedVector2Array()


func ruby_center() -> Vector2:
	var staff := _sprites[&"far_item"]
	return staff.to_global(staff.offset + Vector2(888, 120))


func breath_origin() -> Vector2:
	if _smith_helm():
		return _bones[&"head"].to_global(Vector2(50, -16) * SMITH.UNIT)
	if _exhale != null and _exhale.visible:
		return _exhale.to_global(Vector2(49, 0))
	var head := _sprites[&"head"]
	return head.to_global(head.offset + FACIAL_HAIR.anchor_px(&"moustache", _head_id, _expression) + Vector2(30, 34))


func _open_mouth(amount: float) -> void:
	if _smith_helm() or amount <= 0.0:
		if _exhale != null:
			_exhale.hide()
		return
	var head := _sprites[&"head"]
	if _exhale == null:
		_exhale = Sprite2D.new()
		_exhale.texture = EXHALE
		_exhale.use_parent_material = true
		head.add_child(_exhale)
	# Anchor the upper teeth. Only the lower lip and jaw drop on release.
	var lip := FACIAL_HAIR.anchor_px(&"moustache", _head_id, _expression)
	_exhale.scale.y = lerpf(0.51, 1.0, amount)
	_exhale.position = head.offset + lip + Vector2(-19, 34 * _exhale.scale.y)
	_exhale.show()


func spell_origin(side: StringName = &"") -> Vector2:
	if side.is_empty():
		side = _pose.get(&"cast_side", &"far")
	if held_item(side) in STAFFS:
		var staff := _sprites[_side_id(side, "item")]
		if staff.visible:
			return staff.to_global(staff.offset + _item_specs[held_item(side)].end_px)
	# The hand bone runs from the wrist to the painted palm center.
	return _bones[_side_id(side, "hand")].to_global(Vector2(HAND + 2.5, 0.0))


## Non-combat spells originate in the crystal of the visible offhand staff.
func ritual_origin() -> Vector2:
	var staff := _sprites[&"far_item"]
	if held_item(&"far") != RITUAL_STAFF or not staff.visible:
		return Vector2.INF
	return staff.to_global(staff.offset + _item_specs[RITUAL_STAFF].end_px)


func spell_direction() -> Vector2:
	return _bones[_side_id(_pose.get(&"cast_side", &"far"), "hand")].global_transform.x.normalized()


func is_firearm(side: StringName) -> bool:
	return GUNS.ITEMS.has(held_item(side))


func is_automatic(side: StringName) -> bool:
	return held_item(side) in [GUNS.SMG, GUNS.RIFLE, GUNS.LAUNCHER, GUNS.TESLA, GUNS.FLAMETHROWER]


func has_shield() -> bool:
	return GRIP_ART.SHIELDS.has(_held_items[&"near"])


# Each value is a percentage of the original hit.
static func armor_value(slot: StringName, id: StringName) -> int:
	var family = HELMET_EQUIPMENT.ARMOR_MATCHES.find_key(id) if slot == &"helmet" else id
	var protection: Vector3i = ARMOR_PROTECTION.get(family, Vector3i.ZERO)
	match slot:
		&"torso": return protection.x
		&"legs": return protection.y
		&"helmet": return protection.z
	return 0


static func full_set_rating(family: StringName) -> int:
	var pieces: Vector3i = ARMOR_PROTECTION[family]
	return pieces.x + pieces.y + pieces.z + (0 if family == ARMOR_EQUIPMENT.DEFAULT_ID else SET_ARMOR)


func has_armor_set() -> bool:
	return _armor != ARMOR_EQUIPMENT.DEFAULT_ID and _armor == _leg_set \
		and _helmet_id == HELMET_EQUIPMENT.for_armor(_armor)


func outfit_rating() -> int:
	if has_armor_set():
		return full_set_rating(_armor)
	return armor_value(&"torso", _armor) + armor_value(&"legs", _leg_set) + armor_value(&"helmet", _helmet_id)


func armor_rating() -> int:
	return outfit_rating() + (SHIELD_ARMOR if has_shield() else 0)


func has_firearm() -> bool:
	return is_firearm(&"near") or is_firearm(&"far")


func pistol_origin(side: StringName = &"near", lower_barrel := false) -> Vector2:
	var sprite := _sprites[_side_id(side, "item")]
	var spec: Dictionary = GUNS.ITEMS.get(held_item(side), {})
	if spec.is_empty():
		return Vector2.INF
	var muzzle: Vector2 = spec.lower_muzzle_px if lower_barrel and spec.has(&"lower_muzzle_px") else spec.muzzle_px
	return sprite.to_global(sprite.offset + muzzle)


func pistol_direction(side: StringName = &"near") -> Vector2:
	return _sprites[_side_id(side, "item")].global_transform.x.normalized()


var titan_scale := 1.0
var titan_active := false


func set_titan_scale(factor: float) -> void:
	if factor != titan_scale:
		# Scale from the feet without resetting the facing, outfit or any
		# scale applied by the scene. The grip sockets grow with the rig.
		transform = transform.scaled_local(Vector2.ONE * (factor / titan_scale))
		titan_scale = factor


func set_facing(direction: int) -> void:
	if direction == 0 or signi(direction) == _facing:
		return
	_facing = signi(direction)
	var mirrored := transform
	mirrored.x *= -1.0
	transform = mirrored
	reset_physics_interpolation()


func motion_base_pose(hands_free := false) -> Dictionary:
	if hands_free:
		return _build_guard_pose(true)
	# Fittings and grip axes only change when equipping. Animation code
	# can still edit its own copy without contaminating the next frame.
	if _guard_template.is_empty():
		_guard_template = _build_guard_pose(false)
	return _guard_template.duplicate()


func _build_guard_pose(hands_free: bool) -> Dictionary:
	var near := &"" if hands_free else held_item(&"near")
	var far := &"" if hands_free else held_item(&"far")
	if GUNS.is_long_gun(near):
		return GUNS.guard_pose(POLISH.FITTINGS[1], near)
	if not hands_free and not two_handed_item().is_empty():
		return TWO_HANDED.guard_pose(POLISH.FITTINGS[1], near)
	var guard := 6
	if not near.is_empty() and not far.is_empty():
		guard = 4
	elif not near.is_empty():
		guard = 5 if _empty_styles[&"far"] == &"support" else 0
	elif not far.is_empty():
		guard = 1
	var base: Dictionary = POLISH.FITTINGS[1].merged(GRIP_POSES.STANCES[guard], true)
	base[&"near_item"] = near
	base[&"far_item"] = far
	base[&"near_weapon_deg"] = base.weapon_deg
	base[&"far_weapon_deg"] = base.get(&"far_weapon_deg", base.weapon_deg)
	for side: StringName in SIDES:
		var grip_axis := float(_hand_styles[side][_held_styles[side]].palm.grip_axis_offset_deg)
		base[_side_id(side, "grip_axis_deg")] = grip_axis
		if not hands_free and not held_item(side).is_empty():
			var blade: float = base[_side_id(side, "weapon_deg")]
			base[_side_id(side, "hand_deg")] = blade - grip_axis
	return base


func apply_motion_pose(pose: Dictionary) -> void:
	# The runtime uses the same fitted Bone2D hierarchy and paint as the static review.
	_variant_index = 1
	_set_pose(pose, POLISH.FITTINGS[1])


func ground_impact_position() -> Vector2:
	return to_global(_ground_contact_point())


func _ground_contact_point() -> Vector2:
	return _floor_anchor if _floor_anchor.is_finite() else Vector2(_weight_center.x, 0.0)


func set_grip_depth(side: StringName, depth: int) -> bool:
	if side not in SIDES:
		return false
	_grip_depths[side] = depth
	_order_grip(side, depth)
	_sort_paint()
	return true


func _refresh_hand(side: StringName) -> void:
	if _pose.is_empty():
		return
	_register_hand_paint(side)
	var hand := _side_id(side, "hand")
	var axis := _axis(hand)
	_fit_art(hand, -axis.angle(), HAND / axis.length())
	_fit_held_paint(side)
	_order_grip(side, _depths[hand])
	_sort_paint()
	# A newly visible prop should render at its fitted scale on the first frame.
	for role: StringName in _grip_paint_order(side):
		_sprites[_side_id(side, role)].reset_physics_interpolation()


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
	return _sprites.get(_paint_id(id))


func get_painted_part(id: StringName) -> Node2D:
	id = _paint_id(id)
	return _lower_legs[id] if _lower_legs.has(id) else _sprites.get(id)


func get_lower_leg(side: StringName) -> LOWER_LEG_PAINT:
	return _lower_legs.get(_side_id(side, "lower_leg"))


func leg_registration(side: StringName) -> Dictionary:
	return _parts[_side_id(side, "lower_leg")]


func lower_leg_point(side: StringName, pixel: Vector2) -> Vector2:
	var leg := _lower_legs.get(_side_id(side, "lower_leg")) as LOWER_LEG_PAINT
	return leg.painted_point(pixel) if leg != null else Vector2.INF


func module_spec(id: StringName) -> Dictionary:
	id = _paint_id(id)
	if _parts.has(id) and (undead or (_smith and (id != &"head" or _smith_helm()))):
		return _parts[id].duplicate(true)
	if id in HELMET_EQUIPMENT.LAYERS:
		return HELMET_EQUIPMENT.paint_spec(_helmet_id, id)
	if id in FACIAL_HAIR.SLOTS:
		var spec := _facial_hair_paint(id).duplicate()
		if not spec.is_empty():
			spec[&"head_anchor_px"] = _facial_anchor_px(id)
			spec[&"units_per_px"] = _scale(&"head")
		return spec
	var spec := _part_spec(id).duplicate(true)
	if not spec.is_empty():
		if id == &"head":
			spec.texture = HEAD_EQUIPMENT.face(_head_id, _expression)
			spec.contact_outline_px = _contact_outline(&"head")
		else:
			spec.texture = _equipped_part_texture(id, spec.texture)
	return spec


func leg_set_ids() -> Array[StringName]:
	return LEG_EQUIPMENT.IDS.filter(can_wear)


func leg_set_info(id: StringName) -> Dictionary:
	return LEG_EQUIPMENT.info(id)


func equipped_leg_set() -> StringName:
	return _leg_set


func equip_leg_set(id: StringName) -> bool:
	if not can_wear(id):
		return false
	id = LEG_EQUIPMENT.DEFAULT_ID if id.is_empty() else id
	var textures := LEG_EQUIPMENT.resolve(id)
	if textures.is_empty():
		return false
	if id == _leg_set:
		return true
	_leg_textures = textures
	_leg_set = id
	if _smith:
		_refresh_outfit()
	elif is_node_ready():
		for part: StringName in LEG_EQUIPMENT.PARTS:
			_register_texture(part, _parts[part])
	return true


func armor_ids() -> Array[StringName]:
	return ARMOR_EQUIPMENT.IDS.filter(can_wear)


func armor_info(id: StringName) -> Dictionary:
	return ARMOR_EQUIPMENT.info(id)


func armor_id() -> StringName:
	return _armor


func equip_armor(id: StringName) -> bool:
	if not can_wear(id):
		return false
	id = ARMOR_EQUIPMENT.DEFAULT_ID if id.is_empty() else id
	var textures := ARMOR_EQUIPMENT.resolve(id)
	if textures.is_empty():
		return false
	if id == _armor:
		return true
	_armor = id
	_armor_textures = textures
	if _smith:
		_smith_rig.pauldrons.clear()
		_refresh_outfit()
	elif is_node_ready():
		for part: StringName in ARMOR_EQUIPMENT.PARTS:
			_register_texture(part, _part_spec(part))
		_register_texture(&"belt", _part_spec(&"belt"))
		_update_far_grip_occlusion()
	return true


func head_ids() -> Array[StringName]:
	return HEAD_EQUIPMENT.HEAD_IDS.duplicate()


func head_info(id: StringName) -> Dictionary:
	return HEAD_EQUIPMENT.head_info(id)


func equipped_head() -> StringName:
	return _head_id


func equip_head(id: StringName) -> bool:
	if id not in HEAD_EQUIPMENT.HEAD_IDS:
		return false
	_head_id = id
	if is_node_ready():
		_register_texture(&"head", _parts[&"head"])
		_register_facial_hair()
	return true


func helmet_ids() -> Array[StringName]:
	return HELMET_EQUIPMENT.IDS.filter(can_wear)


func helmet_info(id: StringName) -> Dictionary:
	return HELMET_EQUIPMENT.info(id)


func helmet_id() -> StringName:
	return _helmet_id


func equip_helmet(id: StringName) -> bool:
	if not id.is_empty() and (id not in HELMET_EQUIPMENT.IDS or not can_wear(id)):
		return false
	if _smith and _helmet_id == id:
		return true
	_helmet_id = id
	if _smith:
		_refresh_outfit()
	elif is_node_ready():
		_register_helmet()
		_order_head_layers()
		_sort_paint()
	return true


func amulet_id() -> StringName:
	return _amulet_id


func mana_multiplier() -> int:
	return 2 if _amulet_id == MANA_AMULET else 1


func critical_rate(base := BASE_CRIT) -> float:
	var chance := MEDALLION_CRIT if _amulet_id == CRIT_MEDALLION and base > 0 and base < 1 else base
	return minf(1.0, chance + 0.25) if titan_active else chance


func equip_amulet(id: StringName) -> bool:
	if not id.is_empty() and id not in [MANA_AMULET, CRIT_MEDALLION]:
		return false
	if id != _amulet_id:
		var previous := mana_multiplier()
		_amulet_id = id
		mana_multiplier_changed.emit(previous)
	return true


func hairstyle_ids() -> Array[StringName]:
	return HEAD_EQUIPMENT.HAIR_IDS.duplicate()


func hairstyle_info(id: StringName) -> Dictionary:
	return HEAD_EQUIPMENT.hairstyle_info(id)


func equipped_hairstyle() -> StringName:
	return _hairstyle_id


func equip_hairstyle(id: StringName) -> bool:
	if id not in HEAD_EQUIPMENT.HAIR_IDS:
		return false
	_hairstyle_id = id
	if is_node_ready():
		_register_hair()
		_order_head_layers()
		_sort_paint()
	return true


func hair_color_ids() -> Array[StringName]:
	return HEAD_EQUIPMENT.COLOR_IDS.duplicate()


func hair_color_info(id: StringName) -> Dictionary:
	return HEAD_EQUIPMENT.hair_color_info(id)


func equipped_hair_color() -> StringName:
	return _hair_color_id


func equip_hair_color(id: StringName) -> bool:
	if id not in HEAD_EQUIPMENT.COLOR_IDS:
		return false
	_hair_color_id = id
	if is_node_ready():
		_refresh_hair_color()
	return true


func beard_ids() -> Array[StringName]:
	return FACIAL_HAIR.BEARDS.duplicate()


func beard_info(id: StringName) -> Dictionary:
	return FACIAL_HAIR.info(&"beard", id)


func equipped_beard() -> StringName:
	return _beard_id


func equip_beard(id: StringName) -> bool:
	if not id.is_empty() and id not in FACIAL_HAIR.BEARDS:
		return false
	_beard_id = id
	if is_node_ready():
		_register_facial_hair()
	return true


func moustache_ids() -> Array[StringName]:
	return FACIAL_HAIR.MOUSTACHES.duplicate()


func moustache_info(id: StringName) -> Dictionary:
	return FACIAL_HAIR.info(&"moustache", id)


func equipped_moustache() -> StringName:
	return _moustache_id


func equip_moustache(id: StringName) -> bool:
	if not id.is_empty() and id not in FACIAL_HAIR.MOUSTACHES:
		return false
	_moustache_id = id
	if is_node_ready():
		_register_facial_hair()
	return true


func set_facial_hair_anchors(beard_px: Vector2, moustache_px: Vector2) -> void:
	_facial_anchor_overrides = {&"beard": beard_px, &"moustache": moustache_px}
	if is_node_ready():
		_register_facial_hair()


func head_registration() -> Dictionary:
	var registration := HEAD_EQUIPMENT.registration(_head_id)
	if _smith:
		registration.reference_scale = _smith_face_scale()
	registration[&"helmet_mount"] = _helmet_mount.position if is_node_ready() else HELMET_EQUIPMENT.MOUNT
	return registration


## Non-inventory artwork uses the same joints and pixel registrations as
## equipment. An empty costume restores every layer on a recycled actor.
func set_costume(paint: Dictionary, profile: Dictionary = {}, offsets: Dictionary = {},
		scales: Dictionary = {}, layers: Dictionary = {}) -> void:
	# Offsets are in texture pixels. The head is a face swap outside the costume layers.
	_costume_offsets = offsets
	_costume_scales = scales
	_costume_layers = layers
	_sprites[&"head"].offset = -_parts[&"head"].pivot_px + offsets.get(&"head", Vector2.ZERO)
	if paint.is_empty() and _costume.is_empty():
		return
	var changed := _costume.merged(paint)
	_costume = paint
	_profile_costume = profile
	for part: StringName in changed:
		# Grip overlays only have a registration while an item is held.
		var spec := _part_spec(part)
		if not spec.is_empty():
			_register_texture(part, spec)
	_update_far_grip_occlusion()


func set_part_texture(id: StringName, texture: Texture2D) -> bool:
	# A replacement shares the chosen module's pixel-space registration.
	id = _paint_id(id)
	var part := get_painted_part(id)
	var spec := _part_spec(id)
	if part == null or spec.is_empty() or texture == null or texture.get_size() != spec.texture.get_size():
		return false
	if not _swapped.has(id):
		_swapped[id] = {}
	var equipped := HEAD_EQUIPMENT.face(_head_id, &"neutral") if id == &"head" \
		else _equipped_part_texture(id, spec.texture)
	if equipped == null:
		return false
	_swapped[id][equipped] = texture
	_register_texture(id, spec)
	if id == &"torso":
		_update_far_grip_occlusion()
	return true


func set_equipment_visible(id: StringName, equipped: bool) -> bool:
	if not _sprites.has(id) or id not in DETACHABLE:
		return false
	if id in ARMOR_EQUIPMENT.OVERLAYS or id == &"belt":
		_hidden_armor[id] = not equipped
	_sprites[id].visible = equipped and _sprites[id].texture != null
	return true


func mount_equipment(slot: StringName, texture: Texture2D, pivot: Vector2, reference_scale: float = 1.0) -> bool:
	var socket: Marker2D
	match slot:
		&"back_gear": socket = _back_mount
		&"front_gear": socket = _front_mount
		&"helmet": socket = _helmet_mount
	if socket == null or reference_scale <= 0.0:
		return false
	if slot == &"helmet" and not _helmet_id.is_empty():
		equip_helmet(&"")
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
	id = _paint_id(id)
	if get_painted_part(id) == null:
		return false
	for side: StringName in SIDES:
		var order := _grip_paint_order(side)
		for index: int in order.size():
			if id == _side_id(side, order[index]):
				return set_grip_depth(side, depth - index)
	_depths[id] = depth
	if id == &"head":
		_order_head_layers()
	_sort_paint()
	return true


func set_silhouette(enabled: bool) -> void:
	for part: Node2D in _paint.get_children():
		part.self_modulate = Color.BLACK if enabled else Color.WHITE


func _add_paint(id: StringName, driver: Node2D) -> void:
	_sorted_depths.clear()
	var sprite := Sprite2D.new()
	sprite.name = id
	sprite.centered = false
	if id in [&"near_item", &"far_item"]:
		sprite.material = WEAPON_INK
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		sprite.use_parent_material = true
	_paint.add_child(sprite)
	_sprites[id] = sprite
	var mount := RemoteTransform2D.new()
	mount.name = &"Paint_" + id
	driver.add_child(mount)
	mount.remote_path = mount.get_path_to(sprite)
	_attachments[id] = mount


func _paint_driver(id: StringName) -> Node2D:
	match id:
		&"near_pauldron": return _bones[&"near_upper_arm"]
		&"near_bracer": return _bones[&"near_forearm"]
		&"far_bracer": return _bones[&"far_forearm"]
		&"belt": return _bones[&"pelvis"]
	return _bones[id]


func _register_view(profile: bool) -> void:
	if not _smith and not undead:
		_parts = _profile_parts if profile else ART.PARTS
	for leg: LOWER_LEG_PAINT in _lower_legs.values():
		leg.transform = Transform2D.IDENTITY
	# Equipment changes register their own textures. Within one view only
	# expression and grip art depend on the current animation sample.
	if not is_same(_parts, _registered_view):
		# Mounts move between skeletons. Clear the off-axis stretch used by
		# Smith's wide sleeves before fitting a different set or body.
		for id: StringName in ARMOR_EQUIPMENT.PARTS:
			_attachments[id].skew = 0.0
		for id: StringName in _parts:
			_register_texture(id, _parts[id])
		if _smith or undead:
			for id in ARMOR_EQUIPMENT.OVERLAYS:
				if not _parts.has(id):
					_register_texture(id, {})
		else:
			_register_texture(&"far_pauldron", _part_spec(&"far_pauldron"))
		_registered_view = _parts
	elif not _smith_helm():
		_register_texture(&"head", _parts[&"head"])
	for side: StringName in SIDES:
		_register_hand_paint(side)


func _register_hand_paint(side: StringName) -> void:
	var hands_free := _pose.has(&"hands_free")
	var item := &"" if hands_free else _held_items[side]
	var style := _hand_style(side)
	var pose: Dictionary = SMITH_HANDS.pose(side, style) if _smith else _hand_styles[side][style]
	if undead:
		pose = undead.hands[side]
	if is_same(_painted_hands.get(side), pose) and _painted_items.get(side) == item:
		return
	_painted_hands[side] = pose
	_painted_items[side] = item
	var gripping := style == GRIP_STYLE if hands_free else \
		not _open_cast_palm(side) and (not item.is_empty() or not two_handed_item().is_empty())
	_register_grip_part(_side_id(side, "hand"), pose.palm)
	var item_layer := _side_id(side, "item")
	_register_grip_part(item_layer, _costume_items[item] if _costume_items.has(item) else _item_specs.get(item, {}))
	if side == &"near":
		var mount := _attachments[item_layer]
		var driver: Node2D = _skeleton if not two_handed_item().is_empty() else _grip_points[side]
		if mount.get_parent() != driver:
			mount.reparent(driver, false)
			mount.transform = Transform2D.IDENTITY
			mount.remote_path = mount.get_path_to(_sprites[item_layer])
	_register_grip_part(_side_id(side, "fingers"), pose.get(&"fingers", {}) if gripping else {})
	_register_grip_part(_side_id(side, "thumb"), pose.get(&"thumb", {}) if gripping else {})


func _hand_style(side: StringName) -> StringName:
	if _pose.has(&"hands_free"):
		return _pose.get(_side_id(side, "empty_style"), CLOSED_STYLE)
	if _open_cast_palm(side):
		return &"support"
	if GRIP_ART.SHIELDS.has(_held_items[side]):
		# The entire fist is behind the face of a center-gripped shield.
		return CLOSED_STYLE
	if side == &"far" and not two_handed_item().is_empty():
		return &"rifle_support" if GUNS.is_long_gun(two_handed_item()) else GRIP_STYLE
	if not _held_items[side].is_empty():
		return _held_styles[side]
	var override: StringName = _pose.get(_side_id(side, "empty_style"), &"")
	var style: Dictionary = _hand_styles[side].get(override, {})
	if not style.is_empty() and style.get(&"fingers", {}).is_empty():
		return override
	return _empty_styles[side]


func _open_cast_palm(side: StringName) -> bool:
	return side == _pose.get(&"cast_side", &"far") and float(_pose.get(&"cast_weight", 0.0)) > 0.20


func _register_grip_part(id: StringName, spec: Dictionary) -> void:
	_sprites[id].visible = not spec.is_empty()
	if is_same(_active_grip_specs.get(id), spec):
		return
	if spec.is_empty():
		_active_grip_specs.erase(id)
		_sprites[id].texture = null
		return
	_active_grip_specs[id] = spec
	_register_texture(id, spec)


func _fit_nape(stock: bool) -> void:
	# Custom heads and the closed Smith helm already have their own edges.
	_sprites[&"head"].material = PAINT_EDGES.head(_smith) if stock else null
	_sprites[&"head"].use_parent_material = not stock


func _register_texture(id: StringName, spec: Dictionary) -> void:
	if id == &"torso":
		var mail := _smith and _armor == &"hauberk"
		_sprites[id].material = PAINT_EDGES.mail_collar() if mail else null
		_sprites[id].use_parent_material = not mail
	if (_smith or undead) and id in ARMOR_EQUIPMENT.OVERLAYS and not _parts.has(id):
		_sprites[id].texture = null
		_sprites[id].hide()
		return
	if _parts.has(id) and (undead or (_smith and (id != &"head" or _smith_helm()))):
		spec = _parts[id]
		if id == &"head":
			_fit_nape(false)
		if _lower_legs.has(id):
			_lower_legs[id].register_art(spec, spec.texture, false)
		else:
			_sprites[id].texture = spec.texture
			_sprites[id].offset = -spec.pivot_px
			_sprites[id].visible = spec.texture != null and not _hidden_armor.get(id, false)
		return
	var equipped := HEAD_EQUIPMENT.face(_head_id, &"neutral") if id == &"head" \
		else _equipped_part_texture(id, spec.texture)
	var texture: Texture2D = _swapped.get(id, {}).get(equipped, equipped)
	if id == &"head":
		var stock := texture == equipped
		if not is_same(_parts, _registered_view) or _sprites[id].use_parent_material == stock:
			_fit_nape(stock)
		var expression: StringName = _pose.get(&"expression", &"neutral")
		var active := expression if texture == equipped and expression in HEAD_EQUIPMENT.EXPRESSIONS else &"neutral"
		if _expression != active:
			_expression = active
			_register_facial_hair()
		if texture == equipped:
			texture = HEAD_EQUIPMENT.face(_head_id, _expression)
	if _lower_legs.has(id):
		_lower_legs[id].register_art(spec, texture, not _costume.has(id))
		return
	var sprite := _sprites[id]
	sprite.texture = texture
	sprite.offset = -spec.pivot_px + _costume_offsets.get(id, Vector2.ZERO)
	if id in ARMOR_EQUIPMENT.OVERLAYS or id == &"belt":
		var bare := plain_clothes and _armor == ARMOR_EQUIPMENT.DEFAULT_ID and id in ARMOR_EQUIPMENT.OVERLAYS
		sprite.visible = not bare and texture != null and not _hidden_armor.get(id, false)


func _register_helmet() -> void:
	var coif := _smith and _helmet_id == &"hauberk_helmet"
	_sprites[&"helmet"].material = PAINT_EDGES.mail_coif() if coif else null
	_sprites[&"helmet"].use_parent_material = not coif
	if _smith_helm():
		for layer in HELMET_EQUIPMENT.LAYERS:
			_sprites[layer].texture = null
			_sprites[layer].hide()
		_register_hair()
		_register_facial_hair()
		return
	var fit := SMITH.helmet_fit(_helmet_id) if _smith else Transform2D.IDENTITY
	var scale_px := _smith_face_scale() if _smith else HELMET_EQUIPMENT.paint_scale(_helmet_id)
	var pivot := HELMET_EQUIPMENT.MOUNT_PX
	for layer: StringName in HELMET_EQUIPMENT.LAYERS:
		var part := HELMET_EQUIPMENT.paint_spec(_helmet_id, layer)
		var sprite := _sprites[layer]
		sprite.texture = part.get(&"texture")
		sprite.visible = not part.is_empty()
		if sprite.visible:
			# Both layers share a head-space transform, independent of canvas padding.
			sprite.offset = -part.pivot_px
			var mount := Transform2D(fit.x, fit.y, fit * pivot - pivot)
			_attachments[layer].transform = mount.scaled(Vector2.ONE * scale_px)
			sprite.global_transform = _attachments[layer].global_transform
	_sprites[&"head"].visible = not HELMET_EQUIPMENT.closed(_helmet_id)
	_register_hair()
	_register_facial_hair()


func _register_hair() -> void:
	if _smith_helm():
		_sprites[&"hair_front"].hide()
		_sprites[&"hair_rear"].hide()
		return
	var hair := HELMET_EQUIPMENT.hair_layers(_helmet_id, _hairstyle_id)
	_register_hair_sprite(&"hair_rear", hair.get(&"rear"))
	_register_hair_sprite(&"hair_front", hair.get(&"front"))
	_fit_scalp()


func _register_hair_sprite(id: StringName, texture: Texture2D) -> void:
	var sprite := _sprites[id]
	sprite.texture = texture
	sprite.visible = texture != null


func _fit_scalp() -> void:
	var fit := HEAD_EQUIPMENT.scalp_fit(_hairstyle_id) if _helmet_id.is_empty() \
		else Transform2D(0.0, -HEAD_EQUIPMENT.HAIR_CANVAS_OFFSET)
	var offset := -(fit.affine_inverse() * HEAD_EQUIPMENT.HEAD_PIVOT)
	var scale_on_head := fit.get_scale() * _scale(&"head")
	for id: StringName in [&"hair_rear", &"hair_front"]:
		var mount := _attachments[id]
		mount.scale = scale_on_head
		_sprites[id].offset = offset
		_sprites[id].global_transform = mount.global_transform


func _facial_hair_paint(layer: StringName) -> Dictionary:
	return FACIAL_HAIR.paint(layer, _beard_id if layer == &"beard" else _moustache_id)


func _facial_anchor_px(layer: StringName) -> Vector2:
	var override: Vector2 = _facial_anchor_overrides.get(layer, Vector2.INF)
	return override if override.is_finite() else FACIAL_HAIR.anchor_px(layer, _head_id, _expression)


func _register_facial_hair() -> void:
	var face_visible := not HELMET_EQUIPMENT.closed(_helmet_id)
	for layer: StringName in FACIAL_HAIR.SLOTS:
		var paint := _facial_hair_paint(layer)
		var sprite := _sprites[layer]
		sprite.texture = paint.get(&"texture")
		sprite.visible = face_visible and not paint.is_empty()
		if sprite.visible:
			sprite.offset = _facial_anchor_px(layer) - HEAD_EQUIPMENT.HEAD_PIVOT - paint.pivot_px
			_fit_art(layer, 0.0, _scale(&"head"))


func _refresh_hair_color() -> void:
	var material := HEAD_EQUIPMENT.hair_material(_hair_color_id)
	for layer: StringName in [&"hair_rear", &"hair_front"] + FACIAL_HAIR.SLOTS:
		_sprites[layer].use_parent_material = material == null
		_sprites[layer].material = material


func _order_head_layers() -> void:
	var head_depth: int = _depths[&"head"]
	_depths[&"hair_rear"] = mini(48 if _hairstyle_id == &"long_hair" else 59, head_depth - 3)
	_depths[&"hair_front"] = head_depth + 1
	_depths[&"beard"] = head_depth + 1
	_depths[&"moustache"] = head_depth + 1
	_depths[&"helmet_rear"] = head_depth - 3
	_depths[&"helmet"] = head_depth + 2


func _equipped_part_texture(id: StringName, registered: Texture2D) -> Texture2D:
	if _costume.has(id):
		# Hand art follows the active pose, including a mid-ritual interruption.
		if _costume[id] is Dictionary:
			return _costume[id].get(registered, registered)
		if is_same(_parts, _profile_parts):
			return _profile_costume.get(id, _costume[id])
		return _costume[id]
	if id == &"neck" and not show_scarf:
		return GORGET
	if id == &"belt":
		return WAIST_ARMOR.texture_for(_armor, registered == ART.PROFILE_PARTS[&"belt"].texture)
	if id in ARMOR_EQUIPMENT.PARTS:
		return ARMOR_EQUIPMENT.texture_for(_armor_textures, id, registered)
	return LEG_EQUIPMENT.texture_for(_leg_textures, id, registered)


func _order_grip(side: StringName, depth: int) -> void:
	var order := _grip_paint_order(side)
	for index: int in order.size():
		_depths[_side_id(side, order[index])] = depth + index
	# Preserve a custom cuff's position relative to the palm during windup
	# and carry. At equal depth the weapon still draws above the cuff.
	if not _costume_layers.is_empty():
		var cuff := _side_id(side, "bracer")
		if _costume_layers.has(cuff):
			_depths[cuff] = _costume_layers[cuff] + depth - DRAW_DEPTHS[_side_id(side, "hand")]


func _grip_paint_order(side: StringName) -> Array[StringName]:
	if undead:
		return GRIP_PALM_IN_FRONT
	if _thumb_order(side) == THUMB_BEHIND:
		# The wide Tesla grip sits under the entire back of the glove.
		if side == &"near" and held_item(side) == GUNS.TESLA:
			return GRIP_PALM_IN_FRONT
		return GRIP_THUMB_BEHIND
	return GRIP_THUMB_IN_FRONT


func _thumb_order(side: StringName) -> StringName:
	if not _active_grip_specs.has(_side_id(side, "thumb")):
		return &""
	return _painted_hands[side].thumb_order


func _set_pose(pose: Dictionary, variant: Dictionary) -> void:
	_pose = pose
	if _smith:
		pose = SMITH.retarget(pose, _smith_costume.is_empty() and _armor == ARMOR_EQUIPMENT.DEFAULT_ID)
		if not _costume_items.is_empty() and _costume_items.has(held_item(&"near")):
			var shield: Dictionary = _costume_items[held_item(&"near")]
			if shield.has(&"brace"):
				shield.brace.call(pose)
		_leg = SMITH.LEG
	elif undead:
		pose = pose.duplicate()
		_leg = undead.fit.leg
	else:
		_leg = LEG * float(variant.get(&"leg_scale", 1.0))
	_skeleton.transform = Transform2D.IDENTITY
	_register_view(bool(variant.get(&"profile", false)))
	_depths = DRAW_DEPTHS.duplicate()
	if undead:
		_depths[&"pelvis"] = DRAW_DEPTHS.belt if undead.raven else DRAW_DEPTHS.torso - 1
	if not _costume_layers.is_empty():
		_depths.merge(_costume_layers, true)
	# The costume's round shin tops tuck under the loose trouser folds.
	if _costume.has(&"near_lower_leg"):
		_depths[&"near_lower_leg"] = DRAW_DEPTHS.near_thigh - 1
		_depths[&"far_lower_leg"] = DRAW_DEPTHS.far_thigh - 1
	var pose_layers: Dictionary = pose.get(&"layers", {})
	_depths.merge(pose_layers, true)
	var attack_side: StringName = pose.get(&"attack_side", &"")
	var carrying := attack_side.is_empty() \
		and (pose.has(&"far_carry_depth") or float(pose.get(&"far_wrist_alignment", 0.0)) >= FAR_CARRY_DEPTH_ALIGNMENT) \
		and float(pose.get(&"far_pistol_weight", 0.0)) < 0.5
	var far_reserved := attack_side == &"near" or (attack_side.is_empty() and not carrying \
		and (has_firearm() or held_profile(&"far") != &"none"))
	# The reserve sits behind the coat. Relaxed carry also passes behind
	# the thigh, where the forearm reaches past the silhouette.
	if far_reserved:
		_depths.merge(FAR_RESERVE_DEPTHS, true)
	elif carrying:
		_depths.merge(FAR_CARRY_DEPTHS, true)
	_order_head_layers()
	for side: StringName in SIDES:
		var hand := _side_id(side, "hand")
		var pose_depth: int = _depths[hand]
		# A swing can author either hand's depth without splitting
		# the individual palm, thumb, item and finger layers.
		var authored := attack_side == side or pose_layers.has(hand) \
			or (side == &"far" and (carrying or far_reserved))
		var depth: int = pose_depth if authored else _grip_depths.get(side, pose_depth)
		_order_grip(side, depth)
	_contacts.clear()
	_knees.clear()
	_floor_anchor = Vector2.INF

	var pelvis_turn := deg_to_rad(pose.pelvis_deg)
	var torso_turn := deg_to_rad(pose.torso_deg)
	var neck_turn := deg_to_rad(pose.neck_deg)
	var head_turn := deg_to_rad(pose.head_deg)
	var ankles: Dictionary[StringName, Vector2] = {}
	var pitches: Dictionary[StringName, float] = {}
	var hip_offsets: Dictionary[StringName, Vector2] = {}
	for side: StringName in SIDES:
		var foot_deg: float = pose.get(_side_id(side, "foot_deg"), 0.0)
		if pose.get(_side_id(side, "planted"), true):
			foot_deg = clampf(foot_deg, -SUPPORT_ROCK_LIMIT, SUPPORT_ROCK_LIMIT)
		pitches[side] = deg_to_rad(foot_deg)
		ankles[side] = _ankle_target(_side_id(side, "lower_leg"), pose[_side_id(side, "sole")], pitches[side])
		hip_offsets[side] = _socket_offset(&"pelvis", _side_id(side, "hip")).rotated(pelvis_turn)
	var pelvis: Vector2 = pose.pelvis
	if not pose.get(&"ground_on_art", false):
		pelvis = _fit_pelvis(pelvis, hip_offsets, ankles, pose)
	if (_smith or undead) and pose.has(&"arm_follow"):
		# Carry the relaxed hands with the shoulders as the knees settle.
		# Even a small height correction can snap an almost straight elbow.
		var shift := pelvis - (pose.pelvis as Vector2)
		var follow: Vector2 = pose.arm_follow
		pose.near_grip += shift * follow.x
		pose.far_grip += shift * follow.y
	var waist := pelvis + _end_offset(&"pelvis").rotated(pelvis_turn)
	var collar := waist + _socket_offset(&"torso", &"neck").rotated(torso_turn)
	var skull := collar + _end_offset(&"neck").rotated(neck_turn)

	_set_bone(&"body", Vector2(pelvis.x, 0.0), 0.0)
	_set_module(&"pelvis", pelvis, pelvis_turn)
	_set_module(&"torso", waist, torso_turn)
	_set_module(&"neck", collar, neck_turn)
	_set_module(&"head", skull, head_turn)
	if _exhale != null or pose.has(&"exhale"):
		_open_mouth(pose.get(&"exhale", 0.0))
	if _sprites[&"hair_rear"].visible or _sprites[&"hair_front"].visible:
		_fit_scalp()
	for layer: StringName in FACIAL_HAIR.SLOTS:
		if _sprites[layer].visible:
			_fit_art(layer, 0.0, _scale(&"head"))
	if not _smith_helm() and not _helmet_id.is_empty():
		for layer: StringName in HELMET_EQUIPMENT.LAYERS:
			_sprites[layer].global_transform = _attachments[layer].global_transform
	if _parts.has(&"belt"):
		var folds: float = pose.get(&"tabard_fold", 0.0)
		_fit_art(&"belt", 0.0, _scale(&"belt"), 1.0 - 0.35 * folds)
	if _parts.has(&"scarf_tail"):
		var knot := collar + _socket_offset(&"neck", &"scarf_tail").rotated(neck_turn)
		_set_module(&"scarf_tail", knot, neck_turn + deg_to_rad(pose.get(&"scarf_tail_deg", 0.0)))
	var kick_side: StringName = pose.get(&"kick_side", &"")
	if not kick_side.is_empty() and float(pose.kick_lift) > 0.0:
		# Aim the ankle from the hip after the support leg has fitted the pelvis.
		var kick_ankle := pelvis + hip_offsets[kick_side] + (pose.kick_ankle as Vector2) * (_leg.x + _leg.y)
		var sole_key := _side_id(kick_side, "sole")
		var grounded_ankle := ankles[kick_side]
		var kick_pitch := pitches[kick_side]
		var ankle := grounded_ankle.lerp(kick_ankle, pose.kick_lift)
		if is_finite(pose.kick_wall):
			var hip := pelvis + hip_offsets[kick_side]
			var edge := float(pose.kick_wall) - _boot_forward_extent(kick_side, kick_pitch)
			if ankle.x > edge:
				ankle.x = edge
				# A blocked extension stays tucked instead of reaching through the wall.
				var minimum := _knee_span(KNEE_FLEXION_LIMIT)
				var dx := ankle.x - hip.x
				ankle.y = minf(ankle.y, hip.y - sqrt(maxf(0.0, minimum * minimum - dx * dx)) - .01)
		ankles[kick_side] = ankle
		pose = pose.duplicate()
		pose[sole_key] = (pose[sole_key] as Vector2) + ankles[kick_side] - grounded_ankle
	for side: StringName in SIDES:
		_place_leg(side, pelvis + hip_offsets[side], ankles[side], pitches[side], pose)
	if two_handed_item().is_empty() or pose.has(&"hands_free"):
		for side: StringName in SIDES:
			_place_arm(side, waist, torso_turn, pose)
	else:
		_place_two_handed(waist, torso_turn, pose)

	if pose.has(&"craft_weight") or pose.has(&"drink_time") or pose.has(&"stake_time"):
		_depths.merge(FAR_RESERVE_DEPTHS, true)
		_order_grip(&"far", DRAW_DEPTHS.far_hand)
	elif _open_cast_palm(&"far") or pose.has(&"hands_free"):
		_depths.merge({&"far_forearm": 80, &"far_bracer": 81}, true)
		# A casting palm must not paint over the near weapon or its trigger.
		var paired := _open_cast_palm(&"far") and two_handed_item().is_empty()
		_order_grip(&"far", DRAW_DEPTHS.far_hand if paired else 117)
	var cast_side: StringName = pose.get(&"cast_side", &"far")
	if not held_item(cast_side).is_empty() and pose.get(&"cast_weight", 0.0) > 0.0:
		_stow_cast_weapon(cast_side, pelvis, pose.cast_weight)
	_weight_center = pelvis * 0.66 + waist * 0.24 + skull * 0.10
	_apply_body_roll(pelvis, pose)
	if undead and undead.raven:
		undead.raven.balance()
	# In relaxed carry the entire far arm is behind the body. Keep Smith's
	# shoulder cap over its sleeve, even when the forearm passes behind a leg.
	if _smith and _parts.has(&"far_pauldron"):
		_depths[&"far_pauldron"] = _depths[&"far_upper_arm"] + 1
		# The overlapping scales slide under the cheek guard when leaning
		# into a strike. The bracer, wrist and weapon keep their own depth.
		if _armor == &"scale":
			_depths[&"near_upper_arm"] = 56
			_depths[&"near_pauldron"] = 57
	_update_far_grip_occlusion()
	_sort_paint()
	_workpiece.fit(self, pose)
	if pose.has(&"stake_time"):
		var hand := _sprites[&"far_hand" if pose.has(&"hammer_angle") else &"near_hand"]
		if _stake == null:
			_stake = STAKE.new()
			hand.add_child(_stake)
		elif _stake.get_parent() != hand:
			_stake.reparent(hand, false)
	if _stake != null and (_stake.visible or pose.has(&"stake_time")):
		_stake.fit(self, pose)
		# The hero kneels behind the body. Only the working hands pass in front.
		for side in SIDES:
			var active := _stake.visible and (side == &"near" or pose.has(&"hammer_angle"))
			if _sprites[_side_id(side, "hand")].z_index != int(active):
				for part in ["forearm", "bracer", "hand", "thumb", "fingers"]:
					_sprites[_side_id(side, part)].z_index = int(active)
	if pose.has(&"drink_time") and _potion == null:
		_potion = DRINK.new()
		_sprites[&"near_hand"].add_child(_potion)
	if _potion != null:
		_potion.fit(self, pose)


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


func _ankle_target(id: StringName, sole: Vector2, pitch: float) -> Vector2:
	var spec: Dictionary = _parts[id]
	var scale_factor: float = spec.units_per_px
	var end: Vector2 = spec.end_px
	var center := ((spec.sole_px as Vector2) - end).rotated(pitch) * scale_factor
	# The registered sole is already on the bottom edge of a flat boot.
	if pitch == 0.0:
		return sole - center
	var bottom := -INF
	for pixel: Vector2 in spec.sole_outline_px:
		bottom = maxf(bottom, (pixel - end).rotated(pitch).y * scale_factor)
	return sole - Vector2(center.x, bottom)


func _boot_forward_extent(side: StringName, pitch: float) -> float:
	var id := _side_id(side, "lower_leg")
	var spec: Dictionary = _parts[id]
	var front := 0.0
	for pixel: Vector2 in spec.sole_outline_px:
		front = maxf(front, (pixel - (spec.end_px as Vector2)).rotated(pitch).x)
	return front * _scale(id)


func _place_leg(side: StringName, hip: Vector2, ankle: Vector2, pitch: float, pose: Dictionary) -> void:
	# A broader pelvis carries the entire leg outward by a constant amount.
	# The planted foot and hip move together, preserving the original stride.
	var spread := 0.0
	if _costume_scales.has(&"pelvis"):
		var width: float = _costume_scales[&"pelvis"].x
		spread = _socket_offset(&"pelvis", _side_id(side, "hip")).x * (width - 1.0)
		hip.x += spread
		ankle.x += spread
	var thigh := _side_id(side, "thigh")
	var shin := _side_id(side, "shin")
	var foot := _side_id(side, "foot")
	var art := _side_id(side, "lower_leg")
	var chain := _fit_chain(hip, ankle, _leg, pose.get(_side_id(side, "leg_bend"), -1.0), KNEE_FLEXION_LIMIT)
	_place_link(thigh, hip, chain[0], _leg.x)
	_place_bone_link(shin, chain[0], chain[1], _leg.y)
	var spec: Dictionary = _parts[art]
	_set_bone(foot, chain[1], pitch)
	_bones[foot].set_length(absf(spec.sole_px.y - spec.end_px.y) * _scale(art))
	_bones[foot].set_bone_angle(PI * 0.5)
	_lower_legs[art].fit(chain[0], chain[1], pitch)
	_knees[side] = absf(rad_to_deg((chain[0] - hip).angle_to(chain[1] - chain[0])))
	var sole: Vector2 = pose[_side_id(side, "sole")]
	sole.x += spread
	var heel: Vector2 = spec.get(&"heel_px", spec.sole_outline_px.front())
	var toe: Vector2 = spec.get(&"toe_px", spec.sole_outline_px.back())
	var floor_y := float(pose.get(_side_id(side, "floor_y"), 0.0 if side == &"near" else -2.2))
	_contacts.append({&"side": side, &"point": sole + chain[1] - ankle, &"floor_y": floor_y,
		&"heel": _painted_point(art, heel), &"toe": _painted_point(art, toe),
		&"support_point": Vector2.INF, &"pitch": pitch,
		&"planted": pose.get(_side_id(side, "planted"), true)})


func _foot_contacts() -> Array[Dictionary]:
	# A grounded pose fits the ankle from its pitch. Only kick setup and
	# diagnostics also need the exact supporting pixel after body roll.
	for contact: Dictionary in _contacts:
		if contact.support_point == Vector2.INF:
			contact.support_point = _sole_support(_side_id(contact.side, "lower_leg"))
	return _contacts


func _sole_support(art: StringName) -> Vector2:
	var spec: Dictionary = _parts[art]
	var support := _painted_point(art, spec.sole_px)
	for sample: Vector2 in spec.sole_outline_px:
		var edge := _painted_point(art, sample)
		if edge.y > support.y + 0.001:
			support = edge
	return support


func _shoulder(side: StringName, waist: Vector2, turn: float, pose: Dictionary) -> Vector2:
	var socket := _socket_offset(&"torso", _side_id(side, "shoulder"))
	if _smith:
		socket.x += pose.get(_side_id(side, "shoulder_shift"), 0.0)
	return waist + socket.rotated(turn)


func _place_two_handed(waist: Vector2, turn: float, pose: Dictionary) -> void:
	var item_id := two_handed_item()
	var item: Dictionary = _item_specs[item_id]
	var firearm := GUNS.is_long_gun(item_id)
	var hold := pose if pose.get(&"near_item") == item_id and pose.has(&"two_hand_hilt") else motion_base_pose()
	var target: Vector2 = hold.two_hand_hilt
	if _smith:
		target = SMITH.fit_hilt(pose, item_id, target, _armor == ARMOR_EQUIPMENT.DEFAULT_ID)
	var angle := deg_to_rad(hold.two_hand_deg)
	# A haft turning into the depth plane foreshortens both sockets and
	# the sprite by the same amount, before either wrist is solved.
	var projection := Vector2(hold.get(&"two_hand_projection", 1.0), 1.0)
	var blade_frame := Transform2D(angle, Vector2.ZERO).scaled_local(projection * float(item.units_per_px))
	var centers: Array[Vector2] = []
	var offsets: Array[Vector2] = []
	var hand_angles: Array[float] = []
	for side: StringName in SIDES:
		var hand: Dictionary = _active_grip_specs[_side_id(side, "hand")]
		# The trigger and supporting palm face along the barrel. A blade
		# instead follows the registered handle axis through each hand.
		var hand_angle := angle - deg_to_rad(float(hand.grip_axis_offset_deg))
		if firearm:
			hand_angle = angle - deg_to_rad(12.0 if side == &"near" else 21.0)
		hand_angles.append(hand_angle)
		var wrist_to_grip := Vector2.from_angle(hand_angle) * HAND
		var shoulder := _shoulder(side, waist, turn, pose)
		var socket_px: Vector2 = item.grip_px[side]
		if firearm and side == &"far":
			socket_px = hold.get(&"long_gun_support_px", socket_px)
		var socket_bias := blade_frame * (socket_px - item.pivot_px as Vector2)
		centers.append(shoulder + wrist_to_grip - socket_bias)
		offsets.append(socket_bias)
	var hilt := waist + target
	var min_span := _span_at_flexion(_arm, ELBOW_FLEXION_LIMIT) + 0.04
	var max_span := _arm.x + _arm.y - 1.5
	var release := smoothstep(0.0, 0.42, pose.get(&"cast_weight", 0.0))
	# Both wrists share a feasible translation. Keep their separation rigid and clamp before IK.
	for iteration in 18:
		var previous := hilt
		for index in centers.size() - int(is_equal_approx(release, 1.0)):
			var center := centers[index]
			var loosen := release if index == 1 else 0.0
			var offset := hilt - center
			var length := offset.length()
			if length < min_span * (1.0 - loosen):
				hilt = center + (offset / length if length > 0.001 else Vector2.DOWN) * min_span * (1.0 - loosen)
			elif length > max_span + 30.0 * loosen:
				hilt = center + offset * ((max_span + 30.0 * loosen) / length)
		if previous == hilt:
			break
	var shared := pose.duplicate()
	for index in SIDES.size():
		var side: StringName = SIDES[index]
		shared[_side_id(side, "grip")] = hilt + offsets[index]
		shared[_side_id(side, "socket_hand_deg")] = rad_to_deg(hand_angles[index])
		# The glove follows its painted grip axis. Keep each elbow on the same
		# side of its own shoulder-to-wrist line throughout the swing.
		shared[_side_id(side, "wrist_alignment")] = 0.0
		shared[_side_id(side, "arm_bend")] = 1.0
		_place_arm(side, waist, turn, shared)
	# One prop transform drives the painted handle, physical sockets and blade sweep.
	_attachments[&"near_item"].position = hilt
	_fit_art(&"near_item", angle, item.units_per_px)
	if projection.x != 1.0:
		_sprites[&"near_item"].transform = _sprites[&"near_item"].transform.scaled_local(projection)
	_depths.merge(FAR_RESERVE_DEPTHS, true)
	if hold.get(&"two_hand_behind", false):
		_depths.merge({&"near_forearm": 34, &"near_bracer": 35, &"near_hand": 36,
			&"near_thumb": 37, &"near_item": 38, &"near_fingers": 39,
			&"far_fingers": 46, &"far_thumb": 47}, true)
		return
	_depths.merge({&"near_hand": 110, &"near_item": 112, &"far_fingers": 113, &"near_fingers": 115}, true)
	# The low curved wooden stock rests inside the crook of the arm.
	if item_id in [GUNS.MUSKET, GUNS.CROSSBOW]:
		_depths[&"near_item"] = 98
	# The cupped glove is one silhouette on the viewer side of the fore-end.
	if firearm and not _open_cast_palm(&"far"):
		_depths[&"far_hand"] = _depths[&"far_fingers"]
	_depths[&"far_thumb"] = 114 if _thumb_order(&"far") == THUMB_IN_FRONT else 46
	_depths[&"near_thumb"] = 114 if _thumb_order(&"near") == THUMB_IN_FRONT else 111


func _update_far_grip_occlusion() -> void:
	var torso := _sprites[&"torso"]
	var shared := not two_handed_item().is_empty() and torso.visible and torso.texture != null
	for id: StringName in FAR_GRIP_OVERLAYS:
		var overlay := _sprites[id]
		var mask: ShaderMaterial = _far_grip_masks.get(id)
		if not shared or not overlay.visible or _depths[id] < _depths[&"torso"]:
			if mask != null and overlay.material == mask:
				overlay.material = null
				overlay.use_parent_material = true
			continue
		if mask == null:
			mask = ShaderMaterial.new()
			mask.shader = TWO_HANDED_GRIP_OCCLUSION
			_far_grip_masks[id] = mask
		overlay.use_parent_material = false
		overlay.material = mask
		# The fingers wrap over the shaft where the offhand clears the torso.
		var to_torso := torso.global_transform.affine_inverse() * overlay.global_transform
		var rect := torso.get_rect()
		var uv_x := to_torso.x / rect.size
		var uv_y := to_torso.y / rect.size
		mask.set_shader_parameter(&"torso_texture", torso.texture)
		mask.set_shader_parameter(&"torso_uv_basis", Vector4(uv_x.x, uv_x.y, uv_y.x, uv_y.y))
		mask.set_shader_parameter(&"torso_uv_origin", (to_torso.origin - rect.position) / rect.size)


func _place_arm(side: StringName, waist: Vector2, turn: float, pose: Dictionary) -> void:
	var upper := _side_id(side, "upper_arm")
	var lower := _side_id(side, "forearm")
	var hand := _side_id(side, "hand")
	var item := _side_id(side, "item")
	var shoulder := _shoulder(side, waist, turn, pose)
	var hand_angle := deg_to_rad(pose[_side_id(side, "hand_deg")])
	var alignment := 0.0
	if pose.has(&"hammer_angle"):
		alignment = pose[_side_id(side, "wrist_alignment")]
		if side == &"near":
			hand_angle = pose.hammer_angle - PI / 2.0 - deg_to_rad(float(_active_grip_specs[hand].grip_axis_offset_deg))
	elif pose.has(_side_id(side, "socket_hand_deg")):
		hand_angle = deg_to_rad(pose[_side_id(side, "socket_hand_deg")])
	elif not pose.has(&"hands_free") and _active_grip_specs.has(item):
		var native_axis: float = _active_grip_specs[hand].grip_axis_offset_deg
		var weapon_angle: float = pose.get(_side_id(side, "weapon_deg"), pose.weapon_deg)
		hand_angle = deg_to_rad(weapon_angle - native_axis)
		alignment = clampf(pose.get(_side_id(side, "wrist_alignment"), 0.0), 0.0, 1.0)
	var grip: Vector2 = pose[_side_id(side, "grip")]
	if side == &"near" and pose.has(&"drink_time"):
		grip = DRINK.grip_target(pose, to_local(_bones[&"head"].global_position))
	# Aim by rotating a full-length arm around its own shoulder. The glove
	# and barrel share this axis, including during recoil.
	var full_reach := _arm.x + _arm.y + HAND - 0.02
	if pose.has(&"pistol_weight"):
		var weight: float = pose.pistol_weight
		if is_firearm(side):
			weight = pose[_side_id(side, "pistol_weight")]
			var recoil: float = pose[_side_id(side, "recoil")]
			var kick := 0.054 if is_automatic(side) else 0.085
			var angle := (pose.aim_direction as Vector2).angle() - recoil * kick
			# Stagger parallel pistols at the shoulders so both barrels read
			# in profile. Leave the hand on the same firing axis.
			var offset := 0.0
			if side == &"far" and is_firearm(&"near"):
				offset = deg_to_rad(13.0) * (1.0 - float(pose.get(&"cast_weight", 0.0)))
			if pose.has(&"cast_side") and side != pose.cast_side:
				# Leave space for the spell below the barrel (above it when mirrored).
				# As in dual fire, stagger at the shoulder without changing the aim.
				offset += deg_to_rad(6.0 if side == &"far" else -6.0) * pose.cast_weight
			var reach := Vector2.from_angle(angle + offset) * (full_reach - HAND) + Vector2.from_angle(angle) * HAND
			if _smith and weight > 0.0 and weight < 1.0:
				# Sweep the handgun in front of the chest. A straight interpolation
				# from the hip to a high shot can pass right through the shoulder.
				var rest := grip - shoulder
				var bearing := lerpf(rest.angle(), reach.angle(), weight)
				grip = shoulder + Vector2.from_angle(bearing) * lerpf(rest.length(), reach.length(), weight)
				hand_angle = lerpf(hand_angle, angle, weight)
			else:
				grip = grip.lerp(shoulder + reach, weight)
				hand_angle = lerp_angle(hand_angle, angle, weight)
			alignment = lerpf(alignment, 0.0, weight)
		elif held_item(side).is_empty():
			# The gun's fallback rest fades out as the free arm enters its carry swing.
			weight *= 1.0 - float(pose.get(_side_id(side, "wrist_alignment"), 0.0))
			var rest := Vector2(9.0, 34.0) if side == &"far" else Vector2(4.0, 39.0)
			grip = grip.lerp(shoulder + rest, weight)
			hand_angle = lerp_angle(hand_angle, 0.85, weight)
			alignment = lerpf(alignment, 0.75, weight)
	# Keep the centre grip braced on the torso through the gait cycle.
	# Casting and hands-free activities can still stow the shield.
	var shield := side == &"near" and has_shield() and not pose.has(&"hands_free")
	if shield:
		var lift: float = pose.get(&"shield_lift", 0.0)
		var hold: Vector2 = pose.get(&"shield_grip", Vector2(35, 21).lerp(Vector2(49, 5), lift))
		grip = shoulder + hold.rotated(turn)
		alignment = 1.0
	if held_item(side) in STAFFS and not pose.has(&"hands_free"):
		# Lift the staff on the summoner's arc, clear of the face.
		var lift := float(pose.get(&"staff_lift", 0.0))
		var arc := 6.0 * sin(PI * lift)
		grip = shoulder + Vector2(29 + arc - 14 * lift, 16 - 51 * lift)
		var staff_deg := lerpf(-65.0, -81.0, lift)
		hand_angle = deg_to_rad(staff_deg - float(_active_grip_specs[hand].grip_axis_offset_deg))
		alignment = 0.0
	var free := float(pose.get(&"cast_weight", 0.0)) if side == pose.get(&"cast_side", &"far") else 0.0
	if free > 0.0:
		var aim: Vector2 = pose.get(&"aim_direction", Vector2.RIGHT)
		# Preserve distant spell accuracy. Only steer toward a cursor well
		# beyond the fingertips, so crossing the hand cannot flip the arm.
		if pose.has(&"cast_cursor"):
			var delta: Vector2 = pose.cast_cursor - shoulder
			var distance: float = pose.cast_cursor.distance_to(PISTOL.AIM_ORIGIN)
			var correction := smoothstep(114.0, 154.0, distance) * smoothstep(0.0, 22.0, delta.x)
			if correction > 0.0:
				aim = aim.slerp(delta.normalized(), correction)
		grip = grip.lerp(shoulder + aim * full_reach, free)
		hand_angle = lerp_angle(hand_angle, aim.angle(), free)
		alignment = lerpf(alignment, 0.0, free)
	var bend: float = 1.0 if shield else pose.get(_side_id(side, "arm_bend"), 1.0)
	var chain := PackedVector2Array()
	if alignment > 0.0:
		# A neutral wrist continues the forearm to the same grip point.
		var carry := _fit_chain(shoulder, grip, Vector2(_arm.x, _arm.y + HAND), bend, ELBOW_FLEXION_LIMIT)
		var direction := (carry[1] - carry[0]).normalized()
		hand_angle = lerp_angle(hand_angle, direction.angle(), alignment)
		if alignment == 1.0:
			chain = PackedVector2Array([carry[0], carry[1] - direction * HAND])
	var hand_offset := Vector2.from_angle(hand_angle) * HAND
	if chain.is_empty():
		chain = _fit_chain(shoulder, grip - hand_offset, _arm, bend, ELBOW_FLEXION_LIMIT)
	_place_link(upper, shoulder, chain[0], _arm.x)
	_place_link(lower, chain[0], chain[1], _arm.y)
	_place_link(hand, chain[1], chain[1] + hand_offset, HAND)
	_fit_held_paint(side)
	var bracer := _side_id(side, "bracer")
	var pauldron := _side_id(side, "pauldron")
	if undead:
		# A loose mantle follows the slope of the shoulder rather than
		# turning upside down when the forearm reaches out.
		var slope := turn - (0.32 if undead.raven else 0.0)
		_fit_art(pauldron, slope - (chain[0] - shoulder).angle(), _scale(pauldron))
		return
	if _smith:
		if _parts.has(pauldron):
			if not _smith_rig.pauldrons.has(side):
				_smith_rig.pauldrons[side] = SMITH.Pauldron.new(
					_attachments[pauldron], _sprites[pauldron], _parts[pauldron])
			_smith_rig.pauldrons[side].place(_bones[upper])
		_attach_arm_layer(bracer, lower)
		return
	if _parts.has(bracer):
		_fit_art(bracer, -_axis(lower).angle(), FOREARM / _axis(lower).length())
	var upper_axis := _axis(upper)
	if _costume.has(pauldron):
		# The rigid cap rides on the shoulder, even with the arm overhead.
		# A lateral swing stays continuous as the elbow crosses vertical.
		var arm := chain[0] - shoulder
		var swing := arm.rotated(-turn) / UPPER_ARM
		var tilt := turn - deg_to_rad(15.0) * (1.0 + swing.x)
		# Give the far cap enough travel to clear the silhouette of the chest.
		var travel := 0.25 if side == &"far" else 0.09
		# Gornox braces both pipe assemblies against his cuirass during the jet.
		var brace: float = pose.get(&"pauldron_brace", 0.0)
		if brace > 0.0:
			tilt = lerpf(tilt, turn - deg_to_rad(8.0 if side == &"near" else 14.0), brace)
			travel *= 1.0 - brace
		_attachments[pauldron].position.x = UPPER_ARM * travel * smoothstep(0.0, 0.45, -swing.y)
		_fit_art(pauldron, tilt - arm.angle(), UPPER_ARM / upper_axis.length())
	else:
		_attachments[pauldron].position = Vector2.ZERO
		_fit_art(pauldron, -upper_axis.angle(), UPPER_ARM / upper_axis.length())


func advance_pauldrons(step: float, snap := false) -> void:
	if _smith:
		for side in _smith_rig.pauldrons:
			_smith_rig.pauldrons[side].advance(step, snap)


func _attach_arm_layer(layer: StringName, limb: StringName) -> void:
	if _parts.has(layer):
		var mount := _attachments[layer]
		mount.transform = _attachments[limb].transform * _parts[layer].get(&"fit", Transform2D.IDENTITY)
		_sprites[layer].global_transform = mount.global_transform


func _fit_held_paint(side: StringName) -> void:
	var palm: Dictionary = _active_grip_specs[_side_id(side, "hand")]
	_hand_sockets[side].rotation = deg_to_rad(palm.grip_axis_offset_deg)
	if undead and palm.get(&"chain", false):
		# A chain hangs down on the approach, trails the wind-up, then
		# swings out in front. Pivot at the ring, keeping the fist neutral.
		var local := _skeleton.global_transform.affine_inverse() * _bones[&"near_hand"].global_transform
		var swing := clampf(90.0 - rad_to_deg(local.x.angle()) * 1.4 + 27.0, -26.0, 148.0)
		_hand_sockets[side].rotation = deg_to_rad(swing) - local.x.angle()
	var item := _side_id(side, "item")
	if _active_grip_specs.has(item) and two_handed_item().is_empty():
		_attachments[item].position = Vector2.ZERO
		var angle := -_axis(item).angle()
		if GRIP_ART.SHIELDS.has(held_item(side)):
			# Keep the crest upright as the wrist swings down into relaxed carry.
			var socket := _bones[&"torso"].global_transform.affine_inverse() * _grip_points[side].global_transform
			angle = -socket.x.angle() + deg_to_rad(7.0) * socket.x.x
		_fit_art(item, angle, _scale(item))
	for suffix: String in ["fingers", "thumb"]:
		var layer := _side_id(side, suffix)
		if _active_grip_specs.has(layer):
			var axis := _axis(layer)
			_fit_art(layer, -axis.angle(), HAND / axis.length())


func _stow_cast_weapon(side: StringName, pelvis: Vector2, weight: float) -> void:
	# The casting hand's weapon rests at the hip while its hand is open.
	# Keep the existing painted item and return it along the same path.
	var item := _side_id(side, "item")
	var mount := _attachments[item]
	var frame := global_transform.affine_inverse() * mount.global_transform
	var rest := Transform2D(deg_to_rad(143.0) - _axis(item).angle(), pelvis + Vector2(-10.0, -4.0))
	if GRIP_ART.SHIELDS.has(held_item(side)):
		rest = Transform2D(-0.14, pelvis + Vector2(-19.0, -9.0))
	rest = rest.scaled_local(Vector2.ONE * _scale(item))
	mount.global_transform = global_transform * frame.interpolate_with(rest, smoothstep(0.0, 0.38, weight))
	_sprites[item].global_transform = mount.global_transform
	if weight > 0.20:
		_depths[item] = 28


func _apply_body_roll(pivot: Vector2, pose: Dictionary) -> void:
	var roll := deg_to_rad(pose.get(&"body_roll_deg", 0.0))
	var grounded_shape: bool = pose.get(&"ground_on_art", false)
	var ground_fit := clampf(pose.get(&"ground_fit", 1.0 if grounded_shape else 0.0), 0.0, 1.0)
	var lift := maxf(pose.get(&"visual_lift", 0.0), 0.0)
	if is_zero_approx(roll) and is_zero_approx(lift) and is_zero_approx(ground_fit) and not pose.has(&"plunge_frame"):
		return
	var frame := Transform2D(roll, pivot - pivot.rotated(roll))
	if ground_fit > 0.0:
		var lowest := Vector2(0.0, -INF)
		for id: StringName in [&"head", &"neck", &"torso", &"pelvis", &"near_lower_leg", &"far_lower_leg"]:
			for pixel: Vector2 in _contact_outline(id):
				var point := frame * _painted_point(id, pixel)
				if point.y > lowest.y:
					lowest = point
		frame.origin.y -= lowest.y * ground_fit
		_floor_anchor = Vector2(lowest.x, 0.0)
	# Ground shadow and gameplay origin belong to the actor, outside the lifted rig.
	frame.origin.y -= lift
	if pose.has(&"plunge_frame"):
		# RemoteTransform2D drives each piece of armour from these bones.
		# Offset the same skeleton that also positions the painted boots.
		frame = pose.plunge_frame * frame
	_skeleton.transform = frame
	for id: StringName in _sprites:
		_sprites[id].global_transform = _attachments[id].global_transform
	if ground_fit > 0.0 and not _costume_items.is_empty() and has_shield():
		# A fallen knight's shield tips flat onto the street, behind the
		# chest. Keep the live hand socket intact for the return to guard.
		var shield := _sprites[&"near_item"]
		var lowered := global_transform.affine_inverse() * shield.global_transform
		var tilt := lerpf(1.0, 0.28, ground_fit)
		lowered.x.y *= tilt
		lowered.y.y *= tilt
		lowered.origin.y = lerpf(lowered.origin.y, -9.0, ground_fit)
		shield.global_transform = global_transform * lowered
		if ground_fit > 0.4:
			_depths[&"near_item"] = 1
	for leg: LOWER_LEG_PAINT in _lower_legs.values():
		leg.transform = frame
	for contact: Dictionary in _contacts:
		contact.point = frame * (contact.point as Vector2)
		contact.heel = frame * (contact.heel as Vector2)
		contact.toe = frame * (contact.toe as Vector2)
		contact.pitch += roll
		if grounded_shape or not is_zero_approx(roll):
			contact.floor_y = 0.0
	_weight_center = frame * _weight_center


func _contact_outline(id: StringName) -> Array:
	if id == &"head" and not _smith_helm() and not undead:
		var fit := SMITH.helmet_fit(_helmet_id) if _smith else Transform2D.IDENTITY
		var points := HELMET_EQUIPMENT.contact_outline(_helmet_id, _head_id, _hairstyle_id, fit)
		if not HELMET_EQUIPMENT.closed(_helmet_id):
			for layer: StringName in FACIAL_HAIR.SLOTS:
				var paint := _facial_hair_paint(layer)
				if not paint.is_empty():
					var offset_px := _facial_anchor_px(layer) - (paint.pivot_px as Vector2)
					for point: Vector2 in paint.outline_px:
						points.append(offset_px + point)
		return points
	var spec: Dictionary = _parts[id]
	return spec.get(&"contact_outline_px", [spec.pivot_px])


static func _side_id(side: StringName, suffix: String) -> StringName:
	var keys: Dictionary = _side_keys[side]
	if not keys.has(suffix):
		keys[suffix] = StringName(str(side) + "_" + suffix)
	return keys[suffix]


func _paint_id(id: StringName) -> StringName:
	return &"near_item" if id == &"weapon" else id


func _part_spec(id: StringName) -> Dictionary:
	if id == &"far_pauldron" and not _smith and not undead:
		return _parts[&"far_upper_arm"]
	if _active_grip_specs.has(id):
		return _active_grip_specs[id]
	return _parts[id] if _parts.has(id) else {}


func _place_link(id: StringName, at: Vector2, end: Vector2, length: float) -> void:
	var axis := _axis(id)
	_place_bone_link(id, at, end, length)
	var scale_factor := length / axis.length()
	if (_smith or undead) and _parts.has(id) and _parts[id].has(&"width_scale"):
		var mount := _attachments[id]
		mount.transform = Transform2D(-axis.angle(), Vector2.ZERO).scaled(Vector2(1, _parts[id].width_scale) * scale_factor)
		_sprites[id].global_transform = mount.global_transform
	else:
		_fit_art(id, -axis.angle(), scale_factor)


func _place_bone_link(id: StringName, at: Vector2, end: Vector2, length: float) -> void:
	_set_bone(id, at, (end - at).angle())
	_bones[id].set_length(length)
	_bones[id].set_bone_angle(0.0)


func _set_module(id: StringName, at: Vector2, rotation: float) -> void:
	_set_bone(id, at, rotation)
	_fit_art(id, 0.0, _scale(id))
	_bones[id].set_length(_end_offset(id).length())
	_bones[id].set_bone_angle(_axis(id).angle())


func _set_bone(id: StringName, at: Vector2, rotation: float) -> void:
	_bones[id].global_transform = global_transform * Transform2D(rotation, at)


func _fit_art(id: StringName, rotation: float, amount: float, height_scale := 1.0) -> void:
	var mount := _attachments[id]
	# The shared transform changes with the bone, but the art's local
	# registration usually stays fixed for the entire animation.
	var size := Vector2(1.0, height_scale) * amount
	# Change the outline without stretching bones, hand sockets or the step length.
	if not _costume_scales.is_empty():
		size *= _costume_scales.get(id, Vector2.ONE)
	if id == &"torso" or (undead and id == &"pelvis"):
		size.x *= _parts[id].get(&"width_scale", 1.0)
	if mount.rotation != rotation:
		mount.rotation = rotation
	if mount.scale != size:
		mount.scale = size
	_sprites[id].global_transform = mount.global_transform


func _painted_point(id: StringName, pixel: Vector2) -> Vector2:
	if _lower_legs.has(id):
		return _lower_legs[id].painted_point(pixel)
	var sprite := _sprites[id]
	return sprite.transform * (sprite.offset + pixel)


func _axis(id: StringName) -> Vector2:
	var spec := _part_spec(id)
	return spec.end_px - spec.pivot_px


func _end_offset(id: StringName) -> Vector2:
	return _axis(id) * _scale(id)


func _socket_offset(id: StringName, name: StringName) -> Vector2:
	var spec: Dictionary = _parts[id]
	var point: Vector2 = spec.sockets_px[name]
	var offset := (point - (spec.pivot_px as Vector2)) * _scale(id)
	offset.x *= spec.get(&"width_scale", 1.0)
	return offset


func _scale(id: StringName) -> float:
	return _part_spec(id).units_per_px


func _sort_paint() -> void:
	if _depths == _sorted_depths:
		return
	_sorted_depths = _depths.duplicate()
	var ids := _sprites.keys()
	ids.append_array(_lower_legs.keys())
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		if _depths[a] == _depths[b]:
			return DRAW_DEPTHS[a] < DRAW_DEPTHS[b]
		return _depths[a] < _depths[b]
	)
	for index: int in ids.size():
		var part := get_painted_part(ids[index])
		if part.get_index() != index:
			_paint.move_child(part, index)


func diagnostics() -> Dictionary:
	var joints: Dictionary[StringName, Vector2] = {}
	var layers: Array[Dictionary] = []
	var bounds := Rect2()
	for id: StringName in _bones:
		joints[id] = to_local(_bones[id].global_position)
	for part: Node2D in _paint.get_children():
		if not part.visible:
			continue
		var extent: Rect2 = _lower_legs[part.name].painted_bounds() if _lower_legs.has(part.name) \
			else part.transform * _sprites[part.name].get_rect()
		bounds = extent if layers.is_empty() else bounds.merge(extent)
		layers.append({&"id": part.name, &"z": _depths[part.name], &"position": part.position})
	var hands: Dictionary[StringName, Dictionary] = {}
	for side: StringName in SIDES:
		var hand := _side_id(side, "hand")
		var thumb := _side_id(side, "thumb")
		var point := _grip_points[side]
		var spec: Dictionary = _active_grip_specs[hand]
		var thumb_spec := _part_spec(thumb)
		hands[side] = {
			&"item": _held_items[side], &"pose": _hand_style(side),
			&"anatomical_hand": spec.anatomical_hand, &"thumb_side": spec.thumb_side,
			&"wrist": joints[hand], &"palm": _painted_point(hand, spec.palm_center_px),
			&"grip": to_local(point.global_position),
			&"angle": (global_transform.affine_inverse() * point.global_transform).get_rotation(),
			&"back_layer": hand, &"item_layer": _side_id(side, "item"), &"front_layer": _side_id(side, "fingers"),
			&"thumb_layer": thumb, &"thumb_order": _thumb_order(side),
			&"thumb": _painted_point(thumb, thumb_spec.thumb_tip_px) if thumb_spec.has(&"thumb_tip_px") else Vector2.INF,
		}
	var near_grip: Vector2 = hands[&"near"].grip
	var support_side: StringName = _pose.get(&"support_hand", &"")
	var hand_contact := {}
	if hands.has(support_side) and hands[support_side].pose == &"support" \
			and _pose.has_all([&"support_hand_px", &"support_hand_anchor"]):
		var palm := _side_id(support_side, "hand")
		hand_contact = {
			&"side": support_side,
			&"point": _painted_point(palm, _active_grip_specs[palm].get(&"support_px", _pose.support_hand_px)),
			&"anchor": _pose.support_hand_anchor,
		}
	return {
		&"name": _pose.name, &"reason": _pose.reason, &"support": _pose.support,
		&"variant": POLISH.FITTINGS[_variant_index].name, &"knees": _knees.duplicate(), &"legs": _leg,
		&"joints": joints, &"bones": LINKS, &"layers": layers, &"contacts": _foot_contacts().duplicate(true),
		&"hands": hands, &"hand_contact": hand_contact,
		&"two_hand_sockets": {} if two_handed_item().is_empty() or _pose.has(&"hands_free") else {
			&"near": to_local(two_hand_socket(&"near")), &"far": to_local(two_hand_socket(&"far"))},
		&"sockets": {&"weapon": _sprites[&"near_item"].position if not _held_items[&"near"].is_empty() else near_grip, &"grip": near_grip,
			&"near_grip": near_grip, &"far_grip": hands[&"far"].grip,
			&"back": to_local(_back_mount.global_position), &"front": to_local(_front_mount.global_position),
			&"helmet": to_local(_helmet_mount.global_position)},
		&"weight_center": _weight_center, &"floor_y": 0.0, &"art_bounds": bounds,
		&"visual_lift": maxf(_pose.get(&"visual_lift", 0.0), 0.0),
		&"floor_anchor": _ground_contact_point(), &"expression": _expression, &"leg_set": _leg_set,
		&"head": _head_id, &"hairstyle": _hairstyle_id, &"hair_color": _hair_color_id,
		&"beard": _beard_id, &"moustache": _moustache_id,
		&"helmet": _helmet_id, &"armor": _armor, &"amulet": _amulet_id,
	}
