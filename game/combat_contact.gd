extends RefCounted
## Shared floor-lane and painted-blade contact for training and encounters.

const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Damage := preload("res://actors/ember_guard/guard_damage_profile.gd")
const Sweep := preload("res://game/blade_sweep.gd")
const LANE_REACH := 28.0
const REFERENCE_PAUSE := 0.045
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
		return {&"kind": &"ground_knockback", &"scale": 5.0 / 21.0, &"pause": 0.015, &"kick": true}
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
	return {&"kind": kind, &"scale": scale, &"pause": actor.held_strike_pause(side), &"kick": false}


static func apply_hit(receiver: Motion, health: int, kind: StringName, direction: Vector2,
		impact_scale: float = 1.0, weapon_pause: float = 0.0, kick: bool = false) -> Dictionary:
	if health <= 0 or not direction.is_finite():
		return {}
	var profile := Damage.preset(&"knockdown" if kind == &"death" else kind)
	if profile == null:
		return {}
	if kick:
		profile.hitstun = 0.22
		profile.knockback_velocity = 168.0
		profile.intensity = 0.79
	if weapon_pause > 0.0:
		profile.hitstop_duration = clampf(profile.hitstop_duration * weapon_pause / REFERENCE_PAUSE, 0.015, 0.11)
	var raw := health if kind == &"death" else maxi(1, roundi(DAMAGE_BY_REACTION[kind] * impact_scale))
	var amount := mini(health, raw)
	var fatal := amount == health
	if not receiver.receive_hit(profile, direction, fatal):
		return {}
	return {&"amount": amount, &"fatal": fatal, &"pause": profile.hitstop_duration}
