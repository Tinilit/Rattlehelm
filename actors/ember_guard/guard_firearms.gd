extends RefCounted
## Weapon registration and trigger timing. Long guns share the two-hand rig.

const PISTOL := preload("res://actors/ember_guard/guard_pistol.gd")
const SMG := &"smg"
const RIFLE := &"rifle"
const MUSKET := &"musket"
const CROSSBOW := &"crossbow"
const SHOTGUN := &"shotgun"
const SAWED_OFF := &"sawed_off"
const LAUNCHER := &"grenade_launcher"
const FLAMETHROWER := &"flamethrower"
const RAILGUN := &"railgun"
const RAIL_CHARGE := 1.0
const RAIL_CELLS := 50
const HAND_LAUNCHER := &"hand_launcher"
const HAND_LAUNCHER_GRIP := Vector2(112, 192)
const TESLA := &"tesla"
const TESLA_GRIP := Vector2(356, 595)
const SMG_GRIP := Vector2(92, 202)
const TRIGGER := Vector2(586, 346)
const SUPPORT := Vector2(1390, 316)
const SHOTGUN_PUMP_REAR := Vector2(1195, 316)
const SHOTGUN_LOAD_GATE := Vector2(860, 300)
const ITEMS := {
	PISTOL.ID: PISTOL.PAINT,
	SMG: {
		&"label": "Ember SMG", &"profile": &"smg",
		&"texture": preload("res://actors/ember_guard/art/props/smg.svg"),
		&"units_per_px": 0.089, &"pivot_px": SMG_GRIP,
		&"end_px": SMG_GRIP + PISTOL.HANDLE_AXIS * 70.0, &"muzzle_px": Vector2(499, 96),
	},
	RIFLE: {
		&"label": "Ember Rifle", &"profile": &"rifle",
		&"texture": preload("res://actors/ember_guard/art/props/rifle.svg"),
		&"units_per_px": 0.052, &"pivot_px": TRIGGER,
		&"grip_px": {&"near": TRIGGER, &"far": SUPPORT},
		&"end_px": Vector2(1876, 184), &"muzzle_px": Vector2(1876, 184),
	},
	SHOTGUN: {
		&"label": "Ember Shotgun", &"profile": SHOTGUN,
		&"texture": preload("res://actors/ember_guard/art/props/shotgun.svg"),
		&"units_per_px": 0.052, &"pivot_px": TRIGGER,
		&"grip_px": {&"near": TRIGGER, &"far": SUPPORT},
		&"end_px": Vector2(1876, 184), &"muzzle_px": Vector2(1876, 184),
	},
	TESLA: {
		&"label": "Tesla Gun", &"profile": TESLA,
		&"texture": preload("res://actors/ember_guard/art/props/tesla.svg"),
		&"units_per_px": 0.0365, &"pivot_px": TESLA_GRIP,
		&"end_px": TESLA_GRIP + PISTOL.HANDLE_AXIS * 170.0, &"muzzle_px": Vector2(1407, 338),
	},
	LAUNCHER: {
		&"label": "Ember Launcher", &"profile": LAUNCHER,
		&"texture": preload("res://actors/ember_guard/art/props/grenade-launcher.svg"),
		&"units_per_px": 0.052, &"pivot_px": TRIGGER,
		&"grip_px": {&"near": TRIGGER, &"far": SUPPORT},
		&"end_px": Vector2(1876, 184), &"muzzle_px": Vector2(1876, 184),
	},
	FLAMETHROWER: {
		&"label": "Flamethrower", &"profile": FLAMETHROWER,
		&"texture": preload("res://actors/ember_guard/art/props/flamethrower.svg"),
		&"units_per_px": 0.052, &"pivot_px": TRIGGER,
		&"grip_px": {&"near": TRIGGER, &"far": SUPPORT},
		&"end_px": Vector2(1876, 184), &"muzzle_px": Vector2(1876, 184),
	},
	HAND_LAUNCHER: {
		&"label": "Hand Launcher", &"profile": HAND_LAUNCHER,
		&"texture": preload("res://actors/ember_guard/art/props/hand-launcher.svg"),
		&"units_per_px": 0.089, &"pivot_px": HAND_LAUNCHER_GRIP,
		&"end_px": HAND_LAUNCHER_GRIP + PISTOL.HANDLE_AXIS * 70.0, &"muzzle_px": Vector2(497, 90),
	},
	RAILGUN: {
		&"label": "Railgun", &"profile": RAILGUN,
		&"texture": preload("res://actors/ember_guard/art/props/railgun.svg"),
		&"units_per_px": 0.052, &"pivot_px": TRIGGER,
		&"grip_px": {&"near": TRIGGER, &"far": SUPPORT},
		&"end_px": Vector2(1876, 184), &"muzzle_px": Vector2(1876, 184),
	},
	SAWED_OFF: {
		&"label": "Sawed-Off", &"profile": SAWED_OFF,
		&"texture": preload("res://actors/ember_guard/art/props/sawed-off.svg"),
		&"units_per_px": 0.108, &"pivot_px": PISTOL.HANDLE_CENTER,
		&"end_px": PISTOL.HANDLE_CENTER + PISTOL.HANDLE_AXIS * 68.0,
		&"muzzle_px": Vector2(546, 50), &"lower_muzzle_px": Vector2(546, 110),
	},
	CROSSBOW: {
		&"label": "Crossbow", &"profile": CROSSBOW,
		&"texture": preload("res://actors/ember_guard/art/props/crossbow.svg"),
		&"units_per_px": 0.063, &"pivot_px": Vector2(480, 464),
		&"grip_px": {&"near": Vector2(480, 464), &"far": Vector2(1110, 433)},
		&"end_px": Vector2(1584, 322), &"muzzle_px": Vector2(1584, 322),
	},
	MUSKET: {
		&"label": "Musket", &"profile": MUSKET,
		&"texture": preload("res://actors/ember_guard/art/props/musket.png"),
		&"units_per_px": 0.046, &"pivot_px": Vector2(528, 402),
		&"grip_px": {&"near": Vector2(528, 402), &"far": Vector2(1437, 368)},
		&"end_px": Vector2(2132, 278), &"muzzle_px": Vector2(2132, 278),
	},
}
const CADENCE := {PISTOL.ID: PISTOL.CADENCE, SMG: 0.10, RIFLE: 0.125, MUSKET: 1.07, CROSSBOW: 0.85, SHOTGUN: 0.70, TESLA: 0.20,
	LAUNCHER: 0.75, HAND_LAUNCHER: 0.90, FLAMETHROWER: 0.10, RAILGUN: 0.65, SAWED_OFF: 0.60}
