extends RefCounted
## A player's view of the bag. All views share stock and grid positions.
## Each view reserves its character's worn gear and both weapon sets.

signal outfit_upgraded

const Ammo := preload("res://actors/ember_guard/guard_ammo.gd")
const Supply := preload("res://game/ammo_drop.gd")
const Recipes := preload("res://game/recipes.gd")
const Loot := preload("res://actors/ember_guard/guard_loot.gd")
const Combat := preload("res://game/combat_contact.gd")
const Spells := preload("res://game/spell_book.gd")
const Guns := Spells.GUNS
enum Grade { NONE, COMMON, FINE, RARE, EPIC }
const POTION := &"healing_potion"
const MANA_POTION := &"mana_potion"
const BOMB := &"bomb"
const MOLOTOV := &"molotov"
const HOLY_WATER := &"holy_water"
const HASTE_POTION := &"haste_potion"
const TITAN_POTION := &"titan_potion"
const QUICK_ACTIONS := [&"yard_quick_1", &"yard_quick_2", &"yard_quick_3", &"yard_quick_4"]
const QUICK_DEFAULTS: Array[StringName] = [POTION, MANA_POTION, BOMB, MOLOTOV]
const THROWABLES := [BOMB, MOLOTOV, HOLY_WATER]
const BUFF_POTIONS := [HASTE_POTION, TITAN_POTION]
const SHIELD_STATS := "+%d%% armor · +%d%% block" % [EmberGuard.SHIELD_ARMOR, EmberGuard.SHIELD_BLOCK]
const MANA_AMULET := EmberGuard.MANA_AMULET
const CONSUMABLES := {
	POTION: {label = "Healing potion",
		description = Recipes.ALL[POTION].description,
		icon = EmberGuard.DRINK.FLASKS[POTION]},
	MANA_POTION: {label = "Mana potion",
		description = Recipes.ALL[MANA_POTION].description,
		icon = EmberGuard.DRINK.FLASKS[MANA_POTION]},
	BOMB: {label = "Bomb", description = "Blast for up to 100 damage.",
		icon = preload("res://actors/ember_guard/art/props/bomb.svg")},
	MOLOTOV: {label = "Molotov", description = "Burn the ground for 5s.",
		icon = preload("res://actors/ember_guard/art/props/molotov.svg")},
	HOLY_WATER: {label = "Holy water", description = "Deal 120 damage to undead.",
		details = "Hit undead for 120 damage.\nBanish fallen undead.",
		icon = preload("res://actors/ember_guard/art/props/holy-water.svg")},
	HASTE_POTION: {label = "Haste potion", description = Recipes.ALL[HASTE_POTION].description,
		icon = EmberGuard.DRINK.FLASKS[HASTE_POTION]},
	TITAN_POTION: {label = "Titan potion", description = "2× melee, ½ damage for 30s.",
		icon = EmberGuard.DRINK.FLASKS[TITAN_POTION]},
}
const MATERIALS := {
	&"ingot": {label = "Iron ingot", value = 5, icon = preload("res://content/salvage/ingot.svg")},
	&"powder": {label = "Gunpowder", value = 3, icon = preload("res://content/salvage/powder.svg")},
	&"casings": {label = "Brass casings", value = 2, icon = preload("res://content/salvage/casings.svg")},
	&"sage": {label = "Sage", value = 2, icon = preload("res://content/salvage/sage.svg")},
	&"mint": {label = "Mint", value = 2, icon = preload("res://content/salvage/mint.svg")},
	&"yarrow": {label = "Yarrow", value = 3, icon = preload("res://content/salvage/yarrow.svg")},
	&"ruby": {label = "Ruby", value = 30, icon = preload("res://content/salvage/ruby.svg")},
	&"crystal": {label = "Crystal", value = 30, icon = preload("res://content/salvage/crystal.svg")},
}
const GRID := Vector2i(10, 6)
const HANDS := [&"near", &"far"]
const OUTFIT := [&"helmet", &"armor", &"legs"]
# Keep their catalog indices stable, but never grant any part of these
# parked sets, including when a workshop selection is synced to the bag.
const INACTIVE_ARMOR := [&"grove", &"frostfang"]
const BONE_CHANCE := 0.20
const SLOTS := [&"helmet", &"amulet", &"armor", &"legs", &"near", &"far"]
const BASE_OUTFIT := {
	&"armor": EmberGuard.ARMOR_EQUIPMENT.DEFAULT_ID,
	&"legs": EmberGuard.LEG_EQUIPMENT.DEFAULT_ID,
}

