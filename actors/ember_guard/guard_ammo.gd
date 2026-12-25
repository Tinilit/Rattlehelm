extends RefCounted
## One magazine and reserve per hand and weapon. Unequipping only hides the counts.

const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
var _counts := {&"near": GUNS.AMMUNITION.duplicate(), &"far": GUNS.AMMUNITION.duplicate()}


func snapshot(side: StringName, gun: StringName) -> Dictionary:
	if not GUNS.AMMUNITION.has(gun):
		return {}
	var count: Vector2i = _counts[side][gun]
	return {&"weapon": gun, &"loaded": count.x, &"capacity": GUNS.AMMUNITION[gun].x, &"reserve": count.y}


func loaded(side: StringName, gun: StringName) -> bool:
	return not GUNS.AMMUNITION.has(gun) or _counts[side][gun].x > 0


func consume(side: StringName, gun: StringName) -> bool:
	if not GUNS.AMMUNITION.has(gun):
		return gun == GUNS.TESLA
	var count: Vector2i = _counts[side][gun]
	if count.x == 0:
		return false
	_counts[side][gun] = count - Vector2i.RIGHT
	return true


func can_reload(side: StringName, gun: StringName) -> bool:
	if not GUNS.AMMUNITION.has(gun):
		return false
	var count: Vector2i = _counts[side][gun]
	return count.y > 0 and count.x < GUNS.AMMUNITION[gun].x


func refill(side: StringName, gun: StringName) -> void:
	var count: Vector2i = _counts[side][gun]
	var rounds := mini(count.y, GUNS.AMMUNITION[gun].x - count.x)
	_counts[side][gun] = count + Vector2i(rounds, -rounds)
