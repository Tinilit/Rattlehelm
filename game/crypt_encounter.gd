extends Node
## One encounter with three independent users of the shared actor controller.

signal impact(position: Vector2)
signal swing(actor: EmberGuard, side: StringName, position: Vector2)
signal ground_impact(position: Vector2, fatal: bool, target: StringName)
signal player_hit(kind: StringName, direction: Vector2, amount: int, fatal: bool)
signal enemy_hit(target: StringName, kind: StringName, direction: Vector2, amount: int, fatal: bool)

const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const WalkableArea := preload("res://actors/ember_guard/guard_walkable_area.gd")
const Skeleton := preload("res://game/skeleton_swordsman.gd")
const DeathSmoke := preload("res://game/skeleton_death_smoke.gd")
const Combat := preload("res://game/combat_contact.gd")
const Sweep := preload("res://game/blade_sweep.gd")
const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const SPAWNS := [Vector2(534, 558), Vector2(777, 493), Vector2(986, 603)]
const ENEMY_HEALTH := 46
const ATTACK_CAPACITY := 2
const HALF_EXTENT := Vector2(14, 7)
const SOLID_HALF_EXTENT := Vector2(11, 6)


class Swordsman:
	var rig: EmberGuard
	var motion: Motion
	var brain: Skeleton
	var floor: WalkableArea
	var health := ENEMY_HEALTH
	var last_received := -1
	var last_dealt := -1
	var last_swing := -1
	var state: StringName = &"idle"
	var outfit: StringName
	var dispersed := false


var _enemies: Array[Swordsman] = []
var _smoke: Array[DeathSmoke] = []
var _player: EmberGuard
var _player_motion: Motion
var _active := false
var _player_health := 100


func setup(actor: EmberGuard, controller: Motion, bounds: Rect2) -> void:
	if not _enemies.is_empty():
		return
	_player = actor
	_player_motion = controller
	for index in SPAWNS.size():
		var enemy := Swordsman.new()
		enemy.rig = GUARD.instantiate() as EmberGuard
		enemy.rig.name = "Skeleton%d" % (index + 1)
		enemy.rig.visible = false
		enemy.rig.position = SPAWNS[index]
		enemy.rig.show_ground_shadow = true
		get_parent().add_child(enemy.rig)
		enemy.outfit = Skeleton.variant_for_slot(index)
		var skinned := Skeleton.skin(enemy.rig, enemy.outfit)
		assert(skinned, "Skeleton art must fit the shared guard rig.")
		enemy.motion = Motion.new(enemy.rig)
		enemy.motion.strike_sampled.connect(_enemy_strike.bind(index))
		enemy.motion.ground_impact.connect(_enemy_landed.bind(index))
		enemy.floor = WalkableArea.new(bounds, [], HALF_EXTENT)
		_enemies.append(enemy)
	reset()


func reset() -> void:
	_clear_smoke()
	for index in _enemies.size():
		var enemy := _enemies[index]
		enemy.rig.position = SPAWNS[index]
		enemy.rig.reset_physics_interpolation()
		enemy.brain = Skeleton.new(index)
		enemy.motion.reset(-1)
		enemy.health = ENEMY_HEALTH
		enemy.last_received = -1
		enemy.last_dealt = -1
		enemy.last_swing = -1
		enemy.state = &"idle"
		enemy.dispersed = false
		enemy.rig.visible = _active


func set_active(active: bool, player_health: int) -> void:
	_active = active
	_player_health = player_health
	if not active:
		_clear_smoke()
	for enemy in _enemies:
		enemy.rig.visible = active and not enemy.dispersed
		enemy.last_received = -1
		if not active and enemy.motion.snapshot().state == &"attack":
			enemy.motion.reset(enemy.motion.snapshot().facing)


func update_player_health(health: int) -> void:
	_player_health = health


func tick(delta: float) -> void:
	if not _active:
		return
	_step_smoke(delta)
	var attacks := 0
	for enemy in _enemies:
		if enemy.health > 0 and enemy.motion.snapshot().state == &"attack":
			attacks += 1
	for index in _enemies.size():
		var enemy := _enemies[index]
		if enemy.dispersed:
			continue
		var action := enemy.motion.snapshot()
		var offset := _player.position - enemy.rig.position
		var separate := _separation(enemy)
		var wants := enemy.brain.intent(delta, offset, action, _player_motion.snapshot().visual_height,
			_player_health > 0 and attacks < ATTACK_CAPACITY, separate)
		enemy.state = wants.state
		var movement: Vector2 = wants.axis if _player_health > 0 else Vector2.ZERO
		if _player_health > 0 and not wants.attack.is_empty() and enemy.motion.request_attack(wants.attack, &"near", float(wants.facing)):
			attacks += 1
			movement = Vector2.ZERO
		var solids := footprints(enemy)
		if _player_health > 0:
			solids.append(Rect2(_player.position - SOLID_HALF_EXTENT, SOLID_HALF_EXTENT * 2.0))
		enemy.floor.set_solid_footprints(solids)
		enemy.motion.advance_2d(delta, movement, wants.running, enemy.floor)
		if enemy.health == 0 and enemy.motion.snapshot().state == &"dead":
			_disperse(enemy, index)


func _disperse(enemy: Swordsman, index: int) -> void:
	var joints: Dictionary = enemy.rig.diagnostics().joints
	var torso: Vector2 = joints.torso
	var center := torso.lerp(joints.pelvis, 0.42)
	var smoke := DeathSmoke.new(enemy.rig.transform.basis_xform(center), index)
	# Keep the effect anchored to the actor's floor position for Y sorting.
	smoke.position = enemy.rig.position
	smoke.add_to_group(&"skeleton_death_smoke")
	get_parent().add_child(smoke)
	_smoke.append(smoke)
	enemy.dispersed = true
	enemy.rig.hide()


