extends SceneTree
## Exercise the shared armor stand through real room transitions and loot animations.
const Main := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Pack := preload("res://game/guard_backpack.gd")
const Stand := preload("res://game/armor_stand.gd")
const STEP := 1.0 / 60.0
var yard
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _step(frames: int) -> void:
	for i in frames:
		yard.tick(STEP, Vector2.ZERO, false)


func _run() -> void:
	var ratings := {&"leather": 16, &"grove": 21, &"bone": 27, &"hauberk": 30,
		&"chainmail": 32, &"scale": 34, &"frostfang": 37, &"blacksteel": 42, &"forge": 45, &"plate": 50}
	var previous := 0
	for kit: StringName in ratings:
		var total: int = ratings[kit]
		var helmet := EmberGuard.HELMET_EQUIPMENT.for_armor(kit)
		_check(EmberGuard.armor_value(&"torso", kit) + EmberGuard.armor_value(&"legs", kit)
			+ EmberGuard.armor_value(&"helmet", helmet) == total, "Full protection for %s" % kit)
		for worn in range(previous, total):
			_check(Stand.upgrade_for(worn) == kit, "Next complete set at %d%% protection is %s" % [worn, kit])
		previous = total
	for depth in range(1, 25):
		var street := Plan.new(depth, 17)
		_check(street.smithy_house == (depth % 8 == 3), "Smithy schedule on street %d" % depth)
		if street.smithy_house:
			_check(street.special_house and street.special_plan().smithy and not street.house.is_zero_approx(),
				"Street %d has a reachable smithy" % depth)
	_guest_pickup()
	_mixed_bodies()
	_plate_cap()
	_autoplay()
	print("Smithy failures: ", failures)
	quit(int(failures != 0))


func _street(coop := false, legacy := false) -> Plan:
	yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	if coop:
		yard.start_coop()
		yard.party.join(2)
	if legacy:
		yard.guard.set_body_type(&"ember_guard")
		if coop:
			yard.party.guests[2].rig.set_body_type(&"ember_guard")
	var street := Plan.new(3, 17)
	street.enemies.clear()
	street.props.clear()
	street.chest_reward = &""
	yard._stage.plan = street
	_door(yard.YARD_DOOR)
	_check(yard._stage.marker.visible and yard._encounter.cleared(), "Cleared street offers the smithy")
	return street


func _door(point: Vector2) -> void:
	yard.guard.position = point
	if yard.party:
		var guest: Dictionary = yard.party.guests[2]
		guest.rig.position = point
		_check(yard.guest_interact(guest), "Guest confirms door")
	_check(yard.request_passage(), "Host confirms door")


func _stock(pack: Pack, family: StringName, count: int) -> bool:
	var helmet := EmberGuard.HELMET_EQUIPMENT.for_armor(family)
	var slots := 0
	for item in pack.items:
		if item.slot in Pack.OUTFIT and item.id == (helmet if item.slot == &"helmet" else family):
			if item.stock != count:
				return false
			slots += 1
	return slots == Pack.OUTFIT.size()


func _guest_pickup() -> void:
	var street := _street(true, true)
	var guest: Dictionary = yard.party.guests[2]
	var host: Pack = yard.inventory.pack
	host.collect(&"plate", &"armor")
	host.collect(&"plate", &"legs")
	host.collect(&"plate_helmet", &"helmet")
	# The guest has 23% worn protection. Counting the shield would incorrectly yield Forge.
	guest.pack.collect(&"leather", &"armor")
	guest.pack.collect(&"plate", &"legs")
	guest.pack.collect(&"leather_cap", &"helmet")
	_check(guest.rig.equip_hand(&"near", &"oak_buckler"), "Guest equips a shield before entering")
	guest.pack.reconcile()
	_door(street.house)
	var home: Plan = yard._stage.plan
	_check(home.smithy and yard._encounter.cleared() and home.stand_items == [&"bone"],
		"Offer the next complete set above the weakest party member without the shield bonus")
	guest.rig.position = yard._stage.display.approach(1)
	_check("Take" in yard.interaction_hint(guest) and yard.guest_interact(guest), "Guest starts taking armor")
	_step(30)
	_check(_stock(guest.pack, &"bone", 0) and not home.stand_items.is_empty(), "Wait for hand contact")
	yard.guard.position = yard._stage.display.approach(-1)
	_check(yard.request_interaction(), "Host also reaches for the unclaimed set")
	_step(90)
	_check(_stock(guest.pack, &"bone", 1) and _stock(host, &"bone", 0)
		and home.stand_items.is_empty(), "One complete set goes to the collector")
	_check(guest.rig.armor_id() == &"bone" and guest.rig.helmet_id() == &"bone_helmet"
		and guest.rig.equipped_leg_set() == &"plate" and guest.rig.has_shield(),
		"Upgrade only weaker pieces and keep the shield")
	_door(home.exit)
	_door(street.house)
	_check(yard._stage.plan == home and home.stand_items.is_empty(), "Returning cannot duplicate a set")
	yard.free()


func _mixed_bodies() -> void:
	var street := _street(true, true)
	_door(street.house)
	var guest: Dictionary = yard.party.guests[2]
	var home: Plan = yard._stage.plan
	_check(home.stand_items == [&"leather"], "Ember Guard party can take Leather")
	guest.rig.set_body_type(&"smith")
	_step(2)
	_check(home.stand_items == [&"grove"], "Changing body at equal protection refits the shared stand")
	_check(Stand.upgrade_for(27, true) == &"hauberk" and Stand.upgrade_for(30, true) == &"scale"
		and Stand.upgrade_for(37, true) == &"blacksteel" and Stand.upgrade_for(45, true) == &"forge",
		"A Smith party skips Chainmail and caps at Forge")
	guest.rig.position = yard._stage.display.approach(1)
	_check(yard.guest_interact(guest), "Smith guest reaches for shared gear")
	_step(90)
	_check(_stock(guest.pack, &"grove", 1) and guest.rig.outfit_rating() == 21, "Smith guest equips the full set")
	yard.free()


func _plate_cap() -> void:
	var street := _street(false, true)
	var pack: Pack = yard.inventory.pack
	_door(street.house)
	_check(yard._stage.plan.stand_items == [&"leather"], "Base outfit starts with a leather offer")
	# A player may change gear inside the smithy before taking the set.
	pack.collect(&"plate", &"armor")
	pack.collect(&"plate", &"legs")
	pack.collect(&"plate_helmet", &"helmet")
	yard.guard.position = yard._stage.display.approach(1)
	_step(2)
	_check(yard._stage.plan.stand_items == [&"plate"] and "Plate" in yard._passage.text,
		"The smithy refreshes the displayed set after a gear change inside")
	_check(yard.request_interaction(), "The best-equipped solo player can still claim the stand")
	_step(90)
	_check(_stock(pack, &"plate", 2), "At maximum protection the spare set is still complete")
	yard.free()


func _autoplay() -> void:
	var street := _street()
	yard.set_autoplay(true)
	for i in 60 * 20:
		yard.tick(STEP, Vector2.ZERO, false)
		if street.house_cleared:
			break
	_check(street.house_cleared and yard._stage.plan == street and _stock(yard.inventory.pack, &"grove", 1)
		and yard.guard.armor_rating() == 21, "Unarmored Smith takes Grove, equips it and returns outside")
	yard.free()
