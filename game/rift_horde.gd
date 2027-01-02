extends RefCounted
## One active opening at a time, shared between all players. The light
## burns until the last pair of boots is on the bank.

const Mist := preload("res://game/rift_mist.gd")
const Street := preload("res://game/depth_room.gd")
const RANGE := 485.0
const STEP_OUT := 50.0
const INTERVALS := [0.45, 1.05, 0.42, 0.55, 1.1, 0.45, 1.0, 0.42, 0.55]
const REINFORCEMENTS := 10
const MAX_ACTIVE := 15
var rows: Array[Rect2] = []
var count := 0
var mist: Mist
var started := false
var released := 0
var landed := 0
var _clock := 0.0
var _first := 0
var _left := 0.0
var _right := 0.0
var _street: Street
var _banks: Array[Rect2] = []
var _original_size := 0
var _opened := false
var _rekindled := false


func select(street: Street, pits: Array[Rect2]) -> void:
	rows.clear()
	_banks.clear()
	_street = street
	_original_size = pits.size()
	_opened = false
	_rekindled = false
	count = 0
	released = 0
	landed = 0
	started = false
	_index_banks(pits)
	if street == null or street.rift_size == 0 or pits.size() < 3:
		return
	count = street.rift_size
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(street.room_seed, 931))
	_focus(pits, rng.randi_range(0, pits.size() - 1))
	_first = rng.randi_range(0, rows.size() - 1)


func _index_banks(pits: Array[Rect2]) -> void:
	for i in pits.size():
		if i > 0 and _joined(pits[i - 1], pits[i]):
			_banks[-1] = _banks[-1].merge(pits[i])
		else:
			_banks.append(pits[i])


func _focus(pits: Array[Rect2], first: int) -> void:
	rows.clear()
	_first = 0
	while first > 0 and _joined(pits[first - 1], pits[first]):
		first -= 1
	_left = INF
	_right = -INF
	for i in range(first, pits.size()):
		if not rows.is_empty() and not _joined(rows[-1], pits[i]):
			break
		rows.append(pits[i])
		_left = minf(_left, pits[i].position.x)
		_right = maxf(_right, pits[i].end.x)


static func _joined(a: Rect2, b: Rect2) -> bool:
	return is_equal_approx(a.end.y, b.position.y) and a.position.x < b.end.x and a.end.x > b.position.x


func banks() -> Array[Rect2]:
	return _banks


# Lifetime objectives can increase twice without tripling the live rig pool.
# A full room simply meters the next climber out after a kill.
func capacity() -> int:
	return mini(count, MAX_ACTIVE)


func can_open() -> bool:
	return _street != null and _street.cemetery and _street.number >= 3 and not _opened and landed == count


func can_rekindle() -> bool:
	return _street != null and _street.cemetery and _street.number >= 3 and not _rekindled \
		and not _banks.is_empty() and (not started or landed == count)


func cast(arena, create: bool, caster: Vector2, target: Vector2) -> bool:
	if create:
		if not can_open():
			return false
		var feet := PackedVector2Array([caster, target])
		for hero in arena._party:
			feet.append(hero.rig.position)
			if hero.motion.descent.safe.is_finite():
				feet.append(hero.motion.descent.safe)
		for enemy in arena._enemies:
			if not enemy.dispersed:
				feet.append(enemy.rig.position)
		var gap := Street.Chasm.conjure(_street, caster, target, feet, arena._obstacles)
		if gap.is_empty():
			return false
		_opened = true
		_street.pits.append_array(gap)
		_focus(gap, 0)
		_index_banks(gap)
		_refresh_floor(arena)
		for bank in [rows[0], rows[-1]]:
			arena.feedback.emit(&"stone", arena.get_parent().to_global(bank.get_center()), Vector2.UP)
	else:
		if not can_rekindle():
			return false
		_rekindled = true
		# On the third street the pits have no natural wave. Light the
		# nearest one. Otherwise reignite the existing glowing shaft.
		if rows.is_empty():
			var closest := 0
			var best := INF
			for i in _street.pits.size():
				var distance := caster.distance_squared_to(_street.pits[i].get_center())
				if distance < best:
					best = distance
					closest = i
			_focus(_street.pits, closest)
	count += REINFORCEMENTS
	arena._total += REINFORCEMENTS
	arena._cleared = false
	started = true
	_clock = 0.4
	_light(arena.get_parent().get_node(^"WatchCrypt"))
	mist.erupt()
	return true


func _refresh_floor(arena) -> void:
	arena._set_floor(_street.bounds, _street.pits)
	arena.set_obstacles(arena._obstacles)
	arena.terrain_changed.emit()


func restore(arena) -> void:
	if not _opened and not _rekindled:
		return
	if _opened:
		_street.pits.resize(_original_size)
		_refresh_floor(arena)
	select(_street, _street.pits)


func approach(point: Vector2) -> Vector2:
	var west := point.x < (_left + _right) * 0.5
	var x := _left - 86.0 if west else _right + 86.0
	return Vector2(x, rows[rows.size() / 2].get_center().y)


func reset(backdrop: Node) -> void:
	started = false
	released = 0
	landed = 0
	_clock = 0.26
	_light(backdrop)


func _light(backdrop: Node) -> void:
	if mist == null:
		mist = Mist.new()
		backdrop.add_child(mist)
	mist.setup(rows)


func hide() -> void:
	if mist != null:
		mist.hide()


func advance(delta: float, party: Array) -> bool:
	mist.advance(delta, landed < count)
	if released >= count:
		return false
	if not started:
		for hero in party:
			var x: float = hero.rig.position.x
			if hero.health > 0 and not hero.motion.descent.active and x >= _left - RANGE and x <= _right + RANGE:
				started = true
				break
	if started:
		_clock -= delta
	return started and _clock <= 0.0


func choose_edge(occupied: Callable) -> Vector3:
	# Alternate banks and stagger rows. Allow a crowded landing only as a
	# last resort so camping at the rim cannot stall the wave indefinitely.
	var edge := Vector3.ZERO
	for i in rows.size() * 2:
		var row := rows[(_first + released / 2 + i / 2 + (released % 2) * 2) % rows.size()]
		var sign_x := -1 if (released + i) % 2 == 0 else 1
		var lip := Vector2(row.position.x if sign_x < 0 else row.end.x, row.get_center().y)
		edge = Vector3(lip.x, lip.y, sign_x)
		if not occupied.call(lip + Vector2(sign_x * STEP_OUT, 0)):
			break
	return edge


func release() -> void:
	var step := released % REINFORCEMENTS
	_clock = INTERVALS[step] if step < INTERVALS.size() else 1.25
	released += 1
