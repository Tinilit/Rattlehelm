class_name FighterRig
extends Node2D

const BODY := preload("res://actors/ironpass/ironpass_body.gd")
const GAIT := preload("res://actors/ironpass/gait_solver.gd")
const PROFILES := preload("res://actors/ironpass/gait_profiles.gd")
const ACTIONS := preload("res://actors/ironpass/action_poses.gd")
const WARDROBE := preload("res://actors/ironpass/ironpass_wardrobe.gd")
const WARDROBE_PARTS := preload("res://actors/ironpass/wardrobe/parts.gd")
const FLASK := preload("res://ui/flask.svg")
const KNIFE_TIMING := preload("res://actors/combat/knife_throw_timing.gd")
const LOCOMOTION := [&"walk", &"run", &"charge"]
const SWORD_TIP := Vector2(39.12, -78.0)
const BLADE_ROOT := Vector2(9.84, -17.28)
const OFFHAND_GUARD_ANGLE := 12.0
const GAIT_RATE_LIMIT := 1.45
const DEATH_DURATION := 0.90
const TAKEOFF_TICKS := 3.0
const LAND_TICKS := 7.0
const JUMP_SPEED := 515.0

@export var palette_tint := Color.WHITE
@export var goblin_skin := false

@onready var _facing_node: Node2D = $Facing
@onready var _body: BODY = $Facing/Body

var _gait := GAIT.new()
var _actions := ACTIONS.new()
var _wardrobe := WARDROBE.new()
var _appearance := PackedInt32Array(WARDROBE_PARTS.DEFAULT)
var _slots: Dictionary[StringName, Marker2D]
var _socket: Marker2D
var _flask: Sprite2D
var _knife: Sprite2D
var _native_tip: Marker2D
var _native_blade: Marker2D
var _held: Node2D
var _tip: Marker2D
var _blade_root: Marker2D
var _offhand_tip: Marker2D
var _offhand_blade_root: Marker2D
var _striking_offhand := false
var _bashing_with_shield := false
var _offhand: StringName
var _clip: StringName
var _context: StringName
var _revision := -1
var _facing := 1
var _elapsed := 0.0
var _phase := 0.0
var _pose: Dictionary
var _entry_pose: Dictionary


func _ready() -> void:
	_body.modulate = palette_tint
	_socket = _make_anchor(_body.pivot_for(&"weapon"), &"WeaponSocket")
	_native_tip = _make_anchor(_socket, &"Tip", SWORD_TIP)
	_native_blade = _make_anchor(_socket, &"BladeRoot", BLADE_ROOT)
	var second_sword := _body.offhand_sword_pivot()
	_offhand_tip = _make_anchor(second_sword, &"Tip", SWORD_TIP)
	_offhand_blade_root = _make_anchor(second_sword, &"BladeRoot", BLADE_ROOT)
	_tip = _native_tip
	_blade_root = _native_blade
	_add_wearable_anchors()
	_wardrobe.attach(_body)
	if goblin_skin:
		_wardrobe.apply_goblin()
	else:
		_wardrobe.apply(_appearance)

	_flask = Sprite2D.new()
	_flask.texture = FLASK
	_flask.scale = Vector2.ONE * 0.52
	_flask.position = Vector2(20.5, 28.0)
	_flask.hide()
	_body.pivot_for(&"arm_screen_left").add_child(_flask)
	_knife = Sprite2D.new()
	_knife.name = &"Knife"
	_knife.texture = KNIFE_TIMING.TEXTURE
	_knife.centered = false
	_knife.offset = -KNIFE_TIMING.GRIP
	_knife.scale = Vector2.ONE / BODY.SCALE
	_knife.hide()
	_body.offhand_socket().add_child(_knife)
	_body.show_offhand(_offhand)


func equip(weapon: WeaponDef) -> void:
	var sword := weapon != null and weapon.id == &"sword"
	var next: Node2D
	var next_grip: Marker2D
	var next_tip: Marker2D
	if weapon != null and not sword:
		if weapon.held_scene == null:
			return
		var item := weapon.held_scene.instantiate()
		next = item as Node2D
		if next != null:
			next_grip = next.get_node_or_null(^"Grip") as Marker2D
			next_tip = next.get_node_or_null(^"Tip") as Marker2D
		if next_grip == null or next_tip == null:
			item.free()
			return

	if is_instance_valid(_held):
		_socket.remove_child(_held)
		_held.queue_free()
	_held = next
	_body.get_part(&"weapon").visible = sword
	_body.get_part(&"grip_fingers").visible = weapon != null
	_tip = _native_tip if sword else null
	_blade_root = _native_blade if sword else null
	if _held != null:
		_socket.add_child(_held)
		var grip_point := _held.to_local(next_grip.global_position)
		var axis := _held.to_local(next_tip.global_position) - grip_point
		_held.rotation = SWORD_TIP.angle() - axis.angle()
		_held.position = -_held.transform.basis_xform(grip_point)
		_tip = next_tip
		_blade_root = _held.get_node_or_null(^"BladeRoot") as Marker2D


