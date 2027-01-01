extends RefCounted
## Shared floor-lane and painted-blade contact for training and encounters.

const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Damage := preload("res://actors/ember_guard/guard_damage_profile.gd")
const Sweep := preload("res://game/blade_sweep.gd")
enum Guard { BLOCKABLE, BYPASS, BREAK }

const LANE_REACH := 28.0
const PLAYER_LANE_REACH := 48.0
const HEAVY_IMPACT := 1.16
const ATTACK_REACTIONS := {
	&"horizontal": &"hit_reaction",
	&"reverse": &"stagger",
	&"overhead": &"knockdown",
	&"thrust": &"ground_knockback",
}
const DAMAGE_BY_REACTION := {
	&"hit_reaction": 12,
	&"stagger": 16,
	&"ground_knockback": 21,
	&"stumbling_back": 5,
	&"airborne_knockback": 26,
	&"knockdown": 32,
}


static func lane_ok(source: Node2D, target: Node2D) -> bool:
	return absf(source.global_position.y - target.global_position.y) <= LANE_REACH


static func guard_contact(source: EmberGuard, target: EmberGuard, previous: PackedVector2Array,
		current: PackedVector2Array) -> Vector2:
	if not lane_ok(source, target):
		return Vector2.INF
	return Sweep.guard_contact(target, previous, current)


static func player_contact(source: EmberGuard, target: EmberGuard, previous: PackedVector2Array,
		current: PackedVector2Array) -> Vector2:
	var depth := target.global_position.y - source.global_position.y
	if previous.size() != 2 or current.size() != 2 or absf(depth) > PLAYER_LANE_REACH:
		return Vector2.INF
	# Prefer actual blade overlap. For a cut across the street, project
	# the same sweep into the target's lane without extending its reach.
	var point := Sweep.guard_contact(target, previous, current)
	if point.is_finite() or is_zero_approx(depth):
		return point
	var offset := Vector2(0, depth)
	return Sweep.guard_contact(target, PackedVector2Array([previous[0] + offset, previous[1] + offset]),
		PackedVector2Array([current[0] + offset, current[1] + offset]))


static func attack_effect(actor: EmberGuard, side: StringName, attack: StringName, fallback: StringName) -> Dictionary:
	if attack == &"kick":
		return {&"kind": &"stumbling_back", &"scale": 1.0, &"pause": 0.035}
	var scale := actor.held_impact_scale(side)
	var kind := fallback
	if actor.held_item(side) == &"dagger":
		# Keep the reaction animation but use the opening cut's damage for every strike.
		var base: int = DAMAGE_BY_REACTION[ATTACK_REACTIONS.horizontal]
		scale *= float(base) / DAMAGE_BY_REACTION.get(kind, base)
	elif not actor.two_handed_item().is_empty():
		match attack:
			&"heavy":
				kind = &"knockdown"
				scale *= HEAVY_IMPACT
			&"air_cut", &"overhead":
				kind = &"ground_knockback"
			_:
				kind = ATTACK_REACTIONS.get(attack, &"stagger")
	return {&"kind": kind, &"scale": scale, &"pause": actor.held_strike_pause(side)}


static func melee_damage(kind: StringName, impact_scale: float) -> int:
	return maxi(1, roundi(DAMAGE_BY_REACTION.get(kind, 0) * impact_scale))


static func apply_hit(receiver: Motion, health: int, kind: StringName, direction: Vector2,
		impact_scale: float = 1.0, weapon_pause: float = 0.0, follow_up := false) -> Dictionary:
	var raw := health if kind == &"death" else melee_damage(kind, impact_scale)
	return apply_damage(receiver, health, kind, direction, raw, weapon_pause, follow_up)


static func mitigated(receiver: Motion, damage: int, blocked: bool) -> int:
	var protection := receiver.protection(blocked)
	# A partial block cannot round a small hit away completely.
	return 0 if protection >= 100 else maxi(1, roundi(damage * (100 - protection) * 0.01))


static func apply_damage(receiver: Motion, health: int, kind: StringName, direction: Vector2,
		damage: int, weapon_pause: float = 0.0, sustained := false, guard := Guard.BLOCKABLE) -> Dictionary:
	if receiver.cheats_enabled or receiver.descent.active or health <= 0 or damage <= 0 or not direction.is_finite():
		return {}
	var profile := Damage.preset(&"knockdown" if kind == &"death" else kind)
	if profile == null:
		return {}
	if weapon_pause > 0.0:
		profile.hitstop_duration = clampf(weapon_pause, 0.001, 0.11)
	var blocked := guard != Guard.BYPASS and kind != &"death" and receiver.blocks(direction)
	var amount := health if kind == &"death" else mini(health, mitigated(receiver, damage, blocked))
	var fatal := amount == health
	# The Sovereign's spinning axe breaks a partial guard. A shield
	# that absorbs every point of damage can still hold the ground.
	if blocked and not fatal and (amount == 0 or guard != Guard.BREAK):
		return {&"amount": amount, &"fatal": false, &"pause": profile.hitstop_duration, &"blocked": true}
	if not fatal and receiver.resists_stun():
		return {&"amount": amount, &"fatal": false, &"pause": 0.0}
	if not receiver.receive_hit(profile, direction, fatal):
		# Independent hits still deal damage during the original stun without
		# replacing its stronger reaction or extending its hitstop.
		if not sustained or fatal or receiver.snapshot().reaction.is_empty():
			return {}
		return {&"amount": amount, &"fatal": false, &"pause": 0.0}
	return {&"amount": amount, &"fatal": fatal, &"pause": profile.hitstop_duration}
