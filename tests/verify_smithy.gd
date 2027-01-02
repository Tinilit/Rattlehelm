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
	for kit: StringName in ratings:
		var total: int = ratings[kit]
		var helmet := EmberGuard.HELMET_EQUIPMENT.for_armor(kit)
		_check(EmberGuard.armor_value(&"torso", kit) + EmberGuard.armor_value(&"legs", kit)
			+ EmberGuard.armor_value(&"helmet", helmet) == total, "Base protection before set bonus for %s" % kit)
	for advanced: bool in [false, true]:
		var previous := 0
		var families := [&"hauberk", &"scale", &"blacksteel"]
		if advanced:
			families.append(&"forge")
		for kit: StringName in families:
			var full: int = ratings[kit] + EmberGuard.SET_ARMOR
			for worn in range(previous, full):
				_check(Stand.upgrade_for(worn, advanced) == kit, "Next complete set at %d%% protection is %s" % [worn, kit])
			previous = full
		_check(Stand.upgrade_for(50, advanced) == families.back(), "Spare sets respect the portal unlock")
	for depth in range(1, 25):
		var street := Plan.new(depth, 17)
		_check(street.smithy_house == (depth % 8 == 3), "Smithy schedule on street %d" % depth)
		if street.smithy_house:
			_check(street.special_house and street.special_plan().smithy and not street.house.is_zero_approx(),
				"Street %d has a reachable smithy" % depth)
	_guest_pickup()
	_mixed_bodies()
	_armor_cap(3, &"blacksteel")
	_armor_cap(11, &"forge")
	_autoplay()
	print("Smithy failures: ", failures)
	quit(int(failures != 0))


func _street(coop := false, legacy := false, depth := 3) -> Plan:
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
	var street := Plan.new(depth, 17)
	street.enemies.clear()
	street.props.clear()
	street.chest_reward = &""
	yard._stage.plan = street
	yard._set_room(true)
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
	# The guest has 23% worn protection. Counting the shield would incorrectly yield Blacksteel.
	guest.pack.collect(&"leather", &"armor")
	guest.pack.collect(&"plate", &"legs")
	guest.pack.collect(&"leather_cap", &"helmet")
	_check(guest.rig.equip_hand(&"near", &"oak_buckler"), "Guest equips a shield before entering")
	guest.pack.reconcile()
	_door(street.house)
	var home: Plan = yard._stage.plan
	_check(home.smithy and yard._encounter.cleared() and home.stand_items == [&"hauberk"],
		"Offer the next complete set above the weakest party member without the shield bonus")
	guest.rig.position = yard._stage.display.approach(1)
	_check("Take" in yard.interaction_hint(guest) and yard.guest_interact(guest), "Guest starts taking armor")
	_step(30)
	_check(_stock(guest.pack, &"hauberk", 0) and not home.stand_items.is_empty(), "Wait for hand contact")
	yard.guard.position = yard._stage.display.approach(-1)
	_check(yard.request_interaction(), "Host also reaches for the unclaimed set")
	_step(90)
	_check(_stock(guest.pack, &"hauberk", 1) and _stock(host, &"hauberk", 1)
		and home.stand_items.is_empty(), "The shared stand grants exactly one complete set")
	for item in host.items:
		if item.id in [&"hauberk", &"hauberk_helmet"]:
			_check(item.available == 0, "All three Hauberk pieces are worn")
		elif item.id == &"plate" and item.slot == &"legs":
			_check(item.available == 1, "The guest returns the spare Plate leggings to the shared bag")
	_check(guest.rig.armor_id() == &"hauberk" and guest.rig.helmet_id() == &"hauberk_helmet"
		and guest.rig.equipped_leg_set() == &"hauberk" and guest.rig.has_shield() and guest.rig.outfit_rating() == 35,
		"Full Hauberk beats the 34% mix with Plate legs and keeps the shield")
	_door(home.exit)
	_door(street.house)
	_check(yard._stage.plan == home and home.stand_items.is_empty(), "Returning cannot duplicate a set")
	yard.free()


func _mixed_bodies() -> void:
	var street := _street(true, true)
	_door(street.house)
	var guest: Dictionary = yard.party.guests[2]
	var home: Plan = yard._stage.plan
	_check(home.stand_items == [&"hauberk"], "Ember Guard party starts with Hauberk")
	guest.rig.set_body_type(&"smith")
	_step(2)
	_check(home.stand_items == [&"hauberk"], "Changing body keeps the same wearable shared reward")
	guest.rig.position = yard._stage.display.approach(1)
	_check(yard.guest_interact(guest), "Smith guest reaches for shared gear")
	_step(90)
	_check(_stock(guest.pack, &"hauberk", 1) and guest.rig.outfit_rating() == 35 and yard.guard.outfit_rating() == 0,
		"Only the guest wearing the shared set gains its bonus")
	yard.free()


func _armor_cap(depth: int, family: StringName) -> void:
	var street := _street(false, false, depth)
	var pack: Pack = yard.inventory.pack
	_door(street.house)
	_check(yard._stage.plan.stand_items == [&"hauberk"], "Base outfit starts with a Hauberk offer")
	# A player may change gear inside the smithy before taking the set.
	pack.collect(&"blacksteel", &"armor")
	pack.collect(&"blacksteel", &"legs")
	pack.collect(&"blacksteel_helmet", &"helmet")
	yard.guard.position = yard._stage.display.approach(1)
	_step(2)
	_check(yard._stage.plan.stand_items == [family] and yard.guard.armor_info(family).label in yard._passage.text,
		"Street %d caps at %s and updates when changing gear" % [depth, family])
	_check(yard.request_interaction(), "The player can claim the best available set")
	_step(90)
	_check(_stock(pack, family, 2 if depth == 3 else 1) and yard.guard.outfit_rating() == (47 if depth == 3 else 50),
		"Blacksteel repeats before the portal and upgrades to Forge afterwards")
	yard.free()


func _autoplay() -> void:
	var street := _street()
	yard.set_autoplay(true)
	for i in 60 * 20:
		yard.tick(STEP, Vector2.ZERO, false)
		if street.house_cleared:
			break
	_check(street.house_cleared and yard._stage.plan == street and _stock(yard.inventory.pack, &"hauberk", 1)
		and yard.guard.armor_rating() == 35, "Unarmored Smith takes Hauberk, equips it and returns outside")
	yard.free()
