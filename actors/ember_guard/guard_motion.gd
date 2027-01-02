extends RefCounted
## Shared live and review playback for Ember Guard's posed Skeleton2D.

signal attack_started(attack: StringName, side: StringName, serial: int)
signal strike_started(attack: StringName, side: StringName, serial: int)
signal strike_sampled(side: StringName, serial: int, previous: PackedVector2Array, current: PackedVector2Array)
signal reaction_started(state: StringName, direction: Vector2, fatal: bool)
signal ground_impact(world_position: Vector2, fatal: bool)
signal jump_landed(world_position: Vector2)
signal finisher_impact
signal loot_opened
signal loot_taken(equip: bool)
signal search_taken
signal display_taken
signal potion_drunk
signal breath_pulsed
signal breath_stopped
signal spell_released(spell: StringName, palm: Vector2, facing: int, frame_remaining: float)

const LOCOMOTION := preload("res://actors/ember_guard/guard_locomotion.gd")
const SMITH_GAIT := preload("res://actors/ember_guard/smith_gait.gd")
const RELAXED_POSES := preload("res://actors/ember_guard/guard_relaxed_poses.gd")
const JUMP_POSES := preload("res://actors/ember_guard/guard_jump_poses.gd")
const WALKABLE_AREA := preload("res://actors/ember_guard/guard_walkable_area.gd")
const TWO_HANDED := preload("res://actors/ember_guard/guard_two_handed.gd")
const FRONT_KICK := preload("res://actors/ember_guard/guard_front_kick.gd")
const GRAPPLE := preload("res://actors/ember_guard/guard_grapple.gd")
const Chasm := preload("res://game/chasm.gd")
const DRINK := preload("res://actors/ember_guard/guard_drink.gd")
const CRAFT := preload("res://actors/ember_guard/guard_craft.gd")
const LOOT := preload("res://actors/ember_guard/guard_loot.gd")
const REVIVE := preload("res://actors/ember_guard/guard_revive.gd")
const CAST := preload("res://actors/ember_guard/guard_cast.gd")
const SUMMON_RELEASE := CAST.SUMMON_RELEASE
const SUMMON_DURATION := CAST.SUMMON_DURATION
const ACTION_DURATION := {
	&"craft": CRAFT.DURATION, &"drink": DRINK.DURATION, &"loot": LOOT.DURATION, &"summon": SUMMON_DURATION,
}
const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const AMMO := preload("res://actors/ember_guard/guard_ammo.gd")
const RELOAD := preload("res://actors/ember_guard/guard_reload.gd")
const PISTOL := preload("res://actors/ember_guard/guard_pistol.gd")
const STUMBLE := preload("res://actors/ember_guard/guard_stumble.gd")
const ATTACKS := preload("res://actors/ember_guard/guard_attack_poses.gd")
const REACTIONS := preload("res://actors/ember_guard/guard_reaction_poses.gd")
const COMBO := [&"horizontal", &"reverse", &"overhead"]
const SIDES := [&"near", &"far"]
## Depth is foreshortened on screen, while gait speed remains in ground-plane units.
const GROUND_PROJECTION := WALKABLE_AREA.GROUND_PROJECTION
const STEP := 1.0 / 120.0
const EPSILON := 0.0000001
const STUN_GRACE := 1.0
const TURN_MARGIN := 14.0
const AIM_BODY := Rect2(-42.0, -181.0, 84.0, 188.0)
const AIM_SPEED := 20.0
const MOVEMENT_BLEND := 0.10
const STANCE_BLEND := 0.18
const ATTACK_BLEND := 0.048
const READYING_ATTACK_BLEND := 0.09
const FOOT_SETTLE := 0.100
const GAIT_ENTRY := 0.24
const GAIT_STEER_TIME := 0.048
const DEPTH_STRIDE_WIDTH := 0.74
const DEPTH_STRIDE_TRAVEL := 0.23
const DEPTH_SUPPORT_RAMP := 0.14
const DEPTH_REACH_MARGIN := 0.4
const MAX_CONTACT_CORRECTION := 4.0
const SWING_BLEND := 0.063
const ACCELERATION := 1550.0
const SPRINT_MULTIPLIER := 3.0
const LIGHTNING_SPRINT_DURATION := 4.0
const REACTION_BLEND := 0.044
const LIFT_POSE_PHASE := 0.16
const TUCK_POSE_PHASE := 0.43
const FATAL_IMPACT_PHASE := 0.70
const COMBAT_STANCE := &"combat"
const RELAXED_STANCE := &"relaxed"
const JUMP_PREPARATION := 0.075
const JUMP_TAKEOFF := 0.040
const JUMP_APEX_HALF := 0.022
const JUMP_LANDING := 0.113
const JUMP_IMPULSE := 294.0
const JUMP_GRAVITY := 960.0
# Clear the 105-unit upper tier, but keep the arc short enough to land
# on a 60-unit-deep standalone deck while running across the lane.
const DOUBLE_JUMP_IMPULSE := 492.0
const DOUBLE_JUMP_GRAVITY := 1800.0
# Carry over the low step when approaching the tall one from the side.
const DOUBLE_JUMP_PROJECTION := Vector2(1.15, GROUND_PROJECTION.y)
const BACKSTEP_IMPULSE := 192.0
const AIR_STEERING := 124.0
const JUMP_STATES := [&"jump_preparation", &"jump_takeoff", &"jump_rise", &"jump_apex", &"jump_fall", &"jump_landing"]
const JUMP_PHASES := [&"preparation", &"takeoff", &"rise", &"apex", &"fall", &"landing"]
const AIR_UPPER_FIELDS := [&"torso_deg", &"neck_deg", &"head_deg", &"scarf_tail_deg", &"expression",
	&"near_grip", &"far_grip", &"near_hand_deg", &"far_hand_deg", &"weapon_deg", &"near_weapon_deg", &"far_weapon_deg",
	&"near_arm_bend", &"far_arm_bend", &"near_wrist_alignment", &"far_wrist_alignment", &"far_carry_depth", &"layers", &"attack_side",
	&"two_hand_hilt", &"two_hand_deg"]
const AIR_IMPULSE_TIME := 0.044

enum JumpStage {PREPARATION, TAKEOFF, RISE, APEX, FALL, LANDING}

## Seconds of simulation time. Zero keeps AI and preview stances under explicit control.
var auto_relax_after := 0.0
var movement_multiplier := 1.0
# A tether pins the feet while leaving both weapon hands usable.
var rooted := false
var _lightning_sprint_left := 0.0
const TONIC_TIME := 30.0
var haste_left := 0.0
var titan_left := 0.0
# Crowds may sample locomotion less often without skipping attack boundaries.
var simulation_step := STEP
# The arena can coalesce visual samples. Collision-critical samples always
# reach the skeleton immediately, even within a single physics step.
var defer_paint := false
var _pending_paint: Dictionary = {}
var _overlay_pose: Dictionary = {}
var execution_invulnerable := false
## Set just before a fatal hit on the victim. Never affects ordinary reactions.
var execution_cut: StringName = &""
var combo_kick_chance := 0.05
## Encounter actors can retain their authored two-handed attack patterns.
var preserve_two_handed_patterns := false

# Player-only action rules. Reviews and AI keep the original animation clock.
var _player := false
var descent := Chasm.new()
var cheats_enabled := false:
	set(enabled):
		if not _player or cheats_enabled == enabled:
			return
		cheats_enabled = enabled
		_ammo.unlimited = enabled
		if enabled:
			if is_reloading():
				_resume_gait()
			_held_triggers.merge(_dry_triggers)
			_dry_triggers.clear()
		else:
			# Recheck any trigger held over the toggle against the real magazine.
			for side: StringName in SIDES:
				if _held_triggers.has(side) and not _ammo.loaded(side, _rig.held_item(side)):
					_held_triggers.erase(side)
					_rail_charge = 0.0
					set_trigger(side, true)
var _block_held := false
var _shield_lift := 0.0
var _painted_lift := 0.0
var _dash_duration := 0.18
var _dash_interval := 0.60
var _dash_speed := 0.0
var _dash_axis := Vector2.ZERO
var _dash_remaining := 0.0
var _dash_cooldown := 0.0
var _finisher_duration := 0.45
var _finisher_hand := &""
var _finisher_time := 0.0
var _moving_action := false
var _action_running := false
var _ready_at: Dictionary[StringName, float] = {}
# A hit freezes melee animation, but the firing mechanism keeps cycling.
var _action_clock := 0.0
var _gun_clock := 0.0
var _stun_grace_until := 0.0

var _rig: EmberGuard
var _state := &"idle"
var _facing := 1
var _speed := 0.0
var _phase := 0.0
var _plane_velocity := Vector2.ZERO
var _gait_direction := Vector2.ZERO
var _stance := COMBAT_STANCE
var _time_out_of_combat := 0.0
var _relaxed_clock := 0.0
var _stance_transition := false
var _pose: Dictionary
var _blend_from: Dictionary = {}
var _blend_time := 0.0
var _blend_duration := 0.0
var _keep_stride := false
var _hilt_blend_arc := Vector2.ZERO
var _foot_locks: Dictionary[StringName, Vector2] = {}
var _foot_offsets: Dictionary[StringName, Vector2] = {}
var _foot_releases: Dictionary[StringName, Vector3] = {}
var _settle_from: Dictionary = {}
var _settle_time := 0.0
var _in_place := false

var _jump_index := -1
var _jump_count := 0
var _jump_time := 0.0
var _jump_velocity := Vector2.ZERO
var _jump_speed := 0.0
var _jump_effort := 0.0
var _descent_span := 0.0
var _jump_edges := PackedFloat64Array()
var _jump_base: Dictionary = {}
var _jump_source: Dictionary = {}
var _jump_takeoff_pose: Dictionary = {}

var _attack := &""
var _prop_pose: Dictionary
var _drink_item: StringName
var drink_slot := 0
var _craft_item := -1
var _craft_pool: Array[int] = []
var _loot_spot := Vector2.INF
var _loot_facing := 1
var _loot_reward: StringName
var _draw_loot := false
var _loot_display := false
var _spell := &""
var _cast_time := 0.0
var _breath_pulses := 0
var _cast_side := &""
var _holding_lightning := false
var _cast_cooldown := 0.0
var _aim_world := Vector2.INF
var _aim_direction := Vector2.ZERO
var _pending_shots: Array[StringName] = []
var _held_triggers: Dictionary[StringName, StringName] = {}
var _preview_lower: Dictionary[StringName, bool] = {}
var _rail_charge := 0.0
var _rail_brace := 0.0
# Remember a physically held trigger on an empty magazine without treating
# the character as firing or scheduling a shot until a manual reload completes.
var _dry_triggers: Dictionary[StringName, StringName] = {}
var _shot_cooldown: Dictionary[StringName, float] = {&"near": 0.0, &"far": 0.0}
var _recoil: Dictionary[StringName, float] = {&"near": 0.0, &"far": 0.0}
var _gun_lift := 0.0
# Each side returns to carry independently, without waiting for the combat stance timer.
var _handgun_lift: Dictionary[StringName, float] = {&"near": 0.0, &"far": 0.0}
var _firing_side := &"near"
var _ammo: AMMO
var _reload: RELOAD
var _reload_base: Dictionary
var front_kick_enabled := false
var _front_kick: FRONT_KICK
var _air_attack := false
var _air_ground_pose: Dictionary = {}
var _attack_side := &""
var _attack_item := &""
var _weapon_profile := &""
var _profile: Dictionary = {}
var _attack_time := 0.0
var _serial := 0
# Zero until first contact, then the facing of the last sampled blade.
var _strike_facing := 0
var _queued_attack := &""
var _queued_side := &""
var _queued_default := false
var _combo_step := 0
var _combo_near := &""
var _combo_far := &""
var _next_hand := &"near"
var _hitstop := 0.0
var _tick_remaining := STEP

var _damage: GuardDamageProfile
var _stumble: STUMBLE
var _state_time := 0.0
var _reaction_time := 0.0
var _impulse_direction := Vector2.ZERO
var _knockback := Vector2.ZERO
var _relaunched := false
var _visual_height := 0.0
# Elevation of the floor the actor is standing on. During a jump the
# trajectory owns absolute height until the boots cross a raised surface.
var _platform_height := 0.0
var _painted_platform := 0.0
var _above_deck := false
var _drop_speed := 0.0
var _edge_clearance := Vector2.ZERO
var _plant_at := Vector2.ZERO
var _takeoff_time := 0.0
var _flight_time := 0.0
var _launch_height := 0.0
var _launch_speed := 0.0
var _launch_gravity := 0.0
var _flight_pose_start := LIFT_POSE_PHASE
var _impact_sent := false
var _fatal := false
var _air_reaction_clock := false
var _air_impulse := Vector2.ZERO


func _init(rig: EmberGuard, initial_stance: StringName = COMBAT_STANCE, paint_initial := true) -> void:
	_rig = rig
	_facing = -1 if _rig.transform.x.x < 0.0 else 1
	_pose = _rig.motion_base_pose()
	if initial_stance == RELAXED_STANCE:
		_stance = RELAXED_STANCE
	# A pooled demon is re-equipped and reset before it is first shown.
	if not paint_initial:
		return
	if _stance == RELAXED_STANCE or RELAXED_POSES.has_free_arm(_pose):
		_set_pose(_standing_pose(_pose, true))


func configure_player(speed: float, dash_duration: float, dash_cooldown: float, dash_speed: float) -> void:
	_player = true
	_rig.enable_player_shadow()
	if _ammo == null:
		reset_ammo()
	front_kick_enabled = true
	movement_multiplier = speed
	_dash_duration = maxf(STEP, dash_duration)
	_dash_interval = maxf(0.0, dash_cooldown)
	_dash_speed = maxf(0.0, dash_speed)


func combat_state() -> StringName:
	return _state


func visual_height() -> float:
	return _visual_height + _platform_height


func plane_knockback_velocity() -> Vector2:
	return _knockback


func attack_id() -> int:
	return _serial


func attack_name() -> StringName:
	return _attack


func combat_snapshot() -> Dictionary:
	# Avoid copying each enemy's attack profile and presentation data every tick.
	return {&"state": _state, &"attack": _attack, &"attack_id": _serial, &"facing": _facing,
		&"knockback_velocity": _knockback.x, &"plane_knockback_velocity": _knockback,
		&"visual_height": visual_height()}


func get_stance() -> StringName:
	return _stance


func facing() -> int:
	return _facing


# Hold through recovery, but do not grant protection during the swing,
# a jump, hitstun, casting or an interaction.
func set_blocking(held: bool) -> void:
	_block_held = held and _rig.has_shield()
	if _block_held:
		cancel_triggers()
		set_stance(COMBAT_STANCE)


func is_blocking() -> bool:
	return _block_held and _rig.has_shield() and _free_on_ground() and _spell.is_empty()


func blocks(direction: Vector2) -> bool:
	return is_blocking() and direction.x * _facing < -EPSILON


func protection(blocked: bool) -> int:
	var amount := _rig.armor_rating()
	if blocked and _rig.has_shield():
		amount += EmberGuard.SHIELD_BLOCK
	return mini(100, amount)


func set_stance(stance: StringName) -> bool:
	if stance == RELAXED_STANCE and is_blocking():
		return false
	if not can_switch_stance() or stance not in [COMBAT_STANCE, RELAXED_STANCE]:
		return false
	_time_out_of_combat = 0.0
	if stance == _stance:
		return true
	_stance = stance
	_change_state(_state, STANCE_BLEND)
	_stance_transition = true
	if _state == &"idle":
		_settle_from = _pose
		_settle_time = 0.0
	return true


func toggle_stance() -> bool:
	return set_stance(RELAXED_STANCE if _stance == COMBAT_STANCE else COMBAT_STANCE)


func _advance_auto_relax(step: float) -> void:
	if auto_relax_after <= 0.0 or _stance != COMBAT_STANCE:
		return
	if is_blocking() or _damage != null or not _attack.is_empty() or _state in [&"cast", &"dash", &"finisher", &"reload"] \
			or not _held_triggers.is_empty() or not _pending_shots.is_empty():
		_time_out_of_combat = 0.0
		return
	_time_out_of_combat += step
	# A jump, crafting or looting can delay the transition without restarting the clock.
	if _time_out_of_combat >= auto_relax_after - EPSILON:
		set_stance(RELAXED_STANCE)


func _free_on_ground() -> bool:
	return _state in [&"idle", &"walk", &"run"] and _damage == null and _hitstop <= EPSILON and not _loot_spot.is_finite()


func can_switch_stance() -> bool:
	return _free_on_ground() and _held_triggers.is_empty() and _pending_shots.is_empty() and _recoil_time() <= EPSILON


func _recoil_time() -> float:
	return maxf(_recoil.near, _recoil.far)


func _is_stance_transitioning() -> bool:
	return _stance_transition and _blend_time < _blend_duration - EPSILON


func _attack_entry_blend(startup: float) -> float:
	var readying := _stance == RELAXED_STANCE or _is_stance_transitioning()
	return minf(startup, READYING_ATTACK_BLEND if readying else ATTACK_BLEND)


func advance(delta: float, move_axis: float, running: bool, bounds: Vector2 = Vector2(-INF, INF)) -> void:
	_advance(delta, Vector2(move_axis, 0.0), running, bounds, null, false)


func advance_2d(delta: float, move_axis: Vector2, running: bool, area: WALKABLE_AREA,
		guided_aim := Vector2.INF) -> void:
	var cursor := _aim_world
	if guided_aim.is_finite():
		_aim_world = guided_aim
	_advance(delta, move_axis, running, Vector2(-INF, INF), area, false)
	if _player and area != null:
		# The platform's front lip occludes ground-level boots at its sides.
		# Only draw over it while the boots actually clear the lid.
		var support := area.landing_at(_rig.position, visual_height()).z
		_set_above_deck(support > 0.0 or _edge_clearance.y > 0.0 or _edge_clearance.x != 0.0)
		_rig.set_shadow_height(support, visual_height() > support + 1.0)
	if guided_aim.is_finite():
		_aim_world = cursor


