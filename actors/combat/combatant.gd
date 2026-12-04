class_name Combatant
extends CharacterBody2D

signal defeated(actor: Combatant)
signal air_landed(floor_point: Vector2)
signal recovered_health(floor_point: Vector2)
signal action_started(clip: StringName)
signal sound_requested(stream: AudioStream, floor_point: Vector2)
signal acted(command: ActionCommand.Kind)

const BUFFER_TICKS := 7
const CHARGE_TICKS := 24
const RUN_SPEED_RATIO := 0.62
const MAX_WALK_SPEED := 85.0
const TAKEOFF_TICKS := 3
const LAND_TICKS := 7
const FLASK_TICKS := 27
const FLASK_EFFECT_TICK := 16
const JUMP_SPEED := 515.0
const FLASK_HEAL := 30
const WARDROBE_PARTS := preload("res://actors/ironpass/wardrobe/parts.gd")
const SHIELD_BASH := preload("res://content/weapons/shield/offhand_bash.tres")
const KNIFE_THROW := preload("res://actors/combat/knife_throw_timing.gd")
const SWORD := preload("res://content/weapons/sword/sword.tres")

@export var hurt_width := 10.0
@export var hurt_depth := 4.0
@export var hurt_floor := 5.0
@export var hurt_ceiling := 150.0

@onready var rig: FighterRig = get_node_or_null(^"Rig") as FighterRig
@onready var _shadow: Sprite2D = $Shadow

var spawn_id: int
var team: int
var max_health := 100
var health := 100
var flasks := 0
var weapon: WeaponDef
var offhand_equipment: StringName
var appearance := PackedInt32Array(WARDROBE_PARTS.DEFAULT)
var speed := CombatSpace.SPEED.x
var action := ActionState.new()
var facing := 1
var height := 0.0
var vertical_speed := 0.0
var previous_floor := Vector2.ZERO
var invulnerable_ticks := 0
var last_action: StringName
var interact_requested := false
var reduce_flashes := false

var _floor_velocity := Vector2.ZERO
var _knockback := Vector2.ZERO
var _charge_direction := Vector2.ZERO
var _pending: ActionCommand
var _pending_until := 0
var _stagger_ticks := 0
var _hurt_push_direction := 0.0
var _air_attack_spent := false
var _next_strike_offhand := false
var _allows_actor_collision := true
var _sampled_revision := -1


func _ready() -> void:
	previous_floor = position
	if rig != null:
		if weapon != null:
			rig.equip(weapon)
		if not offhand_equipment.is_empty():
			rig.equip_offhand(offhand_equipment)
		rig.equip_appearance(appearance)
		sample_pose(0.0)
		present(0.0)


func equip_offhand(equipment: StringName, starts_offhand := false) -> void:
	var changed := offhand_equipment != equipment
	offhand_equipment = equipment
	if changed:
		_next_strike_offhand = starts_offhand and alternates_attack_hands()
	if rig != null:
		rig.equip_offhand(equipment)


func alternates_attack_hands() -> bool:
	return weapon != null and weapon.player_equippable and offhand_equipment in [&"sword", &"shield"]


func next_strike_uses_offhand() -> bool:
	return _next_strike_offhand


func equip_weapon(definition: WeaponDef) -> void:
	if weapon == definition:
		return
	weapon = definition
	_next_strike_offhand = false
	if rig != null:
		rig.equip(definition)


func equip_appearance(selection: PackedInt32Array) -> void:
	appearance = WARDROBE_PARTS.normalize(selection)
	if rig != null:
		rig.equip_appearance(appearance)


func is_dead() -> bool:
	return action.kind == ActionState.Kind.DEAD


func is_practice_target() -> bool:
	return false


func contact_material() -> AttackDef.ContactMaterial:
	return AttackDef.ContactMaterial.FLESH


func protected_from(definition: AttackDef) -> bool:
	if invulnerable_ticks > 0:
		return true
	return (
		action.kind == ActionState.Kind.CHARGE
		and action.tick >= 3 and action.tick <= 11
		and definition.reach_height != AttackDef.ReachHeight.LOW
	)


