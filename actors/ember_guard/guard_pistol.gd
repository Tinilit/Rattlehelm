extends RefCounted

const ID := &"pistol"
const CADENCE := 0.35
const RECOVERY := 0.20
const RAISE := 0.11
const PAINT := {
	&"label": "Ember Pistol", &"profile": &"pistol",
	&"texture": preload("res://actors/ember_guard/art/props/pistol.png"),
	&"units_per_px": 0.108, &"pivot_px": Vector2(114, 126),
	&"end_px": Vector2(387, 126), &"muzzle_px": Vector2(387, 74),
}
const MUZZLE: Vector2 = (PAINT.muzzle_px - PAINT.pivot_px) * PAINT.units_per_px


static func aim_angle(offset: Vector2, lateral: float, fallback: float) -> float:
	# In the aim frame the cursor must have the muzzle's lateral offset.
	var distance := offset.length()
	if distance <= absf(lateral) + 0.1:
		return fallback
	return offset.angle() - asin(lateral / distance)
