extends RefCounted
## One connected opening, shared between all players. The light outlives
## the spawn clock: it burns until the last pair of boots is on the bank.

const Mist := preload("res://game/rift_mist.gd")
const COUNT := 10
const RANGE := 485.0
const STEP_OUT := 50.0
const INTERVALS := [0.45, 1.05, 0.42, 0.55, 1.1, 0.45, 1.0, 0.42, 0.55]
var rows: Array[Rect2] = []
var mist: Mist
var started := false
var released := 0
var landed := 0
var _clock := 0.0
var _first := 0
var _left := 0.0
var _right := 0.0


func select(street, pits: Array[Rect2]) -> void:
	rows.clear()
	if street == null or not street.cemetery or street.indoors or street.merchant_house or street.finale or pits.size() < 3:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(street.room_seed, 931))
	# Introduce the encounter on Raven Hill. Leave ordinary gaps elsewhere.
	if street.number > 1 and rng.randf() >= 0.55:
		return
	var first := rng.randi_range(0, pits.size() - 1)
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
	_first = rng.randi_range(0, rows.size() - 1)


static func _joined(a: Rect2, b: Rect2) -> bool:
	return is_equal_approx(a.end.y, b.position.y) and a.position.x < b.end.x and a.end.x > b.position.x


func approach(point: Vector2) -> Vector2:
	var west := point.x < (_left + _right) * 0.5
	var x := _left - 86.0 if west else _right + 86.0
	return Vector2(x, rows[rows.size() / 2].get_center().y)


func reset(backdrop: Node) -> void:
	started = false
	released = 0
	landed = 0
	_clock = 0.26
	if mist == null:
		mist = Mist.new()
		backdrop.add_child(mist)
	mist.setup(rows)


func hide() -> void:
	if mist != null:
		mist.hide()


func advance(delta: float, party: Array) -> bool:
	mist.advance(delta, landed < COUNT)
	if released == COUNT:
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
	if released < INTERVALS.size():
		_clock = INTERVALS[released]
	released += 1
