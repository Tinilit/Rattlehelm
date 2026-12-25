extends Node
## Endless arena with one reusable rig and motion controller per slot.

signal impact(position: Vector2)
signal swing(actor: EmberGuard, side: StringName, position: Vector2)
signal ground_impact(position: Vector2, fatal: bool, target: StringName)
signal player_hit(kind: StringName, direction: Vector2, amount: int, fatal: bool)
signal enemy_hit(target: StringName, kind: StringName, direction: Vector2, amount: int, fatal: bool)
signal feedback(kind: StringName, point: Vector2, direction: Vector2)
signal obstacle_hit(point: Vector2, direction: Vector2)

const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Damage := preload("res://actors/ember_guard/guard_damage_profile.gd")
const WalkableArea := preload("res://actors/ember_guard/guard_walkable_area.gd")
const DemonSkin := preload("res://actors/demon/demon_skin.gd")
const Portal := preload("res://game/demon_portal.gd")
const Marker := preload("res://game/demon_marker.gd")
const Combat := preload("res://game/combat_contact.gd")
const Sweep := preload("res://game/blade_sweep.gd")
const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const HALF_EXTENT := Vector2(14, 7)
const SOLID_HALF_EXTENT := Vector2(11, 6)
const CROWD_SPACING := Vector2(158, 78)
const TYPES := [&"fiend", &"imp", &"brute"]
const HEALTH := [46, 34, 76]
const PACE := [1.0, 1.23, 0.83]
const RESISTANCE := [1.0, 1.15, 0.52]
const DAMAGE_SCALE := [0.80, 0.65, 1.0]
const SPAWN_OFFSETS := [
	Vector2(-38, 30), Vector2(58, 10), Vector2(-84, 55), Vector2(38, 66),
	Vector2(-72, -10), Vector2(95, 42), Vector2(-4, 0), Vector2(-24, 63),
	Vector2(14, 33), Vector2(-109, 24), Vector2(102, -6), Vector2(82, 78),
]

@export_group("Demon portal")
@export var portal_position := Vector2(780, 504)
@export_range(0.1, 15.0, 0.05) var spawn_interval := 1.5
@export_range(1, 40, 1) var max_demons := 20
@export_flags("Fiend", "Imp", "Brute") var demon_types := 7
@export_group("Demon difficulty")
@export_range(0.25, 3.0, 0.05) var health_multiplier := 1.0
@export_range(0.25, 3.0, 0.05) var damage_multiplier := 1.0
@export_range(0.25, 2.0, 0.05) var pursuit_multiplier := 1.0
@export_range(0.0, 1.0, 0.01) var attack_recovery := 0.10
@export_range(0.0, 1.0, 0.01) var execution_threshold := 0.15
@export_range(0.25, 2.0, 0.05) var knockback_multiplier := 1.0


class Demon:
	var rig: EmberGuard
	var marker: Marker
	var motion: Motion
	var floor: WalkableArea
	var health := 0
	var health_max := 0
	var last_received := -1
	var last_dealt := -1
	var last_swing := -1
	var intent: StringName = &"idle"
	var kind := -1
	var formation := 0
	var cooldown := 0.0
	var flash := 0.0
	var emerging := 0.0
	var pending_time := 0.0
	var propelled := false
	var dispersed := true


var _enemies: Array[Demon] = []
var _player: EmberGuard
var _player_motion: Motion
var _active := false
var _player_health := 100
var _portal: Portal
var _bounds: Rect2
var _obstacles: Array[Rect2] = []
var _next_spawn := 0.0
var _spawned := 0
var _reserved := -1
var _button_label := "F"
var _tick := 0


func setup(actor: EmberGuard, controller: Motion, bounds: Rect2) -> void:
	if _portal != null:
		return
	_player = actor
	_player_motion = controller
	_bounds = bounds
	_portal = Portal.new()
	_portal.name = "DemonPortal"
	_portal.position = portal_position
	_portal.hide()
	get_parent().get_node(^"WatchCrypt").add_child(_portal)