func _set_above_deck(above: bool) -> void:
	if above != _above_deck:
		_rig.z_index += 1 if above else -1
		_above_deck = above


func advance_in_place(delta: float, running: bool = true) -> void:
	_advance(delta, Vector2(float(_facing), 0.0), running, Vector2(-INF, INF), null, true)


func is_jumping() -> bool:
	return _jump_index >= 0


func is_dashing() -> bool:
	return _dash_remaining > EPSILON


func request_dash(axis: Vector2) -> bool:
	if rooted or not _player or _dash_cooldown > EPSILON or is_dashing() or not axis.is_finite() \
			or _damage != null or _looting() or _state in [&"craft", &"drink", &"finisher"]:
		return false
	# Dash can break startup, active contact or a frozen attack.
	_hitstop = 0.0
	_clear_attack()
	_clear_cast()
	cancel_triggers()
	_clear_foot_locks()
	_speed = 0.0
	_dash_axis = Vector2(_facing, 0) if axis.is_zero_approx() else axis.normalized()
	_dash_cooldown = _dash_interval
	_dash_remaining = _dash_duration
	if is_jumping():
		_jump_velocity = _dash_axis * _jump_velocity.length()
		_begin_pose_blend(0.06)
	else:
		_change_state(&"dash", 0.055)
		if _pose.has(&"two_hand_deg") and cos(deg_to_rad(_pose.two_hand_deg)) < 0.0:
			_hilt_blend_arc = Vector2(0, -26)
	_settle_from = {}
	return true


func _step_dash(step: float, bounds: Vector2, area: WALKABLE_AREA) -> void:
	# Integrate the easing curve at both ends so even a partial tick travels
	# the same distance. The normal ground sweep still clips against scenery.
	var start := 1.0 - _dash_remaining / _dash_duration
	var end := start + step / _dash_duration
	var distance := _dash_speed * step * (1.38 - 0.38 * (start + end))
	_move_on_plane(_dash_axis * distance * GROUND_PROJECTION * _body_scale(), bounds, area)
	if is_jumping():
		_step_jump(step, Vector2.ZERO, bounds, area, step)
	else:
		var pose := _rig.motion_base_pose()
		var drive := sin(PI * end)
		var lean := _dash_axis.x * _facing
		pose.pelvis += Vector2(lean * 4.0, 8.0) * drive
		pose.torso_deg += lean * 19.0 * drive
		pose.neck_deg -= lean * 8.0 * drive
		pose.scarf_tail_deg = -lean * 36.0 * drive
		pose.fit_standing_knees = false
		pose.near_sole += Vector2(-12.0, -5.0) * drive
		pose.far_sole += Vector2(8.0, -2.0) * drive
		pose.near_planted = false
		pose.far_planted = false
		_apply_pose(pose, step)
	_dash_remaining = maxf(0.0, _dash_remaining - step)
	if not is_dashing() and not is_jumping():
		_change_state(&"idle", 0.065)


## Call after a successful equipment change. Preserve any incoming hit,
## airborne trajectory and action cooldowns, including those of stored guns.
func cancel_for_equipment() -> void:
	_block_held = false
	_shield_lift = 0.0
	_lower_firearms(_rig.has_firearm())
	if _damage != null:
		return
	if _state == &"finisher":
		# The lethal strike already reserved this enemy. Resolve it once so
		# a weapon switch cannot leave an untargetable enemy in the room.
		if _finisher_time < _finisher_duration * 0.52 - EPSILON:
			finisher_impact.emit()
		execution_invulnerable = false
		_finisher_time = 0.0
	_hitstop = 0.0
	_dash_remaining = 0.0
	_loot_spot = Vector2.INF
	_clear_attack()
	_clear_cast()
	_next_hand = &"near"
	if is_jumping():
		# Takeoff and landing normally share one cached grip. Refit the arms
		# without resetting flight time, vertical speed or the jump count.
		_jump_base = _standing_pose(_rig.motion_base_pose())
		_begin_pose_blend(MOVEMENT_BLEND)
	elif _state not in [&"idle", &"walk", &"run"]:
		_resume_gait()


func cancel_recovery() -> bool:
	if not _player:
		return can_switch_stance()
	if _hitstop > EPSILON or _damage != null or is_jumping() or is_dashing() or _looting():
		return false
	if not _spell.is_empty() and (_holding_lightning or _cast_time < CAST.RELEASE + 0.045 - EPSILON):
		return false
	if _state == &"attack":
		var release := FRONT_KICK.RECOIL if _front_kick != null else float(_profile.active.y) + 0.035
		if _attack_time < release - EPSILON:
			return false
		_finish_attack()
	if _state == &"cast":
		_clear_cast()
		_resume_gait()
	if not _free_on_ground() or not _pending_shots.is_empty():
		return false
	for hand: StringName in SIDES:
		var recoil: float = GUNS.RECOVERY.get(_rig.held_item(hand), 0.0)
		if _recoil[hand] > maxf(0.0, recoil - 0.035) + EPSILON:
			return false
	cancel_triggers()
	_recoil.near = 0.0
	_recoil.far = 0.0
	return true


func request_finisher(direction: int, duration: float, contact_side: StringName = &"") -> bool:
	if is_blocking():
		return false
	if not _player or not is_finite(duration) or duration <= 0.0:
		return false
	if not contact_side.is_empty():
		# Called from the active blade sample. Keep the hand that landed
		# the critical instead of switching to a gun in the opposite hand.
		if _state != &"attack" or _attack_side != contact_side or _air_attack or _front_kick != null \
				or not _spell.is_empty() or not _pending_shots.is_empty():
			return false
		_clear_attack()
		cancel_triggers()
	elif not cancel_recovery():
		return false
	if direction != 0:
		_face(signi(direction))
	_stance = COMBAT_STANCE
	_finisher_duration = duration
	_finisher_time = 0.0
	_finisher_hand = _rig.primary_weapon_hand() if contact_side.is_empty() else contact_side
	execution_invulnerable = true
	_speed = 0.0
	_change_state(&"finisher", 0.06)
	_clear_foot_locks()
	return true


func _step_finisher(step: float) -> void:
	# This pose has exactly one contextual hit. It never arms a normal
	# weapon sweep or queues a round, even for a held automatic weapon.
	var impact := _finisher_duration * 0.52
	var before := _finisher_time
	_finisher_time += step
	var phase := _finisher_time / _finisher_duration
	var pose := _rig.motion_base_pose()
	# The mobile backpack can replace the attacking blade while paused.
	if _rig.held_profile(_finisher_hand) == &"none":
		_finisher_hand = _rig.primary_weapon_hand()
	var item := _rig.held_item(_finisher_hand)
	if _rig.is_firearm(_finisher_hand):
		_gun_lift = move_toward(_gun_lift, 1.0, step / PISTOL.RAISE)
		var punch := smoothstep(0.30, 0.52, phase) - smoothstep(0.52, 0.86, phase)
		pose.pelvis += Vector2(7.0, 5.0) * punch
		pose.torso_deg += 12.0 * punch
		pose.expression = &"effort"
		if before < impact - EPSILON and _finisher_time >= impact - EPSILON:
			_recoil[_finisher_hand] = GUNS.RECOVERY[item]
	elif _rig.held_profile(_finisher_hand) == &"none":
		pose = CAST.sample(pose, CAST.RELEASE * phase / 0.52, false)
	else:
		var shared := not _rig.two_handed_item().is_empty()
		var attack := &"heavy" if shared and not preserve_two_handed_patterns else &"overhead"
		var timing := _attack_profile(attack, _finisher_hand)
		var contact := (float(timing.active.x) + float(timing.active.y)) * 0.5
		var t := contact * phase / 0.52 if phase <= 0.52 else lerpf(contact, timing.duration, (phase - 0.52) / 0.48)
		if shared:
			pose = TWO_HANDED.sample(attack, t, timing, pose, false, preserve_two_handed_patterns)
		else:
			pose = ATTACKS.sample(attack, _finisher_hand, t, pose,
				_rig.held_profile(_finisher_hand), _rig.held_tempo(_finisher_hand))
	_apply_pose(pose, step)
	if before < impact - EPSILON and _finisher_time >= impact - EPSILON:
		finisher_impact.emit()
	if _finisher_time >= _finisher_duration - EPSILON:
		execution_invulnerable = false
		_change_state(&"idle", 0.065)


func apply_tonic(item: StringName) -> void:
	if item == &"haste_potion":
		haste_left = TONIC_TIME
	elif item == &"titan_potion":
		titan_left = TONIC_TIME
		_rig.titan_active = true


func clear_tonics() -> void:
	haste_left = 0.0
	titan_left = 0.0
	_rig.titan_active = false
	_rig.set_titan_scale(1.0)


func _tick_tonics(delta: float) -> void:
	if haste_left > 0.0:
		haste_left = maxf(0.0, haste_left - delta)
		if haste_left <= EPSILON:
			haste_left = 0.0
			if _lightning_sprint_left <= 0.0:
				_limit_sprint()
	if titan_left > 0.0:
		titan_left = maxf(0.0, titan_left - delta)
		if titan_left <= EPSILON:
			titan_left = 0.0
			_rig.titan_active = false
			_rig.set_titan_scale(1.0)
			return
		_rig.set_titan_scale(move_toward(_rig.titan_scale, 1.0 + smoothstep(0.0, 0.25, titan_left), delta * 6.5))


func charge_lightning_sprint() -> void:
	if _player and _rig.held_item(&"far") == EmberGuard.CRYSTAL_STAFF:
		_lightning_sprint_left = LIGHTNING_SPRINT_DURATION


func clear_lightning_sprint() -> void:
	if _lightning_sprint_left <= 0.0:
		return
	_lightning_sprint_left = 0.0
	if haste_left <= 0.0:
		_limit_sprint()


func _limit_sprint() -> void:
	# An airborne player must not carry the bonus past the end of the spell.
	var limit := LOCOMOTION.RUN_SPEED * movement_multiplier
	_speed = minf(_speed, limit)
	if is_jumping():
		_jump_speed = minf(_jump_speed, limit)
		_jump_velocity = _jump_velocity.limit_length(limit)


func _tick_lightning_sprint(delta: float) -> void:
	if _lightning_sprint_left <= delta + EPSILON:
		clear_lightning_sprint()
	else:
		_lightning_sprint_left -= delta


func _lightning_sprint_active() -> bool:
	return haste_left > 0.0 or (_lightning_sprint_left > 0.0 and _rig.held_item(&"far") == EmberGuard.CRYSTAL_STAFF)


func _travel_speed(running: bool) -> float:
	if _lightning_sprint_active() and not _looting():
		return LOCOMOTION.RUN_SPEED * movement_multiplier * SPRINT_MULTIPLIER
	return LOCOMOTION.speed(running) * movement_multiplier


func request_jump(move_axis: Vector2 = Vector2.ZERO, running: bool = false) -> bool:
	if rooted or _drop_speed > 0.0 or not move_axis.is_finite():
		return false
	if is_jumping():
		if not _can_double_jump():
			return false
		# Re-launch from the current body pose, independently of a live
		# swing, aim, or recoil. Their own clocks and hit IDs continue.
		_jump_takeoff_pose = _flight_pose()
		if not move_axis.is_zero_approx():
			_jump_speed = _travel_speed(running)
			_direct_jump(move_axis.limit_length())
		_launch_jump(_visual_height, 0.0, DOUBLE_JUMP_IMPULSE, DOUBLE_JUMP_GRAVITY)
		return true
	if not _free_on_ground() and not cancel_recovery():
		return false
	# Pending shots and recoil keep their own clocks across takeoff.
	var axis := move_axis.limit_length()
	var current_speed := _plane_velocity / (GROUND_PROJECTION * _body_scale())
	var stride_speed := _travel_speed(running or _state == &"run")
	_jump_speed = stride_speed if not axis.is_zero_approx() or not current_speed.is_zero_approx() else LOCOMOTION.speed(false)
	_jump_velocity = current_speed.limit_length(_jump_speed)
	if has_aim():
		_face_aim()
	_direct_jump(axis)
	_start_jump(JUMP_IMPULSE)
	return true


# Automatic crossings start on the bank, independent of a zombie's walk
# speed. The usual takeoff, arc, landing and combat interruptions still run.
func request_gap_jump(landing: Vector2) -> bool:
	if rooted or not _free_on_ground() or visual_height() > 0 or descent.active:
		return false
	var travel := (landing - _rig.position) / GROUND_PROJECTION
	if travel.length() > 178.0 or not travel.is_finite():
		return false
	var flight := 2.0 * JUMP_IMPULSE / JUMP_GRAVITY
	_jump_velocity = travel / (flight * _body_scale())
	_jump_speed = _jump_velocity.length()
	_jump_effort = clampf(_jump_speed / LOCOMOTION.RUN_SPEED, 0.0, 1.0)
	_start_jump(JUMP_IMPULSE)
	return true


# A low, committed backward bound. The same flight and landing code sweeps
# the ground footprint and transfers momentum on a lethal interruption.
func request_backstep(heading: int, distance: float) -> bool:
	if not _free_on_ground() or absi(heading) != 1 or distance <= 0:
		return false
	_face(heading)
	var flight := 2.0 * BACKSTEP_IMPULSE / JUMP_GRAVITY
	_jump_speed = distance / (flight * _body_scale())
	_jump_velocity = Vector2(-heading * _jump_speed, 0)
	_jump_effort = clampf(_jump_speed / LOCOMOTION.RUN_SPEED, 0.0, 1.0)
	_start_jump(BACKSTEP_IMPULSE)
	return true


func _start_jump(impulse: float) -> void:
	_jump_base = _standing_pose(_rig.motion_base_pose())
	_jump_source = _pose.duplicate()
	var takeoff := _rig.kick_entry()
	_jump_source[&"pelvis"] = takeoff.pelvis
	if _rig.body_type() == &"smith":
		# Return the solved hip to controller space before blending into takeoff.
		_jump_source.pelvis -= SMITH_GAIT.RIG.RETARGET_PELVIS
	for side: StringName in SIDES:
		var contact: Dictionary = takeoff[side]
		_jump_source[_side_key(side, "sole")] = contact.point
		_jump_source[_side_key(side, "floor_y")] = contact.floor_y
		_jump_source[_side_key(side, "planted")] = contact.planted
		_jump_source[_side_key(side, "foot_deg")] = rad_to_deg(contact.pitch)
	_jump_takeoff_pose = JUMP_POSES.preparation(_jump_base, _jump_source, 1.0, _jump_effort)
	_change_state(JUMP_STATES[JumpStage.PREPARATION], 0.0)
	_clear_foot_locks()
	_launch_jump(0.0, JUMP_PREPARATION, impulse, JUMP_GRAVITY)


func _can_double_jump() -> bool:
	return _jump_count == 1 and _jump_in_flight() and _visual_height > EPSILON and not is_dashing()


func _direct_jump(axis: Vector2) -> void:
	# Travel and facing are independent. Backward input uses the same
	# launch, gravity, steering and collision sweep as forward input.
	if not axis.is_zero_approx():
		var direction := axis.normalized()
		var momentum := maxf(_jump_velocity.dot(direction), 0.83 * _jump_speed) * axis.length()
		_jump_velocity = direction * momentum
	_jump_effort = clampf(_jump_velocity.length() / LOCOMOTION.RUN_SPEED, 0.0, 1.0)


func _launch_jump(height: float, delay: float, impulse: float, gravity: float) -> void:
	_set_launch(height, impulse, delay, gravity)
	var apex := _takeoff_time + _launch_speed / _launch_gravity
	var touchdown := _takeoff_time + _flight_time
	_descent_span = touchdown - apex
	_jump_edges = PackedFloat64Array([_takeoff_time, _takeoff_time + JUMP_TAKEOFF,
		apex - JUMP_APEX_HALF, apex + JUMP_APEX_HALF, touchdown, touchdown + JUMP_LANDING])
	_jump_count += 1
	_jump_index = JumpStage.PREPARATION if _jump_count == 1 else JumpStage.TAKEOFF
	_state = JUMP_STATES[_jump_index]
	_jump_time = 0.0


func request_kick(axis: Vector2) -> bool:
	if not _player or is_jumping() or not axis.is_finite() or not request_attack(&"kick"):
		return false
	# The planted foot fixes both the facing and depth before the swing.
	_front_kick.launch = Vector2(_facing, clampf(axis.y, -1.0, 1.0) * GROUND_PROJECTION.y).normalized()
	return true


func begin_brawl(kind: StringName, direction: int) -> bool:
	if not _player or is_blocking() or kind not in GRAPPLE.MOVES:
		return false
	if _state not in GRAPPLE.MOVES and not cancel_recovery():
		return false
	_face(direction)
	_stance = COMBAT_STANCE
	_start_prop_action(kind, 0.055 if kind != &"throw" else 0.0)
	return true


func begin_barrel(direction: int, throwing := false) -> bool:
	if not begin_brawl(&"throw" if throwing else &"lift", direction):
		return false
	_prop_pose.barrel = true
	return true


func begin_toss(direction: int) -> bool:
	if _state in GRAPPLE.MOVES or _state == &"drink" or not begin_brawl(&"throw", direction):
		return false
	_prop_pose.toss = true
	return true


func begin_stake(direction: int, heart: Vector2, stride: Vector2, hammer := false) -> bool:
	if not begin_brawl(&"stake", direction):
		return false
	_prop_pose.stake_aim = heart
	_prop_pose.stake_stride = stride
	_prop_pose.stake_hammer = hammer
	return true


func brawl_time() -> float:
	return _state_time


func end_brawl() -> void:
	if _state in GRAPPLE.MOVES:
		_resume_gait()


