extends Node
## A single authoritative world. Peer input contains buttons and an aim point
## only. Movement, weapon timing, healing and damage run on the host's clock.

const HERO := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Combat := preload("res://game/combat_contact.gd")
const Sweep := preload("res://game/blade_sweep.gd")
const Effects := preload("res://game/spell_effects.gd")
const Book := preload("res://game/spell_book.gd")
const Grenade := preload("res://game/grenade.gd")
const Flame := preload("res://game/flame_stream.gd")
const FF := 0.25
const PLAYER_TARGET := -100
const ATTACK := 1
const HEAL := 2
const JUMP := 4
const DASH := 8
const RELOAD := 16
const SWAP := 32
const RESPAWN := 5.0

var yard
var bridge
var guests := {}
var _host := {}
var _arena
var _status_left := 0.0
var _host_down := 0.0


func setup(game, browser = null) -> void:
	yard = game
	bridge = browser
	_host = {slot = 1, rig = yard.guard, motion = yard.motion, serial = -1, touched = {}}
	yard.motion.strike_sampled.connect(_swing.bind(_host))
	yard.renewal_cast.connect(_renew)
	_sync_arena()


func _sync_arena() -> void:
	if _arena != yard._encounter:
		if is_instance_valid(_arena):
			_arena.set_allies([])
			_arena.ally_hit.disconnect(_hurt)
		_arena = yard._encounter
		_arena.ally_hit.connect(_hurt)
	_arena.set_allies(guests.values() if yard._in_crypt else [])


func join(slot: int) -> void:
	if slot < 2 or slot > 4 or guests.has(slot):
		return
	var rig: EmberGuard = HERO.instantiate()
	rig.name = "Player%d" % slot
	rig.show_ground_shadow = true
	yard.add_child(rig)
	rig.equip_armor([&"leather", &"chainmail", &"plate"][slot - 2])
	rig.equip_hand(&"near", &"falchion")
	rig.equip_hand(&"far", EmberGuard.EMERALD_STAFF)
	var motion := Motion.new(rig, &"combat")
	motion.configure_player(yard.movement_multiplier, yard.dash_duration, yard.dash_cooldown, yard.dash_speed)
	motion.auto_relax_after = 1.0
	var effects := Effects.new()
	yard._effects.add_child(effects)
	var hero := {rig = rig, motion = motion, slot = slot, effects = effects, serial = -1, touched = {},
		health = yard.MAX_HEALTH, mana = yard.MAX_MANA, respawn = 0.0, axis = Vector2.ZERO,
		aim = Vector2(0.8, 0.55), held = 0, pressed = 0, idle = 0.0}
	guests[slot] = hero
	motion.strike_sampled.connect(_swing.bind(hero))
	motion.spell_released.connect(_release.bind(hero))
	effects.contact_query = _guest_trace.bind(slot)
	effects.struck.connect(_shot.bind(hero))
	_spawn(hero)
	_sync_arena()


func leave(slot: int) -> void:
	if not guests.has(slot):
		return
	var hero: Dictionary = guests[slot]
	guests.erase(slot)
	_sync_arena()
	hero.effects.queue_free()
	hero.rig.queue_free()
	hero.clear()


func _exit_tree() -> void:
	# Release bound dictionaries which otherwise retain their own motion.
	_host.clear()
	for hero in guests.values():
		hero.clear()


func relocate(restart := false) -> void:
	_host_down = 0.0
	_sync_arena()
	for hero in guests.values():
		if restart or hero.health == 0:
			hero.health = yard.MAX_HEALTH
			hero.mana = yard.MAX_MANA
			hero.motion.reset_ammo()
		_spawn(hero)


func _spawn(hero: Dictionary) -> void:
	var offset: Vector2 = [Vector2(88, 16), Vector2(-82, 16), Vector2(30, -52)][hero.slot - 2]
	hero.rig.position = yard._floor.move(yard.guard.position + offset, Vector2.ZERO)
	hero.motion.reset(yard.motion.facing())
	hero.rig.reset_physics_interpolation()
	hero.effects.clear()
	hero.axis = Vector2.ZERO
	hero.held = 0
	hero.pressed = 0
	hero.respawn = 0.0


# Host JS assigns the slot from the authenticated connection, never the payload.
func poll() -> void:
	if bridge == null:
		return
	var batch: String = bridge.drain()
	if not batch.is_empty():
		for event in JSON.parse_string(batch):
			command(event)


func command(event: Array) -> void:
	var slot := int(event[0])
	match event[1]:
		"join": join(slot)
		"leave": leave(slot)
		"input":
			if not guests.has(slot) or event.size() != 7:
				return
			var hero: Dictionary = guests[slot]
			var buttons := int(event[6]) & 63
			hero.pressed |= buttons & ~int(hero.held)
			hero.held = buttons
			hero.axis = Vector2(event[2], event[3]).limit_length()
			hero.aim = Vector2(event[4], event[5]).clamp(Vector2.ZERO, Vector2.ONE)
			hero.idle = 0.0