func tick(intent: CombatIntent, room: RoomController, clock: int) -> void:
	interact_requested = false
	previous_floor = position
	if invulnerable_ticks > 0:
		invulnerable_ticks -= 1
	_end_expired_action()
	_use_commands(intent.commands, room, clock)
	_update_action_cues()
	_move_on_floor(intent.move)
	_update_height()


func _end_expired_action() -> void:
	match action.kind:
		ActionState.Kind.ATTACK:
			if action.tick >= action.attack.duration():
				action.start(ActionState.Kind.FREE)
		ActionState.Kind.CHARGE:
			if action.tick >= CHARGE_TICKS:
				action.start(ActionState.Kind.FREE)
		ActionState.Kind.TAKEOFF:
			if action.tick >= TAKEOFF_TICKS:
				vertical_speed = JUMP_SPEED
				_air_attack_spent = false
				action.start(ActionState.Kind.FREE)
		ActionState.Kind.LAND:
			if action.tick >= LAND_TICKS:
				action.start(ActionState.Kind.FREE)
		ActionState.Kind.STAGGER:
			if action.tick >= _stagger_ticks:
				action.start(ActionState.Kind.FREE)
		ActionState.Kind.FLASK:
			if action.tick >= FLASK_TICKS:
				action.start(ActionState.Kind.FREE)
		ActionState.Kind.KNIFE:
			if action.tick >= KNIFE_THROW.DURATION:
				action.start(ActionState.Kind.FREE)


func _use_commands(commands: Array[ActionCommand], room: RoomController, clock: int) -> void:
	if is_dead():
		_pending = null
		return
	if clock > _pending_until:
		_pending = null
	var next_pending := _pending
	for kind: int in ActionCommand.Kind.size():
		var candidate: ActionCommand
		for fresh: ActionCommand in commands:
			if fresh.kind == kind:
				candidate = fresh
				break
		var is_fresh := candidate != null
		if candidate == null and _pending != null and _pending.kind == kind:
			candidate = _pending
		if candidate == null:
			continue
		if _apply_command(candidate, room):
			_pending = null
			acted.emit(candidate.kind)
			return
		if is_fresh and kind <= ActionCommand.Kind.ATTACK and (
			next_pending == null or next_pending == _pending
		):
			next_pending = candidate
	if next_pending != _pending:
		_pending = next_pending
		_pending_until = clock + BUFFER_TICKS


func clear_commands() -> void:
	_pending = null


func _apply_command(command: ActionCommand, room: RoomController) -> bool:
	if command.kind == ActionCommand.Kind.ATTACK:
		return _try_attack(command.direction, room)
	if action.kind != ActionState.Kind.FREE or height > 0.0 or vertical_speed > 0.0:
		return false
	match command.kind:
		ActionCommand.Kind.CHARGE:
			_charge_direction = command.direction.normalized()
			if _charge_direction == Vector2.ZERO:
				_charge_direction = Vector2(facing, 0.0)
			_aim(_charge_direction)
			_begin(ActionState.Kind.CHARGE, &"charge")
		ActionCommand.Kind.JUMP:
			_aim(command.direction)
			_begin(ActionState.Kind.TAKEOFF, &"jump")
		ActionCommand.Kind.INTERACT:
			interact_requested = true
		ActionCommand.Kind.FLASK:
			if flasks == 0 or health == max_health:
				return false
			_begin(ActionState.Kind.FLASK, &"flask")
		ActionCommand.Kind.KNIFE:
			_aim(command.direction)
			_begin(ActionState.Kind.KNIFE, &"knife")
	return true