func _step_brawl(step: float, axis: Vector2, bounds: Vector2, area: WALKABLE_AREA) -> void:
	_state_time += step
	if _state == &"stake":
		var stride := smoothstep(0, 0.23, _state_time) - smoothstep(0, 0.23, _state_time - step)
		if stride > 0.0:
			_move_on_plane(_prop_pose.stake_stride * stride, bounds, area)
		_apply_pose(GRAPPLE.Stake.sample(_prop_pose, _state_time, _rig.to_local(_prop_pose.stake_aim)), step)
		return
	var pose := GRAPPLE.sample(_prop_pose, _state, _state_time)
	if _state == &"lift" and _state_time >= GRAPPLE.OVERHEAD:
		if has_aim():
			_face_aim()
		elif not is_zero_approx(axis.x):
			_face(1 if axis.x > 0 else -1)
		_step_ground_action(pose, step, axis, false, bounds, area)
	else:
		_apply_pose(pose, step)


func is_prone() -> bool:
	return _state in [&"knockdown", &"grounded"]


func time_until_get_up() -> float:
	if not is_prone():
		return 0.0
	var landing := _damage.landing_duration if _state == &"knockdown" else 0.0
	return maxf(EPSILON, landing + _damage.grounded_duration - _state_time)


func hold_down(seconds: float) -> void:
	if is_prone():
		var elapsed := _state_time if _state == &"grounded" else 0.0
		_damage.grounded_duration = maxf(_damage.grounded_duration, elapsed + seconds)


# The carrier owns the captive's position. Stop the old swing, spell and
# reaction clocks, including their pending impacts, until the landing.
func begin_carry() -> void:
	_clear_cast()
	_clear_attack()
	_clear_reaction()
	_clear_foot_locks()
	_lower_firearms()
	_hitstop = 0.0
	_speed = 0.0
	_block_held = false
	_shield_lift = 0.0
	_settle_from = {}
	_change_state(&"carried", 0.19)
	_prop_pose = REACTIONS.sample(&"grounded", 1.0, _rig.motion_base_pose(true), -1, 1)
	_prop_pose.hands_free = true
	_prop_pose.expression = &"pain"


func place_carried(height: float, roll: float, step: float) -> void:
	var pose := _mixed_pose(_prop_pose, step)
	_visual_height = maxf(0, height)
	pose.visual_lift = _visual_height
	pose.body_roll_deg = roll
	_set_pose(pose)
	flush_paint()


func land_throw(direction: Vector2, remaining := 0.0) -> void:
	_visual_height = 0.0
	_damage = GuardDamageProfile.preset(&"knockdown")
	_damage.grounded_duration = maxf(GRAPPLE.DOWN_TIME, remaining) - _damage.landing_duration
	_impulse_direction = direction
	_impact_sent = true
	_enter_reaction(&"knockdown", 0.0)
	flush_paint()
	ground_impact.emit(_rig.ground_impact_position(), false)


func kick_direction() -> Vector2:
	return _front_kick.launch if _front_kick != null else Vector2.ZERO


func request_attack(attack: StringName = &"", side: StringName = &"", move_axis: float = 0.0) -> bool:
	if is_blocking():
		return false
	if is_dashing() or _state in [&"finisher", &"reload", &"summon", &"carried"] or _state in GRAPPLE.MOVES:
		return false
	var paired := attack != &"kick" and _can_pair_cast(side)
	if not _spell.is_empty() and side == _cast_side and attack != &"kick":
		return false
	var shared := _rig.two_handed_item()
	var single_heavy := shared in TWO_HANDED.ITEMS and not preserve_two_handed_patterns
	if single_heavy and attack != &"kick":
		if attack not in [&"", &"heavy"] or _attack == &"heavy":
			return false
		attack = &"heavy"
		side = &"near"
	var automatic := _player and attack.is_empty() and side.is_empty() and not is_jumping() and not _air_attack
	if _player and not is_jumping():
		var change_action := (_state == &"cast" and not paired) or _front_kick != null or attack == &"kick" \
			or not _held_triggers.is_empty() or _recoil_time() > EPSILON
		if not paired and not _attack.is_empty() and (_profile.combo == Vector2.ZERO or _attack_time > _profile.combo.y):
			change_action = true
		if change_action and not cancel_recovery():
			return false
	if _looting() or _damage != null or _state in [&"craft", &"drink"] or (_state == &"cast" and not paired) \
			or (is_jumping() and not _jump_in_flight() and not _air_attack):
		return false
	if not _held_triggers.is_empty() or not _pending_shots.is_empty() or _recoil_time() > EPSILON:
		return false
	var attacking := not _attack.is_empty()
	if attacking and (not _queued_attack.is_empty() or _profile.combo == Vector2.ZERO
			or _attack_time > _profile.combo.y + EPSILON):
		return false
	if attack == &"kick":
		if not can_switch_stance():
			return false
	elif not shared.is_empty() and not single_heavy:
		if _jump_in_flight() or _air_attack:
			if attacking:
				return false
			attack = &"air_cut"
		elif attack == &"air_cut":
			return false
		elif side == &"far" and attack.is_empty():
			attack = &"heavy"
		side = &"near"
	if attack.is_empty():
		var chain: Array = COMBO if shared.is_empty() else TWO_HANDED.SWORD_COMBO
		attack = chain[(chain.find(_attack) + 1) % chain.size()]
	if side.is_empty():
		side = _automatic_hand(attack)
	if _attack_profile(attack, side).is_empty():
		return false
	if attacking:
		_queued_attack = attack
		_queued_side = side
		_queued_default = automatic
		return true
	if not is_jumping():
		if has_aim():
			_face_aim()
		elif attack != &"kick" and is_finite(move_axis) and not is_zero_approx(move_axis):
			_face(1 if move_axis > 0.0 else -1)
	return _start_attack(attack, side, automatic)


func _looting() -> bool:
	return _loot_spot.is_finite() or _state in [&"loot", &"revive"]


func begin_revive(direction: int, contact: Vector2, stride: Vector2, breath: bool) -> bool:
	if not _player or not can_switch_stance() or descent.active or rooted:
		return false
	_face(direction)
	_block_held = false
	_start_prop_action(&"revive", 0.08)
	_prop_pose.rescue_contact = contact
	_prop_pose.rescue_stride = stride
	_prop_pose.rescue_breath = breath
	return true


func _step_revive(step: float, bounds: Vector2, area: WALKABLE_AREA) -> void:
	var before := smoothstep(0.0, REVIVE.STEP, _state_time)
	_state_time += step
	if before < 1.0:
		var progress := smoothstep(0.0, REVIVE.STEP, _state_time) - before
		_move_on_plane(_prop_pose.rescue_stride * progress, bounds, area)
	var point := _rig.to_local(_prop_pose.rescue_contact)
	point.y += _platform_height / _body_scale()
	_apply_pose(REVIVE.sample(_prop_pose, _state_time, point), step)


func revive_progress() -> float:
	return clampf((_state_time + EPSILON) / REVIVE.DURATION, 0, 1) if _state == &"revive" else 0.0


func end_revive() -> void:
	if _state == &"revive":
		_resume_gait()


func rise_after_revive() -> void:
	_clear_reaction()
	_damage = GuardDamageProfile.preset(&"knockdown")
	_enter_reaction(&"get_up", 0.11)


func _start_prop_action(state: StringName, gather: float) -> void:
	_lower_firearms()
	var keep_moving := state == &"drink" and _state in [&"walk", &"run"]
	if keep_moving:
		_action_running = _state == &"run"
	else:
		_speed = 0.0
		_clear_foot_locks()
	_state_time = 0.0
	_settle_from = {}
	_change_state(state, gather)
	_moving_action = keep_moving
	_keep_stride = keep_moving
	_blend_from = _blend_from.duplicate()
	_rig.capture_hand_targets(_blend_from)
	_prop_pose = _rig.motion_base_pose(true)


func drink_item() -> StringName:
	return _drink_item if _state == &"drink" else &""


func request_drink(item: StringName = &"healing_potion", slot := 0) -> bool:
	if not DRINK.FLASKS.has(item) or is_blocking() or not can_switch_stance():
		return false
	_drink_item = item
	drink_slot = slot
	_start_prop_action(&"drink", DRINK.GATHER)
	return true


func request_craft() -> bool:
	if not can_switch_stance():
		return false
	_start_prop_action(&"craft", CRAFT.GATHER)
	# Keep the last prop out of the first draw when the pool refills.
	var previous := -1
	if _craft_pool.is_empty():
		previous = _craft_item
		_craft_pool.assign(range(CRAFT.ITEM_COUNT))
		_craft_pool.erase(previous)
	_craft_item = _craft_pool.pop_at(randi_range(0, _craft_pool.size() - 1))
	if previous >= 0:
		_craft_pool.append(previous)
	return true


func request_loot(spot: Vector2, facing_direction: int, reward: StringName) -> bool:
	if reward not in LOOT.REWARDS or not spot.is_finite():
		return false
	return _begin_loot(spot, facing_direction, reward)


func request_search(facing_direction: int) -> bool:
	# Search from the curb. Walking to the painted object would leave the floor.
	return _begin_loot(_rig.position, facing_direction, &"")


func request_display(spot: Vector2, facing_direction: int) -> bool:
	return _begin_loot(spot, facing_direction, &"", true)


func _begin_loot(spot: Vector2, facing_direction: int, reward: StringName, display := false) -> bool:
	if not can_switch_stance():
		return false
	_loot_display = display
	_loot_reward = reward
	# Snapshot the choice before the kneel. Even a second copy of a weapon
	# already in hand goes into the pack and never appears in the grip.
	_draw_loot = not reward.is_empty() and _rig.held_item(&"near").is_empty() and _rig.held_item(&"far").is_empty()
	_loot_spot = spot
	_loot_facing = facing_direction
	_face(_loot_facing)
	_lower_firearms()
	return true


func _occupied_trigger(side: StringName) -> bool:
	return _held_triggers.has(side) or side in _pending_shots or _recoil[side] > EPSILON


func needs_tesla_aim() -> bool:
	# The arc can bend independently. Preserve the player's manual aim
	# whenever another attack or spell also needs the shared facing.
	if not _spell.is_empty() or _state == &"attack":
		return false
	var active := false
	for side: StringName in SIDES:
		if _occupied_trigger(side):
			if _rig.held_item(side) != GUNS.TESLA:
				return false
			active = true
	return active


func _choose_cast_hand() -> StringName:
	# Reserve the striking hand through the whole swing. For dual fire keep
	# the primary gun. If only the off hand is busy, mirror the palm instead.
	if _state == &"attack":
		return &"near" if _attack_side == &"far" else &"far"
	if not _rig.held_item(&"far").is_empty() and (_rig.primary_weapon_hand() == &"far" \
			or (_occupied_trigger(&"far") and not _occupied_trigger(&"near"))):
		return &"near"
	return &"far"


func cast_hand() -> StringName:
	return _cast_side


func _can_pair_cast(side: StringName) -> bool:
	return _player and not _spell.is_empty() and _cast_side != side and _rig.two_handed_item().is_empty()


func _cast_duration() -> float:
	return CAST.BREATH_END if _spell == &"fire_breath" else CAST.DURATION


func _clear_cast() -> void:
	if _spell == &"fire_breath":
		breath_stopped.emit()
	_breath_pulses = 0
	_spell = &""
	_holding_lightning = false
	_cast_side = &""
	_cast_time = 0.0


func request_summon(direction: int) -> bool:
	if _player or not can_switch_stance():
		return false
	if not _rig.held_item(&"near").is_empty() or _rig.held_item(&"far") != EmberGuard.RITUAL_STAFF:
		return false
	if direction != 0:
		_face(signi(direction))
	_speed = 0.0
	_state_time = 0.0
	_clear_foot_locks()
	_change_state(&"summon", FOOT_SETTLE)
	return true


func summon_time() -> float:
	return _state_time if _state == &"summon" else 0.0


func request_cast(spell: StringName, held := false) -> bool:
	if is_blocking():
		return false
	var staff := _rig.staff_hand()
	var available := &"lightning" if staff.is_empty() else _rig.staff_spell()
	if spell != available or _cast_cooldown > EPSILON or not _spell.is_empty():
		return false
	var striking := _state == &"attack" and _front_kick == null and not _air_attack
	var paired := _player and _rig.two_handed_item().is_empty() and (striking or _free_on_ground())
	var hand := staff if not staff.is_empty() else &"far"
	if paired:
		if staff.is_empty():
			hand = _choose_cast_hand()
		if hand in _pending_shots or (_queued_side == hand and not _queued_default):
			return false
		if _queued_side == hand:
			_queued_side = _attack_side
		set_trigger(hand, false)
		_recoil[hand] = 0.0
	elif not cancel_recovery():
		return false
	if has_aim() and _state != &"attack":
		_face_aim()
	_spell = spell
	_cast_side = hand
	_cast_time = 0.0
	_holding_lightning = held and staff.is_empty()
	_cast_cooldown = CAST.COOLDOWN if staff.is_empty() else CAST.STAFF_COOLDOWN
	if _state == &"attack":
		return true
	var moving := _state in [&"walk", &"run"]
	if not _player:
		_speed = 0.0
	_change_state(&"cast", 0.09)
	_clear_foot_locks()
	_settle_from = {}
	if moving:
		_settle_from = _pose.duplicate()
		var feet := _rig.kick_entry()
		for side: StringName in SIDES:
			_settle_from[_side_key(side, "sole")] = feet[side].point
			_settle_from[_side_key(side, "foot_deg")] = rad_to_deg(feet[side].pitch)
		_settle_time = 0.0
	return true


func release_channel() -> void:
	_holding_lightning = false


func cancel_cast() -> void:
	_clear_cast()
	if _state == &"cast":
		_resume_gait()


func channel_active() -> bool:
	return _holding_lightning and _cast_time >= CAST.RELEASE - EPSILON


func aim_target() -> Vector2:
	return _aim_world


func aim_at(target: Vector2) -> void:
	if target.is_finite():
		_aim_world = target


func has_aim() -> bool:
	return _aim_world.is_finite()


func clear_aim() -> void:
	_aim_world = Vector2.INF
	_aim_direction = Vector2.ZERO


func ranged_direction(kind: StringName) -> Vector2:
	if kind == &"fire_breath":
		var origin := _rig.breath_origin()
		var delta := _aim_world - origin
		if not has_aim() or delta.length_squared() < 16.0:
			return Vector2(_facing, 0.15).normalized()
		# Avoid breathing back through the skull when crossing the face.
		if delta.x * _facing < 0.0:
			delta.x = _facing * 4.0
		return delta.normalized()
	if GUNS.ITEMS.has(kind):
		return _rig.pistol_direction(_firing_side)
	if not _cast_side.is_empty() and _rig.held_item(_cast_side) in EmberGuard.STAFFS and has_aim():
		var axis := _rig.spell_origin(_cast_side).direction_to(_aim_world)
		return Vector2(_facing, 0) if axis.is_zero_approx() else axis
	return _rig.spell_direction() if _aim_world.is_finite() else Vector2(_facing, 0)


func firing_side() -> StringName:
	return _firing_side


func trigger_held(side: StringName) -> bool:
	return not is_reloading() and _held_triggers.get(side) == _rig.held_item(side)


func rail_charge() -> float:
	return _rail_charge


func ammo(side: StringName) -> Dictionary:
	return _ammo.snapshot(side, _rig.held_item(side)) if _player else {}


func ammunition() -> AMMO:
	return _ammo


func reset_ammo() -> void:
	# The backpack and motion controller must keep the same store across runs.
	if _ammo == null:
		_ammo = AMMO.new(_rig)
	else:
		_ammo.reset()


func consume_round(side: StringName) -> bool:
	return _player and _ammo.consume(side, _rig.held_item(side))


func is_reloading() -> bool:
	return _reload != null


func request_reload() -> bool:
	if is_blocking():
		return false
	if not _player or not _free_on_ground() or not _pending_shots.is_empty():
		return false
	var targets: Array[StringName] = []
	var available: Dictionary[StringName, int] = {}
	for side: StringName in SIDES:
		var mag := ammo(side)
		if mag.is_empty() or mag.loaded == mag.capacity:
			continue
		# A second light weapon may share the first one's last rounds.
		# Plan the handoff without spending anything before completion.
		var left: int = available.get(mag.type, mag.reserve)
		var cost := GUNS.shot_cost(mag.weapon)
		if left >= cost:
			targets.append(side)
			available[mag.type] = maxi(0, left - (mag.capacity - mag.loaded) * cost)
	if targets.is_empty():
		return false
	_reload = RELOAD.new(targets)
	_reload.mobile = _state == &"walk" or _state == &"run"
	if not _reload.mobile:
		_speed = 0.0
		_phase = 0.0
		_clear_foot_locks()
	_action_running = _state == &"run"
	_stance = COMBAT_STANCE
	_reload_base = _standing_pose(_rig.motion_base_pose())
	_state_time = 0.0
	_settle_from = {}
	_change_state(&"reload", 0.11)
	_moving_action = _reload.mobile
	_keep_stride = _moving_action
	return true


func _step_reload(step: float, axis: Vector2, running: bool, bounds: Vector2, area: WALKABLE_AREA) -> void:
	_state_time += step
	if not _reload.mobile and not axis.is_zero_approx():
		# Stand up from the actual crouch without restarting the hand work.
		_reload.mobile = true
		_begin_pose_blend(0.16)
	if _reload.mobile:
		if has_aim():
			_face_aim()
		elif not is_zero_approx(axis.x):
			_face(1 if axis.x > 0.0 else -1)
	_track_aim(step)
	var rising := _state_time >= _reload.duration - 0.15
	_gun_lift = move_toward(_gun_lift, float(rising), step / 0.14)
	_step_ground_action(_reload.sample(_reload_base, _state_time), step, axis, running, bounds, area)


func _resolve_reload() -> void:
	for side: StringName in SIDES:
		if _rig.held_item(side) != _reload_base[_side_key(side, "item")]:
			cancel_triggers()
			_resume_gait()
			return
	if _state_time < _reload.duration - EPSILON:
		return
	# Commit only on completion. A reaction or a dash can interrupt the
	# entire sequence, including the handoff between two magazines.
	for side: StringName in _reload.sides:
		_ammo.refill(side, _rig.held_item(side))
	for side: StringName in SIDES:
		var gun := _rig.held_item(side)
		if _dry_triggers.get(side) == gun:
			if _ammo.loaded(side, gun):
				_held_triggers[side] = gun
			_dry_triggers.erase(side)
	_resume_gait()