func _report() -> void:
	var stats := {}
	for hero in guests.values():
		var ammo: Dictionary = hero.motion.ammo(&"near")
		stats[hero.slot] = [hero.health, hero.mana, ammo.get(&"loaded", -1), ammo.get(&"reserve", 0)]
	bridge.vitals(JSON.stringify(stats))


func _recover_leader(delta: float) -> void:
	if yard._health.player > 0:
		_host_down = 0.0
		return
	for hero in guests.values():
		if hero.health <= 0:
			continue
		_host_down += delta
		if _host_down >= RESPAWN:
			yard.guard.position = yard._floor.move(hero.rig.position + Vector2(-65, 8), Vector2.ZERO)
			yard.motion.reset(hero.motion.facing())
			yard.guard.reset_physics_interpolation()
			yard._health.player = yard.MAX_HEALTH
			_arena.update_player_health(yard.MAX_HEALTH)
			yard._refresh_passage()
			_host_down = 0.0
		break


func advance(delta: float) -> void:
	if guests.is_empty():
		_host_down = 0.0
		return
	_recover_leader(delta)
	_status_left -= delta
	if bridge != null and _status_left <= 0.0:
		_status_left = 0.2
		_report()
	var viewport: Rect2 = yard.get_viewport_rect()
	var world: Transform2D = yard.get_canvas_transform().affine_inverse()
	var visible := world * viewport
	for hero in guests.values():
		hero.effects.advance(delta)
		hero.idle += delta
		if hero.idle > 0.45:
			hero.held = 0
			hero.pressed = 0
			hero.axis = Vector2.ZERO
		if hero.health <= 0:
			hero.effects.show_charge(&"", Vector2.ZERO, Vector2.ZERO, 0)
			hero.respawn += delta
			hero.motion.advance_2d(delta, Vector2.ZERO, false, yard._floor)
			if hero.respawn >= RESPAWN and yard._health.player > 0:
				hero.health = yard.MAX_HEALTH
				_spawn(hero)
			continue
		var motion: Motion = hero.motion
		var rig: EmberGuard = hero.rig
		motion.aim_at(world * (hero.aim * viewport.size))
		var pressed: int = hero.pressed
		hero.pressed = 0
		var active: int = pressed | hero.held
		if pressed & SWAP and motion.can_switch_stance():
			var weapon := &"pistol" if rig.held_item(&"near") == &"falchion" else &"falchion"
			rig.equip_hand(&"near", weapon)
			motion.ammunition().register_gun(weapon)
		if pressed & JUMP:
			if not motion.request_get_up():
				motion.request_jump(hero.axis, true)
		if pressed & DASH:
			motion.request_dash(hero.axis)
		if pressed & RELOAD:
			motion.request_reload()
		if pressed & HEAL and hero.mana >= Book.RENEWAL_COST:
			motion.request_cast(&"renewal")
		if active & ATTACK:
			if rig.held_item(&"near") == &"pistol":
				if motion.ammo(&"near").loaded == 0:
					motion.request_reload()
				else:
					motion.request_shot(&"near")
			elif motion.attack_name().is_empty() or pressed & ATTACK:
				motion.request_attack(&"", &"near", hero.axis.x)
		motion.advance_2d(delta, hero.axis, true, yard._floor)
		if not motion.cast_hand().is_empty():
			var state := motion.snapshot()
			hero.effects.show_charge(state.spell, rig.spell_origin(), Vector2.ZERO, state.cast_time)
		else:
			hero.effects.show_charge(&"", Vector2.ZERO, Vector2.ZERO, 0)
		# The party travels together. Keep the guest inside the shared shot.
		var x := clampf(rig.global_position.x, visible.position.x + 45, visible.end.x - 45)
		if x != rig.global_position.x:
			rig.position = yard._floor.move(rig.position, Vector2(x - rig.global_position.x, 0))


func needs_mana() -> bool:
	for hero in guests.values():
		if hero.mana < yard.MAX_MANA:
			return true
	return false


func refill() -> void:
	for hero in guests.values():
		hero.mana = yard.MAX_MANA


func _renew(origin: Vector2, radius: float) -> void:
	for hero in guests.values():
		if hero.health > 0 and hero.rig.position.distance_squared_to(origin) <= radius * radius:
			hero.health = yard.MAX_HEALTH


func _release(kind: StringName, source: Vector2, _facing: int, elapsed: float, hero: Dictionary) -> void:
	if kind == &"renewal" and hero.mana >= Book.RENEWAL_COST:
		hero.mana -= Book.RENEWAL_COST
		yard.release_renewal(hero.rig.position)
	elif kind == &"pistol":
		yard._play_spell(kind, 1, source)
		hero.effects.release(kind, source, hero.motion.ranged_direction(kind), hero.rig.global_position,
			yard.global_transform * yard._floor.world_rect(), yard._spell_blockers(kind, source, hero.rig), elapsed, true)