const RECOVERY := {PISTOL.ID: PISTOL.RECOVERY, SMG: 0.086, RIFLE: 0.115, MUSKET: 0.40, CROSSBOW: 0.25, SHOTGUN: 0.30, TESLA: 0.0,
	LAUNCHER: 0.36, HAND_LAUNCHER: 0.28, FLAMETHROWER: 0.09, RAILGUN: 0.36, SAWED_OFF: 0.28}
# Magazine capacity / starting loose rounds, granted once per ammo type.
const AMMUNITION := {PISTOL.ID: Vector2i(6, 112), SMG: Vector2i(14, 112),
	RIFLE: Vector2i(30, 120), MUSKET: Vector2i(1, 120), CROSSBOW: Vector2i(1, 24), SHOTGUN: Vector2i(3, 30), TESLA: Vector2i(10, 70), LAUNCHER: Vector2i(6, 16),
	HAND_LAUNCHER: Vector2i(1, 16), FLAMETHROWER: Vector2i(50, 300), RAILGUN: Vector2i(1, 70),
	SAWED_OFF: Vector2i(2, 30)}
const AMMO_TYPE := {PISTOL.ID: &"light", SMG: &"light", RIFLE: &"rifle_round", MUSKET: &"rifle_round", CROSSBOW: &"bolt",
	SHOTGUN: &"shell", TESLA: &"battery", LAUNCHER: &"grenade", HAND_LAUNCHER: &"grenade",
	FLAMETHROWER: &"fuel", RAILGUN: &"battery", SAWED_OFF: &"shell"}


# Magazines count shots. Loose ammunition is traded and picked up in units.
static func shot_cost(id: StringName) -> int:
	return RAIL_CELLS if id == RAILGUN else 1


static func is_launcher(id: StringName) -> bool:
	return id == LAUNCHER or id == HAND_LAUNCHER


static func is_long_gun(id: StringName) -> bool:
	return id in [RIFLE, MUSKET, CROSSBOW, SHOTGUN, LAUNCHER, FLAMETHROWER, RAILGUN]


static func guard_pose(base: Dictionary, gun: StringName = RIFLE) -> Dictionary:
	return base.merged({
		&"near_item": gun, &"far_item": &"",
		&"pelvis": Vector2(-3.0, -57.5), &"pelvis_deg": -4.0,
		&"near_sole": Vector2(-17.0, 0.0), &"far_sole": Vector2(20.0, -2.2),
		&"torso_deg": 8.0, &"head_deg": -1.5, &"neck_deg": -2.0,
		&"two_hand_hilt": Vector2(19, -20), &"two_hand_deg": 0.0,
		# Jump and recovery poses sample both wrist tracks before fitting the shared grip.
		&"near_weapon_deg": 0.0, &"far_weapon_deg": 0.0,
	}, true)


static func carry(base: Dictionary, clock: float, relaxed: bool, moving := false, running := false) -> Dictionary:
	var stride := sin(clock * TAU)
	var bounce := cos(clock * TAU * 2.0)
	var pose := base.duplicate()
	if relaxed and not moving:
		pose.torso_deg = 3.0 + stride * 0.9
		pose.head_deg = 0.0
		pose.neck_deg = -1.0
		pose.pelvis += Vector2(0.0, 0.6 * stride)
	var reach := Vector2(15, -10) if relaxed else Vector2(19, -20)
	var sway := 1.7 if running else 0.85
	pose.two_hand_hilt = reach + Vector2(stride, bounce) * sway
	pose.two_hand_deg = (15.0 + stride * sway * 1.6) if relaxed else 0.0
	return pose


static func aim(pose: Dictionary, direction: Vector2, weight: float, recoil: float) -> void:
	# Bring the stock to the shoulder. Elevation rotates the entire weapon.
	var angle := direction.angle()
	var carry_angle := deg_to_rad(pose.get(&"two_hand_deg", 15.0))
	var carry_grip: Vector2 = pose.get(&"two_hand_hilt", Vector2(15, -10))
	# Extend in front of the face at steep elevations rather than swinging
	# the stock across the eyes. Keep the bore parallel to the aim line.
	var sight := Vector2(19, -20) + Vector2(16.0 * direction.y * direction.y, 9.0 * direction.y)
	sight -= direction * 3.5 * recoil
	pose[&"two_hand_hilt"] = carry_grip.lerp(sight, weight)
	pose[&"two_hand_deg"] = rad_to_deg(lerp_angle(carry_angle, angle - 0.062 * recoil, weight))
	pose[&"head_deg"] += 1.8 * recoil + rad_to_deg(angle) * 0.23 * weight
	pose[&"neck_deg"] += rad_to_deg(angle) * 0.12 * weight