func equip_wearable(slot: StringName, wearable: PackedScene) -> bool:
	var mount: Marker2D = _slots.get(slot)
	if mount == null:
		return false
	var item: Node2D
	if wearable != null:
		var candidate := wearable.instantiate()
		item = candidate as Node2D
		if item == null:
			candidate.free()
			return false
	if slot == &"OffHandGear":
		equip_offhand(&"")
	else:
		_clear_mount(mount)
	if item != null:
		mount.add_child(item)
	return true


func equip_offhand(equipment: StringName) -> void:
	if equipment not in [&"", &"shield", &"sword"]:
		return
	_offhand = equipment
	if equipment != &"sword":
		_striking_offhand = false
	if equipment != &"shield":
		_bashing_with_shield = false
	if not is_node_ready():
		return
	_clear_mount(_slots[&"OffHandGear"])
	_body.show_offhand(_offhand if _context != &"flask" and _clip != &"knife" else &"")


func current_offhand() -> StringName:
	return _offhand


func equip_appearance(selection: PackedInt32Array) -> void:
	_appearance = WARDROBE_PARTS.normalize(selection)
	if is_node_ready() and not goblin_skin:
		_wardrobe.apply(_appearance)


func appearance_feature_visible(slot: int) -> bool:
	return _wardrobe.feature_visible(slot)


func offhand_socket() -> Marker2D:
	return _body.offhand_socket()


func knife_release_point() -> Vector2:
	return _knife.global_position


func sample(
	clip: StringName, revision: int, facing: int, height: float, delta: float,
	attack: AttackDef = null, action_tick: int = -1, move_speed: float = 0.0,
	vertical_speed: float = 0.0, context: StringName = &"", offhand_strike: bool = false,
	hurt_progress: float = -1.0, hurt_direction: float = -1.0
) -> void:
	_update_clock(clip, revision, context, delta, action_tick)
	if facing != _facing:
		_facing = facing
		_facing_node.transform = Transform2D(Vector2(float(facing), 0.0), Vector2.DOWN, Vector2.ZERO)
		_facing_node.reset_physics_interpolation()
	position = CombatSpace.project(Vector2.ZERO, height)

	var throwing_knife := clip == &"knife"
	var held_offhand := _offhand if context != &"flask" and not throwing_knife else &""
	_bashing_with_shield = (
		offhand_strike and clip == &"attack" and held_offhand == &"shield"
		and attack != null and attack.id == &"offhand_bash"
	)
	_striking_offhand = (
		offhand_strike and clip == &"attack" and held_offhand == &"sword"
		and (attack == null or attack.uses_blade_span)
	)
	var next_pose := _sample_pose(
		delta, attack, move_speed, vertical_speed, hurt_progress, hurt_direction, height <= 0.0 and vertical_speed <= 0.0
	)
	_body.show_offhand(held_offhand)
	if held_offhand == &"sword" and not _striking_offhand:
		next_pose[&"arm_screen_left"] = float(next_pose.get(&"arm_screen_left", 0.0)) + OFFHAND_GUARD_ANGLE
	var blend_time := 0.08 if clip == &"idle" or clip in LOCOMOTION else 0.05
	var active := attack != null and clip == &"attack" and _elapsed >= attack.startup * CombatSpace.STEP
	if not _entry_pose.is_empty() and _elapsed < blend_time and not active:
		_blend_entry(next_pose, smoothstep(0.0, blend_time, _elapsed))
	if clip in [&"jump", &"hurt"] or height > 0.0:
		# Jump and hurt poses use the fighter's gameplay height.
		next_pose[&"height"] = 0.0
	_pose = next_pose
	var sword_or_shield := clip == &"attack" and (
		attack == null or _bashing_with_shield or (attack.uses_blade_span and attack.id != &"air_slash")
	)
	var ground_strike := height <= 0.0 and vertical_speed <= 0.0 and (sword_or_shield or throwing_knife)
	_body.apply_pose(_pose, clip == &"die", ground_strike)
	if throwing_knife:
		_aim_knife_grip(ground_strike)
	_present_knife(throwing_knife)
	_flask.visible = context == &"flask" and _elapsed >= 4 * CombatSpace.STEP and _elapsed < 24 * CombatSpace.STEP
	if clip == &"die" and is_instance_valid(_held) and is_instance_valid(_tip):
		_body.keep_above_floor(_tip.global_position)