func _step_smoke(delta: float) -> void:
	for index in range(_smoke.size() - 1, -1, -1):
		var smoke := _smoke[index]
		if not smoke.advance(delta):
			continue
		smoke.hide()
		smoke.queue_free()
		_smoke.remove_at(index)


func _clear_smoke() -> void:
	for smoke in _smoke:
		smoke.hide()
		smoke.queue_free()
	_smoke.clear()


func footprints(exclude: Swordsman = null) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for enemy in _enemies:
		if enemy != exclude and enemy.health > 0:
			result.append(Rect2(enemy.rig.position - SOLID_HALF_EXTENT, SOLID_HALF_EXTENT * 2.0))
	return result


func living_count() -> int:
	var count := 0
	for enemy in _enemies:
		if enemy.health > 0:
			count += 1
	return count


func cleared() -> bool:
	for enemy in _enemies:
		if not enemy.dispersed:
			return false
	return not _enemies.is_empty()


func snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for enemy in _enemies:
		var state := enemy.motion.snapshot()
		state.merge({&"health": enemy.health, &"health_max": ENEMY_HEALTH,
			&"intent": enemy.state, &"position": enemy.rig.position, &"outfit": enemy.outfit,
			&"dispersed": enemy.dispersed, &"visible": enemy.rig.visible}, true)
		result.append(state)
	return result


func player_sweep(side: StringName, serial: int, previous: PackedVector2Array,
		current: PackedVector2Array) -> Vector2:
	var first := Vector2.INF
	var attack: StringName = _player_motion.snapshot().attack
	var effect := Combat.attack_effect(_player, side, attack, Combat.ATTACK_REACTIONS.get(attack, &"hit_reaction"))
	for index in _enemies.size():
		var enemy := _enemies[index]
		if enemy.health == 0 or enemy.last_received == serial:
			continue
		var point := Combat.guard_contact(_player, enemy.rig, previous, current)
		if not point.is_finite():
			continue
		var direction := _away(_player, enemy.rig, current)
		var hit := Combat.apply_hit(enemy.motion, enemy.health, effect.kind, direction, effect.scale, effect.pause)
		if hit.is_empty():
			continue
		enemy.health -= hit.amount
		enemy.last_received = serial
		_player_motion.hitstop(hit.pause)
		enemy_hit.emit(_enemy_id(index), effect.kind, direction, hit.amount, hit.fatal)
		impact.emit(point)
		if not first.is_finite():
			first = point
	return first


func spell_contact(lane: float, start: Vector2, end: Vector2, radius: float) -> Dictionary:
	var first := INF
	var victim := -1
	for index in _enemies.size():
		var enemy := _enemies[index]
		if enemy.health <= 0 or absf(enemy.rig.global_position.y - lane) > Combat.LANE_REACH:
			continue
		var fraction := Sweep.spell_fraction(enemy.rig, start, end, radius)
		if fraction < first:
			first = fraction
			victim = index
	return {&"fraction": first, &"target": victim}


func spell_hit(index: int, spell: Dictionary, direction: Vector2) -> void:
	var enemy := _enemies[index]
	var hit := Combat.apply_damage(enemy.motion, enemy.health, spell.reaction, direction, spell.damage, 0.015)
	if hit.is_empty():
		return
	enemy.health -= hit.amount
	enemy_hit.emit(_enemy_id(index), spell.reaction, direction, hit.amount, hit.fatal)


func _enemy_strike(side: StringName, serial: int, previous: PackedVector2Array,
		current: PackedVector2Array, index: int) -> void:
	if not _active or _player_health <= 0:
		return
	var enemy := _enemies[index]
	if enemy.health == 0:
		return
	if serial != enemy.last_swing:
		enemy.last_swing = serial
		swing.emit(enemy.rig, side, current[0])
	if serial == enemy.last_dealt:
		return
	var point := Combat.guard_contact(enemy.rig, _player, previous, current)
	if not point.is_finite():
		return
	var kind: StringName = Combat.ATTACK_REACTIONS.get(enemy.motion.snapshot().attack, &"hit_reaction")
	var direction := _away(enemy.rig, _player, current)
	var hit := Combat.apply_hit(_player_motion, _player_health, kind, direction,
		enemy.rig.held_impact_scale(side) * 0.8, enemy.rig.held_strike_pause(side))
	if hit.is_empty():
		return
	enemy.last_dealt = serial
	_player_health -= hit.amount
	enemy.motion.hitstop(hit.pause)
	player_hit.emit(kind, direction, hit.amount, hit.fatal)
	impact.emit(point)


func _enemy_landed(position: Vector2, fatal: bool, index: int) -> void:
	if _active:
		ground_impact.emit(position, fatal, _enemy_id(index))


func _separation(active: Swordsman) -> Vector2:
	var result := Vector2.ZERO
	for enemy in _enemies:
		if enemy == active or enemy.health == 0:
			continue
		var away := active.rig.position - enemy.rig.position
		var scaled := away / Vector2(72, 35)
		if scaled.length_squared() > 0.01 and scaled.length_squared() < 1.0:
			result += scaled.normalized() * (1.0 - scaled.length())
	return result.limit_length()


func _away(source: EmberGuard, target: EmberGuard, segment: PackedVector2Array) -> Vector2:
	var away := (target.global_position - source.global_position).normalized()
	if away.is_zero_approx():
		return Vector2.RIGHT if segment[1].x >= segment[0].x else Vector2.LEFT
	return away


func _enemy_id(index: int) -> StringName:
	return StringName("skeleton_%d" % (index + 1))
