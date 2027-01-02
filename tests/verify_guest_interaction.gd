extends SceneTree
## Only the player at a prop interacts. The party shares its contents.
const Main := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Loot := preload("res://actors/ember_guard/guard_loot.gd")
const Supply := preload("res://game/ammo_drop.gd")
const Pack := preload("res://game/guard_backpack.gd")
const STEP := 1.0 / 60.0

var yard
var hero: Dictionary
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
	else:
		print("PASS ", label)


func _step(frames: int) -> void:
	for frame in frames:
		yard.tick(STEP, Vector2.ZERO, false)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard.start_coop()
	yard.party.join(2)
	hero = yard.party.guests[2]
	_starter_gear()
	_controls()
	var appearance := _look(hero.rig)
	_watchman_hut()
	_search_and_travel()
	_check(_look(hero.rig) == appearance, "P2 keeps their style between rooms")
	_chest_and_well()
	_floor_loot()
	_house_and_shop()
	_camera()
	yard.free()
	print("Guest interaction failures: ", failures)
	quit(int(failures != 0))


func _dagger_only(rig: EmberGuard, pack: Pack, motion) -> bool:
	return motion.get_stance() == &"relaxed" and rig.armor_rating() == 0 \
		and rig.held_item(&"near") == &"dagger" and rig.held_item(&"far").is_empty() \
		and pack.owned_count(&"dagger") == 1 and rig.helmet_id().is_empty() and rig.amulet_id().is_empty() \
		and rig.armor_id() == Pack.BASE_OUTFIT.armor and rig.equipped_leg_set() == Pack.BASE_OUTFIT.legs


func _look(actor: EmberGuard) -> Array:
	return [actor.equipped_hairstyle(), actor.equipped_hair_color(), actor.equipped_beard(), actor.equipped_moustache()]


func _starter_gear() -> void:
	var group = yard.party
	_check(_dagger_only(yard.guard, yard.inventory.pack, yard.motion)
		and not yard.inventory.pack.items.any(func(item): return item.available > 0),
		"P1 starts relaxed with one dagger and an empty bag")
	group.join(3)
	group.join(4)
	var styles := []
	var faces := []
	for actor in [yard.guard, hero.rig, group.guests[3].rig, group.guests[4].rig]:
		var look := _look(actor)
		var face := look.slice(2)
		_check(look[0] not in styles and face not in faces and face != [&"", &""],
			"Different hairstyle and facial hair in slot %d" % (styles.size() + 1))
		styles.append(look[0])
		faces.append(face)
		_check(not actor.get_part(&"near_pauldron").visible and not actor.get_part(&"near_bracer").visible,
			"Base clothes hide the detachable armor")
	var fourth := _look(group.guests[4].rig)
	for player in group.guests.values():
		_check(_dagger_only(player.rig, player.pack, player.motion)
			and not player.pack.items.any(func(item): return item.available > 0),
			"P%d starts relaxed with only the dagger and base outfit" % player.slot)
	var fourth_rig: EmberGuard = group.guests[4].rig
	fourth_rig.equip_armor(&"blacksteel")
	_check(fourth_rig.get_part(&"near_pauldron").visible and fourth_rig.get_part(&"near_bracer").visible
		and fourth_rig.armor_rating() == 26, "Found armor restores both guards and protection")
	fourth_rig.equip_armor(&"")
	_check(not fourth_rig.get_part(&"near_pauldron").visible and not fourth_rig.get_part(&"near_bracer").visible
		and fourth_rig.armor_rating() == 0, "Removing armor restores the plain clothes")
	group.guests[4].pack.collect(&"smg")
	group.guests[4].pack.collect(&"light", &"ammo", 30)
	group.leave(4)
	group.join(4)
	var replacement = group.guests[4]
	_check(_look(replacement.rig) == fourth, "A reused slot has the same appearance")
	_check(_dagger_only(replacement.rig, replacement.pack, replacement.motion)
		and replacement.pack.owned_count(&"smg") == 1 and yard.inventory.pack.owned_count(&"smg") == 1
		and replacement.pack.item_count(&"light") == 30 and hero.pack.item_count(&"light") == 30,
		"A reconnected guest starts with a dagger and sees the preserved loot without duplicates")
	group.leave(4)
	group.leave(3)