func _can_fire(side: StringName = &"") -> bool:
	if is_dashing():
		return false
	if _state == &"cast":
		return _can_pair_cast(side) and _hitstop <= EPSILON
	if _free_on_ground():
		return true
	if not is_jumping() or _air_attack or _hitstop > EPSILON:
		return false
	if side.is_empty():
		return _rig.has_firearm()
	return _rig.is_firearm(side)


func set_trigger(side: StringName, pressed: bool) -> bool:
	if not pressed:
		if _held_triggers.get(side) == GUNS.RAILGUN:
			# A full release during a hit waits for recovery and a raised muzzle.
			if _rail_charge >= 1.0 and trigger_held(side) and (_can_fire(side) or _damage != null):
				_pending_shots.append(side)
			_rail_charge = 0.0
		var was_dry := _dry_triggers.erase(side)
		return _held_triggers.erase(side) or was_dry
	if is_blocking() or side == _cast_side:
		return false
	var gun := _rig.held_item(side)
	if gun == GUNS.RAILGUN:
		if trigger_held(side):
			return true
		if not _prepare_shot(side):
			return false
		_held_triggers[side] = gun
		_rail_charge = 0.0
		return true
	if not _rig.is_automatic(side):
		return false
	if _player and not _ammo.loaded(side, gun):
		if not _ammo.can_reload(side, gun):
			return false
		_dry_triggers[side] = gun
		return true
	if not is_reloading() and not _can_fire(side) and not cancel_recovery():
		return false
	_held_triggers[side] = gun
	if not is_reloading():
		request_shot(side)
	return true


func cancel_triggers() -> void:
	_rail_charge = 0.0
	_rail_brace = 0.0
	_held_triggers.clear()
	_dry_triggers.clear()
	_pending_shots.clear()


func request_shot(side: StringName = &"near") -> bool:
	if _rig.held_item(side) == GUNS.RAILGUN or not _prepare_shot(side):
		return false
	_pending_shots.append(side)
	return true


func _prepare_shot(side: StringName) -> bool:
	if is_blocking():
		return false
	if side == _cast_side or not _rig.is_firearm(side) or side in _pending_shots or not _shot_ready(side):
		return false
	if _player and not _ammo.loaded(side, _rig.held_item(side)):
		return false
	if not _can_fire(side) and not cancel_recovery():
		return false
	if _stance == RELAXED_STANCE:
		_stance = COMBAT_STANCE
		_change_state(_state, PISTOL.RAISE)
	return true


func _gun_slot(side: StringName) -> StringName:
	# A second copy in the opposite hand is independent. A single gun
	# crossing hands or getting unequipped retains its own cadence.
	var gun := _rig.held_item(side)
	if side == &"far" and _rig.held_item(&"near") == gun:
		return StringName("second_" + str(gun))
	return gun


func _shot_ready(side: StringName) -> bool:
	if not _player:
		return _shot_cooldown[side] <= EPSILON
	return _gun_clock + EPSILON >= _ready_at.get(_gun_slot(side), 0.0)


func _lower_firearms(keep_aim := false) -> void:
	cancel_triggers()
	if not keep_aim:
		_gun_lift = 0.0
	for side: StringName in SIDES:
		_recoil[side] = 0.0
		_handgun_lift[side] = 0.0


func _advance_rail_charge(step: float) -> void:
	_rail_charge += step / GUNS.RAIL_CHARGE
	if _rail_charge >= 1.0 - EPSILON:
		_rail_charge = 1.0


func _advance_triggers(step: float) -> void:
	# Advance on the simulation clock, including multiple releases in a long frame.
	for side: StringName in SIDES:
		_recoil[side] = maxf(0.0, _recoil[side] - step)
		_shot_cooldown[side] = maxf(0.0, _shot_cooldown[side] - step)
		var item := _rig.held_item(side)
		if _held_triggers.has(side):
			if _held_triggers[side] != item:
				_held_triggers.erase(side)
				_rail_charge = 0.0
			elif item == GUNS.RAILGUN:
				_advance_rail_charge(step)
			elif not is_reloading() and _shot_ready(side):
				request_shot(side)
		if item == GUNS.RAILGUN:
			_rail_brace = move_toward(_rail_brace, _rail_charge, step / 0.14)
		# Keep the initial kick of a single shot. Automatic fire only holds
		# its arm up while the trigger is live, including between rounds.
		var kick: bool = item in [PISTOL.ID, GUNS.HAND_LAUNCHER, GUNS.SAWED_OFF] \
			and _recoil[side] > GUNS.RECOVERY[item] - 0.06
		if side in _pending_shots or _held_triggers.has(side) or kick:
			_handgun_lift[side] = 1.0
		else:
			_handgun_lift[side] = maxf(0.0, _handgun_lift[side] - step / PISTOL.RAISE)


func _release_shots(frame_remaining: float) -> void:
	# Both triggers can fire in the same tick, each from its own painted muzzle.
	for side: StringName in _pending_shots:
		var gun := _rig.held_item(side)
		if GUNS.ITEMS.has(gun) and (not _player or consume_round(side)):
			_firing_side = side
			var lower_barrel := false
			if gun == GUNS.SAWED_OFF and (not _player or cheats_enabled):
				# Workshop and unlimited ammo have no magazine counter to alternate the bores.
				lower_barrel = _preview_lower.get(side, false)
				_preview_lower[side] = not lower_barrel
			if _player:
				_ready_at[_gun_slot(side)] = _gun_clock + float(GUNS.CADENCE[gun])
				if not _ammo.loaded(side, gun):
					# The last shell in this hand leaves the lower of the two bores.
					lower_barrel = gun == GUNS.SAWED_OFF
					var held := _held_triggers.erase(side)
					if held and _ammo.can_reload(side, gun):
						_dry_triggers[side] = gun
			else:
				_shot_cooldown[side] = GUNS.CADENCE[gun]
			_recoil[side] = GUNS.RECOVERY[gun]
			spell_released.emit(gun, _rig.pistol_origin(side, lower_barrel), _facing, frame_remaining)
	_pending_shots.clear()


func hitstop(seconds: float) -> void:
	if _state != &"dead" and not is_dashing() and is_finite(seconds) and seconds > 0.0:
		_hitstop = maxf(_hitstop, seconds)


func break_dash() -> void:
	_dash_remaining = 0.0
	if _state == &"dash":
		_change_state(&"idle", 0.065)


func receive_hit(profile: GuardDamageProfile, impulse_direction: Vector2, fatal: bool = false,
		recover_after := 0.0) -> bool:
	if is_dashing() or execution_invulnerable:
		return false
	if _state in [&"dying", &"dead"] or profile == null or not profile.is_valid() or not impulse_direction.is_finite():
		return false
	if not fatal and not _can_take_hit(profile):
		return false
	var casting := not _spell.is_empty() or _state == &"summon"
	_clear_cast()
	_loot_spot = Vector2.INF
	if not fatal and _held_triggers.get(&"near") == GUNS.RAILGUN:
		# Lower the two-handed gun for the reaction without releasing its trigger.
		_gun_lift = 0.0
	else:
		_lower_firearms()
	var down := _state in [&"knockdown", &"grounded"] \
		or (_state == &"airborne_knockback" and _impact_sent and _damage.causes_knockdown) \
		or (_state == &"get_up" and _state_time < _damage.recovery_duration * 0.35)
	var inherited_height := _visual_height
	var inherited_speed := _vertical_speed()
	var interrupted_jump := _jump_in_flight()
	var inherited_flight := interrupted_jump or (_air_reaction_clock and inherited_height > EPSILON)
	var inherited_phase := _airborne_phase() if inherited_height > EPSILON and not interrupted_jump else LIFT_POSE_PHASE
	var inherited_momentum := _air_plane_velocity()
	var readying := _stance == RELAXED_STANCE or _is_stance_transitioning()
	# Recover around the folded wrists when damage interrupts a drawn-back swing.
	var heavy := _attack == &"heavy" and not _rig.two_handed_item().is_empty()
	var rear_windup := heavy and cos(deg_to_rad(_pose.get(&"two_hand_deg", 0.0))) < 0.0
	var reaction_blend := .20 if rear_windup else (.13 if casting else (.15 if heavy else REACTION_BLEND))
	var hilt_arc := Vector2(0.0, -26.0) if rear_windup else Vector2.ZERO
	if not casting:
		_stance = COMBAT_STANCE
	_clear_jump()
	_clear_attack()
	_next_hand = &"near"
	_clear_foot_locks()
	_settle_from = {}
	_damage = profile.duplicate() as GuardDamageProfile
	_fatal = fatal and recover_after <= 0.0
	if fatal:
		clear_tonics()
		clear_lightning_sprint()
	_impulse_direction = impulse_direction.normalized()
	_reaction_time = 0.0
	_state_time = 0.0
	_speed = 0.0
	_phase = 0.0
	_impact_sent = down and fatal
	var force := _damage.knockback_velocity
	if fatal:
		force = maxf(force, 156.0) if not down else 0.0
	var impact := force * _impulse_direction * _body_scale()
	_air_reaction_clock = inherited_flight
	_air_impulse = impact if inherited_flight else Vector2.ZERO
	_knockback = inherited_momentum if inherited_flight else impact
	var next := _damage.reaction
	if fatal:
		next = &"dying"
		# A zombie at zero HP takes the full impact, but follows the normal
		# landing and rise clips. The recovery clock starts on contact.
		if recover_after > 0.0:
			next = &"grounded" if down else &"airborne_knockback"
			_damage.causes_knockdown = true
			_damage.grounded_duration = recover_after - (0.0 if down else _damage.landing_duration)
		if not execution_cut.is_empty():
			reaction_blend = maxf(reaction_blend, 0.10)
		if down:
			if execution_cut == &"stake":
				_damage.landing_duration = REACTIONS.LAST_BREATH
			elif not execution_cut.is_empty():
				# Leave time for the reach even when there is no flight phase.
				_damage.landing_duration = maxf(_damage.landing_duration, 0.42)
			_set_launch(0.0, 0.0, 0.0, _damage.gravity)
		elif inherited_height > EPSILON or interrupted_jump:
			_set_launch(inherited_height, inherited_speed, 0.0, _damage.gravity)
			_flight_pose_start = inherited_phase
		else:
			_set_launch(0.0, maxf(_damage.vertical_impulse, 137.0), _damage.launch_delay, _damage.gravity)
	elif interrupted_jump:
		next = &"airborne_knockback"
		_set_launch(inherited_height, inherited_speed, 0.0, _damage.gravity)
	elif next in [&"airborne_knockback", &"knockdown"]:
		next = &"airborne_knockback"
		_set_launch(0.0, _damage.vertical_impulse, _damage.launch_delay, _damage.gravity)
	else:
		_set_launch(0.0, 0.0, 0.0, _damage.gravity)
	_stumble = null
	if next == &"stumbling_back":
		if not is_zero_approx(_impulse_direction.x):
			_face(-1 if _impulse_direction.x > 0.0 else 1)
		flush_paint()
		_stumble = STUMBLE.new(_rig.position, _rig.kick_entry())
		reaction_blend = minf(reaction_blend, 0.115)
	_hitstop = 0.0
	hitstop(_damage.hitstop_duration)
	_enter_reaction(next, reaction_blend, hilt_arc)
	_stance_transition = readying
	reaction_started.emit(next, _impulse_direction, fatal)
	return true


func request_get_up() -> bool:
	if _state != &"grounded":
		return false
	_enter_reaction(&"get_up", 0.0)
	return true


func reset(facing: int = 0, fallen := false) -> void:
	descent.restore(_rig)
	if _state in GRAPPLE.KICKS:
		_rig.z_index -= 1
	_platform_height = 0.0
	_set_above_deck(false)
	_edge_clearance = Vector2.ZERO
	_drop_speed = 0.0
	_rig.set_shadow_height(0.0)
	rooted = false
	_preview_lower.clear()
	_lightning_sprint_left = 0.0
	_block_held = false
	_shield_lift = 0.0
	execution_cut = &""
	_reload = null
	_reload_base = {}
	_dash_cooldown = 0.0
	_dash_remaining = 0.0
	_dash_axis = Vector2.ZERO
	_finisher_time = 0.0
	execution_invulnerable = false
	_action_clock = 0.0
	_stun_grace_until = 0.0
	_gun_clock = 0.0
	_ready_at.clear()
	_moving_action = false
	_clear_attack()
	_clear_jump()
	_clear_reaction()
	_clear_foot_locks()
	_clear_cast()
	_loot_spot = Vector2.INF
	_cast_cooldown = 0.0
	clear_aim()
	_lower_firearms()
	_firing_side = &"near"
	for side: StringName in SIDES:
		_shot_cooldown[side] = 0.0
	_state = &"idle"
	_state_time = 0.0
	_speed = 0.0
	_plane_velocity = Vector2.ZERO
	_gait_direction = Vector2.ZERO
	_hitstop = 0.0
	_tick_remaining = maxf(STEP, simulation_step)
	_next_hand = &"near"
	_blend_from = {}
	_blend_time = 0.0
	_blend_duration = 0.0
	_keep_stride = false
	_stance_transition = false
	_time_out_of_combat = 0.0
	_relaxed_clock = 0.0
	_settle_from = {}
	if facing != 0:
		_face(signi(facing))
	_phase = 0.0
	if fallen:
		# Relocation through an open combat gate is not a resurrection.
		_damage = GuardDamageProfile.preset(&"knockdown")
		_fatal = true
		_impact_sent = true
		_enter_reaction(&"dead", 0.0)
	else:
		_set_pose(_standing_pose(_rig.motion_base_pose(), true))
	flush_paint()
	_rig.advance_pauldrons(0.0, true)


func land_on_bank() -> void:
	reset(_facing)
	# Cushion the return without locking movement or adding a jump.
	var pose := JUMP_POSES.landing(_pose, 0.28, 0.6)
	pose.pelvis.y += 4.0
	pose.torso_deg += 7.0
	_set_pose(pose)
	_begin_pose_blend(0.16)
	flush_paint()


func snapshot() -> Dictionary:
	var attacking := not _attack.is_empty()
	var reacting := _damage != null
	var jumping := is_jumping()
	var duration := _reaction_duration() if reacting else 0.0
	var state_time := _state_time
	var phase := _phase
	if reacting:
		phase = clampf(_state_time / duration, 0.0, 1.0) if duration > EPSILON else 1.0
	elif jumping:
		duration = _jump_edges[-1]
		phase = _jump_time / duration
		state_time = _jump_time
	elif attacking:
		phase = _attack_time / float(_profile.duration)
		state_time = _attack_time
	elif _state == &"dash":
		duration = _dash_duration
		phase = 1.0 - _dash_remaining / duration
		state_time = duration - _dash_remaining
	elif _state == &"finisher":
		duration = _finisher_duration
		phase = _finisher_time / duration
		state_time = _finisher_time
	elif is_reloading():
		duration = _reload.duration
		phase = _state_time / duration
	elif ACTION_DURATION.has(_state):
		duration = ACTION_DURATION[_state]
		phase = _state_time / duration
	elif _state == &"cast":
		duration = _cast_duration()
		state_time = _cast_time
		phase = state_time / duration
	var locomotion := _state
	if jumping:
		locomotion = &"landing" if _jump_index == JumpStage.LANDING else &"jump"
	elif is_reloading() or _state == &"drink":
		locomotion = (&"run" if _action_running else &"walk") if _moving_action else &"idle"
	elif attacking:
		locomotion = &"idle"
	var sprinting := _lightning_sprint_active() and not reacting and not is_dashing() \
		and (jumping or _state == &"run" or _moving_action) \
		and (_plane_velocity / GROUND_PROJECTION).length() > LOCOMOTION.RUN_SPEED * movement_multiplier * _body_scale() + EPSILON
	return {
		&"sprinting": sprinting, &"lightning_sprint_left": maxf(_lightning_sprint_left, haste_left),
		&"titan_left": titan_left,
		&"state": _state, &"phase": phase, &"locomotion_state": locomotion, &"blocking": is_blocking(),
		&"attacking": attacking, &"airborne_attack": _air_attack,
		&"stance": _stance, &"stance_transitioning": _is_stance_transitioning(),
		&"can_switch_stance": can_switch_stance(),
		&"attack": _attack, &"attack_side": _attack_side, &"attack_id": _serial,
		&"spell": _spell, &"cast_time": _cast_time, &"cast_side": _cast_side,
		&"cast_cooldown": _cast_cooldown, &"channeling": channel_active(),
		&"shot_pending": not _pending_shots.is_empty(), &"pistol_recoil": _recoil_time(),
		&"rail_charge": rail_charge(),
		&"ammo": {&"near": ammo(&"near"), &"far": ammo(&"far")} if _player else {},
		&"reload_progress": phase if is_reloading() else 0.0,
		&"reload_side": _reload.side_at(_state_time) if is_reloading() else &"",
		&"attack_item": _attack_item,
		&"time": _attack_time, &"active": attacking and _inside(_profile.active),
		&"trail": attacking and _inside(_profile.trail), &"profile": _profile.duplicate(true),
		&"queued_attack": _queued_attack, &"queued_side": _queued_side,
		&"facing": _facing, &"hitstop": _hitstop,
		&"dashing": is_dashing(), &"dash_remaining": _dash_remaining, &"dash_cooldown": _dash_cooldown,
		&"dash_direction": _dash_axis, &"finisher_progress": _finisher_time / _finisher_duration,
		&"execution_invulnerable": execution_invulnerable,
		&"reaction": _damage.reaction if reacting else &"", &"reaction_time": _reaction_time,
		&"state_time": state_time,
		&"state_duration": float(_profile.duration) if attacking and not jumping else duration, &"visual_height": visual_height(),
		&"jump_phase": JUMP_PHASES[_jump_index] if jumping else &"", &"vertical_speed": _vertical_speed(),
		&"jump_count": _jump_count, &"can_double_jump": _can_double_jump(),
		&"air_plane_velocity": _air_plane_velocity(),
		&"knockback_velocity": _knockback.x, &"plane_knockback_velocity": _knockback,
		&"impulse_direction": _impulse_direction, &"ground_position": _rig.position, &"plane_velocity": _plane_velocity,
		&"fatal": _fatal, &"can_control": not reacting and not jumping and not _air_attack and not _looting() \
			and _state not in [&"cast", &"craft", &"drink", &"dash", &"finisher", &"reload", &"summon"],
	}


