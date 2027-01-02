extends Node2D
## Room-owned flames outlive a fallen caster. Only the impact hits at once.
const Combat := preload("res://game/combat_contact.gd")
const FLAME := preload("res://content/effects/oil-flame.svg")
const HALO := preload("res://actors/demon/art/aura.png")
const PROJECTION := Vector2(1.0, 0.58)
const BURST_RADIUS := 74.0
const BURST_DAMAGE := 14
const FIRE_RADIUS := 112.0
const BURN_DAMAGE := 3
const LIFE := 5.0
const PULSE := 0.5

class Pool:
	var center: Vector2
	var age := 0.0

var _pools: Array[Pool] = []
var _clock := 0.0


func _init() -> void:
	z_index = -1
	hide()
	# Remap the oil flame's red rim to emerald and its molten core to lime.
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = """
shader_type canvas_item;
void fragment() {
	COLOR.rgb = vec3(COLOR.g * COLOR.g, mix(COLOR.r, COLOR.g, 0.14), 0.4 * COLOR.r + 0.54 * COLOR.b);
	COLOR.a *= 0.92 * (1.0 - smoothstep(0.67, 1.0, UV.y));
}
"""
	material = paint


func clear() -> void:
	_pools.clear()
	_clock = 0.0
	hide()


func ignite(arena, impact: Vector2, world_feet: Vector2) -> void:
	if not arena._party_alive():
		return
	var center := to_local(world_feet)
	if not arena._inside_any(center, arena._pits):
		var pool := Pool.new()
		pool.center = center
		_pools.append(pool)
		show()
		queue_redraw()
	arena.feedback.emit(&"fire", impact, Vector2.UP)
	_damage(arena, center, true, {})


func advance(delta: float, arena) -> void:
	if _pools.is_empty():
		return
	_clock += delta
	for pool in _pools:
		pool.age += delta
	# All pools tick together. Standing in their overlap burns once,
	# while two independent bolt impacts can still hit the same fighter.
	while _clock >= PULSE:
		_clock -= PULSE
		var struck := {}
		for pool in _pools:
			var age := pool.age - _clock
			if age >= PULSE and age < LIFE:
				_damage(arena, pool.center, false, struck)
				if _pools.is_empty(): # Party wipe during the damage callback.
					return
	while not _pools.is_empty() and _pools.front().age >= LIFE:
		_pools.pop_front()
	if _pools.is_empty():
		clear()
	queue_redraw()


func _contact(actor, center: Vector2, burst: bool, struck: Dictionary) -> Vector2:
	if actor.health <= 0 or actor.motion.descent.active or struck.has(actor):
		return Vector2.ZERO
	if not burst and actor.motion.visual_height() > 38.0:
		return Vector2.ZERO
	var offset: Vector2 = actor.rig.position - center
	var radius := BURST_RADIUS if burst else FIRE_RADIUS
	if (offset / PROJECTION).length_squared() > radius * radius:
		return Vector2.ZERO
	struck[actor] = true
	return Vector2.UP if offset.is_zero_approx() else offset.normalized()


func _damage(arena, center: Vector2, burst: bool, struck: Dictionary) -> void:
	var power := BURST_DAMAGE if burst else BURN_DAMAGE
	for index in arena._enemies.size():
		var enemy = arena._enemies[index]
		if enemy.climb != null or arena._reserved.has(index) or arena.knight_antimagic(index):
			continue
		var direction := _contact(enemy, center, burst, struck)
		if not direction.is_zero_approx():
			arena._hit(index, &"hit_reaction", direction, power, 0.0, enemy.rig.get_part(&"torso").global_position)
	var damage := maxi(1, roundi(power * arena.damage_multiplier))
	for hero in arena._party:
		var direction := _contact(hero, center, burst, struck)
		if direction.is_zero_approx():
			continue
		var hit := Combat.apply_damage(hero.motion, hero.health, &"hit_reaction", direction, damage,
			0.0, true, Combat.Guard.BYPASS)
		if not hit.is_empty():
			arena._damage_hero(hero, &"hit_reaction", direction, hit, hero.rig.get_part(&"torso").global_position)


func _draw() -> void:
	for pool in _pools:
		var fade := smoothstep(0.0, 0.16, pool.age) * (1.0 - smoothstep(LIFE - 0.55, LIFE, pool.age))
		var size := PROJECTION * FIRE_RADIUS * 1.4
		draw_texture_rect(HALO, Rect2(pool.center - size, size * 2), false, Color(1, 0.4, 0.04, 0.9 * fade))
		for i in 23:
			var phase := pool.age * 11.0 + i * 3.7
			var offset := Vector2.from_angle(i * 2.4) * PROJECTION * sqrt(i / 23.0) * (FIRE_RADIUS - 9.0)
			var height := (75.0 - (i % 5) * 9.0) * (1.0 + 0.28 * sin(phase)) * fade
			var width := (49.0 + 10.0 * cos(phase * 0.69)) * fade
			draw_set_transform(pool.center + offset, 0.19 * sin(phase * 0.62), Vector2(-1 if i % 2 else 1, 1))
			draw_texture_rect(FLAME, Rect2(-width * 0.5, 6.0 - height, width, height), false)
			var spark := fposmod(phase * 0.12, 1.0)
			var tip := Vector2(sin(i) * 10.0, -height * 0.65 - 48.0 * spark)
			draw_line(tip, tip + Vector2(1, -6), Color(1, 0.87, 0.15, fade * sin(PI * spark)), 2, true)
		draw_set_transform(Vector2.ZERO)
