extends SceneTree
## Exercise painted sites and the autoplay route through a cleared street.

const MAIN := preload("res://game/Main.tscn")
const Search := preload("res://game/scenery_search.gd")
const Plan := preload("res://game/depth_room.gd")
const STEP := 1.0 / 60.0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	if not ok:
		_failed += 1
		push_error(detail)


func _run() -> void:
	_sites()
	_visit()
	_caster()
	print("Scavenging failures: %d" % _failed)
	quit(int(_failed != 0))


func _sites() -> void:
	var search := Search.new()
	var found: Dictionary[StringName, int] = {}
	for i in 256:
		var street := Plan.new(1 + i % 12, i)
		var home := Plan.new(0, i, street.scenery)
		for plan: Plan in [street, home]:
			search.configure(plan)
			_check(search._sites.size() == 2, "Two sites on %s" % plan.location_name())
			for site in search._sites:
				var spot := Vector2(site.x, 492)
				_check(plan.bounds.has_point(spot) and search.nearby(spot), "Reach the site from the curb")
				_check(search.take(spot + Vector2(0, 130)).is_empty(), "No searching from the far lane")
				var item := search.take(spot)
				_check(not item.is_empty() and item.amount >= 1, "Search yields materials")
				found[item.id] = found.get(item.id, 0) + 1
			search.configure(plan)
			for site in search._sites:
				_check(search.take(Vector2(site.x, 492)).is_empty(), "No rerolls on return")
	for id in Search.RESOURCES:
		_check(found.has(id), "Missing material %s" % id)
	_check(found.get(&"ruby", 0) in range(1, 60), "Rubies are rare")
	search.free()


func _visit() -> void:
	var yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard.guard.position = Vector2(550, 487)
	yard.tick(STEP, Vector2.ZERO, false)
	_check(yard._passage.text.begins_with("F ") and "Search" in yard._passage.text,
		"Show F at an unsearched spot in the square")
	var interact := InputEventKey.new()
	interact.physical_keycode = KEY_F
	interact.pressed = true
	root.push_input(interact, true)
	interact.pressed = false
	root.push_input(interact, true)
	var stock := 0
	for item in yard.inventory.pack.items:
		if item.slot == &"resource":
			stock += item.stock
	_check(stock > 0 and not yard.request_interaction(), "Collect the site once into the backpack")
	var plan := Plan.new(2, 97)
	plan.enemies.clear()
	plan.chest_reward = &""
	plan.props = PackedVector2Array(yard._props.PLACEMENT)
	yard._stage.plan = plan
	yard.guard.position = yard.YARD_DOOR
	_check(yard.request_passage(), "Reach the cleared trading street")
	var swings: Array[StringName] = []
	yard.motion.attack_started.connect(func(kind, _hand, _serial): swings.append(kind))
	yard.set_autoplay(true)
	var at_shop := 0
	for frame in 60 * 45:
		yard.tick(STEP, Vector2.ZERO, false)
		if yard._stage.plan.merchant and yard._can_trade():
			at_shop += 1
		if yard._stage.plan.number == 3:
			break
	_check(swings.size() >= 3 and yard._gold == 40, "Hit the barrel, crate and urns and walk over all four drops")
	_check(at_shop > 180 and yard._stage.plan.number == 3, "Visit the merchant and continue east")
	for id in [&"oak_buckler", &"griffin_shield", &"ram_shield"]:
		_check(yard.inventory.pack.owned_count(id) == 0,
			"Passing the merchant does not grant autoplay a free %s" % id)
	yard.free()


func _caster() -> void:
	var yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	var pack = yard.inventory.pack
	pack.add_resource(&"ingot", 2)
	pack.add_resource(&"ruby", 1)
	_check(pack.craft(&"ruby_staff") and yard.set_loadout(&"ruby_staff"),
		"Craft and equip the off-hand staff before leaving the square")
	yard.learn_lightning()
	var plan := Plan.new(1, 15)
	plan.enemies.clear()
	plan.chest_reward = &""
	plan.props = PackedVector2Array([Vector2(407, 534), Vector2(1084, 592)])
	yard._stage.plan = plan
	yard.guard.position = yard.YARD_DOOR
	yard.request_passage()
	for item in pack.items:
		if item.id == &"falchion":
			_check(pack.sell(item.index), "Sell the unequipped starter blade")
	pack.collect(&"pistol")
	# Spend the last lightning bolt on a cask, then use an owned firearm.
	yard.mana = 30
	yard.set_autoplay(true)
	var released: Array[StringName] = []
	yard.motion.spell_released.connect(func(id, _origin, _facing, _remaining): released.append(id))
	for frame in 60 * 10:
		yard.tick(STEP, Vector2.ZERO, false)
		if yard._gold == 20:
			break
	_check(released == [&"lightning", &"pistol"] and yard._gold == 20 and yard.mana == 0,
		"Use staff magic and fall back to the pistol after selling the blade")
	yard.free()