func set_obstacles(boxes: Array[Rect2]) -> void:
	_obstacles = boxes.duplicate()


func reset() -> void:
	_reserved = -1
	_spawned = 0
	_tick = 0
	_next_spawn = 0.0
	for enemy in _enemies:
		enemy.health = 0
		_disperse(enemy)
	if _portal != null:
		_portal.reset()
		_portal.visible = _active
	if _active:
		_try_spawn()


func set_active(active: bool, player_health: int) -> void:
	_player_health = player_health
	if active != _active:
		_active = active
		reset()


func update_player_health(health: int) -> void:
	_player_health = health


func set_gamepad(enabled: bool) -> void:
	_button_label = "LB" if enabled else "F"
	for enemy in _enemies:
		enemy.marker.button_label = _button_label
		enemy.marker.queue_redraw()


func _acquire_slot() -> int:
	for i in _enemies.size():
		if _enemies[i].dispersed:
			return i
	# A fatal reaction may still be playing when a full portal refills.
	# Recycle a dying slot instead of allowing the pool to grow past the cap.
	if _enemies.size() >= max_demons:
		for i in _enemies.size():
			if _enemies[i].health <= 0:
				return i
		return -1
	var index := _enemies.size()
	var enemy := Demon.new()
	enemy.rig = GUARD.instantiate() as EmberGuard
	enemy.rig.name = "Demon%d" % (index + 1)
	enemy.rig.hide()
	enemy.rig.show_ground_shadow = true
	get_parent().add_child(enemy.rig)
	enemy.marker = Marker.new()
	enemy.marker.button_label = _button_label
	enemy.marker.hide()
	enemy.marker.z_index = 2
	get_parent().add_child(enemy.marker)
	enemy.motion = Motion.new(enemy.rig)
	enemy.motion.simulation_step = 1.0 / 30.0
	enemy.motion.strike_sampled.connect(_enemy_strike.bind(index))
	enemy.motion.ground_impact.connect(_enemy_landed.bind(index))
	enemy.floor = WalkableArea.new(_bounds, [], HALF_EXTENT)
	_enemies.append(enemy)
	return index


func _try_spawn() -> void:
	# Retry a congested portal without accruing waves of missed spawns.
	_next_spawn = 0.10
	if living_count() >= max_demons or demon_types == 0:
		return
	var kinds: Array[int] = []
	for i in TYPES.size():
		if demon_types & (1 << i):
			kinds.append(i)
	if kinds.is_empty():
		return
	var floor_area := WalkableArea.new(_bounds, _obstacles, HALF_EXTENT)
	for attempt in SPAWN_OFFSETS.size():
		var point: Vector2 = portal_position + SPAWN_OFFSETS[(_spawned + attempt) % SPAWN_OFFSETS.size()]
		if not floor_area.contains(point) or _occupied(point):
			continue
		var slot := _acquire_slot()
		if slot < 0:
			return
		var enemy := _enemies[slot]
		var kind := kinds[_spawned % kinds.size()]
		if enemy.kind != kind:
			if not DemonSkin.apply(enemy.rig, TYPES[kind]):
				push_error("Unable to equip demon variant %s." % TYPES[kind])
				return
			enemy.kind = kind
		enemy.rig.position = point
		enemy.motion.reset(-1 if _player.position.x < point.x else 1)
		enemy.motion.movement_multiplier = PACE[kind] * pursuit_multiplier
		enemy.rig.reset_physics_interpolation()
		enemy.health_max = maxi(1, roundi(HEALTH[kind] * health_multiplier))
		enemy.health = enemy.health_max
		enemy.formation = _spawned
		enemy.last_received = -1
		enemy.last_dealt = -1
		enemy.last_swing = -1
		enemy.cooldown = 0.0
		enemy.flash = 0.0
		enemy.propelled = false
		enemy.intent = &"approach"
		enemy.dispersed = false
		enemy.emerging = 0.18
		enemy.pending_time = 0.0
		enemy.rig.modulate = Color(1.8, 0.65, 0.45, 0.55)
		enemy.rig.show()
		_next_spawn = spawn_interval
		_spawned += 1
		_portal.burst(point)
		feedback.emit(&"spawn", point, Vector2.UP)
		return