func _search_and_travel() -> void:
	var plan := Plan.new(1, 303)
	plan.enemies.clear()
	plan.props = PackedVector2Array([Vector2(350, 566)])
	yard._stage.plan = plan
	yard.guard.position = Plan.YARD_HOUSE
	hero.rig.position = yard.Contracts.BOARD
	_check(yard._active_chest() == null and yard.interaction_hint(hero) == "Guild contracts"
		and yard.guest_interact(hero) and yard.contracts.operator_slot == 2,
		"P2 can open the board to the right of the watchman's hut")
	yard.party.command([2, "action", "close"])
	hero.rig.position = Vector2(585, 487)
	_check(yard.interaction_hint(hero) == "Search" and yard.guest_interact(hero),
		"P2 chooses the nearby search site even though P1 is at the door")
	_step(30)
	_check(hero.motion.combat_state() == &"loot" and yard._props.search.nearby(hero.rig.position)
		and not yard._in_crypt, "Kneel before taking any resources")
	_step(52)
	var materials := func(item: Dictionary): return item.slot == &"resource" and item.stock > 0
	_check(hero.pack.items.any(materials) and yard.inventory.pack.items.any(materials)
		and not yard.guest_interact(hero), "The guest's search adds materials to the shared bag once")
	yard.guard.position = Vector2(670, 600)
	hero.rig.position = Plan.YARD_HOUSE
	_check(yard.guest_interact(hero) and not yard._in_crypt and yard.party.doors.label(2) == "Ready 1/2",
		"P2 cannot take everyone into the watchman's hut alone")
	_check(yard.guest_interact(hero) and not yard._in_crypt, "Repeated presses count once")
	hero.rig.position = Vector2(700, 600)
	_step(2)
	_check(yard.party.doors.ready.is_empty(), "Walking away withdraws readiness")
	yard.guard.position = Plan.YARD_HOUSE
	hero.rig.position = Plan.YARD_HOUSE
	yard.party.join(3)
	_check(yard.guest_interact(hero) and yard.request_interaction() and not yard._in_crypt
		and yard.party.doors.label(1) == "Ready 2/3",
		"A third player must confirm too")
	yard.party.leave(3)
	_check(not yard._in_crypt and yard.party.doors.ready.is_empty(), "Leaving does not force a transition")
	_check(yard.guest_interact(hero) and yard.request_interaction() and yard._stage.plan.watchman,
		"Host can confirm after guest at the same door")
	_both_through(yard._stage.plan.exit)
	yard._set_room(true)
	hero.rig.position = plan.exit
	_check(yard.guest_interact(hero) and yard._stage.plan == plan
		and yard.party.doors.ready.get(2) == &"next" and yard.party.doors.label(2) == "Ready 1/2",
		"P2 can vote at the open east gate immediately, but P1 must agree")
	yard.guard.position = Plan.ENTRY
	_check(yard.request_interaction() and yard._stage.plan == plan and yard.party.doors.label(1) == "Ready 1/2",
		"Different doors never combine votes")
	hero.rig.position = Plan.ENTRY
	_check(yard.guest_interact(hero) and not yard._in_crypt, "P2 returns to Market Square")
	hero.rig.position = yard.Contracts.BOARD
	_check(yard.guest_interact(hero) and yard.contracts.choice == 1 and yard.contracts.operator_slot == 2,
		"P2 opens the board with the current contract selected")
	yard.party.command([2, "action", "key", "Enter"])
	_check(yard._in_crypt and yard._stage.plan == plan and yard.party.doors.ready.is_empty(),
		"P2 resumes the same street from the guild board")


