extends RefCounted
## Host-authoritative grapples. A hero can carry one captive, but a thrown
## captive owns its own flight and no longer depends on a connected player.

const Poses := preload("res://actors/ember_guard/guard_grapple.gd")
const Floor := preload("res://actors/ember_guard/guard_walkable_area.gd")
const RANGE := 410.0
const CHAIN_GRACE := 0.37
const KICK_DAMAGE := 12
const TOSS_DAMAGE := 14

class Move:
	var victim: int
	var kind: StringName
	var start: Vector2
	var destination := Vector2.INF
	var held := &""
	var queued := false
	var struck := false
	var hammer_hits := 0
	var grace := 0.0
	var approach

class Flight:
	var start: Vector2
	var destination: Vector2
	var height: float
	var duration: float
	var elapsed := 0.0
	var dropped: bool

var _room
var _moves: Dictionary[RefCounted, Move] = {}
var _flights: Dictionary[int, Flight] = {}


func _init(room) -> void:
	_room = room


func clear() -> void:
	for hero in _moves:
		hero.motion.end_brawl()
	_moves.clear()
	_flights.clear()


func release(actor: EmberGuard, action := &"") -> void:
	for hero in _moves:
		if hero.rig == actor and (action.is_empty() or action == _moves[hero].held):
			_moves[hero].held = &""


func detach(hero) -> void:
	if hero == null:
		return
	var move: Move = _moves.get(hero)
	if not move:
		return
	if move.kind == &"lift" or (move.kind == &"throw" and not move.struck):
		_drop(move)
	hero.motion.end_brawl()
	_moves.erase(hero)


func _being_staked(index: int) -> bool:
	for hero in _moves:
		var move := _moves[hero]
		if move.kind == &"stake" and move.victim == index and not move.struck:
			return true
	return false


func _closest(actor: EmberGuard, lift: bool) -> int:
	var result := -1
	var best := INF
	var finishing := false
	for index in _room._enemies.size():
		var enemy = _room._enemies[index]
		if not enemy.alive() or _room._reserved.has(index) or enemy.motion.combat_state() == &"carried":
			continue
		if enemy.downed_time > 0.0 and _being_staked(index):
			continue
		if lift:
			if enemy.kind == _room.KNIGHT and enemy.health > 0:
				continue
			if enemy.kind == _room.BRUTE or _room.is_boss(index) or enemy.motion.visual_height() > 0.0:
				continue
		elif not enemy.motion.is_prone():
			continue
		var offset: Vector2 = enemy.rig.position - actor.position
		if absf(offset.x) > (76.0 if lift else 82.0) or absf(offset.y) > 40.0:
			continue
		var distance := (offset / Floor.GROUND_PROJECTION).length_squared()
		var priority: bool = not lift and enemy.downed_time > 0.0
		if (priority and not finishing) or (priority == finishing and distance < best):
			finishing = priority
			result = index
			best = distance
	return result


# Bots should close to staking range even if their current weapon is a gun.
# A teammate carrying the body or a zombie still airborne isn't a target.
func finish_target(actor: EmberGuard) -> Vector2:
	var goal := Vector2.INF
	if not _room.cemetery:
		return goal
	var nearest := INF
	for index in _room._enemies.size():
		var enemy = _room._enemies[index]
		if enemy.downed_time <= 0.0 or not enemy.motion.is_prone() or _being_staked(index):
			continue
		var offset: Vector2 = (actor.position - enemy.rig.position) / Floor.GROUND_PROJECTION
		if offset.length_squared() < nearest:
			goal = enemy.rig.position
			nearest = offset.length_squared()
	return goal


func _can_shoot_body(hero, enemy) -> bool:
	return hero.rig.held_item(&"near") == _room.Guns.CROSSBOW and enemy.skin in _room.DemonSkin.UNDEAD \
		and hero.motion.ammo(&"near").get(&"loaded", 0) > 0


func hint() -> String:
	if not _room._active or _room._host.motion.visual_height() > 0.0:
		return ""
	if _room._host.motion.combat_state() == &"lift":
		return "Q / LMB   Throw"
	var prone := _closest(_room._player, false)
	if prone >= 0:
		if _can_shoot_body(_room._host, _room._enemies[prone]):
			return "LMB   Fire bolt"
		if _room._enemies[prone].downed_time > 0.0:
			if _room._enemies[prone].kind == _room.KNIGHT:
				return "LMB   Hammer stake through armour"
			return "LMB   Stake zombie"
		return "Hold LMB   Ground kick"
	return "Q   Lift" if _closest(_room._player, true) >= 0 else ""