var items: Array[Dictionary] = []
var catalog_size := 0
var advanced_gear := false
var worn: Dictionary = {}
# The live hands and the inactive set each hold distinct physical copies.
var active_preset := 0
var _spare_hands: Dictionary = {}
# Quick use remembers a type, not an extra item or a specific grid cell.
var quick_slots: Array[StringName] = QUICK_DEFAULTS.duplicate()
var _stacks: Dictionary[StringName, Dictionary] = {}
var _products: Dictionary[StringName, Dictionary] = {}
var _actor: EmberGuard
var _ammo: Ammo
# Share only slot data, never references to the other actors or their menus.
var _loadouts: Dictionary[int, Dictionary] = {}
var _player := 1


func bind(actor: EmberGuard, ammo: Ammo, shared = null, player := 1) -> void:
	_actor = actor
	_ammo = ammo
	_player = player
	_ammo.reserves_changed.connect(reconcile)
	_actor.body_changed.connect(reconcile)
	if shared != null:
		_ammo.share_reserves(shared._ammo)
		_loadouts = shared._loadouts
		items = shared.items
		_stacks = shared._stacks
		_products = shared._products
		catalog_size = shared.catalog_size
	_loadouts[player] = {worn = worn, spare = _spare_hands, starter = -1}
	if shared != null:
		_grant_starter()
		reconcile()
		return
	for id in actor.held_item_ids():
		var info := actor.held_item_info(id)
		var width := 4 if info.two_handed else (3 if id == &"falchion" or id in EmberGuard.STAFFS else 2)
		_add(&"weapon", id, info, Vector2i.ONE if info.shield else Vector2i(width, 1))
	# Both bodies use the same catalogue, even for incompatible pieces.
	for id in EmberGuard.HELMET_EQUIPMENT.IDS:
		_add(&"helmet", id, actor.helmet_info(id))
	for id in EmberGuard.LEG_EQUIPMENT.IDS:
		_add(&"legs", id, actor.leg_set_info(id))
	for id in EmberGuard.ARMOR_EQUIPMENT.IDS:
		_add(&"armor", id, actor.armor_info(id), Vector2i(2, 2))
	_add(&"amulet", MANA_AMULET, {label = "Mana Amulet", description = "2× maximum mana",
		icon = preload("res://ui/mana-amulet.svg")})
	_add(&"amulet", EmberGuard.CRIT_MEDALLION, {label = "Critical Medallion", description = "25% critical hit chance",
		icon = preload("res://ui/crit-medallion.svg")})
	for id: StringName in CONSUMABLES:
		_add(&"consumable", id, CONSUMABLES[id])
	for id: StringName in Supply.TYPES:
		_add(&"ammo", id, Supply.TYPES[id])
	for id: StringName in MATERIALS:
		_add(&"resource", id, MATERIALS[id])
	catalog_size = items.size()
	arrange()


func _grant_starter() -> void:
	# A joining guest brings one dagger, even if a spare is already in the bag.
	var dagger := _obtain(&"weapon", &"dagger")
	dagger.stock = 1
	worn[&"near"] = dagger.index
	_loadouts[_player].starter = dagger.index


func shared_with_party() -> bool:
	return _loadouts.size() > 1


func leave_party() -> void:
	_ammo.reserves_changed.disconnect(reconcile)
	_actor.body_changed.disconnect(reconcile)
	var starter: int = _loadouts[_player].starter
	_loadouts.erase(_player)
	# All acquired gear is released. Retire the loaned dagger unless a
	# remaining player has it equipped. Never take a found dagger in its place.
	if starter >= 0:
		for other in _loadouts.values():
			if starter in other.worn.values() or starter in other.spare.values():
				return
		items[starter].stock = 0
		_forget_weapon(starter)


# The host resets the bag once before guests reserve their new starting kit.
func start_run() -> void:
	advanced_gear = false
	active_preset = 0
	_spare_hands.clear()
	quick_slots.assign(QUICK_DEFAULTS)
	worn.clear()
	if _player == 1:
		for kit in _loadouts.values():
			kit.worn.clear()
			kit.spare.clear()
			kit.starter = -1
		items.resize(catalog_size)
		for item in items:
			item.stock = 0
			item.cell = Vector2i(-1, -1)
	else:
		_grant_starter()
	_ammo.reset(true)