func _occupied(point: Vector2) -> bool:
	var spacing := Vector2(58, 26)
	if ((_player.position - point) / spacing).length_squared() < 1.0:
		return true
	for enemy in _enemies:
		if enemy.health > 0 and ((enemy.rig.position - point) / spacing).length_squared() < 1.0:
			return true
	return false


func tick(delta: float) -> void:
	if not _active or delta <= 0.0:
		return
	_portal.advance(delta)
	_next_spawn -= delta
	if _next_spawn < 0.00001:
		_try_spawn()
	var player := _player_motion.combat_snapshot()
	var count := living_count()
	var density := clampf(float(count - 3) / 15.0, 0.0, 1.0)
	_tick += 1
	for index in _enemies.size():
		var enemy := _enemies[index]
		if enemy.dispersed or index == _reserved:
			continue
		var action := enemy.motion.combat_snapshot()
		# Stagger the expensive animated pursuit poses across two frames in
		# crowds. Contact, reaction and nearby telegraphs stay at physics rate.
		enemy.pending_time += delta
		var distance := enemy.rig.position.distance_to(_player.position)
		if count >= 8 and (_tick + index) % 2 == 0 and enemy.pending_time < 1.0 / 30.0 \
				and distance > 90.0 and action.state in [&"idle", &"walk", &"run"]:
			continue
		var step := enemy.pending_time
		enemy.pending_time = 0.0
		var movement := _intent(enemy, step, action, player.visual_height, density)
		var solids := footprints(enemy)
		solids.append_array(_obstacles)
		if _player_health > 0 and not _player_motion.is_dashing():
			solids.append(Rect2(_player.position - SOLID_HALF_EXTENT, SOLID_HALF_EXTENT * 2.0))
		enemy.floor.set_solid_footprints(solids)
		var running := enemy.intent == &"flank" or distance > 115
		enemy.motion.advance_2d(step, movement, running, enemy.floor)
		if enemy.propelled:
			_check_collision(enemy, action.plane_knockback_velocity)
		var pose := enemy.motion.combat_snapshot()
		if enemy.health == 0 and pose.state == &"dead":
			_disperse(enemy)
			continue
		enemy.flash = maxf(enemy.flash - step, 0.0)
		enemy.emerging = maxf(enemy.emerging - step, 0.0)
		var tint := Color.WHITE.lerp(Color(1.8, 0.65, 0.45, 0.55), enemy.emerging / 0.18)
		tint = tint.lerp(Color(3.0, 1.7, 1.3), enemy.flash / 0.095)
		# Keep the player visible as flankers cross the foreground.
		var relative := enemy.rig.position - _player.position
		if relative.y >= 0 and relative.y < 145 and absf(relative.x) < 60:
			var overlap := 1.0 - smoothstep(15.0, 60.0, absf(relative.x))
			tint.a *= 1.0 - overlap * 0.66 * (1.0 - smoothstep(85.0, 145.0, relative.y))
		enemy.rig.modulate = tint
		enemy.marker.visible = _vulnerable(enemy, pose)
		if enemy.marker.visible:
			var height := 95 if pose.state in [&"grounded", &"knockdown"] else 204
			enemy.marker.position = enemy.rig.position - Vector2(0, height * absf(enemy.rig.scale.y) + pose.visual_height)


func _disperse(enemy: Demon) -> void:
	enemy.dispersed = true
	enemy.marker.hide()
	enemy.rig.hide()


