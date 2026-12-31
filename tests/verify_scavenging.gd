extends SceneTree
## Exercise painted sites and the autoplay route through a cleared street.

const MAIN := preload("res://game/Main.tscn")
const Loot := preload("res://actors/ember_guard/guard_loot.gd")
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
	_staff_materials()
	_displays()
	_search()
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
	_check(found.get(&"crystal", 0) in range(1, 60), "Crystals are rare")
	_check(found.get(&"ruby", 0) in range(1, 60), "Rubies are rare")
	search.free()


func _staff_materials() -> void:
	var search := Search.new()
	for run_seed in 64:
		var counts := {}
		for depth in range(1, Plan.PORTAL_STREET):
			search.configure(Plan.new(depth, run_seed))
			for site in search._sites:
				var item := search.take(Vector2(site.x, 491))
				counts[item.id] = counts.get(item.id, 0) + item.amount
		_check(counts.get(&"ingot", 0) >= 6 and counts.has_all([&"ruby", &"crystal", &"sage"]),
			"All three staff recipes can be supplied before street 5, seed %d" % run_seed)
	search.free()


func _press_f() -> void:
	var interact := InputEventKey.new()
	interact.physical_keycode = KEY_F
	interact.pressed = true
	root.push_input(interact, true)
	interact.pressed = false
	root.push_input(interact, true)


func _materials(pack) -> Array:
	return pack.items.filter(func(item): return item.slot == &"resource" and item.stock > 0)


func _search() -> void:
	var yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	var spot := Vector2(585, 487)
	var pack = yard.inventory.pack
	var sounds: Array[StringName] = []
	var chest_events: Array[StringName] = []
	yard.sound_event.connect(func(id, _where): sounds.append(id))
	yard.motion.loot_opened.connect(func(): chest_events.append(&"open"))
	yard.motion.loot_taken.connect(func(_equip): chest_events.append(&"take"))
	yard.guard.position = spot
	yard.tick(STEP, Vector2.ZERO, false)
	_check(yard._passage.text.begins_with("F ") and "Search" in yard._passage.text,
		"Show F at an unsearched spot in the square")
	_press_f()
	yard.tick(Loot.OPEN, Vector2.ZERO, false)
	_check(yard.motion.combat_state() == &"loot" and yard.apply_training_hit(&"player", &"stagger"),
		"A training hit interrupts the search before the pickup")
	yard.tick(Loot.DURATION, Vector2.ZERO, false)
	_check(yard._props.search.nearby(spot) and _materials(pack).is_empty()
		and yard._loot_popups.active_count() == 0 and not sounds.has(&"loot_pickup"),
		"An interrupted search grants nothing and preserves the site")

	yard.reset_training()
	yard.set_loadout(&"mixed")
	yard.guard.position = spot
	_press_f()
	yard.tick(Loot.OPEN + 0.01, Vector2.RIGHT, true)
	_check(yard.motion.combat_state() == &"loot" and yard.motion.facing() == -1
		and yard.guard.position == spot and yard.guard.diagnostics().joints.near_shin.y > -16.0
		and not yard.guard.get_part(&"near_item").visible and not yard.guard.get_part(&"far_item").visible,
		"Search faces the site, kneels in place and frees both hands")
	_press_f()
	yard.tick(Loot.TAKE - Loot.OPEN - 0.02, Vector2.ZERO, false)
	_check(_materials(pack).is_empty() and yard._props.search.nearby(spot)
		and yard._loot_popups.active_count() == 0 and not sounds.has(&"loot_pickup"),
		"No resources, popup or pickup sound before the gathering pose")
	yard.tick(0.02, Vector2.ZERO, false)
	var items := _materials(pack)
	_check(items.size() == 1 and not yard._props.search.nearby(spot)
		and yard._loot_popups.active_count() == 1 and sounds.count(&"loot_pickup") == 1,
		"The gathering pose awards one stack with a popup and one pickup sound")
	var count := int(items[0].stock) if not items.is_empty() else 0
	if count > 0 and yard._loot_popups.active_count() == 1:
		var popup = yard._loot_popups._live[0]
		_check(popup.label == items[0].label and popup.count == count and popup.icon == items[0].icon
			and popup.point.is_equal_approx(yard.guard.global_position), "The pickup describes the actual drop at the hero")
	_press_f()
	yard.tick(Loot.DURATION - Loot.TAKE + 0.2, Vector2.ZERO, false)
	_check(yard.motion.combat_state() == &"idle" and not yard.request_interaction()
		and _materials(pack).size() == 1 and items[0].stock == count and sounds.count(&"loot_pickup") == 1,
		"Repeated F cannot duplicate or delay the reward")
	_check(yard.guard.held_item(&"near") == &"falchion" and yard.guard.held_item(&"far") == &"dagger"
		and yard.guard.get_part(&"near_item").visible and yard.guard.get_part(&"far_item").visible
		and chest_events.is_empty() and yard._active_chest() == null,
		"Both weapons return and searching Market Square triggers no chest events")
	yard.tick(yard._loot_popups.DURATION, Vector2.ZERO, false)
	_check(yard._loot_popups.active_count() == 0, "The label fades away on the simulation clock")
	yard.free()


