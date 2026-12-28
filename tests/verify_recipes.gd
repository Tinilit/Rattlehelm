extends SceneTree
## Validate stack transactions against the same ammo reserves used by weapons.

const RIG := preload("res://actors/ember_guard/EmberGuard.tscn")
const PACK := preload("res://game/guard_backpack.gd")

var _bag := PACK.new()
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var guard := RIG.instantiate() as EmberGuard
	root.add_child(guard)
	var ammo := PACK.Ammo.new(guard)
	_bag.bind(guard, ammo)
	_check_quick_slot()
	_check_batches(ammo)
	_check_reload(guard, ammo)
	guard.free()
	print("Recipe failures: ", _failures)
	quit(int(_failures > 0))


func _check_quick_slot() -> void:
	var potion := _bag.entry(PACK.POTION)
	_check(_bag.quick_item == PACK.POTION and _bag.quick_count() == 2 and potion.heal == 40,
		"The first two potions share one selected stack")
	_check(not _bag.can_equip(potion.index, &"near") and not _bag.select_consumable(_bag.worn.near)
		and not _bag.select_consumable(-2) and not _bag.select_consumable(_bag.items.size()),
		"Gear and quick-use selections cannot be confused")
	_check(_bag.select_consumable(-1) and not _bag.consume_quick() and potion.available == 2,
		"Clearing Q leaves the potion stack untouched")
	_check(_bag.select_consumable(potion.index) and _bag.consume_quick(), "Q consumes one selected potion")
	_bag.arrange()
	_check(_bag.quick_count() == 1 and _bag.item_at(potion.cell) == potion.index,
		"Sorting preserves Q and never duplicates its contents")
	_check(_bag.consume_quick() and not _bag.consume_quick() and not _bag.select_consumable(potion.index)
		and _bag.item_at(potion.cell) == -1 and potion.stock == 0, "The last dose frees its cell")


func _check_batches(ammo: PACK.Ammo) -> void:
	var size := _bag.items.size()
	for id: StringName in PACK.Supply.TYPES.keys() + [PACK.POTION]:
		var row := _bag.entry(id)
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
			and row.available == 2 * recipe.count, "%s stacks on the same row" % id)
		if id == PACK.POTION:
			_check(_bag.quick_count() == row.available, "A crafted refill is available on Q again")
		else:
			_check(ammo.reserve(id) == row.available, "%s goes directly into shared reserves" % id)


func _check_reload(guard: EmberGuard, ammo: PACK.Ammo) -> void:
	guard.equip_hand(&"near", &"pistol")
	var before := ammo.snapshot(&"near", &"pistol")
	ammo.consume(&"near", &"pistol")
	_bag.add_resource(&"casings", 6)
	_check(not _bag.select_consumable(_bag.entry(&"casings").index) and not _bag.craft(&"unknown")
		and not _bag.craft(&"light") and _bag.item_count(&"casings") == 6
		and _bag.item_count(&"light") == before.reserve, "6/6 casings and 0/1 powder spend nothing")
	_bag.add_resource(&"powder", 2)
	_check(_bag.craft(&"light") and _bag.item_count(&"light") == before.reserve + 6
		and _bag.item_count(&"powder") == 1 and _bag.item_count(&"casings") == 0
		and ammo.snapshot(&"near", &"pistol").loaded == before.loaded - 1,
		"Crafting adds six rounds to reserves without reloading or wasting spare powder")
	ammo.refill(&"near", &"pistol")
	guard.equip_hand(&"near", &"")
	guard.equip_hand(&"near", &"pistol")
	_bag.reconcile()
	_check(ammo.snapshot(&"near", &"pistol").reserve == before.reserve + 5
		and _bag.item_count(&"light") == before.reserve + 5,
		"Reloading and re-equipping spend exactly one round from the same stack")
	var stack := _bag.entry(&"light")
	for remaining in range(stack.available - 1, -1, -1):
		_check(_bag.sell(stack.index) and stack.available == remaining and ammo.reserve(&"light") == remaining,
			"A sale removes one loose round from both the backpack and the gun reserve")
	_check(not _bag.sell(stack.index) and ammo.snapshot(&"near", &"pistol").loaded == before.loaded,
		"An empty reserve cannot sell a loaded round")
	ammo.reset()
	_check(_bag.item_count(&"light") == 0, "Room restarts do not recreate sold ammunition")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
