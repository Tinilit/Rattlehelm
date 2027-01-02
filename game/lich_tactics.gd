extends Node2D
## One raven lich per street. Reconsider the far bank as the party moves,
## but commit to a retreat until there's enough space to cast again.
const Magic := preload("res://game/lich_magic.gd")
const GROUND := GuardWalkableArea.GROUND_PROJECTION
const THREAT := 290.0
const SAFE := 405.0
const CHANNEL := 1.25
const FIRST_RITUAL := 5.0
const NEXT_RITUAL := 12.0
var _fleeing := false
var _search := 0.0
var _cover := Vector2.INF
var _ritual_delay := FIRST_RITUAL
var _ritual := &""
var _chant := 0.0
var _gem: Vector2
var _target: Vector2
var _caster


func _init() -> void:
	hide()
	z_index = 1


func reset() -> void:
	interrupt()
	_fleeing = false
	_search = 0.0
	_cover = Vector2.INF
	_ritual_delay = FIRST_RITUAL


func interrupt() -> void:
	if _ritual.is_empty():
		return
	_caster = null
	_ritual = &""
	_chant = 0.0
	_ritual_delay = 2.0
	hide()


func _bank(arena, origin: Vector2, hero: Vector2) -> Vector2:
	var best := INF
	var result := Vector2.INF
	for pit: Rect2 in arena._rift.banks():
		var east := hero.x < pit.get_center().x
		var bank := pit.end.x + 77.0 if east else pit.position.x - 77.0
		var edge := pit.position.x if east else pit.end.x
		# A hero already on this side of the pit can't be screened by it.
		if (hero.x > edge if east else hero.x < edge):
			continue
		var lane := clampf(hero.y, pit.position.y + 8.0, pit.end.y - 8.0)
		for y: float in [lane, pit.get_center().y]:
			var perch := Vector2(bank, y)
			var reach := ((perch - hero) / GROUND).length()
			if reach < THREAT or reach > Magic.CAST_RANGE - 8 or arena._blocked(perch):
				continue
			var travel := ((perch - origin) / GROUND).length()
			var cost := travel + absf(reach - SAFE)
			if cost < best:
				best = cost
				result = perch
	return result


func intent(arena, enemy, hero, delta: float) -> Vector2:
	var origin: Vector2 = enemy.rig.position
	var target: Vector2 = hero.rig.position
	var offset := origin - target
	var distance := (offset / GROUND).length()
	if distance < Magic.CAST_RANGE + 90:
		_ritual_delay -= delta
	_search -= delta
	if _search <= 0.0:
		_search = 0.3
		_cover = _bank(arena, origin, target)
	enemy.mana = roundi(enemy.mana_max * (1.0 - enemy.cooldown / Magic.RECHARGE))
	if distance < THREAT:
		_fleeing = true
	elif distance >= SAFE:
		_fleeing = false
	if distance < 145.0:
		interrupt()
		if enemy.hex.elapsed < Magic.LOCK:
			enemy.hex.interrupt(enemy.rig)
	if enemy.hex.elapsed < Magic.LOCK:
		enemy.motion.aim_at(hero.rig.global_position)
	if _ritual.is_empty() and enemy.hex.elapsed == 0.0:
		var has_cover := _cover.is_finite()
		var to_bank := has_cover and origin.distance_to(_cover) > 22.0
		if _fleeing and has_cover and not to_bank:
			_fleeing = false
		if _fleeing:
			var axis: Vector2
			if to_bank and (_cover - origin).dot(offset) > 0:
				axis = arena._pursue(enemy, _cover)
			else:
				axis = arena._escape_axis(enemy, offset, 1 if offset.x >= 0.0 else -1)
			if not axis.is_zero_approx():
				enemy.intent = &"flee"
				enemy.motion.aim_at(enemy.rig.global_position + axis * 100)
				return axis
		if distance > Magic.CAST_RANGE:
			enemy.intent = &"approach"
			return arena._pursue(enemy, _cover if has_cover else target)
		if enemy.cooldown > 0.0:
			if to_bank and enemy.cooldown < Magic.RECHARGE - 0.3:
				enemy.intent = &"cover"
				return arena._pursue(enemy, _cover)
			enemy.intent = &"recover"
			return Vector2.ZERO
		if _ritual_delay <= 0.0:
			if arena._rift.can_rekindle():
				_ritual = &"rekindle"
			elif arena._rift.can_open():
				_ritual = &"open_rift"
	if not _ritual.is_empty():
		enemy.intent = _ritual
		_caster = enemy
		_target = target
		_chant += delta
		enemy.rig.undead.cast_weight = smoothstep(0.0, CHANNEL, _chant)
		_gem = to_local(enemy.rig.undead.spell_origin())
		show()
		queue_redraw()
		return Vector2.ZERO
	enemy.intent = &"hex"
	if enemy.hex.charge(enemy.rig, hero.rig, delta):
		enemy.mana = 0
		enemy.cooldown = Magic.RECHARGE
	return Vector2.ZERO


# Replace the floor only after the last actor has finished its move.
func release(arena) -> void:
	if _chant < CHANNEL:
		return
	var lich = _caster
	var create := _ritual == &"open_rift"
	interrupt()
	if lich.health <= 0 or lich.stun > 0 or lich.dispersed or not arena._party_alive():
		return
	if arena._rift.cast(arena, create, lich.rig.position, _target):
		_ritual_delay = NEXT_RITUAL
		_search = 0.0
		lich.cooldown = Magic.RECHARGE
		lich.mana = 0


func _draw() -> void:
	var t := clampf(_chant / CHANNEL, 0.0, 1.0)
	var size := Vector2.ONE * (20.0 + 26.0 * t)
	draw_texture_rect(Magic.HALO, Rect2(_gem - size, size * 2.0), false, Color(Magic.GREEN, 0.86))
	for i in 16:
		var f := fposmod(t * 1.7 + i / 16.0, 1.0)
		var arc := f * TAU * 1.3 + i * PI
		var p := _gem + Vector2(cos(arc) * f * 20.0, 110.0 * f)
		draw_line(p, p + Vector2(-sin(arc) * 3.0, 7), Color(Magic.GREEN, 1.0 - f), 2.4, true)
		draw_circle(p, 1.6, Color(Magic.CORE, 1.0 - f), true, -1, true)