func _intent(enemy: Demon, delta: float, action: Dictionary, target_height: float, density: float) -> Vector2:
	if enemy.health <= 0 or _player_health <= 0:
		enemy.intent = &"death" if enemy.health <= 0 else &"idle"
		return Vector2.ZERO
	if action.state not in [&"idle", &"walk", &"run"]:
		enemy.intent = &"attack" if action.state == &"attack" else &"damage_reaction"
		return Vector2.ZERO
	enemy.cooldown = maxf(0.0, enemy.cooldown - delta)
	var offset := _player.position - enemy.rig.position
	var facing := signf(offset.x)
	enemy.motion.aim_at(_player.position)
	var side := 1.0 if enemy.formation % 2 == 0 else -1.0
	var lane: float = [0, -16, 16][(enemy.formation >> 1) % 3]
	# Alternate shoulders. Route around the player through a free depth lane
	# instead of queueing behind whoever reached the portal-facing side first.
	var goal := _player.position + Vector2(side * 60.0, lane)
	var room := _bounds.grow(-16)
	if not room.has_point(goal):
		side = -facing
		goal = (_player.position + Vector2(side * 58.0, lane)).clamp(room.position, room.end)
	var flank := side == facing and absf(offset.x) < 190.0
	if flank:
		var turn := -1.0 if enemy.formation % 4 == 1 else 1.0
		if not room.has_point(_player.position + Vector2(0, turn * 52.0)):
			turn *= -1.0
		goal.y = _player.position.y + turn * 52.0
		if absf(offset.x) < 65 and absf(offset.y) < 32:
			goal.x = enemy.rig.position.x
	if not flank and absf(offset.x) <= 74 and absf(offset.x) > 24 and absf(offset.y) <= 19:
		if enemy.cooldown <= 0 and target_height < 29.0:
			var heavy: bool = enemy.kind == 2 or (action.attack_id + enemy.formation) % 4 == 2
			var attack := &"overhead" if heavy and absf(offset.x) < 66 else &"horizontal"
			if enemy.motion.request_attack(attack, &"near", facing):
				enemy.intent = &"attack"
				enemy.cooldown = attack_recovery / PACE[enemy.kind]
				return Vector2.ZERO
		enemy.intent = &"recover"
		return Vector2.ZERO
	enemy.intent = &"flank" if flank else &"approach"
	var desired := goal - enemy.rig.position
	# Steer around the sides of solid props.
	for box in _obstacles:
		var solid := Rect2(box.position - HALF_EXTENT, box.size + HALF_EXTENT * 2.0)
		if solid.has_point(enemy.rig.position + desired.limit_length(36)):
			var above := solid.position.y - 8.0
			var below := solid.end.y + 8.0
			desired.y = (above if above >= room.position.y and (goal.y < solid.get_center().y or below > room.end.y) else below) - enemy.rig.position.y
			desired.x *= 0.15
	# A tighter cluster increases the separation force. Keep room for the
	# player in the middle even when several flankers approach together.
	var push := Vector2.ZERO
	var spacing := Vector2(69, 32).lerp(CROWD_SPACING, density)
	var from_player := -offset / Vector2(92, 97)
	if from_player.length_squared() < 1.0:
		push += from_player.normalized() * (1.0 - from_player.length()) * density * 1.4
	for other in _enemies:
		if other == enemy or other.health == 0:
			continue
		var away := (enemy.rig.position - other.rig.position) / spacing
		if away.length_squared() < 1.0:
			push += away.normalized() * (1.0 - away.length())
	var drive := desired.normalized() + push.limit_length(1.2) * lerpf(1.35, 3.2, density)
	return drive.limit_length()


func footprints(exclude: Demon = null) -> Array[Rect2]:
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
	return false


func snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for enemy in _enemies:
		var state := enemy.motion.snapshot()
		state.merge({&"health": enemy.health, &"health_max": enemy.health_max,
			&"intent": enemy.intent, &"position": enemy.rig.position, &"outfit": TYPES[enemy.kind],
			&"executable": _vulnerable(enemy, state),
			&"dispersed": enemy.dispersed, &"visible": enemy.rig.visible}, true)
		result.append(state)
	return result


func _vulnerable(enemy: Demon, pose: Dictionary) -> bool:
	return enemy.health > 0 and (enemy.health <= enemy.health_max * execution_threshold
		or pose.state in [&"knockdown", &"grounded"])


