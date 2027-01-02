extends RefCounted

const MAX_MANA := 90
const ARC_DAMAGE := 8
const TESLA_IDLE_REACH := 220.0
const TESLA_JUMP := 135.0
const TESLA_BOUNCES := 5
const TESLA_RETURN_DAMAGE := 2
const TESLA_STUN := 0.5
const RENEWAL_COST := MAX_MANA / 6
const RENEWAL_RADIUS := 600.0
const RENEWAL_STUN := 1.0
const CHAIN_COST := MAX_MANA / 3
const CHAIN_DAMAGE := 160
const CHAIN_TARGETS := 3
const BREATH_COST := MAX_MANA / 3
const BREATH_DAMAGE := 40
const BREATH_PULSES := 4
const BREATH_INTERVAL := 0.24
const BREATH_LENGTH := BREATH_PULSES * BREATH_INTERVAL
const BREATH_RANGE := 390.0
const BREATH_HIT := {&"damage": BREATH_DAMAGE, &"reaction": &"hit_reaction", &"pause": 0.0}
const SPELLS := {
	&"lightning": {&"label": "Блискавка", &"mana": 6, &"speed": 0.0, &"radius": 2.0,
		&"damage": 16, &"reaction": &"stagger", &"color": Color("588fff"), &"light": Color("99ecff")},
}
const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const BULLET := {&"speed": 4200.0, &"radius": 2.5, &"damage": 19, &"reaction": &"ground_knockback",
	&"color": Color("ff9436"), &"light": Color("ffe48c")}
const SHOTGUN_SPREAD: Array[float] = [-.12, -.08, -.04, 0.0, .04, .08, .12]
const SHOTGUN_RANGE := 275.0
const SAWED_OFF_SPREAD: Array[float] = [-.21, -.15, -.09, -.03, .03, .09, .15, .21]
const SAWED_OFF_RANGE := 210.0
const RAIL_BOSS_MULTIPLIER := 3
const RAIL := {&"radius": 6.0, &"damage": 300, &"reaction": &"knockdown", &"pause": 0.018,
	&"color": Color("58ceff"), &"light": Color.WHITE}
const FLAME_RANGE := 295.0
const FLAME_HIT := {&"damage": 9, &"reaction": &"hit_reaction", &"pause": 0.0}
const BLAST_RADIUS := 165.0
const GRENADE := {&"speed": 920.0, &"radius": 6.0, &"damage": 92, &"reaction": &"knockdown",
	&"color": Color("ff7429"), &"light": Color("ffdf68")}
const BOLT := {&"speed": 1350.0, &"radius": 4.0, &"damage": 42, &"reaction": &"stagger",
	&"pause": 0.024, &"color": Color("ba7439"), &"light": Color("ffdfa4")}
const MUSKET_BALL := {&"speed": 5000.0, &"radius": 4.0, &"damage": 80, &"reaction": &"knockdown",
	&"pause": 0.035, &"color": Color("ff711c"), &"light": Color("fff4bc")}
static var _rifle_round := BULLET.merged({&"speed": 5200.0, &"damage": 12}, true)
static var _smg_round := BULLET.merged({&"speed": 3800.0, &"damage": 7}, true)
static var _shotgun_pellet := BULLET.merged(
	{&"speed": 4000.0, &"radius": 1.5, &"damage": 7, &"reaction": &"knockdown"}, true)


static func is_shotgun(kind: StringName) -> bool:
	return kind == GUNS.SHOTGUN or kind == GUNS.SAWED_OFF


static func is_bullet(kind: StringName) -> bool:
	return kind in [GUNS.PISTOL.ID, GUNS.SMG, GUNS.RIFLE, GUNS.MUSKET, GUNS.CROSSBOW, GUNS.RAILGUN] or is_shotgun(kind)


static func spread(kind: StringName) -> Array[float]:
	return SAWED_OFF_SPREAD if kind == GUNS.SAWED_OFF else SHOTGUN_SPREAD


static func projectile(kind: StringName) -> Dictionary:
	if kind == GUNS.RAILGUN:
		return RAIL
	if kind == GUNS.FLAMETHROWER:
		return FLAME_HIT
	if GUNS.is_launcher(kind):
		return GRENADE
	if kind == &"fire_breath":
		return BREATH_HIT
	if kind == GUNS.RIFLE:
		return _rifle_round
	if kind == GUNS.CROSSBOW:
		return BOLT
	if kind == GUNS.MUSKET:
		return MUSKET_BALL
	if kind == GUNS.SMG:
		return _smg_round
	if is_shotgun(kind):
		return _shotgun_pellet
	return BULLET if kind == &"pistol" else SPELLS[kind]