func _add(slot: StringName, id: StringName, info: Dictionary, size := Vector2i.ONE) -> void:
	var item := info.merged({slot = slot, id = id, size = size, stock = 0, available = 0,
		index = items.size(), cell = Vector2i(-1, -1)})
	item.grade = _grade(item)
	items.append(item)
	if slot in [&"consumable", &"resource", &"ammo", &"amulet"]:
		_stacks[id] = items.back()
	if Recipes.ALL.has(id):
		_products[id] = items.back()


# Single-stack goods share catalogue entries between the bag and recipe book.
func entry(id: StringName) -> Dictionary:
	return _stacks.get(id, {})


func item_count(id: StringName) -> int:
	return entry(id).get(&"available", 0)


# Product art always comes from the catalogue, even after a weapon copy is
# sold. Ownership includes loose stock and both of this player's sets.
func recipe_product(id: StringName) -> Dictionary:
	return _products.get(id, {})


func owned_count(id: StringName) -> int:
	if _stacks.has(id):
		var stack := _stacks[id]
		return stack.available + int(worn.get(&"amulet", -1) == stack.index)
	var count := 0
	for item in items:
		if item.slot == &"weapon" and item.id == id:
			count += int(_usable_weapon(item) or item.index in _spare_hands.values())
	return count


func _usable_weapon(item: Dictionary) -> bool:
	return item.available > 0 or worn.get(&"near", -1) == item.index or worn.get(&"far", -1) == item.index


static func quick_key(event: InputEvent) -> int:
	if event is InputEventKey or event is InputEventAction:
		for i in QUICK_ACTIONS.size():
			if event.is_action_pressed(QUICK_ACTIONS[i]):
				return i
	return -1


func select_consumable(index: int, slot := 0) -> bool:
	if slot < 0 or slot >= quick_slots.size():
		return false
	if index == -1:
		quick_slots[slot] = &""
		return true
	if index < 0 or index >= items.size():
		return false
	var item := items[index]
	if item.slot != &"consumable" or item.available < 1:
		return false
	# Moving an assigned type swaps the two shortcuts. Stock is never moved.
	var previous := quick_slots.find(item.id)
	if previous >= 0:
		quick_slots[previous] = quick_slots[slot]
	quick_slots[slot] = item.id
	return true


func quick_count(slot := 0) -> int:
	return item_count(quick_slots[slot]) if slot >= 0 and slot < quick_slots.size() else 0


# The shop uses the short description. The inventory and quick slots can show
# the same two lines of effect details as the recipe, even for a bought item.
static func consumable_details(id: StringName) -> String:
	return Recipes.ALL[id].description if Recipes.ALL.has(id) else CONSUMABLES[id].details


# Recheck at the sip so an amulet swap or an ally's heal is reflected immediately.
# Auto keeps its existing thresholds of 60% HP and two thirds of maximum mana.
func potion_amount(hp: int, max_hp: int, mana: int, max_mana: int, slot := 0, automatic := false) -> int:
	if hp <= 0 or quick_count(slot) == 0:
		return 0
	match quick_slots[slot]:
		POTION:
			return 0 if automatic and hp > max_hp * 0.6 else maxi(0, max_hp - hp)
		MANA_POTION:
			return 0 if automatic and mana * 3 > max_mana * 2 else maxi(0, max_mana - mana)
	return 0


func auto_potion(hp: int, max_hp: int, mana: int, max_mana: int, has_magic: bool) -> int:
	for id in [POTION, MANA_POTION]:
		if id == MANA_POTION and not has_magic:
			continue
		var slot := quick_slots.find(id)
		if slot >= 0 and potion_amount(hp, max_hp, mana, max_mana, slot, true) > 0:
			return slot
	return -1


func consume_quick(slot := 0) -> bool:
	if quick_count(slot) <= 0:
		return false
	entry(quick_slots[slot]).stock -= 1
	reconcile()
	return true


func weapon_available(id: StringName) -> bool:
	return id.is_empty() or advanced_gear or id in Loot.BASIC_REWARDS \
		or (id in EmberGuard.STAFFS and owns_weapons(&"", id))


