class_name GuardDamageProfile
extends Resource
## Hit response data independent of a particular weapon or target.

const REACTIONS := [&"hit_reaction", &"stagger", &"ground_knockback", &"stumbling_back", &"airborne_knockback", &"knockdown"]

@export var reaction: StringName = &"hit_reaction"
@export_range(0.0, 2.0) var intensity := 0.68
@export_range(0.01, 5.0) var hitstun := 0.26
@export_range(0.0, 1000.0) var knockback_velocity := 0.0
@export_range(0.0, 1000.0) var vertical_impulse := 0.0
@export_range(1.0, 2000.0) var gravity := 620.0
@export_range(0.0, 40.0) var drag := 6.0
@export_range(0.0, 0.3) var launch_delay := 0.044
@export var causes_knockdown := false
@export_range(0.01, 5.0) var landing_duration := 0.17
@export_range(0.0, 8.0) var grounded_duration := 0.30
@export_range(0.01, 5.0) var recovery_duration := 0.62
@export_range(0.0, 0.25) var hitstop_duration := 0.035
@export var interrupts_attack := true
@export_range(0, 10) var interrupt_priority := 0


static func preset(reaction_id: StringName) -> GuardDamageProfile:
	if reaction_id not in REACTIONS:
		return null
	var damage := GuardDamageProfile.new()
	damage.reaction = reaction_id
	match reaction_id:
		&"stagger":
			damage.intensity = 0.94
			damage.hitstun = 0.43
			damage.knockback_velocity = 26.0
			damage.hitstop_duration = 0.052
			damage.interrupt_priority = 1
		&"ground_knockback":
			damage.intensity = 1.02
			damage.hitstun = 0.38
			damage.knockback_velocity = 132.0
			damage.drag = 6.4
			damage.hitstop_duration = 0.058
			damage.interrupt_priority = 2
		&"stumbling_back":
			damage.intensity = 1.0
			damage.hitstun = 0.76
			damage.knockback_velocity = 320.0
			damage.drag = 4.0
			damage.hitstop_duration = 0.058
			damage.interrupt_priority = 2
		&"airborne_knockback":
			damage.intensity = 1.0
			damage.knockback_velocity = 174.0
			damage.vertical_impulse = 150.0
			damage.drag = 4.1
			damage.causes_knockdown = true
			damage.grounded_duration = 0.18
			damage.recovery_duration = 0.55
			damage.hitstop_duration = 0.070
			damage.interrupt_priority = 3
		&"knockdown":
			damage.intensity = 1.16
			damage.knockback_velocity = 202.0
			damage.vertical_impulse = 176.0
			damage.gravity = 670.0
			damage.drag = 3.8
			damage.causes_knockdown = true
			damage.landing_duration = 0.205
			damage.grounded_duration = 0.40
			damage.recovery_duration = 0.67
			damage.hitstop_duration = 0.080
			damage.interrupt_priority = 4
	return damage


func is_valid() -> bool:
	if reaction not in REACTIONS or gravity <= 0.0 or hitstun <= 0.0 or landing_duration <= 0.0 or recovery_duration <= 0.0:
		return false
	for parameter: float in [intensity, hitstun, knockback_velocity, vertical_impulse, gravity, drag,
			launch_delay, landing_duration, grounded_duration, recovery_duration, hitstop_duration]:
		if not is_finite(parameter) or parameter < 0.0:
			return false
	return not _launches() or vertical_impulse > 0.0


func _launches() -> bool:
	return reaction in [&"airborne_knockback", &"knockdown"]
