extends SceneTree
## Validate recipe outputs against live ammunition and individual weapon copies.

const RIG := preload("res://actors/ember_guard/EmberGuard.tscn")
const PACK := preload("res://game/guard_backpack.gd")

var _bag := PACK.new()
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var guard := RIG.instantiate() as EmberGuard
	root.add_child(guard)
	guard.equip_hand(&"near", &"falchion")
	var ammo := PACK.Ammo.new(guard)
	_bag.bind(guard, ammo)
	_check_quick_slot()
	_check_batches(ammo)
	_check_supplies()
	_check_staff(guard, &"ruby_staff", &"ruby")
	_check_staff(guard, &"crystal_staff", &"crystal")
	_check_staff(guard, &"emerald_staff", &"sage")
	_check(_bag.entry(&"ruby").icon != _bag.entry(&"crystal").icon
		and _bag.recipe_product(&"ruby_staff").icon != _bag.recipe_product(&"crystal_staff").icon,
		"Both the gems and the crafted weapons have distinct artwork")
	_check_reload(guard, ammo)
	_check_bolts(ammo)
	guard.free()
	print("Recipe failures: ", _failures)
	quit(int(_failures > 0))


func _check_quick_slot() -> void:
	var potion := _bag.entry(PACK.POTION)
	_check(potion.stock == 0 and not _bag.consume_quick(), "Slot 1 cannot spend an unearned potion")
	_bag.collect(PACK.POTION, &"consumable", 2)
	_check(_bag.quick_slots[0] == PACK.POTION and _bag.quick_count() == 2 and potion.description.contains("all HP"),
		"The first two collected potions share one selected stack")
	_check(not _bag.can_equip(potion.index, &"near") and not _bag.select_consumable(_bag.worn.near)
		and not _bag.select_consumable(-2) and not _bag.select_consumable(_bag.items.size()),
		"Gear and quick-use selections cannot be confused")
	_check(_bag.select_consumable(-1) and not _bag.consume_quick() and potion.available == 2,
		"Clearing Slot 1 leaves the potion stack untouched")
	_check(_bag.select_consumable(potion.index) and _bag.consume_quick(), "Slot 1 consumes one selected potion")
	_bag.arrange()
	_check(_bag.quick_count() == 1 and _bag.item_at(potion.cell) == potion.index,
		"Sorting preserves Slot 1 and never duplicates its contents")
	_check(_bag.consume_quick() and not _bag.consume_quick() and not _bag.select_consumable(potion.index)
		and _bag.item_at(potion.cell) == -1 and potion.stock == 0, "The last dose frees its cell")


func _check_batches(ammo: PACK.Ammo) -> void:
	var size := _bag.items.size()
	for id: StringName in PACK.Supply.TYPES.keys() + PACK.CONSUMABLES.keys():
		if id == PACK.HOLY_WATER:
			continue
		var row := _bag.recipe_product(id)
		var recipe: Dictionary = PACK.Recipes.ALL[id]
		_check(row.icon is Texture2D and not recipe.description.is_empty()
			and recipe.count > 0 and not recipe.ingredients.is_empty(), "%s has a complete recipe" % id)
		for part: StringName in recipe.ingredients:
			var material := _bag.entry(part)
			_check(material.slot == &"resource" and material.icon is Texture2D and recipe.ingredients[part] > 0,
				"%s references a valid ingredient" % id)
			_bag.add_resource(part, 2 * recipe.ingredients[part])
		_check(_bag.can_craft(id) and _bag.craft(id) and _bag.craft(id) and not _bag.craft(id),
			"Two batches use exactly two sets of ingredients for %s" % id)
		for part: StringName in recipe.ingredients:
			_check(_bag.item_count(part) == 0, "Deduct exactly the displayed amount of %s" % part)
		_bag.arrange()
		_check(_bag.items.size() == size and _bag.item_at(row.cell) == row.index
			and row.available == 2 * recipe.count and _bag.owned_count(id) == row.available,
			"%s stacks on the same row" % id)
		if id == PACK.POTION:
			_check(_bag.quick_count() == row.available, "A crafted refill is available on Slot 1 again")
		elif id == PACK.MANA_POTION:
			_check(recipe.ingredients == {&"mint": 1, &"sage": 1} and recipe.count == 1 and row.description.contains("all mana")
				and _bag.quick_slots[0] == PACK.POTION, "Craft mana potions without overriding the chosen bottle")
		elif row.slot == &"ammo":
			_check(ammo.reserve(id) == row.available, "%s goes directly into shared reserves" % id)


