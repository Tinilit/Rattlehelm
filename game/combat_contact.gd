extends RefCounted
## Shared floor-lane and painted-blade contact for training and encounters.

const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Damage := preload("res://actors/ember_guard/guard_damage_profile.gd")
const Sweep := preload("res://game/blade_sweep.gd")
const LANE_REACH := 28.0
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


static func attack_effect(actor: EmberGuard, side: StringName, attack: StringName, fallback: StringName) -> Dictionary:
	if attack == &"kick":
		return {&"kind": &"stumbling_back", &"scale": 1.0, &"pause": 0.035}
	var scale := actor.held_impact_scale(side)
	var kind := fallback
	if not actor.two_handed_item().is_empty():
		match attack:
			&"heavy":
				kind = &"knockdown"
				scale *= 1.16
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


static func apply_damage(receiver: Motion, health: int, kind: StringName, direction: Vector2,
		damage: int, weapon_pause: float = 0.0, sustained := false) -> Dictionary:
	if health <= 0 or damage <= 0 or not direction.is_finite():
		return {}
	var profile := Damage.preset(&"knockdown" if kind == &"death" else kind)
	if profile == null:
		return {}
	if weapon_pause > 0.0:
		profile.hitstop_duration = clampf(weapon_pause, 0.001, 0.11)
	var amount := mini(health, damage)
	var fatal := amount == health
	if not receiver.receive_hit(profile, direction, fatal):
		# Independent hits still deal damage during the original stun without
		# replacing its stronger reaction or extending its hitstop.
		if not sustained or fatal or receiver.snapshot().reaction.is_empty():
			return {}
		return {&"amount": amount, &"fatal": false, &"pause": 0.0}
	return {&"amount": amount, &"fatal": fatal, &"pause": profile.hitstop_duration}