func _swing(side: StringName, serial: int, previous: PackedVector2Array, current: PackedVector2Array,
		hero: Dictionary) -> void:
	if previous.size() != 2 or current.size() != 2:
		return
	var attack: StringName = hero.motion.attack_name()
	if serial != hero.serial:
		hero.serial = serial
		hero.touched.clear()
		if hero.slot != 1:
			yard._play_swing(hero.rig, side, current[0], attack)
	var effect := Combat.attack_effect(hero.rig, side, attack, Combat.ATTACK_REACTIONS.get(attack, &"hit_reaction"))
	var damage := Combat.melee_damage(effect.kind, effect.scale)
	for other in _others(hero.slot):
		if hero.touched.has(other.slot):
			continue
		if Combat.player_contact(hero.rig, other.rig, previous, current).is_finite():
			hero.touched[other.slot] = true
			_friendly(other, damage, hero.rig.global_position)
	if hero.slot == 1:
		return
	if yard._in_crypt:
		yard._props.sweep(hero.rig.global_position, previous, current)
		var hit: Vector2 = _arena.ally_sweep(hero, side, serial, previous, current)
		if hit.is_finite():
			yard._show_impact(hit, yard.GUARD_SOUND)
	elif not hero.touched.has(0):
		if yard._training_target == &"straw":
			if yard.practice_target.accept_sweep(-serial * 4 - hero.slot, previous, current):
				yard._show_straw_damage(damage)
				hero.touched[0] = true
		elif Combat.player_contact(hero.rig, yard.opponent, previous, current).is_finite():
			yard._receive_training_damage(&"opponent", effect.kind, Vector2(hero.motion.facing(), 0), effect.scale, effect.pause)
			hero.touched[0] = true


func _others(slot: int) -> Array:
	var others := []
	if slot != 1 and yard._health.player > 0:
		others.append(_host)
	for hero in guests.values():
		if hero.slot != slot and hero.health > 0:
			others.append(hero)
	return others


func _guest_trace(height: float, start: Vector2, end: Vector2, radius: float, firearm: bool, slot: int) -> Dictionary:
	var hit: Dictionary = yard._world_contact(height, start, end, radius, firearm)
	return trace_shot(slot, hit, height, start, end, radius)


func trace_shot(slot: int, hit: Dictionary, height: float, start: Vector2, end: Vector2, radius: float) -> Dictionary:
	for other in _others(slot):
		var fraction := Sweep.spell_fraction(other.rig, start, end, radius, height, Combat.LANE_REACH, true)
		if fraction < hit.fraction:
			hit = {fraction = fraction, target = PLAYER_TARGET - other.slot}
	return hit


func _shot(target: int, kind: StringName, point: Vector2, direction: Vector2, rolls: Dictionary, hero: Dictionary) -> void:
	if target < PLAYER_TARGET:
		shot_friend(target, kind, point, direction)
	elif target >= 0 and yard._in_crypt:
		_arena.ally_spell_hit(hero, target, Book.projectile(kind).damage, direction, kind)
	else:
		yard._on_spell_struck(target, kind, point, direction, rolls)


func shot_friend(target: int, kind: StringName, point: Vector2, direction: Vector2) -> bool:
	var slot := PLAYER_TARGET - target
	var other: Dictionary = _host if slot == 1 else guests.get(slot, {})
	if other.is_empty():
		return false
	_friendly(other, Book.projectile(kind).damage, point - direction * 100)
	return true


func blast(point: Vector2, target: int) -> void:
	for hero in _others(1):
		var chest: Sprite2D = hero.rig.get_part(&"torso")
		var center := chest.to_global(chest.get_rect().get_center())
		_friendly(hero, Grenade.damage(center.distance_to(point), target == PLAYER_TARGET - hero.slot), point)


func flame(kind: StringName, source: Vector2, axis: Vector2, reach: float) -> void:
	for hero in _others(1):
		if Flame.touches(hero.rig, source, axis, reach):
			_friendly(hero, Book.projectile(kind).damage, source)


func _friendly(other: Dictionary, raw: int, source: Vector2) -> void:
	if raw <= 0:
		return
	var away: Vector2 = (other.rig.global_position - source).normalized()
	var health: int = yard._health.player if other.slot == 1 else other.health
	var hit := Combat.apply_damage(other.motion, health, &"hit_reaction", away, maxi(1, roundi(raw * FF)), 0, true)
	if hit.is_empty():
		return
	if other.slot == 1:
		yard._on_crypt_player_hit(&"hit_reaction", away, hit.amount, hit.fatal)
		_arena.update_player_health(yard._health.player)
	else:
		other.health -= hit.amount
		_hurt(other.rig, &"hit_reaction", away, hit.amount, hit.fatal)


func _hurt(rig: EmberGuard, _kind: StringName, direction: Vector2, amount: int, _fatal: bool) -> void:
	yard._show_damage(rig, amount)
	yard._feedback_event(&"blood", rig.global_position - Vector2(0, 94), direction)