func _chest_and_well() -> void:
	var box = yard._active_chest()
	var item: StringName = box.reward()
	var before: int = hero.pack.owned_count(item)
	var host: int = yard.inventory.pack.owned_count(item)
	hero.rig.position = box.position - Loot.CHEST_OFFSET
	yard.guard.position = hero.rig.position - Vector2(180, 0)
	_check(yard.interaction_hint(hero) == "Open chest" and yard.guest_interact(hero),
		"P2 opens the chest from its own position")
	_step(34)
	_check(box.is_open() and box.has_loot() and hero.pack.owned_count(item) == before,
		"P1 being far away does not close the chest before the guest reaches inside")
	_step(50)
	_check(hero.pack.owned_count(item) == before + 1 and yard.inventory.pack.owned_count(item) == host + 1
		and not box.has_loot(), "The guest loots a weapon into the shared bag")
	for id in [EmberGuard.MANA_AMULET, EmberGuard.CRIT_MEDALLION]:
		_check(hero.pack.owned_count(id) == 0 and yard.inventory.pack.owned_count(id) == 0,
			"Opening the chest grants neither guard a %s" % id)
	_check(yard.knows_lightning and hero.rig.held_item(&"near") == &"dagger",
		"The book benefits the run without replacing held equipment")
	hero.rig.position = yard._stage.well.position + Vector2(0, 60)
	yard.refill_mana()
	hero.mana = hero.max_mana
	hero.health = 59
	_check(yard.needs_well() and "Drink" in yard.interaction_hint(hero),
		"Missing guest HP alone makes the shared well useful")
	yard.set_training_health(&"player", 38)
	yard.mana = 2
	hero.mana = 4
	yard.party.join(3)
	var fallen: Dictionary = yard.party.guests[3]
	fallen.health = 0
	fallen.mana = 0
	_check(yard.guest_interact(hero) and yard.mana == yard.max_mana() and hero.mana == hero.max_mana
		and yard._health.player == yard.MAX_HEALTH and hero.health == yard.MAX_HEALTH
		and yard._stage.well.spent, "P2 restores HP and mana for both living players")
	_check(fallen.health == 0 and fallen.mana == 0 and not yard.needs_well(),
		"A well cannot revive a fallen teammate")
	yard.party.leave(3)


func _floor_loot() -> void:
	var props = yard._props
	props._barrel_rewards[0] = &"shell"
	_check(props.break_object(0, Vector2.RIGHT), "Shatter a cask")
	var before: int = hero.pack.item_count(&"shell")
	var host_ammo: int = yard.inventory.pack.item_count(&"shell")
	var gold: int = yard._gold
	hero.rig.position = props._gold[0].position
	yard.guard.position = hero.rig.position + Vector2(25, 0)
	_step(1)
	_check(yard._gold == gold + props.GoldPile.COINS.size() and yard.party._vitals(hero).gold == yard._gold
		and hero.pack.item_count(&"shell") == before + Supply.TYPES.shell.count
		and yard.inventory.pack.item_count(&"shell") == host_ammo + Supply.TYPES.shell.count,
		"P2 collects one stack of ammunition and one pile of coins for the whole party")
	var collected: int = yard._gold
	yard.guard.position = props._gold[0].position
	hero.rig.position += Vector2.RIGHT * 64
	_step(4)
	_check(yard._gold == collected and props._gold[0]._target.x > 40
		and yard.inventory.pack.item_count(&"shell") == host_ammo + Supply.TYPES.shell.count,
		"Coins follow their first collector and cannot be awarded twice")


func _both_through(door: Vector2) -> void:
	hero.rig.position = door
	yard.guard.position = door
	_check(yard.request_interaction() and yard.party.doors.label(1) == "Ready 1/2", "P1 waits at %s" % door)
	_check(yard.guest_interact(hero) and yard.party.doors.ready.is_empty(), "P2 confirms the same door")


