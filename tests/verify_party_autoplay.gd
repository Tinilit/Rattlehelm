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


func _follow_door(at: Vector2) -> void:
	yard.guard.position = at
	_check(yard.request_interaction(), "P1 chooses the door at %s" % at)
	for frame in 180:
		_step(1)
		if not party.doors.ready.has(1):
			break


func _mixed_party() -> void:
	yard.guard.position = Plan.YARD_HOUSE
	guest.rig.position = Plan.YARD_HOUSE
	party.join(3)
	party.join(4)
	party.guests[3].rig.position = Plan.YARD_HOUSE
	party.guests[4].rig.position = Plan.YARD_HOUSE
	party.command([4, "action", "auto"])
	_step(2)
	_check(party.doors.ready.is_empty(), "Followers cannot initiate travel")
	_check(yard.request_interaction(), "P1 requests the watchman's hut")
	_step(3)
	_check(not yard._in_crypt and party.doors.label(1) == "Ready 3/4",
		"Both followers confirm, but the manual guest still needs F")
	party.command([4, "action", "auto"])
	_check(yard.guest_interact(party.guests[3]) and not yard._in_crypt and not party.doors.ready.has(4),
		"Turning Auto off withdraws its vote")
	yard.guard.position = Vector2(670, 545)
	_step(2)
	_check(not party.doors.ready.has(2) and party.doors.ready.has(3),
		"P1 walking away releases Auto without erasing another player's manual vote")
	party.leave(4)
	party.leave(3)