func _advance(delta: float, move_axis: Vector2, running: bool, bounds: Vector2,
		area: WALKABLE_AREA, in_place: bool) -> void:
	if rooted:
		move_axis = Vector2.ZERO
	if not is_finite(delta) or delta <= 0.0 or not move_axis.is_finite():
		return
	if _in_place != in_place:
		_in_place = in_place
		_clear_foot_locks()
	_cast_cooldown = maxf(0.0, _cast_cooldown - delta)
	if haste_left > 0.0 or titan_left > 0.0:
		_tick_tonics(delta)
	_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	if _lightning_sprint_left > 0.0 and _rig.held_item(&"far") != EmberGuard.CRYSTAL_STAFF:
		clear_lightning_sprint()
	var normal_run := running
	var axis := move_axis.limit_length()
	var remaining := delta
	while remaining > EPSILON:
		running = normal_run or _lightning_sprint_active()
		if _state == &"dead":
			_plane_velocity = Vector2.ZERO
			return
		var paused := _hitstop > EPSILON
		var airborne_reaction := _air_reaction_clock and _state in [&"airborne_knockback", &"dying"] \
			and _state_time < _takeoff_time + _flight_time - EPSILON
		if paused and not is_jumping() and not airborne_reaction:
			var frozen := minf(remaining, _hitstop)
			# Hold the swing clock at contact while an existing run keeps its
			# normal stride and collision checks. Never sample damage twice.
			if _player and _state == &"attack" and _moving_action and _action_running \
					and running and not axis.is_zero_approx() and _front_kick == null and not _air_attack:
				frozen = minf(frozen, _tick_remaining)
				var start := _rig.position
				_step_movement(frozen, axis, running, bounds, area, _attack_pose())
				_finish_motion_step(start, frozen)
			else:
				_plane_velocity = Vector2.ZERO
			_hitstop -= frozen
			if _lightning_sprint_left > 0.0:
				_tick_lightning_sprint(frozen)
			if _player:
				# Do not emit while frozen. Settle the previous recoil on the
				# firing clock so the next round leaves the real sight line.
				_gun_clock += frozen
				if _held_triggers.get(&"near") == GUNS.RAILGUN:
					_advance_rail_charge(frozen)
				for side: StringName in SIDES:
					_recoil[side] = maxf(0.0, _recoil[side] - frozen)
			remaining -= frozen
			continue
		if not paused or _damage != null:
			_resolve_state(axis)
		if _state == &"dead":
			_plane_velocity = Vector2.ZERO
			return
		var previous_position := _rig.position
		var step := minf(remaining, _tick_remaining)
		if _lightning_sprint_left > 0.0:
			step = minf(step, _lightning_sprint_left)
		if not _attack.is_empty():
			if _player and not paused and _front_kick == null and has_aim():
				_face_aim()
			step = minf(step, 1.0 / 60.0)
		if paused:
			step = minf(step, _hitstop)
		if is_jumping():
			step = minf(step, _jump_edges[_jump_index] - _jump_time)
		if is_dashing():
			step = minf(step, _dash_remaining)
		elif _state == &"finisher":
			var impact := _finisher_duration * 0.52
			var boundary := impact if _finisher_time < impact - EPSILON else _finisher_duration
			step = minf(step, boundary - _finisher_time)
		elif _state == &"attack" or (_air_attack and not paused):
			step = _attack_step(step)
		elif _damage != null:
			step = _reaction_step(step)
		elif is_reloading():
			step = minf(step, _reload.duration - _state_time)
		elif ACTION_DURATION.has(_state):
			step = minf(step, ACTION_DURATION[_state] - _state_time)
			if _state == &"drink" and _state_time < DRINK.SIP - EPSILON:
				step = minf(step, DRINK.SIP - _state_time)
		# A swing can cross the spell release on any frame, including the
		# first tick of a chained attack. Split on both clocks' boundaries.
		var release_spell := false
		if not _spell.is_empty():
			var boundary := CAST.RELEASE if _cast_time < CAST.RELEASE - EPSILON else _cast_duration()
			if _spell == &"fire_breath" and _breath_pulses < CAST.Spells.BREATH_PULSES:
				boundary = CAST.RELEASE + _breath_pulses * CAST.Spells.BREATH_INTERVAL
			step = minf(step, boundary - _cast_time)
			release_spell = _advance_cast(step)
		if _player:
			_gun_clock += step
			if not paused:
				_action_clock += step
		# Tick the trigger before sampling either locomotion pose. Emit the round
		# only after the lifted rig and both grips have reached the new frame.
		if _block_held or _shield_lift > 0.0:
			_shield_lift = move_toward(_shield_lift, float(is_blocking()), step / 0.105)
		var can_fire := _can_fire()
		if can_fire:
			var raised := _rig.has_firearm() and _stance == COMBAT_STANCE and not is_blocking()
			_gun_lift = move_toward(_gun_lift, float(raised), step / PISTOL.RAISE)
			_advance_triggers(step)
		if _platform_height > 0.0 and _jump_index != JumpStage.LANDING and area != null:
			_step_off_deck(step, area)
		if is_dashing():
			_step_dash(step, bounds, area)
		elif _state == &"finisher":
			_step_finisher(step)
		elif _damage != null:
			if paused:
				_hitstop -= step
			_step_reaction(step, bounds, area)
		elif is_jumping():
			if paused:
				_hitstop -= step
			_step_jump_with_action(step, axis, bounds, area, paused)
		elif _loot_spot.is_finite():
			_approach_loot(step, bounds, area)
		elif _state in GRAPPLE.MOVES:
			_step_brawl(step, axis, bounds, area)
		elif _state == &"revive":
			_step_revive(step, bounds, area)
		elif _state in [&"craft", &"drink"]:
			_step_prop_action(step, axis, running, bounds, area)
		elif _state == &"summon":
			_state_time += step
			_apply_pose(CAST.summon(_standing_pose(_rig.motion_base_pose()), _state_time), step)
		elif is_reloading():
			_step_reload(step, axis, running, bounds, area)
		elif _state == &"loot":
			_step_loot(step)
		elif _state == &"cast":
			var base := _idle_pose(_rig.motion_base_pose())
			var pose := base if _spell == &"fire_breath" else CAST.sample(base, _cast_time, _stance == RELAXED_STANCE)
			_step_ground_action(pose, step, axis, running, bounds, area)
		elif _state == &"attack":
			_step_attack(step, axis, running, bounds, area)
		else:
			_step_movement(step, axis, running, bounds, area)
		# Spend only time after an actual hit, even across a long frame.
		if _lightning_sprint_left > 0.0:
			_tick_lightning_sprint(step)
		if release_spell and not _spell.is_empty():
			flush_paint()
			var source := _rig.breath_origin() if _spell == &"fire_breath" else _rig.spell_origin()
			spell_released.emit(_spell, source, _facing, remaining - step)
		# Resolve pulses on the animation clock even if one frame spans two hits.
		if _spell == &"fire_breath" and _breath_pulses < CAST.Spells.BREATH_PULSES \
				and _cast_time >= CAST.RELEASE + _breath_pulses * CAST.Spells.BREATH_INTERVAL - EPSILON:
			_breath_pulses += 1
			flush_paint()
			breath_pulsed.emit()
		# Count the firing tick before the shot queue clears, even for guns with no recoil.
		_advance_auto_relax(step)
		if not can_fire:
			# Preserve cooldown progression while casting or recovering.
			_advance_triggers(step)
		elif not _pending_shots.is_empty() and _gun_lift >= 1.0 - EPSILON:
			_release_shots(remaining - step)
		_finish_motion_step(previous_position, step)
		remaining -= step
	if _hitstop <= EPSILON:
		_resolve_state(axis)


func _finish_motion_step(previous_position: Vector2, step: float) -> void:
	if not _edge_clearance.is_zero_approx():
		# Normal movement covers the step first. Supply only the missing
		# distance if input slows or stops before the soles clear the lip.
		var direction := _edge_clearance.normalized()
		var travel := (_rig.position - previous_position).dot(direction)
		var stride := minf(185.0 * step, _edge_clearance.length())
		if travel < stride:
			_rig.position += direction * (stride - travel)
		_edge_clearance = _edge_clearance.move_toward(Vector2.ZERO, maxf(stride, travel))
	_rig.advance_pauldrons(step)
	_plane_velocity = (_rig.position - previous_position) / step if step > EPSILON else Vector2.ZERO
	_tick_remaining -= step
	if _tick_remaining <= EPSILON:
		_tick_remaining = maxf(STEP, simulation_step)


func _resolve_state(axis: Vector2) -> void:
	if _cast_time >= _cast_duration() - EPSILON:
		cancel_cast()
	if _damage != null:
		_resolve_reaction()
	elif is_reloading():
		_resolve_reload()
	elif ACTION_DURATION.has(_state):
		if _state_time >= ACTION_DURATION[_state] - EPSILON:
			_resume_gait()
	else:
		_resolve_attack(axis.x, not axis.is_zero_approx())


func _step_prop_action(step: float, axis: Vector2, running: bool, bounds: Vector2, area: WALKABLE_AREA) -> void:
	var drinking := _state == &"drink"
	var duration: float = ACTION_DURATION[_state]
	var restore := DRINK.RESTORE if drinking else CRAFT.RESTORE
	var sip := drinking and _state_time < DRINK.SIP - EPSILON and _state_time + step >= DRINK.SIP - EPSILON
	if drinking:
		if has_aim():
			_face_aim()
			_track_aim(step)
		elif not is_zero_approx(axis.x):
			_face(1 if axis.x > 0.0 else -1)
	# Sample the actual grip once so empty hands already meet the returning weapon.
	if _state_time < restore and _state_time + step >= restore:
		_prop_pose = _idle_pose(_rig.motion_base_pose())
		_rig.apply_motion_pose(_prop_pose)
		_rig.capture_hand_targets(_prop_pose)
		_begin_pose_blend(duration - _state_time)
		_keep_stride = _moving_action
	_state_time += step
	var pose := _prop_pose
	if _state_time < duration - EPSILON:
		pose = DRINK.sample(_prop_pose, _state_time) if drinking else CRAFT.sample(_prop_pose, _state_time)
		pose[&"hands_free"] = true
		if drinking:
			pose.drink_item = _drink_item
		else:
			pose.craft_item = _craft_item
	if drinking:
		_step_ground_action(pose, step, axis, running, bounds, area)
	else:
		_apply_pose(pose, step)
	if sip:
		flush_paint()
		potion_drunk.emit()


func _approach_loot(step: float, bounds: Vector2, area: WALKABLE_AREA) -> void:
	var travel := (_loot_spot - _rig.position) / GROUND_PROJECTION
	if travel.length() > 1.0:
		var before := _rig.position
		_step_movement(step, travel.normalized(), false, bounds, area)
		# A small first step still counts as movement far along the street.
		if (_rig.position - before).is_zero_approx():
			_loot_spot = Vector2.INF
		return
	_loot_spot = Vector2.INF
	_state_time = 0.0
	_speed = 0.0
	_clear_foot_locks()
	_settle_from = {}
	_change_state(&"loot", 0.10)
	_step_loot(step)


func _step_loot(step: float) -> void:
	var before := _state_time
	_state_time += step
	var searching := _loot_reward.is_empty()
	var pose := LOOT.sample(_rig.motion_base_pose(true), _state_time, _loot_reward if _draw_loot else &"", _loot_display)
	if not searching and before < LOOT.OPEN and _state_time >= LOOT.OPEN:
		loot_opened.emit()
	if before < LOOT.TAKE and _state_time >= LOOT.TAKE:
		if _loot_display:
			display_taken.emit()
		elif searching:
			search_taken.emit()
		else:
			loot_taken.emit(_draw_loot)
	if not _draw_loot or _state_time < LOOT.TAKE or _rig.held_item(&"near") != _loot_reward:
		pose[&"hands_free"] = true
	_apply_pose(pose, step)


func _advance_cast(step: float) -> bool:
	if has_aim() and (_holding_lightning or _spell == &"fire_breath" or (_rig.has_firearm() and _can_pair_cast(&""))):
		_face_aim()
	_track_aim(step)
	var before := _cast_time
	_cast_time += step
	# Hold the outstretched palm, while gait and aiming keep advancing.
	if _holding_lightning:
		_cast_time = minf(_cast_time, CAST.HOLD)
	return before < CAST.RELEASE - EPSILON and _cast_time >= CAST.RELEASE - EPSILON


func _jump_in_flight() -> bool:
	return _jump_index >= JumpStage.TAKEOFF and _jump_index <= JumpStage.FALL


func _air_plane_velocity() -> Vector2:
	if _jump_in_flight():
		return _jump_velocity * _jump_projection() * _body_scale()
	if _air_reaction_clock and _visual_height > EPSILON:
		return _knockback
	return Vector2.ZERO


func _step_jump_with_action(step: float, axis: Vector2, bounds: Vector2, area: WALKABLE_AREA, paused: bool) -> void:
	var advancing_action := _air_attack and not paused
	var serial := _serial
	var previous := _previous_attack_blade() if advancing_action else PackedVector2Array()
	if advancing_action:
		_attack_time += step
	_step_jump(step, axis, bounds, area, 0.0 if paused else step)
	if advancing_action and _air_attack and _serial == serial:
		_sample_attack_blade(previous)


# Walking, dashing or taking knockback off an edge preserves the action.
# Fall until the boots reach either the adjacent step or the street.
func _step_off_deck(step: float, area: WALKABLE_AREA) -> void:
	var support := area.support_at(_rig.position, _platform_height)
	if support >= _platform_height:
		_drop_speed = 0.0
		return
	if _drop_speed == 0.0:
		_edge_clearance = area.deck_exit(_rig.position, _platform_height)
	_platform_height -= step * (_drop_speed + 0.5 * JUMP_GRAVITY * step)
	_drop_speed += step * JUMP_GRAVITY
	if _platform_height <= support:
		_platform_height = support
		_drop_speed = 0.0
		jump_landed.emit(_rig.to_global(Vector2.UP * support))


func _step_jump(step: float, axis: Vector2, bounds: Vector2, area: WALKABLE_AREA, pose_step: float) -> void:
	if _jump_in_flight() and not is_dashing():
		_move_jump(step, axis, bounds, area)
	_jump_time += step
	if area != null and _jump_in_flight() and _vertical_speed() <= 0.0:
		# Test the segment from the last sample. Sampling only the end of
		# the step lets a fast descent skip through the top of a table.
		var landing := area.landing_at(_rig.position, _visual_height)
		var deck := landing.z
		if deck > 0.0:
			# Unfold the knees before an early touchdown instead of snapping
			# out of the tuck when the soles cross a raised surface.
			var apex_height := _launch_height + _launch_speed * _launch_speed / (2.0 * _launch_gravity)
			_descent_span = minf(_descent_span, sqrt(2.0 * maxf(0, apex_height - deck) / _launch_gravity))
		if deck > 0.0 and _height_at(_jump_time) <= deck:
			_plant_at = Vector2(landing.x, landing.y)
			_platform_height = deck
			_flight_time = _jump_time - _takeoff_time
			_jump_index = JumpStage.FALL
			_jump_edges[JumpStage.FALL] = _jump_time
			_jump_edges[JumpStage.LANDING] = _jump_time + JUMP_LANDING
	if _jump_index == JumpStage.LANDING and _platform_height > 0.0:
		# Draw the trailing foot onto the deck over the landing animation.
		var left := _jump_edges[JumpStage.LANDING] - _jump_time
		_rig.position = _rig.position.lerp(_plant_at, step / (step + maxf(0.0, left)))
	var entered := _jump_time >= _jump_edges[_jump_index] - EPSILON
	if entered and _jump_index == JumpStage.LANDING:
		_finish_jump(pose_step)
		return
	if entered:
		_jump_index += 1
		_state = JUMP_STATES[_jump_index]
	_visual_height = 0.0 if _jump_index == JumpStage.LANDING else _height_at(_jump_time)
	if _can_fire():
		if has_aim():
			_face_aim()
		_track_aim(pose_step)
	_apply_jump(pose_step)
	if entered and _jump_index == JumpStage.LANDING:
		jump_landed.emit(_rig.to_global(Vector2.UP * _platform_height))


func _jump_projection() -> Vector2:
	return DOUBLE_JUMP_PROJECTION if _jump_count == 2 else GROUND_PROJECTION


func _move_jump(step: float, axis: Vector2, bounds: Vector2, area: WALKABLE_AREA) -> void:
	var travel := _jump_velocity * step
	if not axis.is_zero_approx():
		var desired := axis * _jump_speed
		var steering_time := minf(step, _jump_velocity.distance_to(desired) / AIR_STEERING)
		var steered := _jump_velocity.move_toward(desired, AIR_STEERING * steering_time)
		travel = (_jump_velocity + steered) * 0.5 * steering_time + steered * (step - steering_time)
		_jump_velocity = steered
	if _in_place:
		return
	var destination := _rig.position + travel * _jump_projection() * _body_scale()
	_move_on_plane(destination - _rig.position, bounds, area)
	# Pushing against a step during takeoff must not kill horizontal
	# momentum before the boots have cleared its side.
	if area != null and _vertical_speed() > 0 and area.landing_at(destination, INF).z > 0:
		return
	if not is_equal_approx(_rig.position.x, destination.x):
		_jump_velocity.x = 0.0
	if not is_equal_approx(_rig.position.y, destination.y):
		_jump_velocity.y = 0.0