func weapon_edge() -> PackedVector2Array:
	var root_marker := _offhand_blade_root if _striking_offhand else _blade_root
	var tip := _offhand_tip if _striking_offhand else _tip
	if not is_instance_valid(root_marker) or not is_instance_valid(tip):
		return PackedVector2Array()
	return PackedVector2Array([root_marker.global_position, tip.global_position])


func shield_edge() -> PackedVector2Array:
	return _body.shield_edge(_facing) if _bashing_with_shield else PackedVector2Array()


func weapon_tip() -> Vector2:
	var tip := _offhand_tip if _striking_offhand else _tip
	return tip.global_position if is_instance_valid(tip) else global_position


func point_on_weapon(world_point: Vector2) -> Vector2:
	var tip := _offhand_tip if _striking_offhand else _tip
	if not is_instance_valid(tip):
		return world_point
	var grip := _body.offhand_socket() if _striking_offhand else _socket
	return Geometry2D.get_closest_point_to_segment(world_point, grip.global_position, tip.global_position)


func playback_position() -> float:
	return _elapsed


func current_clip() -> StringName:
	return _clip


func current_context() -> StringName:
	return _context


func get_part(id: StringName) -> Sprite2D:
	return _body.get_part(id)


func weapon_socket() -> Marker2D:
	return _socket


func _update_clock(clip: StringName, revision: int, context: StringName, delta: float, action_tick: int) -> void:
	var changed := clip != _clip or revision != _revision or context != _context
	if changed:
		if _clip not in LOCOMOTION or clip not in LOCOMOTION:
			_phase = 0.0
		_entry_pose = {} if _clip == &"die" else _pose
		_elapsed = 0.0
		_clip = clip
		_revision = revision
		_context = context
	else:
		_elapsed += maxf(delta, 0.0)
	if action_tick >= 0 and (clip not in [&"idle", &"walk", &"run", &"jump"] or context in [&"flask", &"takeoff", &"land"]):
		_elapsed = action_tick * CombatSpace.STEP


func _sample_pose(
	delta: float, attack: AttackDef, speed: float, vertical_speed: float,
	hurt_progress: float, hurt_direction: float, grounded: bool
) -> Dictionary:
	match _clip:
		&"walk", &"run", &"charge":
			return _gait_pose(delta, speed)
		&"attack":
			var phase := _attack_phase(attack)
			if attack != null and attack.id == &"kick":
				return _kick_pose(phase)
			if _bashing_with_shield:
				return _actions.pose_at(&"offhand_bash", phase)
			var pose := _actions.offhand_sword_pose(phase, BODY.OFFHAND_SWORD_ANGLE, OFFHAND_GUARD_ANGLE) if (
				_striking_offhand
			) else _actions.pose_at(&"attack", phase)
			if attack != null and attack.id == &"air_slash":
				pose[&"leg_screen_left"] += 7.0
				pose[&"leg_screen_right"] -= 9.0
			return pose
		&"knife":
			return _actions.knife_pose(_elapsed / CombatSpace.STEP)
		&"jump":
			return _actions.pose_at(&"jump", _jump_phase(vertical_speed))
		&"hurt":
			var progress := _elapsed / 0.32 if hurt_progress < 0.0 else hurt_progress
			return _actions.hurt_pose(progress, hurt_direction, grounded)
		&"die":
			return _actions.pose_at(&"die", _elapsed / DEATH_DURATION)
		_:
			return _idle_pose()


func _aim_knife_grip(plant_rear_boot: bool) -> void:
	var tick := _elapsed / CombatSpace.STEP
	if tick <= 0.0 or tick >= ACTIONS.KNIFE_SETTLE_TICK:
		return
	var hand := _body.offhand_socket()
	var arm := _body.pivot_for(&"arm_screen_left")
	var torso := _body.pivot_for(&"torso")
	var resting_grip := _facing_node.to_local(hand.global_position)
	var target := _actions.knife_grip_at(tick, resting_grip)
	var reach := torso.to_local(_facing_node.to_global(target)) - arm.position
	var grip: Vector2 = BODY.ART.PARTS[&"shield"][3]
	var shortest_sleeve := grip.y + BODY.OFFHAND_SLEEVE_TOP - BODY.OFFHAND_CUFF + 1.0
	var sleeve := sqrt(maxf(shortest_sleeve ** 2, reach.length_squared() - grip.x ** 2))
	_pose[&"arm_screen_left"] = rad_to_deg(angle_difference(Vector2(grip.x, sleeve).angle(), reach.angle()))
	_pose[&"offhand_extension"] = sleeve - grip.y
	# Resolve the wrist after adapting the body to its current boots and floor contact.
	_body.apply_pose(_pose, false, plant_rear_boot)