func _destination(hero, axis: Vector2) -> Vector2:
	var pos: Vector2 = hero.rig.position
	var projection := Floor.GROUND_PROJECTION
	var direction := axis.normalized() * RANGE
	if hero.motion.has_aim():
		var local: Vector2 = hero.rig.get_parent().to_local(hero.motion.aim_target())
		direction = ((local - pos) / projection).limit_length(RANGE)
	if direction.length() < 20:
		direction = Vector2(hero.motion.facing() * 280, 0)
	var margin: Vector2 = _room.HALF_EXTENT
	return (pos + direction * projection).clamp(_room._bounds.position + margin, _room._bounds.end - margin)


# Return false only when the normal attack should still be tried.
func command(guest: Dictionary, action: StringName, held: bool, axis: Vector2) -> bool:
	var grab := action == &"grab"
	if not _room._active or action not in [&"grab", &"yard_attack", &"yard_main_attack", &"kick"]:
		return grab
	var hero = _room._host if guest.is_empty() else _room._guest(guest)
	if hero == null or hero.health <= 0 or hero.motion.visual_height() > 0.0 or hero.motion.is_blocking():
		return grab
	var move: Move = _moves.get(hero)
	if move != null and hero.motion.combat_state() == move.kind:
		if move.kind == &"lift":
			move.destination = _destination(hero, axis)
			return true
		if move.kind in [&"throw", &"stake"]:
			return true
		if not grab:
			move.queued = true
			move.held = action if held else &""
			return true
		if hero.motion.brawl_time() < Poses.CONTACT:
			return true
	var index := _closest(hero.rig, grab)
	if index < 0:
		return grab
	var enemy = _room._enemies[index]
	# Let a loaded bolt fly even inside the normal automatic stake range.
	# Auto explicitly requests a ground finisher and can conserve ammunition.
	if action in [&"yard_attack", &"yard_main_attack"] and _can_shoot_body(hero, enemy):
		return false
	if not grab and enemy.downed_time > 0.0:
		return _stake(hero, enemy, index)
	var kind := &"lift"
	if not grab:
		var same: bool = move != null and move.victim == index and move.approach == enemy.approach \
			and move.kind in Poses.KICKS and move.grace > 0
		kind = move.kind if same else Poses.KICKS.pick_random()
	if not hero.motion.begin_brawl(kind, _facing(hero, enemy.rig.position)):
		return grab
	move = Move.new()
	move.victim = index
	move.approach = enemy.approach
	move.kind = kind
	move.start = enemy.rig.position
	_moves[hero] = move
	if grab:
		enemy.motion.begin_carry()
		enemy.intent = &"carried"
		enemy.propelled = false
		enemy.repel = Vector2.ZERO
		enemy.pending_time = 0.0
		enemy.block_time = 0.0
		enemy.stun = 0.0
		enemy.flash = 0.0
		enemy.rig.modulate = Color.WHITE
		if enemy.kind == _room.SUMMONER:
			enemy.magic.cancel_ritual()
	else:
		move.held = action if held else &""
		enemy.motion.hold_down(Poses.KICK_TIME)
	return true


func heart_point(enemy) -> Vector2:
	var chest: Sprite2D = enemy.rig.get_part(&"torso")
	var rect := chest.get_rect()
	return chest.to_global(rect.position + rect.size * Vector2(0.55, 0.35))