func _watchman_hut() -> void:
	var street = yard._stage.plan
	_both_through(Plan.YARD_HOUSE)
	_check(yard._stage.plan.watchman and yard._encounter.cleared() and yard._encounter.living_count() == 0,
		"P2 can enter the peaceful watchman's hut before visiting Lantern Row")
	hero.rig.position = yard._stage.display.approach(-1)
	_check(yard.interaction_hint(hero) == "Take weapons" and yard.guest_interact(hero), "Approach the weapon rack")
	_step(88)
	for id in [&"oak_buckler", &"falchion", &"pistol"]:
		_check(hero.pack.owned_count(id) == 1 and yard.inventory.pack.owned_count(id) == 1,
			"P2 takes one %s from the rack for the party" % id)
	_check(not yard.guest_interact(hero), "P2 cannot take the weapons twice")
	_both_through(yard._stage.plan.exit)
	_check(not yard._in_crypt and yard._stage.plan == street, "The hut leads back to Market Square")
	_both_through(Plan.YARD_HOUSE)
	yard.guard.position = yard._stage.display.approach(-1)
	_check(yard._stage.plan.watchman and yard._stage.plan.stand_items.is_empty() and not yard.request_interaction(),
		"P1 can revisit the hut but cannot refill the shared rack")
	_both_through(yard._stage.plan.exit)


func _house_and_shop() -> void:
	var street = yard._stage.plan
	_check(not hero.pack.advanced_gear and yard.party.equip(hero, &"oak_buckler") and hero.rig.has_shield()
		and hero.rig.held_item(&"far") == &"falchion", "P2 can equip the rack's shield and sword before the portal")
	_both_through(street.house)
	hero.rig.position = yard._stage.plan.exit
	_check(yard._stage.plan.indoors and not yard._stage.plan.watchman and yard._encounter.living_count() == 4
		and yard._active_chest() != null and not yard.request_passage(hero),
		"Lantern Row's indoor patrol guards a chest and locks the guest's exit")
	for id in yard._encounter.live_positions():
		yard._encounter.trap_hit(id, 1000)
	_step(90)
	_both_through(yard._stage.plan.exit)
	_check(yard._stage.plan == street and street.house_cleared, "P2 leads everyone outside after the fight")
	var shop_street := Plan.new(2, 303)
	shop_street.enemies.clear()
	yard._stage._upcoming = shop_street
	_both_through(street.exit)
	_check(yard._stage.plan == shop_street, "P2 crosses the open east gate")
	_both_through(shop_street.house)
	_check(yard._stage.plan.merchant and yard._active_chest() == null,
		"P2 enters the trader's house without the previous house's chest")
	hero.rig.position = yard._stage.merchant.position + Vector2(38, 35)
	_check(yard.interaction_hint(hero) == "Trade" and yard.guest_interact(hero)
		and yard.party.menus.owner == 2 and yard.party.menus.trade._pack == hero.pack
		and yard.party.menus.trade.gold == yard._gold, "P2 opens the shop using the shared purse")
	_check(yard.party.menus.trade._offers.all(func(item): return item.slot != &"weapon" or item.id in Loot.BASIC_REWARDS),
		"The guest's merchant also respects the early weapon pool")
	yard.party.menus.request(2, "close")
	yard.inventory.pack.add_resource(&"ingot", 2)
	hero.pack.add_resource(&"ruby", 1)
	_check(not hero.pack.advanced_gear and hero.pack.craft(&"ruby_staff")
		and hero.pack.owned_count(&"ruby_staff") == 1 and yard.inventory.pack.owned_count(&"ruby_staff") == 1,
		"P2 can craft a shared staff before portal victory")
	yard._unlock_advanced_gear()
	yard.party.join(3)
	_check(hero.pack.advanced_gear and yard.party.guests[3].pack.advanced_gear,
		"Portal victory unlocks gear for current guests and late arrivals")
	yard.party.leave(3)


