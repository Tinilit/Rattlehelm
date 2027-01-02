extends Sprite2D
## Draw the flask from the belt, bring it to the lips, swallow and stow it.

const GATHER := 0.16
const SIP := 0.50
const RESTORE := 0.80
const DURATION := 1.00

const MOUTH := Vector2(17.0, -9.0)
const PALM_PX := Vector2(48, 62)
const LIP_PX := Vector2(48, 8)
const SIZE := 0.23
const FLASKS := {
	&"healing_potion": preload("res://actors/ember_guard/art/props/healing-potion.svg"),
	&"mana_potion": preload("res://actors/ember_guard/art/props/mana-potion.svg"),
	&"haste_potion": preload("res://actors/ember_guard/art/props/haste-potion.svg"),
	&"titan_potion": preload("res://actors/ember_guard/art/props/titan-potion.svg"),
}


func _init() -> void:
	name = "DrinkFlask"
	centered = false
	offset = -PALM_PX


static func sample(base: Dictionary, time: float) -> Dictionary:
	var pose := base.duplicate()
	pose.drink_time = time
	if time >= RESTORE:
		return pose
	var lift := smoothstep(0.14, 0.36, time) * (1.0 - smoothstep(0.61, RESTORE, time))
	var tilt := smoothstep(0.32, SIP, time) * (1.0 - smoothstep(0.56, 0.72, time))
	var swallow := smoothstep(0.45, SIP, time) * (1.0 - smoothstep(SIP, 0.58, time))
	pose.torso_deg += 4.0 - 5.0 * lift - 3.0 * tilt
	pose.neck_deg += 3.0 - 3.0 * lift - 6.0 * tilt
	pose.head_deg += 12.0 - 12.0 * lift - 20.0 * tilt - 2.0 * swallow
	if time > 0.415 and time < 0.59:
		pose.expression = &"closed"
	pose.far_grip = Vector2(32.0 + 4.0 * lift, -68.0 - 6.0 * lift)
	pose.far_hand_deg = 45.0 - 12.0 * lift
	pose.near_empty_style = &"weapon_grip" if time >= 0.1 and time < 0.78 else &"closed"
	pose.near_grip = Vector2(10.0 + 20.0 * lift + 9.0 * sin(PI * lift), -70.0 - 44.0 * lift)
	pose.near_hand_deg = 12.0 - 39.0 * lift - 8.0 * tilt
	return pose


static func _roll(time: float) -> float:
	var tip := smoothstep(0.17, 0.36, time) * (1.0 - smoothstep(0.61, 0.78, time))
	var drink := smoothstep(0.34, SIP, time) * (1.0 - smoothstep(0.56, 0.70, time))
	return deg_to_rad(-75.0 * tip - 36.0 * drink)


static func grip_target(pose: Dictionary, skull: Vector2) -> Vector2:
	# Rotate around the lip during the sip. The fingers and bottle always follow
	# the solved grip, even if a running step is still settling on entry.
	var time: float = pose.drink_time
	var contact := smoothstep(0.25, 0.36, time) * (1.0 - smoothstep(0.61, 0.72, time))
	var lip := skull + MOUTH.rotated(deg_to_rad(pose.head_deg))
	var base: Vector2 = pose.near_grip
	return base.lerp(lip + (PALM_PX - LIP_PX).rotated(_roll(time)) * SIZE, contact)


func fit(rig: Node2D, pose: Dictionary) -> void:
	var time: float = pose.get(&"drink_time", 0.0)
	visible = time > 0.10 and time < 0.78
	if visible:
		texture = FLASKS[pose.drink_item]
		var palm: Vector2 = rig.to_local(rig.get_grip_point(&"near").global_position)
		global_transform = rig.global_transform * Transform2D(_roll(time), palm).scaled_local(Vector2.ONE * SIZE)
		modulate.a = smoothstep(0.10, 0.16, time) * (1.0 - smoothstep(0.73, 0.78, time))
