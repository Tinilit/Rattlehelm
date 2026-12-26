extends RefCounted

const DEFAULT := &"fire"
const SPELLS := {
	&"fire": {&"label": "Вогонь", &"mana": 12, &"speed": 340.0, &"radius": 7.0,
		&"damage": 18, &"reaction": &"hit_reaction", &"color": Color("fa7237"), &"light": Color("ffd979")},
	&"lightning": {&"label": "Блискавка", &"mana": 6, &"speed": 0.0, &"radius": 2.0,
		&"damage": 16, &"reaction": &"stagger", &"color": Color("588fff"), &"light": Color("99ecff")},
	&"ice": {&"label": "Лід", &"mana": 15, &"speed": 525.0, &"radius": 5.0,
		&"damage": 14, &"reaction": &"hit_reaction", &"color": Color("60c2fa"), &"light": Color("b7f6ff")},
}
const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const BULLET := {&"speed": 4200.0, &"radius": 2.5, &"damage": 19, &"reaction": &"ground_knockback",
	&"color": Color("ff9436"), &"light": Color("ffe48c")}
const SHOTGUN_SPREAD: Array[float] = [-.12, -.08, -.04, 0.0, .04, .08, .12]
const SHOTGUN_RANGE := 275.0
static var _rifle_round := BULLET.merged({&"speed": 5200.0, &"damage": 12}, true)
static var _smg_round := BULLET.merged({&"speed": 3800.0, &"damage": 7}, true)
static var _shotgun_pellet := BULLET.merged(
	{&"speed": 4000.0, &"radius": 1.5, &"damage": 7, &"reaction": &"knockdown"}, true)


static func projectile(kind: StringName) -> Dictionary:
	if kind == GUNS.RIFLE:
		return _rifle_round
	if kind == GUNS.SMG:
		return _smg_round
	if kind == GUNS.SHOTGUN:
		return _shotgun_pellet
	return BULLET if kind == &"pistol" else SPELLS[kind]
