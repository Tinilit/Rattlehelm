extends Node2D
## A continuously painted jet. Damage and fuel are sampled by the gun clock.
const Jet := preload("res://game/fire_jet.gd")
const Sweep := preload("res://game/blade_sweep.gd")
const Guns := preload("res://actors/ember_guard/guard_firearms.gd")
const Spells := preload("res://game/spell_book.gd")
const LIFE := Guns.CADENCE[Guns.FLAMETHROWER] + 0.045
var origin := Vector2.ZERO
var axis := Vector2.RIGHT
var _remaining := 0.0
var _elapsed := 0.0


func _init() -> void:
	hide()


func pulse(source: Vector2, direction: Vector2) -> void:
	if not visible:
		_elapsed = 0.0
	origin = source
	axis = direction
	_remaining = LIFE
	show()
	queue_redraw()


func advance(delta: float, guard: EmberGuard) -> void:
	if not visible:
		return
	_elapsed += delta
	_remaining -= delta
	if _remaining <= 0.0 or guard.two_handed_item() != Guns.FLAMETHROWER:
		hide()
		return
	origin = guard.pistol_origin()
	axis = guard.pistol_direction()
	queue_redraw()


static func _level(_x: float) -> float:
	return 0.0


func _draw() -> void:
	var fade := smoothstep(0.0, 0.045, _remaining)
	if fade < 0.01:
		return
	draw_set_transform(to_local(origin), axis.angle(), Vector2(1, -1 if axis.x < 0 else 1))
	draw_texture_rect(Jet.AURA, Rect2(-18, -26, 52, 52), false, Color(1, .47, .08, fade))
	Jet.draw(self, Spells.FLAME_RANGE * fade, Spells.FLAME_RANGE, _elapsed, _level, 4.0)


# Sweep three progressively wider sections through the actual body, including
# the head and each leg. Each victim is reported at most once per pulse.
static func touches(rig: EmberGuard, source: Vector2, direction: Vector2, length: float) -> bool:
	var start := source
	for section in 3:
		var distance := length * (section + 1) / 3.0
		var radius := 5.0 + (distance - length / 6.0) * 0.125
		var end := source + direction * (distance - radius if section == 2 else distance)
		if is_finite(Sweep.spell_fraction(rig, start, end, radius, 0.0, 0.0, true)):
			return true
		start = end
	return false


static func covers(point: Vector2, radius: float, source: Vector2, direction: Vector2, length: float) -> bool:
	var delta := point - source
	var along := direction.dot(delta)
	return along >= -radius and along <= length + radius \
		and absf(direction.cross(delta)) <= radius + 5.0 + maxf(0.0, along) * 0.125
