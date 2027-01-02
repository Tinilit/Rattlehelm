extends RefCounted
## Each player keeps their own magazines. The party has one loose ammo stack
## and one starter allowance per type, shared by all players and both hands.

signal reserves_changed

const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")

# Give the gun a virtual full magazine. Backpack stacks and actual rounds
# stay finite so trading and switching back to normal play remain reversible.
var unlimited := false
var _rig: EmberGuard
var _magazines: Dictionary[StringName, int] = {}
var _hands: Dictionary[StringName, StringName] = {}
var _copies: Dictionary[StringName, Dictionary] = {}
var _starter: Dictionary[StringName, int] = {}
var _reserves: Dictionary[StringName, int] = {}
var _owns_reserves := true


func _init(rig: EmberGuard) -> void:
	_rig = rig


func share_reserves(source) -> void:
	# Join before binding the guest's backpack. No player objects are retained.
	_starter = source._starter
	_reserves = source._reserves
	_owns_reserves = false


func reset(new_run := false) -> void:
	_magazines.clear()
	_hands.clear()
	_copies.clear()
	if _owns_reserves:
		if new_run:
			_starter.clear()
		# Keep the same dictionary across room restarts and party wipes.
		_reserves.assign(_starter)
	reserves_changed.emit()


func reserve(kind: StringName) -> int:
	return _reserves.get(kind, 0)


func collect(kind: StringName, amount: int) -> void:
	if amount > 0 and GUNS.AMMO_TYPE.values().has(kind):
		_reserves[kind] = reserve(kind) + amount
		reserves_changed.emit()


func take_reserve(kind: StringName, amount: int) -> bool:
	if amount <= 0 or reserve(kind) < amount:
		return false
	_reserves[kind] -= amount
	# Restarting a room must not recreate rounds already sold for gold.
	if _starter.has(kind):
		_starter[kind] = mini(_starter[kind], _reserves[kind])
	reserves_changed.emit()
	return true


func register_gun(gun: StringName) -> void:
	if not GUNS.AMMUNITION.has(gun):
		return
	var kind: StringName = GUNS.AMMO_TYPE[gun]
	if not _starter.has(kind):
		_starter[kind] = GUNS.AMMUNITION[gun].y
		collect(kind, _starter[kind])


func track_weapons(items: Array[Dictionary], worn: Dictionary) -> void:
	# Keep the last pairing when a gun is stowed, so resupply checks can
	# still see it. A second copy in the other preset has its own magazine.
	var main: Dictionary = items[worn.near] if worn.has(&"near") else {}
	var off: Dictionary = items[worn.far] if worn.has(&"far") else {}
	if main.get(&"firearm", false):
		var slot: StringName = main.get(&"magazine", main.id)
		_copies[main.id] = {near = slot, far = slot}
	if off.get(&"firearm", false):
		var slot: StringName = off.get(&"magazine", off.id)
		if off.id == main.get(&"id"):
			_copies[off.id].far = slot
		else:
			_copies[off.id] = {near = slot, far = slot}


func _magazine(side: StringName, gun: StringName) -> StringName:
	if _copies.has(gun):
		var slot: StringName = _copies[gun][side]
		if not _magazines.has(slot):
			_magazines[slot] = GUNS.AMMUNITION[gun].x
			register_gun(gun)
		return slot
	# Standalone rigs without a backpack can identify guns only by hand.
	# A single gun always uses the first slot. When the off-hand gun
	# becomes the only copy (or gains a partner), keep its own rounds.
	var paired := _rig.held_item(&"near") == gun and _rig.held_item(&"far") == gun
	var hands := &"both" if paired else side
	var before: StringName = _hands.get(gun, &"")
	if before != hands:
		if not _magazines.has(gun):
			_magazines[gun] = GUNS.AMMUNITION[gun].x
			register_gun(gun)
		if paired or before == &"both":
			var second := StringName("second_" + str(gun))
			if not _magazines.has(second):
				_magazines[second] = GUNS.AMMUNITION[gun].x
			if hands == &"far" or before == &"far":
				var first := _magazines[gun]
				_magazines[gun] = _magazines[second]
				_magazines[second] = first
		_hands[gun] = hands
	return StringName("second_" + str(gun)) if paired and side == &"far" else gun


func snapshot(side: StringName, gun: StringName) -> Dictionary:
	if not GUNS.AMMUNITION.has(gun):
		return {}
	var slot := _magazine(side, gun)
	var kind: StringName = GUNS.AMMO_TYPE[gun]
	var capacity: int = GUNS.AMMUNITION[gun].x
	return {&"weapon": gun, &"loaded": capacity if unlimited else _magazines[slot], &"capacity": capacity,
		&"type": kind, &"reserve": reserve(kind)}


func loaded(side: StringName, gun: StringName) -> bool:
	return GUNS.AMMUNITION.has(gun) and (unlimited or _magazines[_magazine(side, gun)] > 0)


# A resupply check must not register an unused weapon or grant starter ammo.
func depleted(gun: StringName) -> bool:
	if _copies.has(gun):
		var pair := _copies[gun]
		return not unlimited and _magazines.get(pair.near, 1) == 0 and _magazines.get(pair.far, 1) == 0 \
			and reserve(GUNS.AMMO_TYPE[gun]) < GUNS.shot_cost(gun)
	if unlimited or not _magazines.has(gun) or _magazines[gun] > 0:
		return false
	if _hands[gun] == &"both" and _magazines[StringName("second_" + str(gun))] > 0:
		return false
	return reserve(GUNS.AMMO_TYPE[gun]) < GUNS.shot_cost(gun)


func consume(side: StringName, gun: StringName) -> bool:
	if not GUNS.AMMUNITION.has(gun):
		return false
	if unlimited:
		return true
	var slot := _magazine(side, gun)
	if _magazines[slot] == 0:
		return false
	_magazines[slot] -= 1
	return true


func can_reload(side: StringName, gun: StringName) -> bool:
	if unlimited or not GUNS.AMMUNITION.has(gun):
		return false
	var slot := _magazine(side, gun)
	return _magazines[slot] < GUNS.AMMUNITION[gun].x and reserve(GUNS.AMMO_TYPE[gun]) >= GUNS.shot_cost(gun)


func refill(side: StringName, gun: StringName) -> void:
	if not can_reload(side, gun):
		return
	var slot := _magazine(side, gun)
	var kind: StringName = GUNS.AMMO_TYPE[gun]
	var cost := GUNS.shot_cost(gun)
	# A competing reload can finish first. Only transfer complete shots.
	@warning_ignore("integer_division")
	var rounds := mini(reserve(kind) / cost, GUNS.AMMUNITION[gun].x - _magazines[slot])
	_magazines[slot] += rounds
	_reserves[kind] -= rounds * cost
	reserves_changed.emit()