func can_craft(id: StringName) -> bool:
	if not _products.has(id):
		return false
	var needed: Dictionary = Recipes.ALL[id].ingredients
	for ingredient: StringName in needed:
		if item_count(ingredient) < needed[ingredient]:
			return false
	return true


func craft(id: StringName) -> bool:
	# Recheck before changing any stacks. Collect publishes the complete
	# change, including the real shared reserve for ammunition.
	if not can_craft(id):
		return false
	var recipe: Dictionary = Recipes.ALL[id]
	for ingredient: StringName in recipe.ingredients:
		entry(ingredient).stock -= recipe.ingredients[ingredient]
	collect(id, recipe_product(id).slot, recipe.count)
	return true


# Stable indices allow two identical weapons to have different grid cells
# and hand assignments. Reuse a sold copy before growing the collection.
func _obtain(kind: StringName, id: StringName, allow_bone := false) -> Dictionary:
	var original: Dictionary
	for item in items:
		if item.slot != kind or item.id != id:
			continue
		if kind in OUTFIT:
			var family: StringName = item.get(&"armor_id", id)
			if family in INACTIVE_ARMOR or (family == &"bone" and not allow_bone):
				return {}
		if kind != &"weapon" or item.stock == 0:
			return item
		original = item
	if original.is_empty():
		return {}
	var copy := original.duplicate()
	copy.merge({index = items.size(), stock = 0, available = 0, cell = Vector2i(-1, -1)}, true)
	if copy.firearm:
		copy.magazine = StringName("%s_%d" % [id, copy.index])
	items.append(copy)
	return copy


func collect(id: StringName, kind: StringName = &"weapon", count := 1, allow_bone := false, auto_wear := true) -> void:
	if count <= 0:
		return
	if kind == &"ammo":
		_ammo.collect(id, count)
		return
	for i in (count if kind == &"weapon" else 1):
		var item := _obtain(kind, id, allow_bone)
		if item.is_empty():
			return
		item.stock += 1 if kind == &"weapon" else count
		if kind in OUTFIT and auto_wear:
			equip_upgrades([item.index])
			return
	reconcile()


# Check field loot immediately and shop purchases together on departure.
# A new piece may finish a set with parts already worn or waiting in the bag.
func equip_upgrades(indices: Array) -> void:
	sync()
	var best := {}
	var sets := {}
	for index: int in indices:
		var item := items[index]
		var slot: StringName = item.slot
		if slot not in OUTFIT or is_base_outfit(item) or not can_equip(index, slot):
			continue
		sets[item.get(&"armor_id", item.id)] = {}
		var current: int = best.get(slot, worn.get(slot, -1))
		if armor_bonus(item) > (armor_bonus(items[current]) if current >= 0 else 0):
			best[slot] = index
	# Compare the strongest individual pieces with complete matching sets.
	# Other players' worn pieces are unavailable even in the shared bag.
	var rating := 0
	for slot in OUTFIT:
		var index: int = best.get(slot, worn.get(slot, -1))
		if index >= 0:
			rating += armor_bonus(items[index])
	for item in items:
		if item.slot not in OUTFIT:
			continue
		var family: StringName = item.get(&"armor_id", item.id)
		if sets.has(family) and (worn.get(item.slot, -1) == item.index or can_equip(item.index, item.slot)):
			sets[family][item.slot] = item.index
	for family: StringName in sets:
		if sets[family].size() == OUTFIT.size() and EmberGuard.full_set_rating(family) > rating:
			rating = EmberGuard.full_set_rating(family)
			best = sets[family]
	var upgraded := false
	if rating > _actor.outfit_rating():
		for slot: StringName in best:
			if worn.get(slot, -1) != best[slot] and equip(best[slot], slot):
				upgraded = true
	reconcile()
	if upgraded:
		outfit_upgraded.emit()


func add_resource(id: StringName, count: int) -> void:
	collect(id, &"resource", count)


static func is_base_outfit(item: Dictionary) -> bool:
	return BASE_OUTFIT.get(item.slot) == item.id


static func armor_bonus(item: Dictionary) -> int:
	return EmberGuard.armor_value(&"torso" if item.slot == &"armor" else item.slot, item.id)