func _visit() -> void:
	var yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	var plan := Plan.new(2, 97)
	plan.enemies.clear()
	plan.chest_reward = &""
	plan.props = PackedVector2Array(yard._props.PLACEMENT)
	yard._stage.plan = plan
	yard.guard.position = yard.YARD_DOOR
	_check(yard.request_passage(), "Reach the cleared trading street")
	var rounds: int = yard.inventory.pack.item_count(&"light")
	var pickups: Array[StringName] = []
	yard.sound_event.connect(func(id, _point): pickups.append(id))
	yard._props._drops[0].drop(&"light", yard.guard.position)
	yard.tick(STEP, Vector2.ZERO, false)
	_check(yard.inventory.pack.item_count(&"light") == rounds + yard.AmmoDrop.TYPES.light.count
		and yard.motion.combat_state() != &"loot", "Walking over loose rounds still picks them up immediately")
	var supply: Dictionary = yard.AmmoDrop.TYPES.light
	_check(yard._loot_popups.active_count() == 1 and yard._loot_popups._live[0].icon == supply.icon
		and yard._loot_popups._live[0].count == supply.count and pickups.count(&"loot_pickup") == 1,
		"The loose ammo pickup shows its actual bundle size and plays once")
	var swings: Array[StringName] = []
	yard.motion.attack_started.connect(func(kind, _hand, _serial): swings.append(kind))
	yard.set_autoplay(true)
	var at_shop := 0
	for frame in 60 * 45:
		var before: int = yard._gold
		yard.tick(STEP, Vector2.ZERO, false)
		if yard._gold > before:
			var gained: int = yard._gold - before
			_check(yard._loot_popups._live.any(func(row):
				return row.label == "Gold" and row.icon != null and row.count == gained and row.age <= 0.0),
				"Gold collected on the move shows the actual amount and coin icon")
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
	pack.add_resource(&"crystal", 1)
	_check(pack.craft(&"crystal_staff") and yard.set_loadout(&"crystal_staff"),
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
		if item.id == &"dagger":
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


func _approach_display_house(yard, depth: int) -> Plan:
	if depth == 0:
		yard.guard.position = Plan.YARD_HOUSE
		return yard._stage.plan
	var plan := Plan.new(depth, 29)
	plan.enemies.clear()
	plan.props.clear()
	plan.chest_reward = &""
	yard._stage.plan = plan
	yard._encounter.wave_min = 1
	yard._encounter.wave_max = 1
	yard.guard.position = yard.YARD_DOOR
	_check(yard.request_passage(), "Enter the loot street")
	yard.guard.position = plan.house
	_check(not yard._near_house() and not yard.inventory.pack.advanced_gear,
		"The altar and advanced equipment stay locked during the portal fight")
	for frame in 240:
		for id in yard._encounter.live_positions():
			yard._encounter.spell_hit(id, {&"damage": 5000, &"reaction": &"hit_reaction"}, Vector2.RIGHT)
		yard.tick(STEP, Vector2.ZERO, false)
		if yard.boss_chest.landed():
			break
	_check(yard.boss_chest.landed() and yard._near_house() and yard.inventory.pack.advanced_gear,
		"Defeating the portal boss opens the wise woman's house and unlocks advanced equipment")
	return plan


func _displays() -> void:
	for depth in [0, Plan.PORTAL_STREET]:
		var yard = MAIN.instantiate()
		root.add_child(yard)
		yard.set_physics_process(false)
		yard.set_combat_effects(false)
		var plan := _approach_display_house(yard, depth)
		yard.tick(STEP, Vector2.ZERO, false)
		var destination := "Watchman's Hut" if depth == 0 else "Wise Woman's House"
		_check(destination in yard._passage.text, "Identify the house before entering")
		_press_f()
		var home: Plan = yard._stage.plan
		var stand = yard._stage.display
		var pack = yard.inventory.pack
		var goods := home.stand_items.duplicate()
		_check(home.location_name() == destination and yard._encounter.cleared() and stand.visible
			and not yard._near_display(), "Enter a safe house away from the goods")
		if depth == 0:
			_check(goods == [&"oak_buckler", &"falchion", &"pistol"], "The starting rack offers three weapons")
		else:
			_check(home == plan.special_plan() and goods.size() == 1 and goods[0] in EmberGuard.STAFFS,
				"The portal street altar offers one staff")
		var sounds: Array[StringName] = []
		yard.sound_event.connect(func(id, _where): sounds.append(id))
		var facing := -1 if home.watchman else 1
		yard.guard.position = stand.approach(facing)
		yard.tick(STEP, Vector2.ZERO, false)
		_check("Take" in yard._passage.text and yard._passage.visible, "F prompt at the stand")
		_press_f()
		yard.tick(Loot.TAKE - 0.01, Vector2.ZERO, false)
		_check(yard.motion.combat_state() == &"loot" and yard.motion.facing() == facing
			and home.stand_items == goods and not sounds.has(&"loot_pickup"), "No grant before hand contact")
		yard.restart_encounter()
		_check(home.stand_items == goods, "Restarting mid pickup keeps the original items")
		yard.guard.position = stand.approach(facing) + Vector2(0, 36)
		_press_f()
		for frame in 140:
			yard.tick(STEP, Vector2.ZERO, false)
			if home.stand_items.is_empty():
				break
		_check(home.stand_items.is_empty() and yard._loot_popups.active_count() == goods.size()
			and sounds.count(&"loot_pickup") == 1, "One sound and a popup per item at pickup")
		var color: Color = yard._loot_popups._live[0].name_color
		_check(color == (yard.inventory.Grid.STAFF_GREEN if home.herbalist else yard.LootPopups.PAPER),
			"Only staff names are green in the pickup card")
		yard.tick(Loot.DURATION, Vector2.ZERO, false)
		_check(not yard._near_display() and not yard.request_interaction()
			and yard.guard.held_item(&"near") == &"dagger" and yard.guard.held_item(&"far").is_empty(),
			"Pack the items without replacing current hands or allowing a duplicate pickup")
		yard.guard.position = home.exit
		_check(yard.request_passage() and yard._stage.plan == plan and yard.request_passage()
			and yard._stage.plan == home and home.stand_items.is_empty(), "Return through the same door without restocking")
		yard.restart_encounter()
		for id in goods:
			_check(pack.owned_count(id) == 1,
				"Exactly one extra copy of " + id)
		if home.watchman:
			_check(not pack.advanced_gear and yard._owns_loadout(&"oak_buckler"),
				"The first weapon rack supplies the complete shield and sword loadout")
		_check(home.stand_items.is_empty(), "Restarting cannot duplicate the display")
		if home.watchman:
			yard._new_run()
			yard.guard.position = Plan.YARD_HOUSE
			_check(yard.request_passage() and yard._stage.plan != home and yard._stage.plan.stand_items == goods
				and pack.owned_count(&"pistol") == 0, "A fresh run replaces the looted rack and resets the bag")
		yard.free()

		# The optional square visit is requested by tapping its shield.
		yard = MAIN.instantiate()
		root.add_child(yard)
		yard.set_physics_process(false)
		yard.set_combat_effects(false)
		plan = _approach_display_house(yard, depth)
		yard.set_autoplay(true)
		if depth == 0:
			yard._autoplay.visit_square_house = true
		var visited := false
		for frame in 60 * 35:
			yard.tick(STEP, Vector2.ZERO, false)
			if yard._stage.plan.indoors:
				visited = true
			elif visited:
				break
		var display_room: Plan = yard._yard_hut if depth == 0 else plan.special_plan()
		_check(visited and display_room.stand_items.is_empty() and yard._stage.plan == plan
			and (not yard._in_crypt if depth == 0 else plan.house_cleared),
			"Autoplay visits the stand and returns outside")
		for id in goods:
			_check(yard.inventory.pack.owned_count(id) == 1,
				"Autoplay collects " + id)
		yard.free()