func _check_supplies() -> void:
	_check(not PACK.Recipes.ALL.has(PACK.HOLY_WATER) and not _bag.craft(PACK.HOLY_WATER),
		"Holy water must come from the priest")
	_bag.collect(PACK.HOLY_WATER, &"consumable")
	_bag.collect(PACK.HOLY_WATER, &"consumable")
	var icons := {}
	for id: StringName in PACK.THROWABLES + PACK.BUFF_POTIONS:
		var item := _bag.entry(id)
		_check(item.slot == &"consumable" and item.icon is Texture2D and not icons.has(item.icon)
			and not PACK.consumable_details(id).is_empty(), "%s has its own icon and details" % id)
		icons[item.icon] = true
		_check(_bag.select_consumable(item.index) and _bag.quick_count() == 2
			and _bag.consume_quick() and _bag.quick_count() == 1 and item.stock == 1,
			"Slot 1 spends one %s from the selected stack" % id)
		_check(EmberGuard.DRINK.FLASKS.has(id) == (id in PACK.BUFF_POTIONS),
			"Only drinkable potions use a flask at the lips")
	_check(_bag.select_consumable(_bag.entry(PACK.POTION).index), "Restore healing on slot 1")


func _check_staff(guard: EmberGuard, id: StringName, gem: StringName) -> void:
	var recipe: Dictionary = PACK.Recipes.ALL[id]
	_check(recipe.count == 1 and recipe.ingredients == {&"ingot": 2, gem: 1}
		and _bag.entry(gem).icon is Texture2D, "Exactly two ingots and one %s make %s" % [gem, id])
	var first := _bag.recipe_product(id)
	var catalog := _bag.catalog_size
	var size := _bag.items.size()
	_check(first.slot == &"weapon" and first.icon is Texture2D and _bag.owned_count(id) == 0
		and not _bag.owns_weapons(&"falchion", id), "A staff in the recipe book grants no equipment")
	_bag.add_resource(&"ingot", 4)
	_check(not _bag.craft(id) and _bag.item_count(&"ingot") == 4, "A missing %s costs no iron" % gem)
	_bag.add_resource(gem, 2)
	_bag.advanced_gear = false
	_check(_bag.can_craft(id) and not _bag.weapon_available(id),
		"Before the portal, the recipe is available but the Workshop cannot give a free %s" % id)
	_check(_bag.craft(id) and _bag.item_count(&"ingot") == 2 and _bag.item_count(gem) == 1
		and _bag.owned_count(id) == 1 and first.available == 1, "Spend one %s on one staff" % gem)
	_check(_bag.weapon_available(id) and not _bag.weapon_available(&"railgun"),
		"Only the owned staff becomes available in the early Workshop")
	_check(not _bag.can_equip(first.index, &"near") and not _bag.equip(first.index, &"near")
		and not _bag.owns_weapons(id, &"") and _bag.owns_weapons(&"falchion", id)
		and _bag.equip(first.index, &"far"), "Staff loadouts and manual equipping require the off hand")
	_check(not _bag.swap_hands() and guard.staff_hand() == &"far" and guard.held_item(&"far") == id and first.available == 0
		and _bag.owned_count(id) == 1, "An equipped staff counts as owned and cannot switch hands")
	_check(_bag.craft(id) and not _bag.craft(id) and _bag.owned_count(id) == 2
		and _bag.catalog_size == catalog and _bag.items.size() == size + 1,
		"Repeat crafting adds a copy without growing the catalogue")
	var other := _bag.items.back() as Dictionary
	_check(_bag.remove(&"far"), "Return the equipped staff")
	_bag.arrange()
	_check(first.available == 1 and other.available == 1 and other.id == id
		and _bag.item_at(first.cell) == first.index and _bag.item_at(other.cell) == other.index,
		"Each staff has its own inventory cell")
	_check(_bag.sell(first.index) and _bag.owned_count(id) == 1
		and is_same(first, _bag.recipe_product(id)), "A sale preserves the original product artwork")
	_check(_bag.sell(other.index) and _bag.owned_count(id) == 0 and not _bag.weapon_available(id),
		"No staff is granted after the last sale")
	_bag.advanced_gear = true
	_bag.add_resource(&"ingot", 2)
	_bag.add_resource(gem, 1)
	_check(_bag.craft(id) and first.stock == 1 and _bag.items.size() == size + 1,
		"Crafting after a sale reuses the empty catalogue row")