# Compare armor within its slot. A plate helmet protects as well as plate
# legwear, even though a chest piece of the same grade absorbs more.
static func _grade(item: Dictionary) -> Grade:
	if item.slot in OUTFIT:
		var protection := armor_bonus(item)
		var torso: bool = item.slot == &"armor"
		if protection >= (30 if torso else 10):
			return Grade.EPIC
		if protection >= (20 if torso else 6):
			return Grade.RARE
		return Grade.FINE if protection >= (10 if torso else 3) else Grade.COMMON
	if item.slot == &"amulet":
		return Grade.RARE
	if item.slot != &"weapon":
		return Grade.NONE
	# All three shield designs grant the same passive and raised protection.
	if item.shield:
		return Grade.RARE
	if item.id in EmberGuard.STAFFS or Guns.is_long_gun(item.id) or Guns.is_launcher(item.id):
		return Grade.EPIC
	if item.firearm:
		return Grade.FINE if item.id == Guns.PISTOL.ID else Grade.RARE
	var damage := _opening_damage(item)
	if item.two_handed:
		return Grade.EPIC if damage >= 50 else Grade.RARE
	return Grade.FINE if damage >= 10 else Grade.COMMON


static func _opening_damage(item: Dictionary) -> int:
	if item.two_handed:
		return Combat.melee_damage(&"knockdown", item.impact_scale * Combat.HEAVY_IMPACT)
	return Combat.melee_damage(Combat.ATTACK_REACTIONS.horizontal, item.impact_scale)


func equipment_stats(item: Dictionary) -> String:
	if item.slot in OUTFIT:
		var part: String = {&"helmet": "Head", &"armor": "Body", &"legs": "Legs"}[item.slot]
		var family: StringName = item.get(&"armor_id", item.id)
		if family == EmberGuard.ARMOR_EQUIPMENT.DEFAULT_ID:
			return "%s · %d%% armor" % [part, armor_bonus(item)]
		var count := 0
		for slot in OUTFIT:
			if worn.has(slot):
				var piece := items[worn[slot]]
				count += int(piece.get(&"armor_id", piece.id) == family)
		return "%s %d%% · Set %d/3 (+%d%%)" % [part, armor_bonus(item), count, EmberGuard.SET_ARMOR]
	if item.slot == &"amulet":
		return item.description
	if item.shield:
		return SHIELD_STATS
	match item.id:
		EmberGuard.EMERALD_STAFF:
			return "Full heal + repel · %d MP" % Spells.RENEWAL_COST
		EmberGuard.RUBY_STAFF:
			return "Fire · %d×%d dmg · %d MP" % [Spells.BREATH_DAMAGE, Spells.BREATH_PULSES, Spells.BREATH_COST]
		EmberGuard.CRYSTAL_STAFF:
			return "Lightning · %d×%d · %d MP" % [Spells.CHAIN_DAMAGE, Spells.CHAIN_TARGETS, Spells.CHAIN_COST]
	var grip := "2H" if item.two_handed else "1H"
	if not item.firearm:
		return "%s · %d dmg · %s" % [grip, _opening_damage(item), "Heavy" if item.two_handed else "First cut"]
	var capacity: int = Guns.AMMUNITION[item.id].x
	var interval := String.num(Guns.CADENCE[item.id], 3)
	if item.id == Guns.TESLA:
		return "Arc ×%d · %ss stun · %d cells" % [Spells.TESLA_BOUNCES + 1, Spells.TESLA_STUN, capacity]
	if item.id == Guns.FLAMETHROWER:
		return "%s · %d dmg · %ss · %d fuel" % [grip, Spells.FLAME_HIT.damage, interval, capacity]
	var damage := str(Spells.projectile(item.id).damage)
	if item.id == Guns.CROSSBOW:
		return "%s dmg · One-shots zombies" % damage
	if item.id == Guns.RAILGUN:
		return "%s dmg · ×%d boss · %ss · %d cells" % [damage,
			Spells.RAIL_BOSS_MULTIPLIER, String.num(Guns.RAIL_CHARGE).trim_suffix(".0"), Guns.RAIL_CELLS]
	if Spells.is_shotgun(item.id):
		damage = "%d×%s" % [Spells.spread(item.id).size(), damage]
	return "%s · %s dmg · %ss · %d mag" % [grip, damage, interval, capacity]


