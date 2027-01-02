extends Node2D
## The same art and names identify loose supplies on the floor and in the bag.
const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const BARREL_CHANCE := 0.65
const CHEST_CHANCE := 0.90
const TYPES := {
	&"light": {label = "Light rounds", fits = "Ember Pistol / SMG", count = 40,
		icon = preload("res://content/ammo/light.svg")},
	&"rifle_round": {label = "Rifle rounds", fits = "Ember Rifle / Musket", count = 45,
		icon = preload("res://content/ammo/rifle.svg")},
	&"shell": {label = "Shotgun shells", fits = "Ember Shotgun / Sawed-Off", count = 16,
		icon = preload("res://content/ammo/shell.svg")},
	&"battery": {label = "Tesla cells", fits = "Tesla Gun / Railgun", count = 32,
		icon = preload("res://content/ammo/battery.svg")},
	&"grenade": {label = "Grenades", fits = "Ember / Hand Launcher", count = 8,
		icon = preload("res://content/ammo/grenade.svg")},
	&"fuel": {label = "Fuel", fits = "Flamethrower", count = 100,
		icon = preload("res://content/ammo/fuel.svg")},
	&"bolt": {label = "Crossbow bolts", fits = "Crossbow", count = 10,
		icon = preload("res://content/ammo/bolt.svg")},
}
const REACH := Vector2(41, 25)
var kind: StringName
var count: int
var _age := 0.0


static func roll(rng: RandomNumberGenerator, chance: float, equipped: Array) -> StringName:
	if rng.randf() >= chance:
		return &""
	# Favour usable ammunition, but allow finding a supply before its gun.
	var matches: Array[StringName] = []
	for gun: StringName in equipped:
		if GUNS.AMMO_TYPE.has(gun):
			matches.append(GUNS.AMMO_TYPE[gun])
	if not matches.is_empty() and rng.randf() < 0.75:
		return matches[rng.randi_range(0, matches.size() - 1)]
	return TYPES.keys()[rng.randi_range(0, TYPES.size() - 1)]


func drop(id: StringName, point: Vector2, minimum := 0) -> void:
	kind = id
	count = maxi(minimum, TYPES[kind].count)
	position = point
	_age = 0.0
	reset_physics_interpolation()
	show()
	queue_redraw()


func advance(delta: float, player: Vector2, can_collect: bool) -> bool:
	_age += delta
	if can_collect and ((player - position) / REACH).length_squared() <= 1.0:
		hide()
		return true
	queue_redraw()
	return false


func _draw() -> void:
	var t := minf(1.0, _age / 0.4)
	var height := 17.0 + 46.0 * (1.0 - t * t) + 14.0 * sin(PI * t) + 2.0 * sin(4 * _age)
	var glow := Color("54e8ff") if kind == &"battery" else Color("ffb944")
	draw_set_transform(Vector2(0, 2), 0, Vector2(1, 0.23))
	draw_circle(Vector2.ZERO, 23.0, Color("100c18aa"), true, -1.0, true)
	draw_set_transform(Vector2(0, -height), (t - 1.0) * 2.2)
	for i in range(5, 0, -1):
		draw_circle(Vector2.ZERO, 10.0 + 3.0 * i, Color(glow, 0.07), true, -1.0, true)
	draw_texture_rect(TYPES[kind].icon, Rect2(-18, -18, 36, 36), false)
	var shine := maxf(0.0, sin(5.0 * _age)) * 5.0
	if shine > 0.0:
		var p := Vector2(-12, -12)
		draw_line(p - Vector2.RIGHT * shine, p + Vector2.RIGHT * shine, glow, 1.5, true)
		draw_line(p - Vector2.UP * shine, p + Vector2.UP * shine, Color.WHITE, 1.5, true)