func _present_knife(throwing: bool) -> void:
	var release_time := KNIFE_TIMING.RELEASE_TICK * CombatSpace.STEP
	_knife.visible = throwing and _elapsed < release_time
	_slots[&"OffHandGear"].visible = not throwing
	if throwing:
		var arm := _body.pivot_for(&"arm_screen_left")
		var torso := _body.pivot_for(&"torso")
		_knife.rotation_degrees = float(_pose[&"knife_angle"]) - torso.rotation_degrees - arm.rotation_degrees


func _gait_pose(delta: float, speed: float) -> Dictionary:
	var profile: Dictionary = PROFILES.WALK if _clip == &"walk" else PROFILES.RUN
	if _clip == &"charge":
		profile = PROFILES.CHARGE
		speed = minf(speed, CombatSpace.SPEED.x)
	var gait := profile.duplicate()
	var duration := float(gait.duration)
	var stride := float(gait.stride)
	var travel := speed * duration * float(gait.duty) / BODY.SCALE
	var rate := 1.0
	if speed > 0.0:
		var minimum_stride := stride * 0.85
		var maximum_stride := 30.0 if _clip == &"walk" else 48.0
		gait[&"stride"] = clampf(maxf(stride, travel / GAIT_RATE_LIMIT), stride, maximum_stride)
		if travel < stride:
			gait[&"stride"] = clampf(travel, minimum_stride, stride)
		rate = clampf(travel / float(gait.stride), 0.25, GAIT_RATE_LIMIT)
	_phase = fposmod(_phase + maxf(delta, 0.0) * rate / duration, 1.0)
	return _gait.pose_at(gait, _phase, _clip != &"walk")


func _attack_phase(attack: AttackDef) -> float:
	if attack == null:
		return clampf(_elapsed / 0.60, 0.0, 1.0)
	var tick := _elapsed / CombatSpace.STEP
	var strike := float(attack.startup)
	var release := float(attack.startup + attack.active)
	if tick < strike:
		return lerpf(0.0, 0.501, tick / strike)
	if tick < release:
		return lerpf(0.501, 0.620, (tick - strike) / float(attack.active))
	return lerpf(0.620, 1.0, clampf((tick - release) / float(attack.recovery), 0.0, 1.0))


func _jump_phase(vertical_speed: float) -> float:
	var takeoff := ACTIONS.JUMP_TAKEOFF / ACTIONS.JUMP_DURATION
	var landing := (ACTIONS.JUMP_TAKEOFF + ACTIONS.JUMP_FLIGHT) / ACTIONS.JUMP_DURATION
	match _context:
		&"takeoff":
			return takeoff * clampf(_elapsed / (TAKEOFF_TICKS * CombatSpace.STEP), 0.0, 1.0)
		&"land":
			return lerpf(landing, 1.0, clampf(_elapsed / (LAND_TICKS * CombatSpace.STEP), 0.0, 1.0))
		_:
			var progress := 0.5 - 0.5 * clampf(vertical_speed / JUMP_SPEED, -1.0, 1.0)
			return lerpf(takeoff, landing, progress)


func _idle_pose() -> Dictionary:
	var wave := TAU * _elapsed / 1.60
	var breath := (1.0 - cos(wave)) * 0.5
	var lean := 0.68 * breath
	var body_shift := Vector2(0.20 * sin(wave), -0.86 * breath)
	var inverse_lean := deg_to_rad(-lean)
	var arm := 1.15 * breath
	if _context == &"flask":
		var lift := smoothstep(0.04, 0.17, _elapsed) * (1.0 - smoothstep(0.30, 0.43, _elapsed))
		arm -= 57.0 * lift
	return {
		&"torso": lean, &"head": -0.95 * breath + 0.22 * sin(wave),
		&"arm_screen_left": arm, &"arm_screen_right": -1.48 * breath + 0.30 * sin(wave),
		&"leg_screen_left": -lean, &"leg_screen_right": -lean,
		&"shift": body_shift,
		&"left_shift": (GAIT.LEFT_HIP - body_shift).rotated(inverse_lean) - GAIT.LEFT_HIP,
		&"right_shift": (GAIT.RIGHT_HIP - body_shift).rotated(inverse_lean) - GAIT.RIGHT_HIP,
	}