func _check_reload(guard: EmberGuard, ammo: PACK.Ammo) -> void:
	guard.equip_hand(&"near", &"pistol")
	var before := ammo.snapshot(&"near", &"pistol")
	ammo.consume(&"near", &"pistol")
	_bag.add_resource(&"casings", 6)
	_check(not _bag.select_consumable(_bag.entry(&"casings").index) and not _bag.craft(&"unknown")
		and not _bag.craft(&"light") and _bag.item_count(&"casings") == 6
		and _bag.item_count(&"light") == before.reserve, "6/6 casings and 0/1 powder spend nothing")
	_bag.add_resource(&"powder", 2)
	_check(_bag.craft(&"light") and _bag.item_count(&"light") == before.reserve + 12
		and _bag.item_count(&"powder") == 1 and _bag.item_count(&"casings") == 0
		and ammo.snapshot(&"near", &"pistol").loaded == before.loaded - 1,
		"Crafting adds twelve rounds to reserves without reloading or wasting spare powder")
	ammo.refill(&"near", &"pistol")
	guard.equip_hand(&"near", &"")
	guard.equip_hand(&"near", &"pistol")
	_bag.reconcile()
	_check(ammo.snapshot(&"near", &"pistol").reserve == before.reserve + 11
		and _bag.item_count(&"light") == before.reserve + 11,
		"Reloading and re-equipping spend exactly one round from the same stack")
	var stack := _bag.entry(&"light")
	for remaining in range(stack.available - 1, -1, -1):
		_check(_bag.sell(stack.index) and stack.available == remaining and ammo.reserve(&"light") == remaining,
			"A sale removes one loose round from both the backpack and the gun reserve")
	_check(not _bag.sell(stack.index) and ammo.snapshot(&"near", &"pistol").loaded == before.loaded,
		"An empty reserve cannot sell a loaded round")
	ammo.reset()
	_check(_bag.item_count(&"light") == 0, "Room restarts do not recreate sold ammunition")


func _check_bolts(ammo: PACK.Ammo) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 54
	var matches := 0
	for roll in 100:
		if PACK.Supply.roll(rng, 1.0, [&"crossbow"]) == &"bolt":
			matches += 1
	var bolts := _bag.entry(&"bolt")
	_check(matches > 60 and bolts.count == 10 and bolts.icon != _bag.entry(&"rifle_round").icon,
		"Crossbows favour ten-bolt drops with distinct artwork")
	_bag.add_resource(&"ingot", 1)
	_bag.craft(&"bolt")
	_bag.collect(&"bolt", &"ammo", bolts.count)
	ammo.register_gun(&"crossbow")
	ammo.register_gun(&"crossbow")
	_bag.arrange()
	_check(bolts.available == 5 + bolts.count + 24 and _bag.item_at(bolts.cell) == bolts.index,
		"Crafting, drops and the one-time crossbow allowance all use one sorted stack")
	var before: int = bolts.available
	ammo.consume(&"near", &"crossbow")
	ammo.refill(&"near", &"crossbow")
	_check(bolts.available == before - 1 and ammo.reserve(&"bolt") == bolts.available and ammo.reserve(&"rifle_round") == 0,
		"Reloading spends exactly one loose bolt")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