func _try_attack(direction: Vector2, room: RoomController) -> bool:
	if weapon == null:
		return false
	if action.kind == ActionState.Kind.ATTACK:
		var definition := action.combo_attack
		if definition.follow_up != null and action.tick >= definition.combo_input_tick and (
			action.tick >= definition.chain_tick
		):
			_aim(direction)
			_begin_attack(definition.follow_up, action.impact_index + 1)
			return true
		return false
	if action.kind != ActionState.Kind.FREE:
		return false
	if height > 0.0 or vertical_speed > 0.0:
		if weapon.aerial == null or _air_attack_spent:
			return false
		_air_attack_spent = true
		_aim(direction)
		_begin_attack(weapon.aerial)
		return true
	_aim(direction)
	if weapon.kick != null and direction.length_squared() < 0.04 and room.has_kick_target(self):
		_begin_attack(weapon.kick)
	else:
		_begin_attack(weapon.opener)
	return true


func _begin_attack(definition: AttackDef, index: int = 0) -> void:
	var alternates := definition.uses_blade_span and alternates_attack_hands()
	var use_offhand := alternates and _next_strike_offhand
	if alternates:
		_next_strike_offhand = not _next_strike_offhand
	var strike := definition
	if use_offhand:
		if offhand_equipment == &"shield":
			strike = SHIELD_BASH
		elif weapon.id != SWORD.id:
			strike = SWORD.aerial if definition == weapon.aerial else SWORD.opener
	action.start(ActionState.Kind.ATTACK, strike, index, use_offhand, definition)
	last_action = strike.id
	action_started.emit(&"attack")


func _begin(next: ActionState.Kind, clip: StringName) -> void:
	action.start(next)
	last_action = clip
	action_started.emit(clip)


func _aim(direction: Vector2) -> void:
	if absf(direction.x) > 0.08:
		facing = 1 if direction.x > 0.0 else -1


func _update_action_cues() -> void:
	match action.kind:
		ActionState.Kind.ATTACK:
			if action.tick == action.attack.swing_tick:
				sound_requested.emit(action.attack.swing_audio, position)
		ActionState.Kind.CHARGE:
			if action.tick == 1:
				sound_requested.emit(preload("res://content/audio/roll.wav"), position)
		ActionState.Kind.FLASK:
			if action.tick == FLASK_EFFECT_TICK:
				flasks -= 1
				health = mini(max_health, health + FLASK_HEAL)
				sound_requested.emit(preload("res://content/audio/flask.wav"), position)
				recovered_health.emit(position)
		ActionState.Kind.KNIFE:
			if action.tick == KNIFE_THROW.RELEASE_TICK:
				sound_requested.emit(KNIFE_THROW.ATTACK.swing_audio, position)


func _move_on_floor(direction: Vector2) -> void:
	var desired := Vector2.ZERO
	var pass_through := action.kind == ActionState.Kind.CHARGE or is_dead()
	if pass_through == _allows_actor_collision:
		_allows_actor_collision = not pass_through
		set_collision_mask_value(2, _allows_actor_collision)
		set_collision_layer_value(2, _allows_actor_collision)
	match action.kind:
		ActionState.Kind.FREE, ActionState.Kind.TAKEOFF:
			if action.kind == ActionState.Kind.FREE:
				_aim(direction)
			var control := 0.76 if height > 0.0 else 1.0
			desired = CombatSpace.velocity_for(direction, speed * control)
		ActionState.Kind.CHARGE:
			var charge_speed := 468.0 if action.tick < 13 else 254.0
			desired = CombatSpace.velocity_for(_charge_direction, charge_speed)
		ActionState.Kind.ATTACK:
			if action.tick >= action.attack.advance_tick and action.tick < action.attack.startup + action.attack.active:
				desired.x = action.attack.advance_speed * facing
			if height > 0.0:
				desired = CombatSpace.velocity_for(direction, speed * 0.42)
	_floor_velocity = _floor_velocity.move_toward(desired, 67.5 if height == 0.0 else 41.0)
	if action.kind == ActionState.Kind.CHARGE:
		_floor_velocity = desired
	velocity = _floor_velocity + _knockback
	move_and_slide()
	if get_slide_collision_count() > 0:
		var surface := get_last_slide_collision().get_normal()
		_knockback = _knockback.slide(surface)
		_floor_velocity = _floor_velocity.slide(surface)
	_knockback = _knockback.move_toward(Vector2.ZERO, 11.5)