func _stake(hero, enemy, index: int) -> bool:
	# A prone torso can lie on either side of the enemy's ground origin.
	enemy.motion.flush_paint()
	var heart := heart_point(enemy)
	var target: Vector2 = hero.rig.get_parent().to_local(heart)
	var facing := _facing(hero, target)
	var start: Vector2 = hero.rig.position
	var ground := Floor.new(_room._bounds, _room._avoid, _room.HALF_EXTENT)
	var hammer: bool = enemy.kind == _room.KNIGHT
	var reach := 55.0
	if hammer:
		# The narrower shoulder on the original rig needs a closer stance.
		reach = 65.0 if hero.rig.body_type() == &"smith" else 62.0
	var goal := target - Vector2(reach * facing, -8)
	var landing := ground.move(start, goal - start)
	# At a wall there may be no room to swing from the nearer side.
	# Step around the prone body only if the other side is reachable.
	if hammer and landing.distance_to(goal) > 5.0:
		var other := target + Vector2(reach * facing, 8)
		var alternate := ground.move(start, other - start)
		if alternate.distance_to(other) < landing.distance_to(goal):
			facing = -facing
			landing = alternate
	var step := landing - start
	if not hero.motion.begin_stake(facing, heart, step, hammer):
		return false
	var move := Move.new()
	move.kind = &"stake"
	move.victim = index
	move.approach = enemy.approach
	_moves[hero] = move
	enemy.motion.hold_down(0.1 if hammer else Poses.STAKE_CONTACT + 0.10)
	return true


func _facing(hero, point: Vector2) -> int:
	return 1 if point.x >= hero.rig.position.x else -1


func advance(delta: float) -> void:
	if not _flights.is_empty():
		for index: int in _flights.keys():
			_fly(index, _flights[index], delta)
	if _moves.is_empty():
		return
	for hero in _moves.keys():
		var move := _moves[hero]
		var enemy = _room._enemies[move.victim]
		if move.grace > 0:
			move.grace -= delta
			if move.grace <= 0 or not enemy.motion.is_prone():
				_moves.erase(hero)
			continue
		if hero.health <= 0 or hero.motion.combat_state() != move.kind:
			detach(hero)
			continue
		var time: float = hero.motion.brawl_time()
		var lost_target: bool = not enemy.alive() or enemy.approach != move.approach or _room._reserved.has(move.victim)
		# Let a committed strike recover even after its victim has retired.
		if move.kind == &"stake":
			_advance_stake(hero, move, enemy, time, lost_target)
			continue
		if move.struck and (move.kind == &"throw" or lost_target):
			var recovery := Poses.RECOVER if move.kind == &"throw" else Poses.KICK_TIME
			if time >= recovery:
				hero.motion.end_brawl()
				_moves.erase(hero)
			continue
		if lost_target:
			hero.motion.end_brawl()
			_moves.erase(hero)
			continue
		if move.kind in Poses.KICKS:
			_ground_attack(hero, move, enemy, time)
		elif enemy.motion.combat_state() == &"carried":
			_carry(hero, move, enemy, time, delta)
		else:
			detach(hero)


func _advance_stake(hero, move: Move, enemy, time: float, lost_target: bool) -> void:
	if move.struck:
		if time >= (Poses.Stake.HAMMER_TIME if move.hammer_hits else Poses.STAKE_TIME):
			detach(hero)
		return
	if lost_target or not enemy.motion.is_prone() or enemy.downed_time <= 0.0:
		detach(hero)
		return
	if enemy.kind == _room.KNIGHT:
		# Pin only while the hero is actually bracing the stake. Interrupting
		# the attempt must not restart the recovery timer.
		enemy.motion.hold_down(0.1)
		while move.hammer_hits < Poses.Stake.BLOWS.size() and time >= Poses.Stake.BLOWS[move.hammer_hits]:
			move.hammer_hits += 1
			var point: Vector2 = heart_point(enemy) + hero.rig.global_transform.basis_xform(Poses.Stake.head_offset(move.hammer_hits))
			_room.impact.emit(point, Poses.Stake.CONTACTS[move.hammer_hits - 1])
			if move.hammer_hits < Poses.Stake.BLOWS.size():
				enemy.flash = 0.055
				_room.feedback.emit(&"armour", point, Vector2.UP)
		if move.hammer_hits < Poses.Stake.BLOWS.size():
			return
	elif time < Poses.STAKE_CONTACT:
		return
	var heart := heart_point(enemy)
	if move.hammer_hits > 0:
		move.struck = _room.hammer_finish(move.victim, heart, hero.rig.global_transform.y.length())
	else:
		move.struck = _room._finishing_hit(move.victim, &"hit_reaction", Vector2.DOWN, 1, 0.0, heart)
	if not move.struck:
		detach(hero)
	elif move.hammer_hits == 0:
		_room.impact.emit(heart, &"stake")