func _flight_pose() -> Dictionary:
	# The second arc has a longer descent. Keep the tuck at the physical apex.
	var age := _jump_time - _takeoff_time
	var apex := _launch_speed / _launch_gravity
	var phase := 0.5 * (age / apex if age <= apex else 1.0 + (age - apex) / maxf(EPSILON, _descent_span))
	return JUMP_POSES.airborne(_jump_base, _jump_takeoff_pose, clampf(phase, 0.0, 1.0), _jump_effort, _jump_count == 2)


func _apply_jump(step: float = 0.0) -> void:
	var pose: Dictionary
	match _jump_index:
		JumpStage.PREPARATION:
			pose = JUMP_POSES.preparation(_jump_base, _jump_source, _jump_time / _takeoff_time, _jump_effort)
		JumpStage.LANDING:
			var phase := clampf((_jump_time - _takeoff_time - _flight_time) / JUMP_LANDING, 0.0, 1.0)
			pose = JUMP_POSES.landing(_jump_base, phase, _jump_effort)
		_:
			pose = _flight_pose()
	if not _rig.two_handed_item().is_empty():
		var takeoff := smoothstep(0.0, _takeoff_time, _jump_time) if _takeoff_time > 0.0 else 1.0
		var tuck := takeoff * smoothstep(0.0, 24.0, _visual_height)
		var source: Vector2 = _jump_source.get(&"two_hand_hilt", pose.two_hand_hilt)
		var source_angle: float = _jump_source.get(&"two_hand_deg", pose.two_hand_deg)
		pose.two_hand_hilt = source.lerp(pose.two_hand_hilt, takeoff) + Vector2(1.5, -4.5) * tuck
		pose.two_hand_deg = lerpf(source_angle, pose.two_hand_deg, takeoff) - 6.0 * tuck
	pose[&"visual_lift"] = _visual_height
	_apply_air_pose(pose, step)


func _apply_air_pose(locomotion: Dictionary, step: float) -> void:
	var target := _attack_pose(locomotion) if _air_attack else locomotion
	var arms := _mixed_pose(target, step)
	if _blend_time >= _blend_duration:
		_set_pose(target)
		return
	# The blended strike or recovery affects only the upper pose. Pelvis,
	# boot tracks and height are sampled directly from the current jump.
	var pose := locomotion.duplicate()
	for key: StringName in AIR_UPPER_FIELDS:
		if arms.has(key):
			pose[key] = arms[key]
		else:
			pose.erase(key)
	if not _air_attack:
		pose.erase(&"attack_side")
		pose.erase(&"layers")
	_set_pose(pose)


func _finish_jump(step: float) -> void:
	_speed = _jump_velocity.length() * 0.74
	_visual_height = 0.0
	_apply_air_pose(_jump_base, step)
	if _air_attack:
		_air_ground_pose = _jump_base
		_state = &"attack"
	_clear_jump()
	if is_dashing():
		_change_state(&"dash", 0.055)
	elif not _air_attack:
		_change_state(&"idle", MOVEMENT_BLEND)


func _clear_jump() -> void:
	_jump_index = -1
	_jump_count = 0
	_jump_time = 0.0
	_jump_velocity = Vector2.ZERO
	_jump_edges.clear()
	_jump_base = {}
	_jump_source = {}
	_jump_takeoff_pose = {}


func _automatic_hand(attack: StringName) -> StringName:
	var preferred := _next_hand if not _attack.is_empty() else &"near"
	if not _attack_profile(attack, preferred).is_empty():
		return preferred
	return &"far" if preferred == &"near" else &"near"


func _attack_profile(attack: StringName, side: StringName) -> Dictionary:
	if attack == &"kick":
		return FRONT_KICK.TIMING if front_kick_enabled else {}
	if side == _cast_side:
		return {}
	if _rig.is_firearm(side) or GUNS.is_long_gun(_rig.two_handed_item()):
		return {}
	var shared := _rig.two_handed_item()
	if not shared.is_empty():
		if side != &"near" or (not preserve_two_handed_patterns and attack != &"heavy"):
			return {}
		var air_heavy := not preserve_two_handed_patterns and _jump_in_flight()
		return TWO_HANDED.profile(attack, air_heavy)
	if side not in SIDES or _rig.held_item(side).is_empty():
		return {}
	var weapon := _rig.held_profile(side)
	if weapon == &"none":
		return {}
	var timing := ATTACKS.profile(attack, side, weapon, _rig.held_tempo(side))
	return timing if attack != &"thrust" or timing.get(&"supports_thrust", true) else {}


func attack_available(attack: StringName, side: StringName = &"") -> bool:
	if is_blocking():
		return false
	if attack == &"heavy" and _rig.two_handed_item() in TWO_HANDED.ITEMS and not preserve_two_handed_patterns:
		return true
	if side.is_empty():
		side = _automatic_hand(attack)
	return not _attack_profile(attack, side).is_empty()


func _combo_finisher(attack: StringName, automatic: bool) -> bool:
	# Only committed links count. Buffer retries, explicit cuts and a lone
	# overhead must never roll, even if the previous pose happened to be reverse.
	if not automatic:
		_combo_step = 0
	elif attack == COMBO[0]:
		_combo_near = _rig.held_item(&"near")
		_combo_far = _rig.held_item(&"far")
		_combo_step = 1
	elif _combo_step > 0 and attack == COMBO[_combo_step] \
			and _rig.held_item(&"near") == _combo_near and _rig.held_item(&"far") == _combo_far:
		_combo_step += 1
		if _combo_step == COMBO.size():
			_combo_step = 0
			if _spell.is_empty() and front_kick_enabled and _action_clock + EPSILON >= _ready_at.get(&"kick", 0.0):
				return combo_kick_chance >= 1.0 or (combo_kick_chance > 0.0 and randf() < combo_kick_chance)
	else:
		_combo_step = 0
	return false


func _start_attack(attack: StringName, side: StringName, automatic := false) -> bool:
	var timing := _attack_profile(attack, side)
	if timing.is_empty():
		return false
	if _player:
		var slot := &"kick" if attack == &"kick" else _rig.held_item(side)
		if _action_clock + EPSILON < _ready_at.get(slot, 0.0):
			return false
		if _combo_finisher(attack, automatic):
			attack = &"kick"
			slot = &"kick"
			timing = FRONT_KICK.TIMING
		_ready_at[slot] = _action_clock + maxf(timing.active.y, timing.chain_at)
	if attack == &"kick":
		_moving_action = false
		_front_kick = FRONT_KICK.new(_pose, _rig.kick_entry(), _facing, _rig.position.x)
		side = _front_kick.side
	var entry := _attack_entry_blend(timing.startup)
	_air_attack = _air_attack or _jump_in_flight()
	if _air_attack:
		_stance = COMBAT_STANCE
		_begin_pose_blend(entry)
	else:
		var running_entry := _player and attack != &"kick" and (_state == &"run" or (_moving_action and _action_running))
		_change_state(&"attack", entry)
		if running_entry:
			_keep_stride = true
			_moving_action = true
			_action_running = true
			_settle_from = {}
		else:
			_clear_foot_locks()
		if not _player or attack == &"kick":
			_speed = 0.0
	_attack = attack
	_attack_side = side
	_attack_item = &"" if attack == &"kick" else _rig.held_item(side)
	_weapon_profile = &"none" if attack == &"kick" else _rig.held_profile(side)
	_profile = timing
	_attack_time = 0.0
	_serial += 1
	_strike_facing = 0
	if _front_kick != null:
		# Keep the painted entry frame until the authored motion takes over on the first tick.
		_settle_from = {}
	else:
		_next_hand = &"far" if side == &"near" else &"near"
		if is_jumping():
			_apply_jump()
		elif _air_attack:
			_apply_air_pose(_air_ground_pose, 0.0)
		else:
			_apply_pose(_attack_pose(), 0.0)
	attack_started.emit(_attack, _attack_side, _serial)
	return true


func _resolve_attack(axis: float, moving: bool = false) -> void:
	if _attack.is_empty():
		return
	if _attack != &"kick" and (_rig.held_item(_attack_side) != _attack_item
			or _rig.held_profile(_attack_side) != _weapon_profile):
		_finish_attack()
		return
	var chain_at := maxf(_profile.chain_at, _profile.combo.x)
	if not _queued_attack.is_empty() and _attack_time >= chain_at - EPSILON:
		var attack := _queued_attack
		var side := _queued_side
		var automatic := _queued_default
		_queued_attack = &""
		_queued_side = &""
		_queued_default = false
		if _start_attack(attack, side, automatic):
			return
	var may_move := not _air_attack and (moving or not is_zero_approx(axis)) \
		and _attack_time >= maxf(_profile.release, _profile.active.y) - EPSILON
	if _attack_time >= float(_profile.duration) - EPSILON or (_queued_attack.is_empty() and may_move):
		_finish_attack()


func _finish_attack() -> void:
	var finished_air_action := _air_attack
	_clear_attack()
	if not _spell.is_empty():
		_change_state(&"cast", MOVEMENT_BLEND)
		return
	if is_jumping():
		_begin_pose_blend(MOVEMENT_BLEND)
		return
	_resume_gait()
	if finished_air_action:
		_settle_from = _pose
		_settle_time = 0.0


func _resume_gait() -> void:
	if _moving_action:
		var keep_stride := is_reloading() or _state == &"drink" or (_state == &"attack" and _action_running)
		_change_state(&"run" if _action_running else &"walk", 0.065)
		_keep_stride = keep_stride
	else:
		_phase = 0.0
		_change_state(&"idle", MOVEMENT_BLEND)


func _clear_attack() -> void:
	if _front_kick != null and _pose.has(&"kick_side"):
		# A hit blends out of the fitted feet, without carrying the airborne ankle target.
		var entry := _rig.kick_entry()
		_pose = _pose.duplicate()
		_pose.pelvis = entry.pelvis
		for side: StringName in SIDES:
			_pose[_side_key(side, "sole")] = entry[side].point
		for field: StringName in [&"kick_side", &"kick_ankle", &"kick_lift", &"kick_wall"]:
			_pose.erase(field)
	_front_kick = null
	_attack = &""
	_air_attack = false
	_air_ground_pose = {}
	_attack_side = &""
	_attack_item = &""
	_weapon_profile = &""
	_profile = {}
	_attack_time = 0.0
	_strike_facing = 0
	_queued_attack = &""
	_queued_side = &""
	_queued_default = false
	_combo_step = 0


func _attack_step(step: float) -> float:
	var active: Vector2 = _profile.active
	var nearest := float(_profile.duration)
	for boundary: float in [active.x, active.y, float(_profile.release), maxf(_profile.combo.x, _profile.chain_at)]:
		if boundary > _attack_time + EPSILON:
			nearest = minf(nearest, boundary)
	return minf(step, nearest - _attack_time)


func _step_attack(step: float, axis: Vector2, running: bool, bounds: Vector2, area: WALKABLE_AREA) -> void:
	var previous := _previous_attack_blade()
	var prior_time := _attack_time
	_attack_time += step
	if _front_kick != null:
		var scale_factor := _body_scale()
		var drive := FRONT_KICK.drive_distance(_attack_time) - FRONT_KICK.drive_distance(prior_time)
		if not _in_place and drive > 0.0:
			_move_on_plane(Vector2(drive * _front_kick.direction * scale_factor, 0.0), bounds, area)
		_front_kick.travel = (_rig.position.x - _front_kick.origin_x) * _front_kick.direction / scale_factor
		if area != null:
			var edge := area.wall_x(_front_kick.direction)
			_front_kick.wall = (edge - _rig.position.x) * _front_kick.direction / scale_factor
		_set_pose(_front_kick.sample(_rig.motion_base_pose(), _attack_time))
	elif _air_attack:
		_apply_air_pose(_air_ground_pose, step)
	else:
		_step_ground_action(_attack_pose(), step, axis, running, bounds, area)
	_sample_attack_blade(previous)


func _previous_attack_blade() -> PackedVector2Array:
	if _strike_facing != 0 and _attack_time < _profile.active.y - EPSILON:
		return _strike_segment()
	return PackedVector2Array()


func _sample_attack_blade(previous: PackedVector2Array) -> void:
	var active: Vector2 = _profile.active
	if _strike_facing == 0 and _attack_time >= active.x - EPSILON:
		var serial := _serial
		_strike_facing = _facing
		strike_started.emit(_attack, _attack_side, _serial)
		if _attack.is_empty() or _serial != serial:
			return
		var contact := _strike_segment()
		if contact.size() == 2:
			strike_sampled.emit(_attack_side, _serial, contact, contact)
	elif previous.size() == 2:
		var current := _strike_segment()
		if current.size() == 2:
			# A turn mirrors the whole rig instantly. Restart the sweep at
			# the painted edge without starting another strike or hit list.
			if _strike_facing != _facing:
				previous = current
				_strike_facing = _facing
			strike_sampled.emit(_attack_side, _serial, previous, current)


func _strike_segment() -> PackedVector2Array:
	flush_paint()
	return _rig.kick_segment(_attack_side) if _attack == &"kick" else _rig.weapon_segment(_attack_side, _attack)


func _attack_pose(locomotion: Dictionary = {}) -> Dictionary:
	var base := _rig.motion_base_pose() if locomotion.is_empty() else locomotion
	var shared := _rig.two_handed_item()
	if not shared.is_empty():
		return TWO_HANDED.sample(_attack, _attack_time, _profile, base, _air_attack, preserve_two_handed_patterns)
	return ATTACKS.sample(_attack, _attack_side, _attack_time, base,
		_weapon_profile, _rig.held_tempo(_attack_side), _air_attack)


func _inside(window: Vector2) -> bool:
	return _attack_time >= window.x - EPSILON and _attack_time <= window.y + EPSILON


# Incoming damage can still land during the first reaction and for one
# playable second after it ends. A dash or execution stays invulnerable.
func resists_stun() -> bool:
	return _player and not _fatal and not is_dashing() and not execution_invulnerable \
		and (_damage != null or _action_clock + EPSILON < _stun_grace_until)


# Repeated shocks extend a standing flinch without restarting its first frame.
func hold_hit_reaction(seconds: float) -> void:
	if not _player and _state == &"hit_reaction" and _damage != null:
		_damage.hitstun = maxf(_damage.hitstun, _state_time + seconds - _hitstop)


func _can_take_hit(profile: GuardDamageProfile) -> bool:
	if _state == &"carried" or resists_stun():
		return false
	if not _attack.is_empty() or _state in [&"cast", &"summon"]:
		return profile.interrupts_attack
	if _damage == null:
		return true
	return _state in [&"hit_reaction", &"stagger", &"ground_knockback", &"stumbling_back"] \
		and profile.interrupt_priority > _damage.interrupt_priority


func _enter_reaction(state: StringName, blend: float, hilt_arc := Vector2.ZERO) -> void:
	_change_state(state, blend)
	if not _overlay_pose.is_empty():
		# A stagger must start at the visible sprint, not the underlying gait.
		_blend_from = _overlay_pose
		_overlay_pose = {}
	_hilt_blend_arc = hilt_arc
	_state_time = 0.0
	if defer_paint and blend > 0.0:
		# A zero-weight blend is the frame already on screen. Keep it
		# through hitstop, then sample the reaction when its clock moves.
		_pending_paint = {}
	else:
		_apply_reaction(0.0)


func _reaction_duration() -> float:
	match _state:
		&"airborne_knockback":
			return _takeoff_time + _flight_time + (0.0 if _damage.causes_knockdown else _damage.landing_duration)
		&"knockdown":
			return _damage.landing_duration
		&"grounded":
			return _damage.grounded_duration
		&"get_up":
			return _damage.recovery_duration
		&"dying":
			return _takeoff_time + _flight_time + maxf(_damage.landing_duration, 0.22)
		&"dead":
			return 0.0
	return _damage.hitstun


func _resolve_reaction() -> void:
	if _state_time < _reaction_duration() - EPSILON:
		return
	match _state:
		&"ground_knockback":
			if _damage.causes_knockdown:
				_set_launch(0.0, _damage.vertical_impulse, 0.0, _damage.gravity)
				# A recoil without launch can still tip into a fall along the floor.
				_flight_time = maxf(_flight_time, 0.22)
				_enter_reaction(&"airborne_knockback", REACTION_BLEND)
			else:
				_finish_reaction()
		&"airborne_knockback":
			if _damage.causes_knockdown:
				_enter_reaction(&"knockdown", 0.0)
			else:
				_finish_reaction()
		&"knockdown":
			_knockback = Vector2.ZERO
			_enter_reaction(&"grounded" if _damage.grounded_duration > EPSILON else &"get_up", 0.0)
		&"grounded":
			request_get_up()
		&"dying":
			_knockback = Vector2.ZERO
			_enter_reaction(&"dead", 0.0)
		&"dead":
			pass
		_:
			_finish_reaction()


func _reaction_step(step: float) -> float:
	var boundary := _reaction_duration()
	if _state in [&"airborne_knockback", &"dying"]:
		for event_time: float in [_takeoff_time, _takeoff_time + _flight_time]:
			if _state_time < event_time - EPSILON:
				boundary = minf(boundary, event_time)
	return minf(step, boundary - _state_time)


func _step_reaction(step: float, bounds: Vector2, area: WALKABLE_AREA) -> void:
	_reaction_time += step
	_state_time += step
	_move_knockback(step, bounds, area)
	if _stumble != null and not _in_place:
		# Forecast the remaining drift through the same collision query used by
		# movement. Plant each boot in ground space only after its swing.
		var drift := _knockback_travel(_reaction_duration() - _state_time, _damage.drag)
		var destination := _plane_destination(drift, bounds, area)
		var to_rig := Vector2(_facing, 1.0) / _body_scale()
		_stumble.travel = (_rig.position - _stumble.origin) * to_rig
		_stumble.destination = (destination - _stumble.origin) * to_rig
	var falling := _state in [&"airborne_knockback", &"dying"]
	if falling and _player and area != null and _platform_height == 0.0 and _visual_height > 0.0:
		# A hit in midair switches to the reaction clock. The deck is
		# still solid on descent even though the jump was interrupted.
		var landing := area.landing_at(_rig.position, _visual_height)
		var deck := landing.z
		if deck > 0.0 and _height_at(_state_time) <= deck and _vertical_speed() <= 0.0:
			_rig.position = Vector2(landing.x, landing.y)
			_platform_height = deck
			_flight_time = _state_time - _takeoff_time
	var landed := falling and _state_time >= _takeoff_time + _flight_time - EPSILON
	_visual_height = _height_at(_state_time) if falling and not landed else 0.0
	_apply_reaction(step)
	if landed and not _impact_sent:
		_impact_sent = true
		_air_impulse = Vector2.ZERO
		_knockback *= 0.23
		flush_paint()
		ground_impact.emit(_rig.ground_impact_position(), _fatal)


