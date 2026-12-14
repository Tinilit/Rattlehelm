extends RefCounted

const GRIP_ART := preload("res://actors/ember_guard/guard_grip_art.gd")
const ID := &"pistol"
const CADENCE := 0.35
const RECOVERY := 0.20
const RAISE := 0.11
const AIM_ORIGIN := Vector2(0.0, -104.0)
const GRIP_ANGLE: float = GRIP_ART.HANDS[&"near"][&"weapon_grip"].palm.grip_axis_offset_deg
const HANDLE_AXIS := Vector2(cos(deg_to_rad(GRIP_ANGLE)), sin(deg_to_rad(GRIP_ANGLE)))
const HANDLE_CENTER := Vector2(110, 126) - HANDLE_AXIS * 22.0
const PAINT := {
	&"label": "Ember Pistol", &"profile": &"pistol",
	&"texture": preload("res://actors/ember_guard/art/props/pistol.png"),
	&"units_per_px": 0.108, &"pivot_px": HANDLE_CENTER,
	&"end_px": HANDLE_CENTER + HANDLE_AXIS * 68.0, &"muzzle_px": Vector2(387, 74),
}
