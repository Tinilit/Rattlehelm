extends RefCounted
## The catalogue describes all possible items. Only acquired copies and the
## current outfit are owned. The backpack displays the unequipped remainder.

const Ammo := preload("res://actors/ember_guard/guard_ammo.gd")
const Supply := preload("res://game/ammo_drop.gd")
const GRID := Vector2i(10, 6)
const HANDS := [&"near", &"far"]
const SLOTS := [&"helmet", &"armor", &"legs", &"near", &"far"]

var items: Array[Dictionary] = []
var worn: Dictionary = {}
var _actor: EmberGuard
var _ammo: Ammo


func bind(actor: EmberGuard, ammo: Ammo) -> void:
	_actor = actor
	_ammo = ammo
	_ammo.reserves_changed.connect(reconcile)
	for id in actor.held_item_ids():
		var info := actor.held_item_info(id)
		var width := 4 if info.two_handed else (3 if id == &"falchion" else 2)
		_add(&"weapon", id, info, Vector2i.ONE if info.shield else Vector2i(width, 1))
		if info.shield:
			items.back().stock = 1
	for id in actor.helmet_ids():
		_add(&"helmet", id, actor.helmet_info(id))
	for id in actor.leg_set_ids():
		_add(&"legs", id, actor.leg_set_info(id))
	for id in actor.armor_ids():
		_add(&"armor", id, actor.armor_info(id), Vector2i(2, 2))
	for id: StringName in Supply.TYPES:
		_add(&"ammo", id, Supply.TYPES[id])
	arrange()


func _add(slot: StringName, id: StringName, info: Dictionary, size := Vector2i.ONE) -> void:
	items.append(info.merged({slot = slot, id = id, size = size, stock = 0, available = 0,
		index = items.size(), cell = Vector2i(-1, -1)}))


func collect(id: StringName, kind: StringName = &"weapon") -> void:
	if kind == &"ammo":
		_ammo.collect(id, 1)
		return
	for item in items:
		if item.slot == kind and item.id == id:
			item.stock += 1
			reconcile()
			break


func roll_armor(rng: RandomNumberGenerator) -> Dictionary:
	var gear: Array[Dictionary] = []
	var missing: Array[Dictionary] = []
	for item in items:
		if item.slot in [&"armor", &"legs", &"helmet"] and item.id != &"ember_guard":
			gear.append(item)
			if item.stock == 0:
				missing.append(item)
	var pool := gear if missing.is_empty() else missing
	return pool[rng.randi_range(0, pool.size() - 1)]


func sync() -> void:
	worn.clear()
	var equipped := {
		&"near": _actor.held_item(&"near"), &"far": _actor.held_item(&"far"),
		&"armor": _actor.armor_id(), &"legs": _actor.equipped_leg_set(), &"helmet": _actor.helmet_id(),
	}
	for item in items:
		if item.slot == &"ammo":
			item.stock = _ammo.reserve(item.id)
			item.available = item.stock
			continue
		var equipped_count := 0
		for slot: StringName in SLOTS:
			var kind: StringName = &"weapon" if slot in HANDS else slot
			if item.slot == kind and item.id == equipped[slot]:
				worn[slot] = item.index
				equipped_count += 1
		# A loadout or Workshop choice grants only the pieces actually fitted.
		item.stock = maxi(item.stock, equipped_count)
		item.available = item.stock - equipped_count


# A quick swap can reuse either equipped weapon. Count each copy once,
# before changing hands: sync() also grants new Workshop selections.
func owns_weapons(main: StringName, off: StringName) -> bool:
	var has_main := main.is_empty()
	var has_off := off.is_empty()
	for item in items:
		if item.slot != &"weapon":
			continue
		if item.id == main:
			has_main = item.stock >= (2 if main == off else 1)
		if item.id == off:
			has_off = not item.shield and not item.two_handed and item.stock >= 1
		if has_main and has_off:
			return true
	return false


func can_equip(index: int, slot: StringName) -> bool:
	if index < 0 or index >= items.size():
		return false
	var item := items[index]
	if item.available < 1 or item.slot == &"ammo":
		return false
	if item.slot == &"weapon":
		return slot == &"near" or (slot == &"far" and not item.two_handed and not item.shield)
	return item.slot == slot


func equip(index: int, slot: StringName) -> bool:
	if not can_equip(index, slot):
		return false
	var id: StringName = items[index].id
	var changed := false
	match slot:
		&"near", &"far":
			if slot == &"far" and not _actor.two_handed_item().is_empty():
				_actor.equip_hand(&"near", &"")
			changed = _actor.equip_hand(slot, id)
		&"helmet": changed = _actor.equip_helmet(id)
		&"armor": changed = _actor.equip_armor(id)
		&"legs": changed = _actor.equip_leg_set(id)
	sync()
	return changed


func remove(slot: StringName) -> bool:
	if not worn.has(slot):
		return false
	if slot in HANDS:
		_actor.equip_hand(slot, &"")
	elif slot == &"helmet":
		_actor.equip_helmet(&"")
	else:
		# Torso and leg sprites always need an outfit.
		var base: StringName = _actor.armor_ids()[0] if slot == &"armor" else _actor.leg_set_ids()[0]
		for item in items:
			if item.slot == slot and item.id == base:
				return equip(item.index, slot)
		return false
	sync()
	return true


func swap_hands() -> bool:
	if not _actor.two_handed_item().is_empty() or EmberGuard.GRIP_ART.SHIELDS.has(_actor.held_item(&"near")):
		return false
	var main := _actor.held_item(&"near")
	_actor.equip_hand(&"near", _actor.held_item(&"far"))
	_actor.equip_hand(&"far", main)
	sync()
	return true


func item_at(cell: Vector2i) -> int:
	for item in items:
		if item.available > 0 and Rect2i(item.cell, item.size).has_point(cell):
			return item.index
	return -1


func fits(index: int, cell: Vector2i) -> bool:
	var destination := Rect2i(cell, items[index].size)
	if not Rect2i(Vector2i.ZERO, GRID).encloses(destination):
		return false
	for item in items:
		if item.index != index and item.available > 0 and item.cell.x >= 0 \
				and destination.intersects(Rect2i(item.cell, item.size)):
			return false
	return true


func move(index: int, cell: Vector2i) -> bool:
	if not fits(index, cell):
		return false
	items[index].cell = cell
	return true


func _place(index: int) -> bool:
	for y in GRID.y:
		for x in GRID.x:
			if move(index, Vector2i(x, y)):
				return true
	return false


func arrange() -> void:
	sync()
	for item in items:
		item.cell = Vector2i(-1, -1)
	# Fill larger rectangles first so small items do not fragment the grid.
	for category: StringName in [&"armor", &"weapon", &"helmet", &"legs", &"ammo"]:
		for item in items:
			if item.available and item.slot == category:
				_place(item.index)


func reconcile() -> void:
	# Preserve custom positions as gear returns from a slot or the Workshop.
	sync()
	for item in items:
		if item.available > 0 and not move(item.index, item.cell) and not _place(item.index):
			arrange()
			return