func _update_height() -> void:
	if height <= 0.0 and vertical_speed <= 0.0:
		return
	height += vertical_speed * CombatSpace.STEP
	vertical_speed -= CombatSpace.GRAVITY * CombatSpace.STEP
	if height > 0.0:
		return
	height = 0.0
	vertical_speed = 0.0
	air_landed.emit(position)
	if action.kind in [ActionState.Kind.FREE, ActionState.Kind.ATTACK]:
		action.start(ActionState.Kind.LAND)


func take_contact(contact: CombatContact) -> void:
	if is_dead():
		return
	health = maxi(0, health - contact.attack.damage)
	_knockback = contact.push
	if health == 0:
		_begin(ActionState.Kind.DEAD, &"die")
		defeated.emit(self)
		return
	if team == 0:
		invulnerable_ticks = 39
	_floor_velocity = Vector2.ZERO
	_hurt_push_direction = signf(contact.push.x)
	_stagger_ticks = contact.attack.stun_ticks
	_begin(ActionState.Kind.STAGGER, &"hurt")


func sample_pose(delta: float) -> void:
	if rig == null:
		return
	# Compare movement along either floor axis in the same units.
	var move_speed := (_floor_velocity / CombatSpace.SPEED).length() * CombatSpace.SPEED.x
	var clip := _current_clip(move_speed)
	var hurt_progress := float(action.tick) / maxi(1, _stagger_ticks - 1) if clip == &"hurt" else -1.0
	rig.sample(
		clip, action.revision, facing, height, delta, action.attack, action.tick,
		move_speed, vertical_speed, _sample_context(clip), action.offhand_strike,
		hurt_progress, _hurt_push_direction * facing
	)
	_sampled_revision = action.revision


func present(_delta: float) -> void:
	if rig == null:
		return
	_shadow.scale = Vector2.ONE * lerpf(0.75, 0.56, clampf(height / 95.0, 0.0, 1.0))
	_shadow.modulate.a = lerpf(1.0, 0.66, clampf(height / 95.0, 0.0, 1.0))
	rig.modulate = Color(1.22, 0.89, 0.78) if (
		invulnerable_ticks > 0 and invulnerable_ticks % 6 < 3 and not reduce_flashes
	) else Color.WHITE
	if action.revision != _sampled_revision:
		sample_pose(0.0)
	if action.kind == ActionState.Kind.FREE and height == 0.0 and action.tick % 16 == 8:
		if position.distance_squared_to(previous_floor) > 2.0:
			sound_requested.emit(preload("res://content/audio/boot.wav"), position)


func _current_clip(move_speed: float) -> StringName:
	match action.kind:
		ActionState.Kind.ATTACK:
			return &"attack"
		ActionState.Kind.CHARGE:
			return &"charge"
		ActionState.Kind.TAKEOFF, ActionState.Kind.LAND:
			return &"jump"
		ActionState.Kind.STAGGER:
			return &"hurt"
		ActionState.Kind.DEAD:
			return &"die"
		ActionState.Kind.FLASK:
			return &"idle"
		ActionState.Kind.KNIFE:
			return &"knife"
	if height > 0.0 or vertical_speed > 0.0:
		return &"jump"
	if move_speed * move_speed <= 220.0:
		return &"idle"
	var run_speed := minf(MAX_WALK_SPEED, speed * RUN_SPEED_RATIO)
	return &"run" if move_speed >= run_speed else &"walk"


func _sample_context(clip: StringName) -> StringName:
	match action.kind:
		ActionState.Kind.TAKEOFF:
			return &"takeoff"
		ActionState.Kind.LAND:
			return &"land"
		ActionState.Kind.FLASK:
			return &"flask"
	return &"airborne" if clip == &"jump" else &""