func _kick_pose(phase: float) -> Dictionary:
	var raise := smoothstep(0.13, 0.50, phase) * (1.0 - smoothstep(0.62, 0.96, phase))
	var prepare := smoothstep(0.04, 0.23, phase) * (1.0 - smoothstep(0.25, 0.50, phase))
	return {
		&"torso": 4.0 * raise - 5.0 * prepare,
		&"head": -4.0 * raise,
		&"arm_screen_left": -13.0 * raise,
		&"arm_screen_right": 27.0 * raise,
		&"leg_screen_left": 6.0 * raise,
		&"leg_screen_right": -42.0 * raise + 12.0 * prepare,
		&"right_shift": Vector2(0.8, -2.65) * raise,
		&"shift": Vector2(3.5 * raise, 0.0),
	}


func _blend_entry(next_pose: Dictionary, amount: float) -> void:
	for id: StringName in BODY.ROTATING_PARTS:
		next_pose[id] = lerpf(float(_entry_pose.get(id, 0.0)), float(next_pose.get(id, 0.0)), amount)
	for id: StringName in [&"shift", &"left_shift", &"right_shift", &"left_base", &"right_base"]:
		var start: Vector2 = _entry_pose.get(id, Vector2.ZERO)
		next_pose[id] = start.lerp(next_pose.get(id, Vector2.ZERO), amount)
	next_pose[&"height"] = lerpf(float(_entry_pose.get(&"height", 0.0)), float(next_pose.get(&"height", 0.0)), amount)
	next_pose[&"offhand_extension"] = lerpf(
		_entry_pose.get(&"offhand_extension", 0.0), next_pose.get(&"offhand_extension", 0.0), amount
	)
	next_pose[&"offhand_mount"] = lerpf(
		_entry_pose.get(&"offhand_mount", BODY.OFFHAND_SWORD_ANGLE),
		next_pose.get(&"offhand_mount", BODY.OFFHAND_SWORD_ANGLE), amount
	)


func _add_wearable_anchors() -> void:
	var mounts := {
		&"HeadGear": [&"head", Vector2(-8.0, -43.0)],
		&"TorsoGear": [&"torso", Vector2(0.0, -28.0)],
		&"WaistGear": [&"torso", Vector2.ZERO],
		&"BackGear": [&"torso", Vector2(-26.0, -26.0)],
		&"NearShoulderGear": [&"arm_screen_right", Vector2.ZERO],
		&"FarShoulderGear": [&"arm_screen_left", Vector2.ZERO],
		&"NearArmGear": [&"arm_screen_right", Vector2(20.0, 23.0)],
		&"FarArmGear": [&"arm_screen_left", Vector2(6.0, 22.0)],
		&"HandGear": [&"arm_screen_right", Vector2(32.76, 32.09)],
		&"NearLegGear": [&"leg_screen_left", Vector2.ZERO],
		&"FarLegGear": [&"leg_screen_right", Vector2.ZERO],
		&"NearShinGear": [&"leg_screen_left", Vector2(0.0, 22.0)],
		&"FarShinGear": [&"leg_screen_right", Vector2(0.0, 22.0)],
		&"NearFootGear": [&"leg_screen_left", Vector2(9.0, 45.0)],
		&"FarFootGear": [&"leg_screen_right", Vector2(9.0, 45.0)],
	}
	for id: StringName in mounts:
		var definition: Array = mounts[id]
		_register_wearable_anchor(_body.pivot_for(definition[0]), id, definition[1])
	_register_wearable_anchor(_body.offhand_socket(), &"OffHandGear", Vector2.ZERO)


func _register_wearable_anchor(parent: Node2D, id: StringName, offset: Vector2) -> void:
	var anchor := _make_anchor(parent, id, offset)
	anchor.owner = self
	anchor.unique_name_in_owner = true
	_slots[id] = anchor


func _clear_mount(mount: Marker2D) -> void:
	for previous: Node in mount.get_children():
		mount.remove_child(previous)
		previous.queue_free()


func _make_anchor(parent: Node2D, id: StringName, offset := Vector2.ZERO) -> Marker2D:
	var anchor := Marker2D.new()
	anchor.name = id
	anchor.position = offset
	parent.add_child(anchor)
	return anchor