func sell(index: int, quantity := 1) -> bool:
	if index < 0 or index >= items.size():
		return false
	var item := items[index]
	if quantity <= 0 or quantity > item.available or is_base_outfit(item):
		return false
	if item.slot == &"ammo":
		return _ammo.take_reserve(item.id, quantity)
	item.stock -= quantity
	if item.slot == &"weapon":
		_forget_weapon(index)
	reconcile()
	return true


func _forget_weapon(index: int) -> void:
	# A later pickup can reuse this index. Drop stale references in every kit.
	for kit in _loadouts.values():
		if kit.starter == index:
			kit.starter = -1
		for hand in HANDS:
			if kit.spare.get(hand, -1) == index:
				kit.spare.erase(hand)


func fits_body(item: Dictionary) -> bool:
	return item.slot not in OUTFIT or _actor.can_wear(item.id)


func armor_available(item: Dictionary) -> bool:
	# Helmets carry the family ID separately from their own item ID.
	return item.slot in OUTFIT and item.get(&"armor_id", item.id) in Loot.armor_families(advanced_gear) \
		and fits_body(item)


func roll_armor(rng: RandomNumberGenerator, cemetery := false) -> Dictionary:
	# Roll the family first so the odds do not depend on unlocked gear.
	var bone := cemetery and rng.randf() < BONE_CHANCE
	var gear: Array[Dictionary] = []
	var missing: Array[Dictionary] = []
	for item in items:
		if bone:
			if item.slot not in OUTFIT or item.get(&"armor_id", item.id) != &"bone" or not fits_body(item):
				continue
		elif not armor_available(item):
			continue
		gear.append(item)
		if item.stock == 0:
			missing.append(item)
	var pool := gear if missing.is_empty() else missing
	return pool[rng.randi_range(0, pool.size() - 1)]


func sync() -> void:
	var previous := worn.duplicate()
	worn.clear()
	var equipped := {
		&"near": _actor.held_item(&"near"), &"far": _actor.held_item(&"far"),
		&"armor": _actor.armor_id(), &"legs": _actor.equipped_leg_set(), &"helmet": _actor.helmet_id(),
		&"amulet": _actor.amulet_id(),
	}
	for item in items:
		if item.slot == &"ammo":
			item.stock = _ammo.reserve(item.id)
		elif is_base_outfit(item):
			# Built-in garments have one copy per wearer and never enter the grid.
			item.stock = int(equipped[item.slot] == item.id)
		item.available = item.stock
	# Reserve every inactive copy before matching the live hands by ID.
	# Otherwise a matching duplicate could move between sets on a sort.
	for kit in _loadouts.values():
		for index: int in kit.worn.values() + kit.spare.values():
			var reserved := items[index]
			if is_base_outfit(reserved):
				reserved.stock += 1
			else:
				reserved.available -= 1
	# Reserve unchanged hands first, even when the other hand now holds
	# the same weapon. Workshop choices can grant missing copies.
	for slot: StringName in previous:
		var item := items[previous[slot]]
		if item.id == equipped[slot] and item.available > 0:
			worn[slot] = item.index
			item.available -= 1
	for slot: StringName in SLOTS:
		var id: StringName = equipped[slot]
		if id.is_empty() or worn.has(slot):
			continue
		var kind: StringName = &"weapon" if slot in HANDS else slot
		for item in items:
			if item.id == id and item.slot == kind and item.available > 0:
				worn[slot] = item.index
				item.available -= 1
				break
		if not worn.has(slot):
			var added := _obtain(kind, id)
			if not added.is_empty():
				added.stock += 1
				worn[slot] = added.index
	_ammo.track_weapons(items, worn)


func owns_weapons(main: StringName, off: StringName) -> bool:
	if not _actor.item_fits_hand(&"near", main) or not _actor.item_fits_hand(&"far", off):
		return false
	var has_main := main.is_empty()
	var has_off := off.is_empty()
	for item in items:
		if item.slot != &"weapon" or not _usable_weapon(item):
			continue
		if not has_main and item.id == main:
			if item.two_handed and not off.is_empty():
				return false
			has_main = true
		elif item.id == off:
			has_off = true
	return has_main and has_off