func execution_target(reach: float) -> int:
	if not _active or _reserved != -1 or _player_health <= 0:
		return -1
	var best := -1
	var distance := reach
	for i in _enemies.size():
		var enemy := _enemies[i]
		var offset := enemy.rig.position - _player.position
		if absf(offset.y) <= Combat.LANE_REACH and offset.length() <= distance \
				and _vulnerable(enemy, enemy.motion.combat_snapshot()):
			distance = offset.length()
			best = i
	return best


func target_position(index: int) -> Vector2:
	if index < 0 or index >= _enemies.size():
		return Vector2.INF
	return _enemies[index].rig.global_position


func reserve_execution(index: int) -> bool:
	if not _active or _reserved != -1 or index < 0 or index >= _enemies.size():
		return false
	var enemy := _enemies[index]
	if not _vulnerable(enemy, enemy.motion.combat_snapshot()):
		return false
	_reserved = index
	enemy.marker.hide()
	enemy.rig.modulate = Color.WHITE
	return true


func cancel_execution() -> void:
	_reserved = -1


func execute(index: int, pause := 0.1) -> bool:
	if not _active or index < 0 or index != _reserved:
		return false
	_reserved = -1
	var enemy := _enemies[index]
	var direction := (enemy.rig.position - _player.position).normalized()
	var point := target_position(index) - Vector2(0, 77)
	return _hit(index, &"knockdown", direction, enemy.health, pause, point, &"execution")


func player_sweep(side: StringName, serial: int, previous: PackedVector2Array,
		current: PackedVector2Array, pause := 0.0) -> Vector2:
	var first := Vector2.INF
	var attack: StringName = _player_motion.combat_snapshot().attack
	var effect := Combat.attack_effect(_player, side, attack, Combat.ATTACK_REACTIONS.get(attack, &"hit_reaction"))
	var damage := maxi(1, roundi(Combat.DAMAGE_BY_REACTION.get(effect.kind, 0) * effect.scale))
	var stop: float = pause if pause > 0 else effect.pause
	for index in _enemies.size():
		var enemy := _enemies[index]
		if enemy.health == 0 or enemy.last_received == serial or index == _reserved:
			continue
		var point := Combat.guard_contact(_player, enemy.rig, previous, current)
		if not point.is_finite():
			continue
		var direction := _away(_player, enemy.rig, current)
		if not _hit(index, effect.kind, direction, damage, stop, point):
			continue
		enemy.last_received = serial
		_player_motion.hitstop(stop)
		impact.emit(point)
		if not first.is_finite():
			first = point
	return first


func spell_contact(height: float, start: Vector2, end: Vector2, radius: float) -> Dictionary:
	var first := INF
	var victim := -1
	for index in _enemies.size():
		var enemy := _enemies[index]
		if enemy.health <= 0 or index == _reserved:
			continue
		var fraction := Sweep.spell_fraction(enemy.rig, start, end, radius, height, Combat.LANE_REACH)
		if fraction < first:
			first = fraction
			victim = index
	return {&"fraction": first, &"target": victim}


func spell_hit(index: int, spell: Dictionary, direction: Vector2, kind: StringName = &"") -> bool:
	if not _active or index < 0 or index >= _enemies.size() or index == _reserved:
		return false
	var point := target_position(index) - Vector2(0, 95)
	var reaction: StringName = spell.reaction
	if reaction == &"hit_reaction" and kind in [&"rifle", &"fire"]:
		reaction = &"stagger"
	return _hit(index, reaction, direction, spell.damage, spell.get(&"pause", 0.02), point)