func _house_and_gate() -> void:
	var street = yard._stage.plan
	guest.rig.position = street.house - Vector2(215, 0)
	_follow_door(street.house)
	_check(yard._stage.plan.indoors and yard._encounter.living_count() == 4 and guest.auto != null,
		"Auto enters the guarded house with P1 after clearing Lantern Row")
	for id in yard._encounter.live_positions():
		yard._encounter.trap_hit(id, 1000)
	_step(90)
	_follow_door(yard._stage.plan.exit)
	_check(yard._stage.plan == street, "Auto follows P1 back through the house entrance")
	_follow_door(street.exit)
	_check(yard._stage.plan.number == 2 and guest.auto != null, "Auto follows through the unlocked east gate and stays on")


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
	_check(guest.auto._ally_in_line(host_start, true), "Auto avoids blasting the host by default")
	party.command([1, "friendly_fire", false])
	_check(not guest.auto._ally_in_line(host_start, true), "Auto can fire past protected teammates")
	_step(90)
	_check(yard._health.player == 100 and guest.mana == 75 and yard.mana == 90,
		"With friendly fire off, the guest still heals a hurt leader with its own staff and mana")
	party.command([1, "friendly_fire", true])
	_check(yard.guard.position == host_start and yard._autoplay == null, "Guest does not move P1 or switch on host autoplay")
	_check(party.equip(guest, &"dagger"), "Fight with the starter dagger alone")
	var plan := Plan.new(1, 12)
	plan.enemies = PackedVector2Array([Vector2(525, 548)])
	plan.props = PackedVector2Array([Vector2(415, 615)])
	plan.chest_position = Vector2.ZERO
	plan.chest_reward = &""
	yard._stage.plan = plan
	_mixed_party()
	yard.guard.position = Plan.YARD_HOUSE
	guest.rig.position = Plan.YARD_HOUSE - Vector2(215, 0)
	party.join(3)
	party.guests[3].rig.position = Plan.YARD_HOUSE
	_check(yard.guest_interact(party.guests[3]), "A manual guest can confirm before P1")
	_check(yard.request_passage(), "Host confirms at the watchman's hut")
	_step(1)
	_check(not yard._in_crypt and not party.doors.ready.has(2), "Auto must reach the host's chosen door")
	for frame in 150:
		_step(1)
		if yard._in_crypt:
			break
	_check(yard._stage.plan.watchman and party.doors.ready.is_empty(), "Auto follows P1 into the hut without guest input")
	party.leave(3)
	_follow_door(yard._stage.plan.exit)
	_check(not yard._in_crypt and yard._stage.plan == plan, "Auto returns to the guild with P1")
	yard._set_room(true)
	# Give the guest four dagger hits to finish the demon.
	yard._encounter._enemies[0].health = 12
	yard._encounter.critical_chance = 0
	for frame in 360:
		_step(1)
		if yard._encounter.cleared():
			break
	_check(yard._encounter.cleared() and guest.serial >= 0, "Guest closes distance and clears a real melee encounter")
	_check(yard._health.player == 100, "Leader behind the fighter takes no friendly damage")
	_step(180)
	_check(yard._props.footprints().is_empty() and yard._gold > 0 and party._vitals(guest).gold == yard._gold,
		"Guest breaks a nearby pot and collects gold for the party after the fight")
	var after_fight: Vector2 = guest.rig.position
	yard.guard.position = plan.well + Vector2(-125, 60)
	guest.rig.position = plan.well + Vector2(0, 60)
	yard.set_training_health(&"player", 68)
	guest.health = yard.MAX_HEALTH
	guest.mana = guest.max_mana
	_step(15)
	_check(plan.well_spent and yard._health.player == yard.MAX_HEALTH,
		"Guest autoplay uses the well for an injured leader even with full mana")
	guest.rig.position = after_fight
	_follow_door(Plan.ENTRY)
	_check(not yard._in_crypt, "Auto returns to Market Square with P1")
	_follow_door(Plan.YARD_HOUSE)
	_check(yard._stage.plan.watchman and yard._encounter.cleared(), "Auto follows P1 into the peaceful yard hut")
	_step(60)
	_check(yard._stage.plan.watchman and party.doors.ready.is_empty(), "Spawning near the exit cannot cause a return trip")
	_follow_door(yard._stage.plan.exit)
	_check(not yard._in_crypt and yard._stage.plan == plan, "Auto leaves the hut with P1 and keeps the parked street")
	yard.guard.position = yard.Contracts.BOARD
	_check(yard.request_interaction() and yard.contracts.visible, "P1 opens the contract board")
	party.command([1, "action", "key", "Enter"])
	_check(yard._in_crypt and yard._stage.plan == plan and yard._encounter.cleared() and guest.auto != null,
		"Auto re-enters the cleared street when P1 resumes the contract")
	party.command([2, "input", -1, 0, 0.1, 0.5, 0])
	_check(guest.auto == null and guest.axis.x == -1, "Manual movement takes control back without an extra tick")
	yard.inventory.pack.collect(&"pistol")
	_check(yard.restart_encounter() and party.equip(guest, &"pistol")
		and yard.inventory.pack.owned_count(&"pistol") == 0, "P2 equips the pistol P1 put in the shared bag")
	var rounds: Dictionary = guest.motion.ammo(&"near")
	guest.motion.ammunition().take_reserve(rounds.type, rounds.reserve)
	for i in rounds.loaded - 1:
		guest.motion.consume_round(&"near")
	party.command([2, "action", "auto"])
	_step(90)
	_check(guest.auto != null and guest.rig.held_item(&"near") == &"dagger"
		and guest.motion.ammunition().snapshot(&"near", &"pistol").loaded == 0
		and yard.inventory.pack.owned_count(&"pistol") == 1 and yard.inventory.pack.item_count(rounds.type) == 0,
		"Guest fires the last round, returns the empty pistol to the bag and draws a blade")
	guest.pack.collect(&"oak_buckler")
	var shield: int = guest.pack.items.find_custom(func(item): return item.id == &"oak_buckler")
	_check(guest.pack.equip(shield, &"near"), "Put away the dagger to wear the shield")
	party.refresh_gear(guest)
	guest.auto._weapon()
	_check(guest.rig.has_shield() and guest.rig.held_item(&"far") == &"dagger"
		and guest.pack.owned_count(&"dagger") == 1, "Autoplay moves the same dagger to the free off-hand")
	yard._stage.plan.enemies.clear()
	yard._start_street()
	yard.restart_encounter()
	_house_and_gate()
	yard.queue_free()
	await process_frame
	await process_frame
	print("Party autoplay failures: %d" % failures)
	quit(int(failures > 0))