func _controls() -> void:
	var group = yard.party
	yard.inventory.pack.collect(Pack.POTION, &"consumable")
	hero.pack.select_consumable(hero.pack.entry(Pack.POTION).index)
	var count: int = hero.pack.quick_count()
	var host: int = yard.inventory.pack.quick_count()
	hero.health = 40
	group.command([2, "action", "inventory"])
	hero.inventory._selected = hero.pack.entry(Pack.POTION).index
	group.command([2, "action", "key", "Digit4"])
	group.command([2, "action", "close"])
	var host_hud: Dictionary = group._vitals(group._host)
	var guest_hud: Dictionary = group._vitals(hero)
	_check(host_hud.quickSlots.size() == 4 and guest_hud.quickSlots.size() == 4
		and host_hud.quickSlots[0].id == Pack.POTION and host_hud.quickSlots[3].id == Pack.MOLOTOV
		and guest_hud.quickSlots[3].id == Pack.POTION and guest_hud.quickSlots[0].id == Pack.MOLOTOV,
		"P2 rebinding does not affect P1's personal HUD")
	for invalid in [-1, 3.5, "3", 4]:
		group.command([2, "action", "quick", invalid])
	_check(hero.motion.combat_state() != &"drink", "Invalid guest shortcut requests are ignored")
	group.command([2, "action", "quick", 3.0])
	_check(hero.motion.combat_state() == &"drink" and hero.pack.quick_count(3) == count,
		"P2 raises the bottle before using it")
	_step(85)
	_check(hero.health == yard.MAX_HEALTH and count == 1 and hero.pack.quick_count(3) == count - 1
		and yard.inventory.pack.quick_count() == host - 1,
		"P2 fully heals from P1's pickup and both quick slots show one fewer potion")
	group.command([2, "action", "pace"])
	_check(not hero.running and yard._run_locked, "Pace switches independently")
	group.command([2, "action", "pace"])
	hero.pack.collect(&"greatsword")
	group.command([2, "action", "hotbar", 5])
	group.command([2, "action", "cycle", 1])
	_check(hero.rig.held_item(&"near") == &"dagger" and hero.rig.held_item(&"far").is_empty(),
		"Legacy wheel and number commands cannot change even an owned weapon")
	group.command([2, "action", "inventory"])
	group.command([2, "action", "key", "KeyQ"])
	_check(hero.pack.active_preset == 0, "Q does not change the guest's weapons in the inventory")
	group.command([2, "action", "key", "KeyE"])
	_check(hero.pack.active_preset == 1 and hero.rig.held_item(&"near").is_empty()
		and yard.inventory.pack.active_preset == 0, "E in P2's inventory selects P2's empty second set")
	group.command([2, "action", "close"])
	_check(group.equip(hero, &"greatsword"), "Set up the guest's second set")
	group.command([2, "action", "preset"])
	_check(hero.rig.held_item(&"near") == &"dagger", "E restores the starter set")
	group.command([2, "action", "preset"])
	_check(hero.rig.held_item(&"near") == &"greatsword" and hero.rig.held_item(&"far").is_empty(),
		"The guest's two-handed weapon survives switching back and forth")
	group.command([2, "action", "preset"])


func _camera() -> void:
	yard._leave_house()
	var group = yard.party
	yard.guard.position.x = 240
	hero.rig.position.x = 1340
	_check(group.frame_party() == 790, "Camera centers both players")
	hero.rig.position.x += 48
	group.frame_party()
	_check(yard.guard.position.x == 240 and hero.rig.position.x == 1360,
		"A guest running ahead does not drag a stationary host")
	yard.guard.position.x -= 48
	group.frame_party()
	_check(yard.guard.position.x == 240 and hero.rig.position.x == 1360,
		"A host running ahead does not drag a stationary guest")
	yard._health.player = 0
	_check(group.frame_party() == hero.rig.position.x, "P2 can lead the camera while P1 is down")
