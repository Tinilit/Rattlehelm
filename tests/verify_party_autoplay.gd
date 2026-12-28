extends SceneTree
## Guest autoplay must exercise the same bodies, ammunition and pickups as manual input.
const Main := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const STEP := 1.0 / 60.0
var yard
var party
var guest: Dictionary
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _step(count: int) -> void:
	for frame in count:
		yard.tick(STEP, Vector2.ZERO, false)


func _run() -> void:
	seed(725)
	root.size = Vector2i(1280, 720)
	yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard.start_coop()
	party = yard.party
	var host_start: Vector2 = yard.guard.position
	for slot in [4, 3, 2]:
		party.join(slot)
		guest = party.guests[slot]
		party.toggle_auto(guest)
		guest.rig.position = Vector2(160, 605)
		_step(120)
		_check(guest.rig.position.distance_to(host_start) < 150, "P%d follows the leader around the rack" % slot)
		if slot != 2:
			party.leave(slot)
	_check(party.equip(guest, &"emerald_staff", true), "Choose a healing staff in the yard")
	guest.auto._weapon()
	_check(guest.rig.held_item(&"near") == &"dagger" and guest.rig.held_item(&"far") == &"emerald_staff",
		"P2 keeps the healing staff and draws the owned dagger")
	yard.set_training_health(&"player", 40)
	_step(90)
	_check(yard._health.player == 100 and guest.mana == 75 and yard.mana == 90,
		"Guest heals a hurt leader with its own staff and mana")
	_check(yard.guard.position == host_start and yard._autoplay == null, "Guest does not move P1 or switch on host autoplay")
	_check(party.equip(guest, &"dagger"), "Fight with the starter dagger alone")
	var plan := Plan.new(1, 12)
	plan.enemies = PackedVector2Array([Vector2(525, 548)])
	plan.props = PackedVector2Array([Vector2(415, 615)])
	plan.chest_position = Vector2.ZERO
	plan.chest_reward = &""
	yard._stage.plan = plan
	yard.guard.position = yard.YARD_DOOR
	_check(yard.request_passage(), "Host confirms at street entrance")
	_step(260)
	_check(not yard._in_crypt and yard._near_passage(guest.rig), "Auto follows to the door and waits for explicit F")
	party.command([2, "action", "interact"])
	_check(yard._in_crypt, "A guest in autoplay can explicitly agree to travel")
	yard._encounter.critical_chance = 0
	for frame in 360:
		_step(1)
		if yard._encounter.cleared():
			break
	_check(yard._encounter.cleared() and guest.serial >= 0, "Guest closes distance and clears a real melee encounter")
	_check(yard._health.player == 100, "Leader behind the fighter takes no friendly damage")
	_step(180)
	_check(yard._props.footprints().is_empty() and guest.gold > 0 and yard._gold == 0,
		"Guest breaks a nearby pot and receives its gold after the fight")
	party.command([2, "input", -1, 0, 0.1, 0.5, 0])
	_check(guest.auto == null and guest.axis.x == -1, "Manual movement takes control back without an extra tick")
	guest.pack.collect(&"pistol")
	_check(yard.restart_encounter() and party.equip(guest, &"pistol"), "Equip P2's own pistol")
	var rounds: Dictionary = guest.motion.ammo(&"near")
	guest.motion.ammunition().take_reserve(rounds.type, rounds.reserve)
	for i in rounds.loaded - 1:
		guest.motion.consume_round(&"near")
	party.command([2, "action", "auto"])
	_step(90)
	_check(guest.auto != null and guest.rig.held_item(&"near") == &"dagger"
		and guest.motion.ammunition().snapshot(&"near", &"pistol").loaded == 0,
		"Guest fires the last round and switches back to an owned blade")
	guest.pack.collect(&"oak_buckler")
	var shield: int = guest.pack.items.find_custom(func(item): return item.id == &"oak_buckler")
	_check(guest.pack.equip(shield, &"near"), "Put away the dagger to wear the shield")
	party.refresh_gear(guest)
	guest.auto._weapon()
	_check(guest.rig.has_shield() and guest.rig.held_item(&"far") == &"dagger"
		and guest.pack.owned_count(&"dagger") == 1, "Autoplay moves the same dagger to the free off-hand")
	yard.queue_free()
	await process_frame
	await process_frame
	print("Party autoplay failures: %d" % failures)
	quit(int(failures > 0))
