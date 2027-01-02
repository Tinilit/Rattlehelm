extends RefCounted
## The host reserves one patient per helper. Time is the helper's actual
## animation clock, so pauses, interruptions and packet repeats cannot
## shorten a rescue or award it twice.
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const REACH := Vector2(126, 70)

var _party
var _yard
var _pairs: Dictionary[int, int] = {}
var _settled: Dictionary[int, bool] = {}


func _init(party) -> void:
	_party = party
	_yard = party.yard


func _player(slot: int) -> Dictionary:
	return _party._host if slot == 1 else _party.guests.get(slot, {})


func _alive(slot: int) -> bool:
	return _yard._health.player > 0 if slot == 1 else _party.guests[slot].health > 0


func _can_help(patient: Dictionary) -> bool:
	return not patient.is_empty() and not _alive(patient.slot) and not patient.motion.descent.active \
		and patient.motion.combat_state() == &"dead"


func interrupt(helper: int) -> void:
	if not _pairs.has(helper):
		return
	Motion.REVIVE.layers(_player(helper).rig, _player(_pairs[helper]).rig, false)
	_player(helper).motion.end_revive()
	_pairs.erase(helper)


func leave(slot: int) -> void:
	for helper in _pairs.keys():
		if helper == slot or _pairs[helper] == slot:
			interrupt(helper)
	_settled.erase(slot)


func clear() -> void:
	for helper in _pairs.keys():
		interrupt(helper)
	_settled.clear()


func target(helper: int, nearby := true) -> int:
	if not _yard._player_down() or _pairs.has(helper) or not _alive(helper):
		return 0
	var rig: EmberGuard = _player(helper).rig
	var best := 1.0 if nearby else INF
	var slot := 0
	for id in range(1, 5):
		var patient := _player(id)
		if id == helper or not _can_help(patient) or _pairs.find_key(id) != null:
			continue
		var cost: float = ((patient.rig.position - rig.position) / REACH).length_squared()
		if cost <= best:
			slot = id
			best = cost
	return slot


func hint(helper: int) -> String:
	var id := target(helper)
	return "Revive P%d · 3s" % id if id else ""


func progress(patient: int) -> float:
	var helper = _pairs.find_key(patient)
	return _player(helper).motion.revive_progress() if helper != null else 0.0


func _ground() -> GuardWalkableArea:
	var solids: Array[Rect2] = _yard._room_obstacles() if _yard._in_crypt else _yard._yard_obstacles()
	if _yard._in_crypt:
		solids.append_array(_yard._stage.plan.pits)
		if _yard.boss_chest.landed():
			solids.append(_yard.global_transform.affine_inverse() * _yard.boss_chest.footprint())
	return GuardWalkableArea.new(_yard._floor.world_rect(), solids, _yard.FOOTPRINT_HALF_EXTENT)


func begin(helper: int) -> bool:
	var id := target(helper)
	if not id:
		return false
	var source := _player(helper)
	var rig: EmberGuard = source.rig
	var motion: Motion = source.motion
	var patient: EmberGuard = _player(id).rig
	var breath := randf() < 0.5
	var torso := patient.get_part(&"torso")
	var contact := patient.breath_origin() if breath else torso.to_global(torso.get_rect().get_center()) + Vector2.UP * 14.0
	var reach := Motion.REVIVE.LIPS if breath else Motion.REVIVE.PALMS
	# Prefer a clear approach, choosing the other side of the body if
	# the ideal knee placement would cross an obstacle or the pit rim.
	var ground := _ground()
	var score := INF
	var facing := 1
	var stride := Vector2.ZERO
	for side in [-1, 1]:
		var goal: Vector2 = _yard.to_local(contact) - reach * Vector2(side, 1) * rig.transform.x.length()
		var step := (goal - rig.position).limit_length(112.0)
		var end := ground.move(rig.position, step)
		var cost := end.distance_to(goal) * 3.0 + end.distance_to(rig.position)
		if cost < score:
			score = cost
			facing = side
			stride = end - rig.position
	if not motion.begin_revive(facing, contact, stride, breath):
		return false
	Motion.REVIVE.layers(rig, patient, true, breath)
	_party.doors.ready.erase(helper)
	if helper == 1:
		_yard._release_inputs(false)
	else:
		_party.reset_input(source)
	_pairs[helper] = id
	return true


# Reuse the regular path finder, including ledge jumps. Let the Auto
# guard finish close threats before committing to an exposed recovery.
func auto_goal(helper: int, foes: Dictionary) -> Vector2:
	var id := target(helper, false)
	if not id:
		return Vector2.INF
	var actor := _player(helper)
	var body: Vector2 = _player(id).rig.position
	var feet: Vector2 = actor.rig.position
	for point: Vector2 in foes.values():
		if minf(feet.distance_to(point), body.distance_to(point)) < 190.0:
			return Vector2.INF
	return body


func advance() -> void:
	# A body that fell on a deck, through a pit or under newly placed
	# scenery must be reachable from the floor before it can be helped.
	for id in range(1, 5):
		var patient := _player(id)
		if _settled.has(id) or not _can_help(patient):
			continue
		var rig: EmberGuard = patient.rig
		var safe := _ground().move(rig.position, Vector2.ZERO)
		if safe != rig.position or patient.motion.visual_height() > 0:
			rig.position = safe
			patient.motion.reset(patient.motion.facing(), true)
			rig.reset_physics_interpolation()
		_settled[id] = true
	for helper in _pairs.keys():
		var id := _pairs[helper]
		var source := _player(helper)
		var patient := _player(id)
		var motion: Motion = source.motion
		if not _alive(helper) or motion.combat_state() != &"revive" or not _can_help(patient) \
				or motion.descent.active or source.rig.position.distance_to(patient.rig.position) > 235.0:
			interrupt(helper)
			continue
		if motion.revive_progress() < 1.0:
			continue
		interrupt(helper)
		_settled.erase(id)
		var hp := roundi(_yard.MAX_HEALTH / 3.0)
		if id == 1:
			_yard._release_inputs(false)
			_yard._health.player = hp
			_yard._encounter.update_player_health(hp)
		else:
			_party.reset_input(patient)
			patient.health = hp
		patient.motion.rise_after_revive()