func _move_knockback(step: float, bounds: Vector2, area: WALKABLE_AREA) -> void:
	if not _air_impulse.is_zero_approx():
		var impulse := _air_impulse * (1.0 - exp(-step / AIR_IMPULSE_TIME))
		_air_impulse -= impulse
		_knockback += impulse
	if _knockback.is_zero_approx():
		return
	var drag := _damage.drag
	if _impact_sent:
		drag += 12.0
	var travel := _knockback_travel(step, drag)
	_knockback *= exp(-drag * step)
	if not _in_place:
		var intended := _rig.position + travel
		_move_on_plane(travel, bounds, area)
		if not is_equal_approx(_rig.position.x, intended.x):
			_knockback.x = 0.0
		if not is_equal_approx(_rig.position.y, intended.y):
			_knockback.y = 0.0


func _knockback_travel(time: float, drag: float) -> Vector2:
	return _knockback * (1.0 - exp(-drag * time)) / drag if drag > EPSILON else _knockback * time


func redirect_flight(velocity: Vector2) -> void:
	if not _player and _state == &"airborne_knockback" and not _impact_sent:
		_air_impulse = Vector2.ZERO
		_knockback = velocity


func relaunch(direction: Vector2, speed: float, pause: float) -> bool:
	if _player or _state != &"airborne_knockback" or _visual_height <= EPSILON or _impact_sent or _relaunched:
		return false
	# Keep both pose and height continuous at the interception. One new
	# arc per fall, even if several allies land their swings together.
	_relaunched = true
	var phase := _airborne_phase()
	_set_launch(_visual_height, 150.0, 0.0, _damage.gravity)
	_flight_pose_start = phase
	_state_time = 0.0
	_impulse_direction = direction.normalized()
	redirect_flight(_impulse_direction * speed * _body_scale())
	hitstop(pause)
	return true


func _set_launch(height: float, speed: float, delay: float, gravity: float) -> void:
	# Jumps and knockback use one ballistic arc. Once launched, moving
	# beyond the deck edge must not apply gravity a second time.
	if _platform_height > 0.0 and speed > 0.0:
		height += _platform_height
		_platform_height = 0.0
		_drop_speed = 0.0
	_launch_height = height
	_launch_speed = speed
	_launch_gravity = gravity
	_takeoff_time = delay
	_flight_time = (speed + sqrt(speed * speed + 2.0 * gravity * height)) / gravity
	_flight_pose_start = LIFT_POSE_PHASE
	_visual_height = height


func _height_at(time: float) -> float:
	var age := maxf(0.0, time - _takeoff_time)
	return maxf(0.0, _launch_height + _launch_speed * age - 0.5 * _launch_gravity * age * age)


func _vertical_speed() -> float:
	if _jump_in_flight():
		return _launch_speed - _launch_gravity * maxf(0.0, _jump_time - _takeoff_time)
	if _damage == null or _visual_height <= EPSILON:
		return 0.0
	return _launch_speed - _launch_gravity * maxf(0.0, _state_time - _takeoff_time)


func _airborne_phase() -> float:
	if _state_time < _takeoff_time:
		return LIFT_POSE_PHASE * _state_time / _takeoff_time
	var flight_progress := clampf((_state_time - _takeoff_time) / maxf(_flight_time, EPSILON), 0.0, 1.0)
	return lerpf(_flight_pose_start, 1.0, flight_progress)


func _apply_reaction(step: float) -> void:
	var duration := _reaction_duration()
	var phase := clampf(_state_time / duration, 0.0, 1.0) if duration > EPSILON else 1.0
	var clip := _state
	if _state == &"airborne_knockback":
		if _damage.causes_knockdown:
			phase = _airborne_phase()
		else:
			var apex := _takeoff_time + _launch_speed / _damage.gravity
			if _state_time < apex:
				phase = TUCK_POSE_PHASE * _state_time / maxf(apex, EPSILON)
			else:
				clip = &"airborne_landing"
				phase = clampf((_state_time - apex) / maxf(duration - apex, EPSILON), 0.0, 1.0)
	elif _state == &"dying" and execution_cut == &"stake":
		clip = &"impaled"
	elif _state == &"dying":
		var contact_time := _takeoff_time + _flight_time
		if contact_time <= EPSILON:
			phase = lerpf(0.90, 1.0, phase)
		elif _state_time < contact_time:
			phase = FATAL_IMPACT_PHASE * _airborne_phase()
		else:
			phase = lerpf(FATAL_IMPACT_PHASE, 1.0, (_state_time - contact_time) / (duration - contact_time))
	var local_direction := signf(_impulse_direction.x) * float(_facing)
	if is_zero_approx(local_direction):
		local_direction = -1.0
	var base := _rig.motion_base_pose()
	if base.far_item == EmberGuard.RITUAL_STAFF:
		# Recover with the free fist low, just as it is between rituals.
		base = _standing_pose(base)
	var reaction := REACTIONS.sample(clip, phase, base, local_direction, _damage.intensity)
	if _fatal and execution_cut in [&"head", &"arm"]:
		REACTIONS.apply_execution(reaction, execution_cut, _reaction_time, phase, _flight_time <= EPSILON)
	var pose := _mixed_pose(reaction, step)
	if _stumble != null:
		_stumble.apply(pose, base, phase)
	pose[&"visual_lift"] = _visual_height
	_set_pose(pose)


func _finish_reaction() -> void:
	if _player:
		_stun_grace_until = _action_clock + STUN_GRACE
	if _stumble != null:
		# The Crypt's other actors can change the available space during a
		# step. Gather any residual foot offsets with the usual settling pose.
		var base := _rig.motion_base_pose()
		for side: StringName in SIDES:
			var sole := _side_key(side, "sole")
			if (_pose[sole] as Vector2).distance_to(base[sole]) >= 0.4:
				_settle_from = _pose
				_settle_time = 0.0
				break
	_clear_reaction()
	_change_state(&"idle", MOVEMENT_BLEND)


func _clear_reaction() -> void:
	_relaunched = false
	_damage = null
	_stumble = null
	_state_time = 0.0
	_reaction_time = 0.0
	_visual_height = 0.0
	_knockback = Vector2.ZERO
	_impulse_direction = Vector2.ZERO
	_takeoff_time = 0.0
	_flight_time = 0.0
	_launch_height = 0.0
	_launch_speed = 0.0
	_launch_gravity = 0.0
	_flight_pose_start = LIFT_POSE_PHASE
	_impact_sent = false
	_fatal = false
	_air_reaction_clock = false
	_air_impulse = Vector2.ZERO


func _step_ground_action(action: Dictionary, step: float, axis: Vector2, running: bool,
		bounds: Vector2, area: WALKABLE_AREA) -> void:
	if _player and not axis.is_zero_approx():
		_step_movement(step, axis, running, bounds, area, action)
	else:
		_stop_action_stride(action, step)


func _stop_action_stride(action: Dictionary, step: float) -> void:
	if _moving_action:
		_moving_action = false
		_speed = 0.0
		_clear_foot_locks()
		_settle_from = _pose
		_settle_time = 0.0
		_begin_pose_blend(0.055)
	_apply_pose(action, step)


func _step_movement(step: float, axis: Vector2, running: bool, bounds: Vector2,
		area: WALKABLE_AREA, action: Dictionary = {}) -> void:
	if _rig.is_undead():
		running = false
	var base := _rig.motion_base_pose()
	var acting := not action.is_empty()
	if not acting and not _looting() and (_stance == RELAXED_STANCE or RELAXED_POSES.has_free_arm(base) \
			or (_rig.has_firearm() and _rig.two_handed_item().is_empty())):
		_relaxed_clock += step
	var aims := has_aim() or _loot_spot.is_finite() or acting
	if _loot_spot.is_finite():
		_face(_loot_facing)
	elif aims and not acting:
		_face_aim()
		_track_aim(step)
	if axis.is_zero_approx():
		_stop_movement(base, step)
		return
	if not aims and not is_zero_approx(axis.x):
		_face(1 if axis.x > 0.0 else -1)
	var speed := LOCOMOTION.speed(running)
	var target := _travel_speed(running) * axis.length()
	if acting and _state == &"cast":
		target *= 0.78
	elif acting and _state == &"attack" and not running:
		target *= 0.68
	_speed = move_toward(_speed, target, ACCELERATION * step * (2.8 if _player else 1.0))
	var scale_factor := _body_scale()
	var displacement := axis.normalized() * (_speed * step * scale_factor)
	if _loot_spot.is_finite():
		displacement = displacement.limit_length(((_loot_spot - _rig.position) / GROUND_PROJECTION).length())
	if not _in_place:
		var previous := _rig.position
		_move_on_plane(displacement * GROUND_PROJECTION, bounds, area)
		displacement = (_rig.position - previous) / GROUND_PROJECTION
	var travel := displacement.length() / scale_factor
	if travel <= EPSILON:
		if acting:
			_stop_action_stride(action, step)
		else:
			_stop_movement(base, step)
		return
	var next := &"run" if running else &"walk"
	if acting:
		if not _moving_action:
			if _phase == 0.0:
				_phase = GAIT_ENTRY
			if _blend_from.is_empty():
				_begin_pose_blend(0.055)
			_settle_from = {}
			_moving_action = true
		elif running != _action_running:
			_match_gait_phase(running)
		_action_running = running
	elif _state != next:
		if _state == &"idle":
			_phase = GAIT_ENTRY
		elif _state != next:
			_match_gait_phase(running)
		_change_state(next, 0.065 if _player else MOVEMENT_BLEND)
	# Spend more of each sprint stride airborne, keeping the planted boot's
	# travel and leg reach unchanged. Ease back to run cadence on release.
	var effort := 0.0
	if running and _player:
		var normal := LOCOMOTION.RUN_SPEED * movement_multiplier
		effort = smoothstep(normal, normal * SPRINT_MULTIPLIER, _speed)
	var stride := 1.0 + 0.84 * effort
	_phase = fposmod(_phase + travel / (speed * LOCOMOTION.duration(running) * stride), 1.0)
	var gait := base
	var smith_run := running and _rig.body_type() == &"smith"
	gait.merge(LOCOMOTION.sample(_phase, running,
		not _rig.held_item(&"near").is_empty(), not _rig.held_item(&"far").is_empty(),
		_rig.held_profile(&"near"), _rig.held_profile(&"far"), stride, smith_run), true)
	if GUNS.is_long_gun(_rig.two_handed_item()):
		gait = GUNS.carry(gait, _phase, _stance == RELAXED_STANCE, true, running)
	elif not _rig.two_handed_item().is_empty():
		gait = TWO_HANDED.gait(gait, _phase, running, _stance == RELAXED_STANCE)
		if smith_run and _stance == RELAXED_STANCE:
			# Carry the hilt nearer the belt so both wrists stay within reach
			# from every running phase through the first frames of a jump.
			gait.two_hand_hilt += Vector2(-3, 7)
			gait.two_hand_deg += 3.0
	elif _stance == RELAXED_STANCE:
		gait = RELAXED_POSES.locomotion(gait, _phase, running, _rig.held_item(&"near"), _rig.held_item(&"far"),
			_rig.body_type() == &"smith")
	elif not acting and not _looting() and RELAXED_POSES.has_free_arm(gait):
		RELAXED_POSES.carry_free_arm(gait, _phase, true, running)
	if not acting and _stance == COMBAT_STANCE and _rig.has_firearm() and _rig.two_handed_item().is_empty():
		RELAXED_POSES.carry_handguns(gait, _phase, true, running)
	var backpedaling := aims and displacement.x * _facing < 0.0
	if effort > 0.0:
		gait.torso_deg += 7.0 * effort * displacement.normalized().x * _facing
	if not acting and _smith_offhand_swing():
		SMITH_GAIT.free_arm(gait, _phase, SMITH_GAIT.RUN_SWING if running else SMITH_GAIT.WALK_SWING)
	if _rig.is_undead():
		_rig.undead.shamble(gait, _phase, true)
	var stride_direction := _project_gait(gait, displacement.normalized(), running, step, backpedaling, smith_run)
	if acting:
		_apply_stride(action, gait, is_reloading() or _state == &"drink" or (running and _state == &"attack"))
	var pose := _mixed_pose(action if acting else gait, step)
	if _keep_stride and (_state != &"attack" or running) and _blend_time < _blend_duration:
		# Blend the upper body without holding back an ongoing stride.
		_apply_stride(pose, gait, true)
	if not _in_place:
		_lock_gait_contacts(pose, stride_direction * travel, step)
	_set_pose(pose)


func _apply_stride(pose: Dictionary, gait: Dictionary, follow_hip_turn: bool) -> void:
	# Keep the authored chest/arm arc relative to the moving hips.
	var shift: Vector2 = gait.pelvis - pose.pelvis
	pose.pelvis = gait.pelvis
	if follow_hip_turn:
		pose.pelvis_deg = gait.pelvis_deg
	pose.near_grip += shift
	pose.far_grip += shift
	pose.support = gait.support
	pose.fit_standing_knees = false
	for side: StringName in SIDES:
		for field: String in ["sole", "floor_y", "foot_deg", "planted"]:
			var key := _side_key(side, field)
			pose[key] = gait[key]


func _move_on_plane(displacement: Vector2, bounds: Vector2, area: WALKABLE_AREA) -> void:
	_rig.position = _plane_destination(displacement, bounds, area)


func _plane_destination(displacement: Vector2, bounds: Vector2, area: WALKABLE_AREA) -> Vector2:
	if rooted:
		return _rig.position
	if area == null:
		return Vector2(clampf(_rig.position.x + displacement.x, bounds.x, bounds.y), _rig.position.y)
	# Resolve controls from the clear landing point while stepping off.
	# Otherwise the solid wall would eject the actor in a single frame.
	return area.move(_rig.position + _edge_clearance, displacement, visual_height()) - _edge_clearance


func _body_scale() -> float:
	return maxf(absf(_rig.transform.x.x) / _rig.titan_scale, EPSILON)


func _match_gait_phase(running: bool) -> void:
	var run_contact := SMITH_GAIT.CONTACT if _rig.body_type() == &"smith" else LOCOMOTION.RUN_STANCE
	var old_contact := LOCOMOTION.WALK_STANCE if running else run_contact
	var new_contact := run_contact if running else LOCOMOTION.WALK_STANCE
	var lead := 0.0 if _phase < 0.5 else 0.5
	var progress := _phase - lead
	if progress < old_contact:
		_phase = lead + minf(progress * new_contact / old_contact, 0.5 - EPSILON)


func _project_gait(gait: Dictionary, direction: Vector2, running: bool, step: float, backwards: bool, smith_run: bool) -> Vector2:
	var side_view := Vector2(absf(direction.x), direction.y)
	if _gait_direction.is_zero_approx():
		_gait_direction = side_view
	else:
		_gait_direction = _gait_direction.lerp(side_view, minf(step / GAIT_STEER_TIME, 1.0))
	# The actor always presents a side view. Give depth steps the same
	# silhouette, with a smaller displacement along the depth of the floor.
	var stride_direction := Vector2(lerpf(DEPTH_STRIDE_WIDTH, 1.0, _gait_direction.x),
		_gait_direction.y * DEPTH_STRIDE_TRAVEL)
	if backwards:
		stride_direction.x *= -1.0
	# A slight depth-dependent drop gives the running stride reach without
	# adding a second vertical correction at every contact switch.
	var depth_axis := _gait_direction.y
	var depth_amount := sqrt(depth_axis * depth_axis + 0.0004) - 0.02
	var depth_drop := SMITH_GAIT.DEPTH_DROP if smith_run else 3.35 - 0.65 * depth_axis
	var hip_depth := depth_amount * depth_drop if running else 0.0
	for side: StringName in SIDES:
		var sole_key := _side_key(side, "sole")
		var floor_key := _side_key(side, "floor_y")
		var center := LOCOMOTION.foot_center(side, running, smith_run)
		var sole: Vector2 = gait[sole_key]
		var stride := sole.x - center
		var depth := stride * stride_direction.y
		sole.x = center + stride * stride_direction.x
		sole.y += depth
		var foot_phase := fposmod(_phase - (0.0 if side == &"near" else 0.5), 1.0)
		if running and _gait_direction.y > 0.0:
			# When coming toward the camera, the rising heel can reach the
			# hip's minimum IK range at the deepest point of the tuck.
			var tuck := smoothstep(0.40, 0.485, foot_phase) * (1.0 - smoothstep(0.56, 0.72, foot_phase))
			var depth_tuck := tuck * _gait_direction.y
			sole.y += 4.6 * depth_tuck
			gait[_side_key(side, "foot_deg")] -= 3.5 * depth_tuck
		gait[sole_key] = sole
		gait[floor_key] += depth
		if not running:
			# Bring the pelvis toward the incoming walk contact before the solver has to extend.
			var departing := 1.0 - smoothstep(LOCOMOTION.WALK_STANCE, LOCOMOTION.WALK_STANCE + DEPTH_SUPPORT_RAMP, foot_phase)
			var approaching := smoothstep(1.0 - DEPTH_SUPPORT_RAMP, 1.0, foot_phase)
			var weight := departing + approaching
			hip_depth = maxf(hip_depth, (depth - DEPTH_REACH_MARGIN) * weight)
	var adjustment := Vector2(0.0, hip_depth)
	gait.pelvis += adjustment
	gait.near_grip += adjustment
	gait.far_grip += adjustment
	return stride_direction