func _hit(index: int, reaction: StringName, direction: Vector2, damage: int,
		pause: float, point: Vector2, effect: StringName = &"") -> bool:
	var enemy := _enemies[index]
	var profile := Damage.preset(reaction)
	if enemy.health <= 0 or damage <= 0 or profile == null or not direction.is_finite():
		return false
	match reaction:
		&"stagger": profile.knockback_velocity = 124.0
		&"ground_knockback": profile.knockback_velocity = 286.0
		&"stumbling_back": profile.knockback_velocity = 430.0
		&"airborne_knockback", &"knockdown": profile.knockback_velocity = 420.0
	profile.knockback_velocity *= RESISTANCE[enemy.kind] * knockback_multiplier
	profile.hitstop_duration = pause
	var amount := mini(enemy.health, damage)
	var fatal := amount == enemy.health
	# Allow follow-up damage during a stronger reaction, without restarting
	# hitstun on every bullet or disrupting the landing/get-up animation.
	if enemy.motion.receive_hit(profile, direction, fatal):
		enemy.pending_time = 0.0
		enemy.propelled = profile.knockback_velocity > 0
	elif fatal:
		return false
	enemy.health -= amount
	enemy.flash = 0.095
	enemy.marker.hide()
	enemy_hit.emit(_enemy_id(index), reaction, direction, amount, fatal)
	if effect.is_empty():
		effect = &"armour" if enemy.kind == 2 else &"demon"
	feedback.emit(effect, point, direction)
	return true


func _check_collision(enemy: Demon, velocity: Vector2) -> void:
	var speed := velocity.length()
	if speed < 55.0:
		enemy.propelled = false
		return
	# Probe just beyond the resolved footprint in the direction of momentum.
	# This distinguishes a real collision from deceleration on an open floor.
	var direction := velocity / speed
	var center := enemy.rig.position + direction * 0.5
	var body := Rect2(center - HALF_EXTENT, 2.0 * HALF_EXTENT)
	for other in _enemies:
		if other == enemy or other.health <= 0:
			continue
		if not body.intersects(Rect2(other.rig.position - SOLID_HALF_EXTENT, 2.0 * SOLID_HALF_EXTENT)):
			continue
		enemy.propelled = false
		if _reserved >= 0 and other == _enemies[_reserved]:
			return
		var impulse: float = speed * 0.73 * RESISTANCE[other.kind]
		var hit := Damage.preset(&"knockdown" if impulse >= 172.0 else &"stagger")
		hit.knockback_velocity = impulse
		hit.hitstop_duration = 0.035
		if other.motion.receive_hit(hit, direction):
			other.pending_time = 0.0
			other.propelled = true
			other.flash = 0.095
		enemy.motion.hitstop(0.035)
		feedback.emit(&"collision", other.rig.global_position - Vector2(0, 83), direction)
		return
	var struck := not _bounds.encloses(body)
	for box in _obstacles:
		if body.intersects(box):
			obstacle_hit.emit(box.get_center(), direction)
			struck = true
			break
	if struck:
		enemy.propelled = false
		enemy.flash = 0.095
		var rebound := Damage.preset(&"stagger")
		rebound.interrupt_priority = 5
		rebound.knockback_velocity = minf(speed * 0.24, 95)
		if enemy.health > 0:
			enemy.motion.receive_hit(rebound, -direction)
		enemy.motion.hitstop(0.055)
		feedback.emit(&"wall", enemy.rig.global_position - Vector2(0, 92), direction)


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
	var kind: StringName = Combat.ATTACK_REACTIONS.get(enemy.motion.combat_snapshot().attack, &"hit_reaction")
	var direction := _away(enemy.rig, _player, current)
	var hit := Combat.apply_hit(_player_motion, _player_health, kind, direction,
		enemy.rig.held_impact_scale(side) * DAMAGE_SCALE[enemy.kind] * damage_multiplier, enemy.rig.held_strike_pause(side))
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


func _away(source: EmberGuard, target: EmberGuard, segment: PackedVector2Array) -> Vector2:
	var away := (target.global_position - source.global_position).normalized()
	if away.is_zero_approx():
		return Vector2.RIGHT if segment[1].x >= segment[0].x else Vector2.LEFT
	return away


func _enemy_id(index: int) -> StringName:
	return StringName("demon_%d" % (index + 1))
