extends SceneTree
## Exercise remote controls against real rigs in the shared game world.
const MAIN := preload("res://game/Main.tscn")
const STEP := 1.0 / 60.0
var yard
var group
var failures := 0
var breaths := 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(result: bool, label: String) -> void:
	if not result:
		failures += 1
		push_error(label)
	else:
		print("OK ", label)


func _step(count: int) -> void:
	for i in count:
		yard.tick(STEP, Vector2.ZERO, true)


func _tap(button: int, x := 0.1) -> void:
	group.command([2, "input", 0, 0, x, 0.61, button])
	group.command([2, "input", 0, 0, x, 0.61, 0])


func _check_starter(slot: int, rig: EmberGuard, motion, pack) -> void:
	_expect(rig.held_item(&"near") == &"dagger" and rig.held_item(&"far").is_empty()
		and pack.owned_count(&"dagger") == 1 and motion.get_stance() == &"relaxed",
		"P%d starts relaxed with exactly one dagger in the main hand" % slot)
	_expect(rig.armor_rating() == 0 and rig.armor_id() == pack.BASE_OUTFIT.armor
		and rig.equipped_leg_set() == pack.BASE_OUTFIT.legs and rig.helmet_id().is_empty()
		and rig.amulet_id().is_empty(), "P%d wears only the unarmored base outfit" % slot)
	_expect(not pack.items.any(func(item: Dictionary): return item.available > 0),
		"P%d has no spare gear, ammunition, potions or materials" % slot)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	_expect(yard.party == null, "Solo has no session")
	yard.start_coop()
	group = yard.party
	for slot in [1, 2, 2, 3, 4, 5]:
		group.command([slot, "join"])
	_expect(group.guests.keys() == [2, 3, 4], "One host, three distinct guest slots")
	_check_starter(1, yard.guard, yard.motion, yard.inventory.pack)
	for member in group.guests.values():
		_check_starter(member.slot, member.rig, member.motion, member.pack)
	var p: Dictionary = group.guests[2]
	var q: Dictionary = group.guests[3]
	var r: Dictionary = group.guests[4]
	_expect(group.equip(p, &"falchion_emerald_staff", true), "Draw the sparring kit in training")
	p.pack.collect(&"pistol")
	var start: Vector2 = p.rig.position
	group.command([2, "input", 1, 0, 0.8, 0.5, 0])
	_step(18)
	_expect(p.rig.position.x > start.x + 10, "Guest moves using normal floor rules")
	_step(65)
	var stopped: Vector2 = p.rig.position
	_step(15)
	_expect(stopped.distance_to(p.rig.position) < 1, "Stale input releases movement")
	for c in [p, q, r]:
		c.health = 40
	yard.guard.position = Vector2(450, 575)
	yard.set_training_health(&"player", 20)
	p.rig.position = Vector2(560, 575)
	q.rig.position = Vector2(1050, 575)
	r.rig.position = Vector2(1185, 575)
	_tap(group.HEAL)
	_step(65)
	_expect(p.mana == 75 and yard.mana == 90, "Only the casting guest spends mana")
	_expect(p.health == 100 and yard._health.player == 100 and q.health == 100 and r.health == 40,
		"Renewal restores living allies in range only")
	_expect(group.equip(r, &"dual_pistols", true) and r.motion.consume_round(&"far"),
		"P4 fires one round from the off hand")
	q.rig.equip_amulet(EmberGuard.MANA_AMULET)
	var leader: Dictionary = group._vitals(group._host)
	var shooter: Dictionary = group._vitals(r)
	_expect(leader.hp == 100 and leader.mana == 90 and leader.ammo.is_empty()
		and group._vitals(p).mana == 75 and group._vitals(q).maxMana == 180
		and shooter.slot == 4 and shooter.hp == 40 and shooter.maxMana == 90,
		"Each HUD uses its own health, current mana and equipped mana capacity")
	_expect(shooter.ammo.contains("Main  6/6") and shooter.ammo.contains("Off  5/6")
		and shooter.ammo.contains("112 shared") and group._vitals(p).ammo.is_empty(),
		"Only P4 sees both magazines and the single shared reserve")
	group.command([3, "leave"])
	group.command([4, "leave"])
	_step(40)
	_tap(group.ATTACK)
	_step(65)
	_expect(yard._health.player in range(90, 100), "Guest melee deals reduced damage to P1")
	yard.reset_training()
	yard.guard.position = Vector2(450, 565)
	p.rig.position = Vector2(560, 565)
	yard.set_loadout(&"near")
	yard.motion.aim_at(Vector2(800, 475))
	yard.motion.request_attack(&"horizontal", &"near")
	_step(60)
	_expect(p.health in range(90, 100), "Host melee deals reduced damage to P2")
	_step(20)
	_tap(group.SWAP)
	_step(10)
	_expect(p.rig.held_item(&"near") == &"pistol", "Guest can change weapon")
	_tap(group.ATTACK)
	_step(55)
	_expect(yard._health.player in range(90, 100), "Guest shot can hit host")
	yard.guard.position = Vector2(380, 550)
	p.rig.position = Vector2(510, 550)
	var ray := [90.0, Vector2(390, 460), Vector2(590, 460), 2.0]
	var magic: Dictionary = yard._spell_contact.callv(ray)
	var bullet: Dictionary = yard._spell_contact.callv(ray + [true])
	_expect(magic.target == 0 and bullet.target == group.PLAYER_TARGET - 2, "Allies intercept bullets but never lightning")
	_expect(yard._staff_target().get(&"target", 0) == 0, "Staff auto-target ignores guests")
	yard.guard.position = yard.YARD_DOOR
	p.rig.position = yard.YARD_DOOR
	_expect(yard.request_passage() and not yard._in_crypt, "P1 waits for the guest at the door")
	group.command([2, "action", "interact"])
	_expect(yard._in_crypt and group.doors.ready.is_empty(), "Both players confirmed the same entrance")
	_step(5)
	_expect(p.rig.position.distance_to(yard.guard.position) < 180 and yard._encounter._party.size() == 2,
		"Guests share encounter and scene changes")
	p.health = 0
	yard.release_renewal(yard.guard.position)
	_expect(p.health == 0, "Healing cannot revive defeated allies")
	yard.restart_encounter()
	_expect(p.health == 100 and p.mana == 90, "Room restart restores guest resources")
	group.command([2, "leave"])
	_step(3)
	_expect(group.guests.is_empty() and yard._encounter._party.size() == 1, "Disconnect removes combat target")
	group.join(2)
	_step(2)
	_expect(yard._encounter._party.size() == 2, "Rejoin creates a working replacement")
	var replacement: Dictionary = group.guests[2]
	_check_starter(2, replacement.rig, replacement.motion, replacement.pack)
	yard._health.player = 0
	yard._encounter.update_player_health(0)
	group._recover_leader(group.RESPAWN)
	_expect(yard._health.player == 100 and yard._encounter._player_health == 100,
		"A surviving teammate brings the leader back into the same fight")
	await _check_breath_audio()
	# Allow the dummy mixer to release the just-stopped WAV.
	await create_timer(0.18).timeout
	yard.queue_free()
	await process_frame
	await process_frame
	quit(int(failures > 0))


func _check_breath_audio() -> void:
	yard.sound_event.connect(func(id: StringName, _point: Vector2) -> void:
		if id == &"ruby_breath":
			breaths += 1)
	var arena = yard._encounter
	arena.start_room(yard._floor.world_rect(), PackedVector2Array())
	var boss: int = arena._spawn(yard.guard.position + Vector2(205, 0), arena.BOSS)
	var ability = arena._enemies[boss].special
	ability._begin(arena.Brute.FIRE, Vector2.LEFT)
	ability.elapsed = arena.Brute.INHALE
	_step(3)
	_expect(breaths == 1 and ability.breath_voice.stream == yard.get_node("RubyBreathSound").stream
		and ability.breath_voice.playing, "One Ruby Staff sound per boss exhale with two players")
	# Let the audio thread process play before asking it to stop.
	await create_timer(0.12).timeout
	yard.set_combat_effects(false)
	_expect(not ability.breath_voice.playing, "Muting effects also silences an active boss breath")