func _face(direction: int) -> void:
	if direction == _facing:
		return
	_facing = direction
	_rig.set_facing(direction)
	_clear_foot_locks()


func _face_aim() -> void:
	var local := _rig.to_local(_aim_world) + Vector2(0, visual_height())
	if local.x < -TURN_MARGIN and not AIM_BODY.has_point(local):
		_face(-_facing)


func _track_aim(step: float) -> void:
	if not has_aim():
		return
	# Ignore the whole actor silhouette, including crossings of the turn axis.
	# Store the heading in facing space, independent of arm motion and recoil.
	var local := _rig.to_local(_aim_world) + Vector2(0, visual_height())
	if AIM_BODY.has_point(local):
		return
	var offset := local - PISTOL.AIM_ORIGIN
	if offset.x < -TURN_MARGIN:
		return
	offset.x = maxf(0.0, offset.x)
	var angle := offset.angle()
	if not _aim_direction.is_zero_approx():
		angle = move_toward(_aim_direction.angle(), angle, AIM_SPEED * step)
	_aim_direction = Vector2.from_angle(angle)


func _stop_movement(base: Dictionary, step: float) -> void:
	if _state != &"idle":
		_change_state(&"idle", 0.065 if _player else MOVEMENT_BLEND)
		_clear_foot_locks()
	_speed = 0.0
	_phase = 0.0
	_gait_direction = Vector2.ZERO
	var idle := _standing_pose(base, true)
	# Skip idle repaint only when both arms have actually settled.
	if _stance == COMBAT_STANCE and _blend_time >= _blend_duration and _settle_from.is_empty() \
			and not _rig.has_firearm() and is_equal_approx(_shield_lift, _painted_lift) and _pose == idle \
			and _painted_platform == _platform_height:
		return
	_apply_pose(idle, step)


func _smith_offhand_swing() -> bool:
	if _rig.body_type() != &"smith" or not _rig.two_handed_item().is_empty() or _looting():
		return false
	return _rig.held_item(&"far").is_empty()


func _standing_pose(base: Dictionary, fit_idle := false) -> Dictionary:
	if _rig.is_undead():
		_rig.undead.shamble(base, _relaxed_clock / 2.6, false)
		return base
	# Cast and interaction clips still use their authored idle base.
	if _stance == COMBAT_STANCE and not _looting() and RELAXED_POSES.has_free_arm(base):
		RELAXED_POSES.carry_free_arm(base, _relaxed_clock)
	if _stance == COMBAT_STANCE and _rig.has_firearm() and _rig.two_handed_item().is_empty():
		RELAXED_POSES.carry_handguns(base, _relaxed_clock, false, false)
	var idle := _idle_pose(base)
	var phase := _relaxed_clock / RELAXED_POSES.BREATH_PERIOD
	if fit_idle and _stance == RELAXED_STANCE and _rig.body_type() == &"smith" and not _looting() \
			and _rig.two_handed_item().is_empty() and SMITH_GAIT.RIG.TUNIC_HEIGHT.has(_rig.armor_id()):
		SMITH_GAIT.armored_idle(idle, phase)
	elif _smith_offhand_swing():
		SMITH_GAIT.free_arm(idle, phase, SMITH_GAIT.IDLE_SWING)
	return idle


func _idle_pose(base: Dictionary) -> Dictionary:
	if _stance == RELAXED_STANCE:
		if GUNS.is_long_gun(_rig.two_handed_item()):
			return GUNS.carry(base, _relaxed_clock / 2.4, true, false)
		if not _rig.two_handed_item().is_empty():
			return TWO_HANDED.relaxed(base, _relaxed_clock)
		return RELAXED_POSES.idle(base, _relaxed_clock, _rig.held_item(&"near"), _rig.held_item(&"far"))
	return base


func _change_state(state: StringName, duration: float) -> void:
	# Y-sort would hide the foot behind a prone foe in the same lane.
	if _player:
		_rig.z_index += int(state in GRAPPLE.KICKS) - int(_state in GRAPPLE.KICKS)
	if _state == &"reload":
		_reload = null
		_reload_base = {}
		_state_time = 0.0
	if state not in [&"attack", &"cast"]:
		_moving_action = false
	var stance_change := _is_stance_transitioning()
	if state == &"attack":
		stance_change = stance_change or _stance == RELAXED_STANCE
		_stance = COMBAT_STANCE
	elif state in [&"idle", &"walk", &"run"]:
		if stance_change:
			duration = maxf(duration, _blend_duration - _blend_time)
	else:
		stance_change = false
	if _state in [&"walk", &"run"] and state in [&"idle", &"attack", &"summon"]:
		_settle_from = _pose
		_settle_time = 0.0
	elif state in [&"walk", &"run"]:
		_settle_from = {}
	_state = state
	_stance_transition = stance_change
	_begin_pose_blend(duration)


func _begin_pose_blend(duration: float) -> void:
	_hilt_blend_arc = Vector2.ZERO
	_keep_stride = false
	_blend_from = _pose
	_blend_time = 0.0
	_blend_duration = duration


func _apply_pose(target: Dictionary, step: float) -> void:
	var pose := _mixed_pose(target, step)
	if not _settle_from.is_empty():
		var settle_duration := maxf(FOOT_SETTLE, _blend_duration) if _stance_transition and _state == &"idle" else FOOT_SETTLE
		_settle_time += step
		if _settle_time < settle_duration:
			pose = pose.duplicate()
			_settle_feet(pose, target, settle_duration)
		else:
			_settle_from = {}
	_set_pose(pose)


func _set_pose(pose: Dictionary) -> void:
	if not _spell.is_empty():
		# Apply the palm after all gait and weapon blends. A new swing must
		# neither bend the extended casting arm nor restart its wind-up.
		pose = pose.duplicate()
		pose[&"cast_side"] = _cast_side
		if _rig.held_item(_cast_side) in EmberGuard.STAFFS:
			# Keep the staff grip closed and the opposite gear in hand.
			pose[&"cast_weight"] = 0.0
			if _spell == &"fire_breath":
				var aim := _rig.to_local(_aim_world) - Vector2(32, -125) if has_aim() else Vector2(1, 0.15)
				CAST.breathe(pose, _cast_time, rad_to_deg(atan2(aim.y, maxf(aim.x, 24.0))))
			else:
				pose[&"staff_lift"] = smoothstep(0.0, CAST.RELEASE, _cast_time) * (1.0 - smoothstep(CAST.HOLD, CAST.DURATION, _cast_time))
		else:
			pose[&"cast_weight"] = CAST.reach(_cast_time)
	_pose = pose
	var painted := pose
	var armed := _rig.has_firearm() and _damage == null and not _looting()
	var aiming := armed and _gun_lift > 0.0
	var carry := armed and _rig.two_handed_item().is_empty() and _stance == COMBAT_STANCE \
		and (_state in [&"attack", &"cast", &"finisher"] or is_jumping())
	if aiming or carry or not _spell.is_empty():
		painted = pose.duplicate()
		if carry:
			var moving := _state == &"walk" or _state == &"run" or _moving_action
			var running := _state == &"run" or (_moving_action and _action_running)
			RELAXED_POSES.carry_handguns(painted, _phase if moving else _relaxed_clock, moving, running)
		painted[&"aim_direction"] = _aim_direction if has_aim() and not _aim_direction.is_zero_approx() else Vector2.RIGHT
		if _state == &"finisher":
			painted[&"aim_direction"] = Vector2.from_angle(0.16)
	if not _spell.is_empty() and has_aim():
		painted[&"cast_cursor"] = _rig.to_local(_aim_world)
	if aiming:
		var weight := smoothstep(0.0, 1.0, _gun_lift)
		if not _held_triggers.is_empty():
			painted[&"expression"] = &"effort"
		for side: StringName in SIDES:
			var recovery: float = GUNS.RECOVERY.get(_rig.held_item(side), PISTOL.RECOVERY)
			# The electric discharge stays aligned with its emitter without ballistic recoil.
			var amount := clampf(_recoil[side] / recovery, 0.0, 1.0) if recovery > 0.0 else 0.0
			# Fast compression followed by a damped return to the sight line.
			if _rig.is_automatic(side) or _rig.held_item(side) == GUNS.RAILGUN:
				amount = smoothstep(0.0, 0.82, amount) * smoothstep(0.0, 0.18, 1.0 - amount)
			else:
				amount = pow(amount, 1.65)
			painted[_side_key(side, "recoil")] = amount
		var long_gun := _rig.two_handed_item()
		if GUNS.is_long_gun(long_gun):
			# Release the sight line gradually as the other action takes the arms.
			var action := maxf(painted.get(&"cast_weight", 0.0), painted.get(&"kick_lift", 0.0))
			weight *= 1.0 - smoothstep(0.0, 0.72, action)
			var recoil := float(painted.near_recoil)
			if long_gun == GUNS.FLAMETHROWER:
				recoil = 0.0
			elif long_gun == GUNS.CROSSBOW:
				recoil *= 0.38
			elif long_gun in [GUNS.LAUNCHER, GUNS.MUSKET]:
				recoil *= 2.0
			elif long_gun == GUNS.RAILGUN:
				# Lean into the stock without changing the bore angle or either socket.
				var brace := smoothstep(0.0, 1.0, _rail_brace)
				painted[&"torso_deg"] += 4.0 * brace - 3.0 * recoil
				painted[&"neck_deg"] -= 2.0 * brace
				recoil *= 2.25
			if long_gun == GUNS.SHOTGUN:
				recoil *= 1.75
				if _state != &"reload":
					var cycle := 1.0 - _recoil[&"near"] / float(GUNS.RECOVERY[GUNS.SHOTGUN])
					var slide := smoothstep(.18, .48, cycle) * (1.0 - smoothstep(.52, .90, cycle))
					painted[&"long_gun_support_px"] = GUNS.SUPPORT.lerp(GUNS.SHOTGUN_PUMP_REAR, slide)
			GUNS.aim(painted, painted.aim_direction, weight, recoil)
			if long_gun == GUNS.MUSKET:
				painted.two_hand_hilt.y -= 11.0 * weight * absf(painted.aim_direction.x)
			painted[&"torso_deg"] -= 3.0 * painted.near_recoil
		else:
			painted[&"pistol_weight"] = weight
			for side: StringName in SIDES:
				var lift := 1.0 if _state == &"finisher" and side == _finisher_hand else _handgun_lift[side]
				painted[_side_key(side, "pistol_weight")] = weight * smoothstep(0.0, 1.0, lift)
			painted[&"torso_deg"] -= 2.0 * maxf(painted.near_recoil, painted.far_recoil)
	_painted_lift = _shield_lift
	if _shield_lift > 0.0:
		painted = painted.duplicate()
		painted[&"shield_lift"] = smoothstep(0.0, 1.0, _shield_lift)
	_painted_platform = _platform_height
	if _platform_height > 0.0:
		painted = painted.duplicate()
		painted[&"platform_lift"] = _platform_height
		painted[&"visual_lift"] = visual_height()
	if defer_paint:
		_pending_paint = painted
	else:
		_rig.apply_motion_pose(painted)


func flush_paint(overlay := Callable()) -> void:
	# An enemy can animate over a settled stance without changing its
	# locomotion clock or feeding the previous overlay back into the IK.
	if overlay.is_valid():
		_overlay_pose = overlay.call(_pose.duplicate(), _rig)
		_pending_paint = _overlay_pose
	elif not _overlay_pose.is_empty():
		# An idle actor can skip _set_pose on the tick the overlay ends.
		_overlay_pose = {}
		if _pending_paint.is_empty():
			_pending_paint = _pose
	if not _pending_paint.is_empty():
		_rig.apply_motion_pose(_pending_paint)
		_pending_paint = {}


func _mixed_pose(target: Dictionary, step: float) -> Dictionary:
	if _blend_time >= _blend_duration:
		return target
	_blend_time = minf(_blend_time + step, _blend_duration)
	var fraction := _blend_time / _blend_duration
	var weight := smoothstep(0.0, 1.0, fraction)
	if weight >= 1.0:
		_blend_from = {}
		return target
	var result := _blend_from.merged(target, true)
	var target_side: StringName = target.get(&"attack_side", &"")
	var previous_side: StringName = _blend_from.get(&"attack_side", &"")
	# An interrupted attack must release its foreground layers immediately.
	var changing_side := target_side != previous_side
	var layer_pose := target if changing_side or weight >= 0.5 else _blend_from
	for key: Variant in result.keys():
		var field: String = key
		var from: Variant = _blend_from.get(key, 0.0 if field.ends_with("_deg") else target.get(key))
		var to: Variant = target.get(key, 0.0 if field.ends_with("_deg") else from)
		if key in [&"hands_free", &"craft_weight", &"craft_item", &"drink_time", &"drink_item"]:
			if not target.has(key):
				result.erase(key)
		elif field == "layers" or field == "attack_side":
			if layer_pose.has(key):
				result[key] = layer_pose[key]
			else:
				result.erase(key)
		elif field.ends_with("_planted"):
			result[key] = bool(_blend_from.get(key, true)) and bool(target.get(key, true))
		elif field.ends_with("_wrist_alignment"):
			result[key] = lerpf(_blend_from.get(key, 0.0), target.get(key, 0.0), weight)
		elif key == &"long_gun_support_px":
			# Return from the magazine to the fore-end on interrupted reloads.
			var gun := _rig.two_handed_item()
			var support: Vector2 = GUNS.ITEMS[gun].grip_px.far if GUNS.is_long_gun(gun) else GUNS.SUPPORT
			var socket: Vector2 = _blend_from.get(key, support)
			result[key] = socket.lerp(target.get(key, support), weight)
		elif key == &"arm_follow":
			result[key] = (_blend_from.get(key, Vector2.ZERO) as Vector2).lerp(target.get(key, Vector2.ZERO), weight)
		elif key == &"cast_weight":
			result[key] = lerpf(_blend_from.get(key, 0.0), target.get(key, 0.0), weight)
		elif field.ends_with("_floor_y"):
			var base_floor := 0.0 if field.begins_with("near_") else -2.2
			result[key] = lerpf(_blend_from.get(key, base_floor), target.get(key, base_floor), weight)
		elif from is Vector2 and to is Vector2:
			result[key] = from.lerp(to, weight)
			if key == &"two_hand_hilt":
				result[key] += _hilt_blend_arc * sin(PI * weight)
		elif (from is float or from is int) and (to is float or to is int) and field.ends_with("_deg"):
			result[key] = rad_to_deg(lerp_angle(deg_to_rad(float(from)), deg_to_rad(float(to)), weight))
		elif weight < 0.5:
			result[key] = from
		elif not target.has(key):
			result.erase(key)
	return result


func _settle_feet(pose: Dictionary, target: Dictionary, duration: float) -> void:
	var first := &"far" if _settle_from.get(&"support") == &"near" else &"near"
	var fraction := _settle_time / duration
	for side: StringName in SIDES:
		var sole_key := _side_key(side, "sole")
		var planted_key := _side_key(side, "planted")
		var foot_angle_key := _side_key(side, "foot_deg")
		var floor_key := _side_key(side, "floor_y")
		var source: Vector2 = _settle_from[sole_key]
		var destination: Vector2 = target[sole_key]
		var from_planted: bool = _settle_from.get(planted_key, true)
		var to_planted: bool = target.get(planted_key, true)
		if source.distance_to(destination) < 0.4 and from_planted == to_planted:
			if from_planted:
				pose[floor_key] = (pose[sole_key] as Vector2).y
			continue
		var t := smoothstep(0.0, 0.5, fraction) if side == first else smoothstep(0.5, 1.0, fraction)
		var sole := source.lerp(destination, t)
		if from_planted and to_planted:
			var lift := minf(4.6, source.distance_to(destination) * 0.3)
			sole.y -= 4.0 * t * (1.0 - t) * lift
		pose[sole_key] = sole
		pose[planted_key] = (t <= EPSILON and from_planted) or (t >= 1.0 - EPSILON and to_planted)
		if pose[planted_key]:
			pose[floor_key] = sole.y
		pose[foot_angle_key] = lerpf(_settle_from.get(foot_angle_key, 0.0), target.get(foot_angle_key, 0.0), t)
	pose[&"fit_standing_knees"] = false


func _lock_gait_contacts(pose: Dictionary, stride_travel: Vector2, step: float) -> void:
	for side: StringName in SIDES:
		var sole_key := _side_key(side, "sole")
		var floor_key := _side_key(side, "floor_y")
		var sole: Vector2 = pose[sole_key]
		var planted: bool = pose.get(_side_key(side, "planted"), true)
		if planted:
			_foot_releases.erase(side)
			sole.y = pose.get(floor_key, 0.0 if side == &"near" else -2.2)
			var anchor: Vector2 = _foot_locks.get(side, sole + stride_travel) - stride_travel
			var offset := (anchor - sole).limit_length(MAX_CONTACT_CORRECTION)
			sole += offset
			_foot_locks[side] = sole
			_foot_offsets[side] = offset
			pose[floor_key] = sole.y
			pose[_side_key(side, "foot_deg")] = 0.0
		elif _foot_locks.has(side):
			# Keep only the correction from the last supported sample.
			# Extrapolating the locked foot here would cancel the new swing's lift.
			var offset: Vector2 = _foot_offsets[side]
			if not offset.is_zero_approx():
				_foot_releases[side] = Vector3(offset.x, offset.y, SWING_BLEND)
			_foot_locks.erase(side)
			_foot_offsets.erase(side)
		if _foot_releases.has(side):
			var release := _foot_releases[side]
			sole += Vector2(release.x, release.y) * smoothstep(0.0, SWING_BLEND, release.z)
			release.z -= step
			if release.z > EPSILON:
				_foot_releases[side] = release
			else:
				_foot_releases.erase(side)
		pose[sole_key] = sole


func _clear_foot_locks() -> void:
	_foot_locks.clear()
	_foot_offsets.clear()
	_foot_releases.clear()


func _side_key(side: StringName, field: String) -> StringName:
	return EmberGuard._side_id(side, field)