func can_equip(index: int, slot: StringName) -> bool:
	if index < 0 or index >= items.size():
		return false
	var item := items[index]
	if item.available < 1 or item.slot in [&"ammo", &"resource", &"consumable"]:
		return false
	if item.slot == &"weapon":
		return _actor.item_fits_hand(slot, item.id)
	return item.slot == slot and fits_body(item)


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
		&"amulet": changed = _actor.equip_amulet(id)
		&"armor": changed = _actor.equip_armor(id)
		&"legs": changed = _actor.equip_leg_set(id)
	if changed:
		worn[slot] = index
	reconcile()
	return changed


func remove(slot: StringName) -> bool:
	if not worn.has(slot) or is_base_outfit(items[worn[slot]]):
		return false
	if slot in HANDS:
		_actor.equip_hand(slot, &"")
	elif slot == &"helmet":
		_actor.equip_helmet(&"")
	elif slot == &"amulet":
		_actor.equip_amulet(&"")
	elif slot == &"armor":
		_actor.equip_armor(&"")
	elif slot == &"legs":
		_actor.equip_leg_set(&"")
	reconcile()
	return true


func switch_to_spare_blade() -> bool:
	for index: int in _spare_hands.values():
		if items[index].id in [&"dagger", &"falchion", &"greatsword", &"battle_axe"]:
			return switch_preset()
	return false


func switch_preset() -> bool:
	sync()
	# The inactive set is already reserved. Exchange its exact indices
	# without exposing either set to the shared bag between the two hands.
	var current := {}
	for hand in HANDS:
		if worn.has(hand):
			current[hand] = worn[hand]
	var main: StringName = items[_spare_hands.near].id if _spare_hands.has(&"near") else &""
	var off: StringName = items[_spare_hands.far].id if _spare_hands.has(&"far") else &""
	var old_main := _actor.held_item(&"near")
	var old_off := _actor.held_item(&"far")
	if not _actor.equip_hand(&"near", main):
		return false
	if not _actor.equip_hand(&"far", off):
		_actor.equip_hand(&"near", old_main)
		_actor.equip_hand(&"far", old_off)
		return false
	for hand in HANDS:
		worn.erase(hand)
	worn.merge(_spare_hands)
	_spare_hands.assign(current)
	active_preset = 1 - active_preset
	sync()
	return true


func swap_hands() -> bool:
	var main := _actor.held_item(&"near")
	var off := _actor.held_item(&"far")
	if not _actor.item_fits_hand(&"near", off) or not _actor.item_fits_hand(&"far", main):
		return false
	_actor.equip_hand(&"near", off)
	_actor.equip_hand(&"far", main)
	# Follow the same copies even if another sword of that type is loose.
	var before := worn.duplicate()
	for hand in HANDS:
		var other: StringName = &"far" if hand == &"near" else &"near"
		if before.has(other):
			worn[hand] = before[other]
		else:
			worn.erase(hand)
	sync()
	return true


func pages() -> int:
	var last := 0
	for item in items:
		if item.available > 0:
			last = maxi(last, item.cell.y)
	return 1 + last / GRID.y


func item_at(cell: Vector2i) -> int:
	for item in items:
		if item.available > 0 and Rect2i(item.cell, item.size).has_point(cell):
			return item.index
	return -1


func fits(index: int, cell: Vector2i) -> bool:
	var destination := Rect2i(cell, items[index].size)
	var page_origin := Vector2i(0, (cell.y / GRID.y) * GRID.y)
	if cell.y < 0 or not Rect2i(page_origin, GRID).encloses(destination):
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
	for y in (pages() + 1) * GRID.y:
		for x in GRID.x:
			if move(index, Vector2i(x, y)):
				return true
	return false


func arrange() -> void:
	sync()
	for item in items:
		item.cell = Vector2i(-1, -1)
	# Fill larger rectangles first so small items do not fragment the grid.
	# Keep catalogue indices stable while placing better gear first in each group.
	for category: StringName in [&"armor", &"weapon", &"helmet", &"amulet", &"legs", &"consumable", &"ammo", &"resource"]:
		var group: Array[Dictionary] = []
		for item in items:
			if item.available and item.slot == category:
				group.append(item)
		group.sort_custom(func(a, b): return a.grade > b.grade if a.grade != b.grade else a.index < b.index)
		for item in group:
			_place(item.index)


func reconcile() -> void:
	# Preserve custom positions as gear returns from a slot or the Workshop.
	sync()
	for item in items:
		if item.available > 0 and not move(item.index, item.cell) and not _place(item.index):
			arrange()
			return
