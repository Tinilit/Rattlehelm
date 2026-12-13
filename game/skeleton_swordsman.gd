class_name SkeletonSwordsman
extends RefCounted
## Per-enemy movement and attack requests. The room owns attack slots and impacts.

const SKIN := preload("res://actors/skeleton_swordsman/skeleton_skin.gd")
const STRIKE_REACH := 77.0
const COMFORT_REACH := 63.0
const MIN_REACH := 42.0
const STRIKE_LANE := 19.0
const JUMP_CLEARANCE := 29.0
const TRAILING_LANES := [-13.0, 0.0, 13.0]
const REACTIONS: Array[StringName] = [&"hit_reaction", &"stagger", &"ground_knockback", &"stumbling_back", &"airborne_knockback"]

var state := &"idle"

var _slot: int
var _detect_time: float
var _cooldown: float
var _last_attack := -1
var _swings := 0
var _alert := false


func _init(slot_index: int = 0) -> void:
	_slot = posmod(slot_index, TRAILING_LANES.size())
	reset()


static func skin(rig: EmberGuard, outfit: StringName = SKIN.DEFAULT_OUTFIT) -> bool:
	return SKIN.apply(rig, outfit)


static func variant_for_slot(slot_index: int) -> StringName:
	return SKIN.ROOM_OUTFITS[posmod(slot_index, SKIN.ROOM_OUTFITS.size())]


func reset() -> void:
	state = &"idle"
	_detect_time = 0.10 + float(_slot) * 0.11
	_cooldown = float(_slot) * 0.20
	_last_attack = -1
	_swings = 0
	_alert = false


func intent(delta: float, target_offset: Vector2, motion_snapshot: Dictionary,
		target_height: float, may_strike: bool, separation: Vector2 = Vector2.ZERO) -> Dictionary:
	if not is_finite(delta) or delta <= 0.0:
		return _order(state)
	var motion_state: StringName = motion_snapshot.get(&"state", &"idle")
	if motion_state in [&"dying", &"dead"]:
		return _order(&"death")
	if motion_state in [&"knockdown", &"grounded", &"get_up"]:
		_cooldown = maxf(_cooldown, 0.22)
		return _order(&"get_up" if motion_state == &"get_up" else &"knockdown")
	if motion_state in REACTIONS:
		_cooldown = maxf(_cooldown, 0.22)
		return _order(&"damage_reaction")
	if motion_state == &"attack":
		var serial: int = motion_snapshot.get(&"attack_id", 0)
		if serial != _last_attack:
			_last_attack = serial
			_swings += 1
			_cooldown = 0.48 + float(_slot) * 0.14
		return _order(&"attack")
	if not target_offset.is_finite() or not is_finite(target_height):
		return _order(&"idle")

	var facing: int = motion_snapshot.get(&"facing", 1)
	if absf(target_offset.x) > 2.0:
		facing = 1 if target_offset.x > 0.0 else -1
	if not _alert:
		_detect_time -= delta
		_alert = _detect_time <= 0.0
		return _order(&"detect_player", Vector2.ZERO, false, facing)

	_cooldown = maxf(0.0, _cooldown - delta)
	var repel := separation.limit_length(0.80) if separation.is_finite() else Vector2.ZERO
	var horizontal := absf(target_offset.x)
	var lane := absf(target_offset.y)
	var approach := Vector2(target_offset.x - float(facing) * COMFORT_REACH, target_offset.y)
	if horizontal > STRIKE_REACH or lane > STRIKE_LANE * 1.45:
		var running := horizontal > 150.0 or lane > 95.0
		return _order(&"approach", approach.normalized() + repel, running, facing)
	if lane > STRIKE_LANE or horizontal < MIN_REACH:
		return _order(&"align", approach.normalized() + repel, false, facing)
	if _cooldown > 0.0:
		return _order(&"recovery", Vector2.ZERO, false, facing)
	if may_strike and target_height <= JUMP_CLEARANCE and repel.length_squared() < 0.36:
		var swing := &"overhead" if (_swings + _slot) % 3 == 2 and horizontal <= 65.0 else &"horizontal"
		return _order(&"attack", Vector2.ZERO, false, facing, swing)

	# Staging lanes keep the other swordsmen moving around the active attacker.
	var staging := target_offset.y + float(TRAILING_LANES[_slot])
	var sidestep := Vector2(0.0, signf(staging) * 0.64) if absf(staging) > 3.0 else Vector2.ZERO
	return _order(&"reposition", sidestep + repel, false, facing)


func _order(next: StringName, axis: Vector2 = Vector2.ZERO, running: bool = false,
		facing: int = 0, attack: StringName = &"") -> Dictionary:
	state = next
	return {&"state": next, &"axis": axis.limit_length(), &"running": running,
		&"facing": facing, &"attack": attack}