func _ground_attack(hero, move: Move, enemy, time: float) -> void:
	var offset: Vector2 = enemy.rig.position - hero.rig.position
	if not enemy.motion.is_prone() or absf(offset.x) > 90 or absf(offset.y) > 45:
		hero.motion.end_brawl()
		_moves.erase(hero)
		return
	if time >= Poses.CONTACT and not move.struck:
		move.struck = true
		var direction := Vector2(hero.motion.facing(), 0)
		var point: Vector2 = enemy.rig.global_position - Vector2(0, 19)
		if _room._hit(move.victim, &"hit_reaction", direction, KICK_DAMAGE, 0, point):
			hero.motion.hitstop(0.035)
			_room.impact.emit(point, &"kick")
	if time < Poses.KICK_TIME:
		return
	if move.queued or not move.held.is_empty():
		if enemy.downed_time > 0.0:
			if not _being_staked(move.victim) and _stake(hero, enemy, move.victim):
				return
			detach(hero)
			return
		move.queued = false
		move.struck = false
		hero.motion.begin_brawl(move.kind, _facing(hero, enemy.rig.position))
		enemy.motion.hold_down(Poses.KICK_TIME)
	else:
		hero.motion.end_brawl()
		move.grace = CHAIN_GRACE


func _carry(hero, move: Move, enemy, time: float, delta: float) -> void:
	# Measure the fitted hands, including Smith's shorter limbs and walk bob.
	var palms: Vector2 = hero.rig.get_grip_point(&"near").global_position.lerp(
		hero.rig.get_grip_point(&"far").global_position, 0.5)
	var local: Vector2 = hero.rig.get_parent().to_local(palms)
	var lifting := move.kind == &"lift"
	var gather := smoothstep(0, Poses.GATHER, time) if lifting else 1.0
	var support := Vector2(local.x, hero.rig.position.y)
	enemy.rig.position = move.start.lerp(support, gather)
	var height: float = (support.y - local.y - 4.0) / enemy.rig.transform.y.length()
	enemy.motion.place_carried(height * gather, 0, delta)
	if lifting and time >= Poses.OVERHEAD and move.destination.is_finite():
		move.kind = &"throw"
		hero.motion.begin_brawl(move.kind, _facing(hero, move.destination))
	elif not lifting and time >= Poses.RELEASE:
		move.struck = true
		_launch(move.victim, move.destination, false)


func _drop(move: Move) -> void:
	var enemy = _room._enemies[move.victim]
	if enemy.alive() and enemy.approach == move.approach and enemy.motion.combat_state() == &"carried":
		_launch(move.victim, enemy.rig.position, true)


func _launch(index: int, destination: Vector2, dropped: bool) -> void:
	var enemy = _room._enemies[index]
	var flight := Flight.new()
	flight.start = enemy.rig.position
	flight.height = enemy.motion.visual_height()
	flight.destination = destination
	flight.dropped = dropped
	flight.duration = 0.36 if dropped else 0.52 + 0.20 * flight.start.distance_to(destination) / RANGE
	_flights[index] = flight
	enemy.intent = &"thrown"


func _fly(index: int, flight: Flight, delta: float) -> void:
	var enemy = _room._enemies[index]
	if not enemy.alive() or enemy.motion.combat_state() != &"carried":
		_flights.erase(index)
		return
	flight.elapsed += delta
	var t := minf(flight.elapsed / flight.duration, 1.0)
	enemy.rig.position = flight.start.lerp(flight.destination, t)
	if t < 1.0:
		# A parabolic vertical trajectory independent of movement in depth.
		var height := flight.height * (1.0 - t * t) + (0.0 if flight.dropped else 142.0 * t * (1.0 - t))
		var roll := 0.0 if flight.dropped else 20.0 * sin(TAU * t)
		enemy.motion.place_carried(height, roll, delta)
		return
	_flights.erase(index)
	var direction := flight.start.direction_to(flight.destination)
	if direction.is_zero_approx():
		direction = Vector2.DOWN
	enemy.motion.land_throw(direction, enemy.downed_time)
	# The room handles pit deaths, including portals, souls and wave credit.
	if _room._inside_any(enemy.rig.position, _room._pits):
		return
	var street := Floor.new(_room._bounds, _room._obstacles, _room.HALF_EXTENT)
	enemy.rig.position = street.move(enemy.rig.position, Vector2.ZERO)
	if not flight.dropped:
		_room._hit(index, &"hit_reaction", direction, TOSS_DAMAGE, 0.0, enemy.rig.global_position)
