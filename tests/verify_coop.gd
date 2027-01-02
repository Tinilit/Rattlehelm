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


func _check_starter(slot: int, rig: EmberGuard, motion, pack, fresh_run := true) -> void:
	_expect(rig.body_type() == &"smith", "P%d starts on Smith" % slot)
	_expect(rig.held_item(&"near") == &"dagger" and rig.held_item(&"far").is_empty()
		and pack.worn.has(&"near") and pack.items[pack.worn.near].id == &"dagger"
		and not pack.worn.has(&"far") and motion.get_stance() == &"relaxed",
		"P%d starts relaxed with exactly one dagger in the main hand" % slot)
	_expect(rig.armor_rating() == 0 and rig.armor_id() == pack.BASE_OUTFIT.armor
		and rig.equipped_leg_set() == pack.BASE_OUTFIT.legs and rig.helmet_id().is_empty()
		and rig.amulet_id().is_empty(), "P%d wears only the unarmored base outfit" % slot)
	if fresh_run:
		_expect(pack.owned_count(&"dagger") == 1 and not pack.items.any(func(item: Dictionary): return item.available > 0),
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
	group.command([2, "action", "preset"])
	_expect(group.equip(p, &"pistol"), "Equip the guest's spare set")
	group.command([2, "action", "preset"])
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
		and shooter.ammo.contains("112 shared") and group._vitals(p).ammo.is_empty()
		and yard.inventory.pack.item_count(&"light") == 112 and p.pack.item_count(&"light") == 112,
		"Only P4 sees both magazines and all players share the single reserve")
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
	group.command([2, "action", "preset"])
	_step(10)
	_expect(p.rig.held_item(&"near") == &"pistol" and p.rig.held_item(&"far").is_empty()
		and p.pack.active_preset == 1 and yard.inventory.pack.active_preset == 0,
		"Guest can change both hands without affecting the host")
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
	_check_friendly_fire(p)
	yard.contracts.completed = 0
	p.rig.position = yard.Contracts.BOARD
	group.command([2, "action", "interact"])
	_expect(yard.contracts.visible and yard.contracts.operator_slot == 2, "P2 opens the guild board")
	group.command([2, "action", "key", "Enter"])
	_expect(yard._in_crypt and not yard._stage.plan.cemetery and group.doors.ready.is_empty(),
		"P2 starts Lantern Row for the party without a door vote")
	_step(5)
	_expect(p.rig.position.distance_to(yard.guard.position) < 180 and yard._encounter._party.size() == 2,
		"Guests share encounter and scene changes")
	_check_revival(p)
	group.command([2, "leave"])
	_step(3)
	_expect(group.guests.is_empty() and yard._encounter._party.size() == 1, "Disconnect removes combat target")
	var pistols: int = yard.inventory.pack.owned_count(&"pistol")
	var rounds: int = yard.inventory.pack.item_count(&"light")
	group.join(2)
	_step(2)
	_expect(yard._encounter._party.size() == 2, "Rejoin creates a working replacement")
	var replacement: Dictionary = group.guests[2]
	_check_starter(2, replacement.rig, replacement.motion, replacement.pack, false)
	_expect(pistols > 0 and replacement.pack.owned_count(&"pistol") == pistols
		and replacement.pack.item_count(&"light") == rounds, "Rejoining sees the existing guns and reserve")
	_check_wipe(replacement)
	_check_rescue_safety(replacement)
	await _check_breath_audio()
	# Allow the dummy mixer to release the just-stopped WAV.
	await create_timer(0.18).timeout
	yard.queue_free()
	await process_frame
	await process_frame
	quit(int(failures > 0))


func _check_friendly_fire(p: Dictionary) -> void:
	_expect(group.friendly_fire, "Friendly fire starts enabled")
	group.command([1, "friendly_fire", false])
	group.command([2, "friendly_fire", true])
	_expect(not group.friendly_fire and not group._vitals(p).friendlyFire
		and not group._vitals(group._host).friendlyFire, "Both HUDs follow the host's setting, ignoring guest changes")
	yard.reset_training()
	yard.guard.position = Vector2(450, 565)
	p.rig.position = Vector2(560, 565)
	yard.motion.aim_at(Vector2(800, 475))
	yard.motion.request_attack(&"horizontal", &"near")
	_step(60)
	yard._fire_cone(group.Guns.FLAMETHROWER, Vector2(500, 470), Vector2.RIGHT, group.Book.FLAME_RANGE)
	_expect(p.health == 100, "Blades and flame also spare teammates")
	yard.set_training_target(&"opponent")
	# P1 shoots through P2 in flight. P2 fires back through P1 under the muzzle.
	# Both allies stand inside the blast radius of the sparring guard.
	for facing in [1, -1]:
		var axis := Vector2(facing, 0)
		var effects = yard._magic if facing == 1 else p.effects
		var shooter: EmberGuard = yard.guard if facing == 1 else p.rig
		var ally: EmberGuard = p.rig if facing == 1 else yard.guard
		for gun in [&"pistol", &"smg", &"rifle", &"musket", &"crossbow", &"shotgun", &"grenade_launcher", &"hand_launcher"]:
			yard.reset_training()
			yard.opponent.position = Vector2(720, 550)
			shooter.position = yard.opponent.position - axis * 240
			ally.position = shooter.position + axis * 115
			var muzzle := shooter.global_position + axis * (50 if facing == 1 else 130) + Vector2.UP * 95
			effects.release(gun, muzzle, axis, shooter.global_position, yard._floor.world_rect(),
				yard._spell_blockers(gun, muzzle, shooter), 0.0, true)
			effects.advance(0.5)
			var damage: int = 100 - yard._health.opponent
			_expect(damage > 0 and (not group.Guns.is_launcher(gun) or damage == group.Book.GRENADE.damage)
				and p.health == 100 and yard._health.player == 100,
				"%s passes through ally to hit opponent without splash damage, facing %d" % [gun, facing])
	group.command([1, "friendly_fire", true])
	var hit: Dictionary = p.effects.contact_query.call(95.0, Vector2(920, 455), Vector2(700, 455), 2.5, true, &"pistol")
	_expect(hit.target == group.PLAYER_TARGET - 1, "Re-enabling friendly fire restores teammate interception")
	yard.reset_training()
	yard.set_training_target(&"straw")


func _check_revival(p: Dictionary) -> void:
	var arena = yard._encounter
	var floor_rect: Rect2 = yard._floor.world_rect()
	arena.start_room(floor_rect, PackedVector2Array([Vector2(1750, 560)]))
	p.rig.equip_amulet(EmberGuard.MANA_AMULET)
	p.mana = 4
	var magazine: Dictionary = p.motion.ammo(&"near")
	yard.set_reaction_preset(&"death")
	group.training_hit(p)
	yard.release_renewal(yard.guard.position)
	group.command([2, "action", "restart"])
	_expect(p.health == 0 and not yard.restart_encounter(), "No spell or restart bypasses a live fight")
	_step(324)
	_expect(p.health == 0 and p.mana == 4, "A fallen guest waits past five seconds while a demon lives")
	arena.trap_hit(0, 1000)
	_step(1)
	_expect(p.health == 0 and p.mana == 4, "Clearing a room does not heal a fallen player")
	yard.guard.position = p.rig.position + Vector2(64, 0)
	_expect("Revive P2" in group.rescue.hint(1) and yard.request_interaction(),
		"The host starts helping P2 with the contextual action")
	_step(179)
	_expect(p.health == 0 and yard.motion.combat_state() == &"revive", "Revival takes three full seconds")
	_step(1)
	_expect(p.health == 33 and p.mana == 4 and p.motion.ammo(&"near") == magazine,
		"The patient rises at one third HP without gaining mana or ammunition")
	_step(60)
	arena.wave_min = 1
	arena.wave_max = 1
	arena.start_portal_room(floor_rect)
	group.join(3)
	var other: Dictionary = group.guests[3]
	other.mana = 3
	group.training_hit(other)
	yard.guard.equip_amulet(EmberGuard.MANA_AMULET)
	yard.mana = 1
	p.mana = 29
	arena.trap_hit(-1, 1000)
	arena.trap_hit(0, 1000)
	_step(10)
	_expect(yard._health.player == 0 and other.health == 0 and arena.living_count() == 0 and not arena.cleared(),
		"Portal intermissions do not revive P1 or P3")
	_step(40)
	arena.trap_hit(arena.progress().boss_index, 1000)
	_step(60)
	_expect(yard._health.player == 0 and other.health == 0, "Boss defeat grants no revival")
	for patient in [group._host, other]:
		p.rig.position = patient.rig.position
		group.command([2, "action", "interact"])
		_step(180)
		_expect((yard._health.player if patient.slot == 1 else other.health) == 33,
			"Remote F revives P%d at one third HP" % patient.slot)
	_expect(arena._player_health == 33 and yard.mana == 1 and other.mana == 3 and p.mana == 29,
		"Remote actions update the encounter and leave each player's mana untouched")
	group.leave(3)


func _check_rescue_safety(p: Dictionary) -> void:
	var arena = yard._encounter
	var gap := Rect2(530, 632, 216, 72)
	yard._stage.plan.pits.assign([gap])
	arena.start_room(yard._stage.plan.bounds, [Vector2(1040, 560)], yard._stage.plan.pits)
	# The distant demon must not chase us into the pit and clear the room.
	arena._enemies[0].stun = 10.0
	p.health = 15
	p.mana = 6
	p.motion.reset(-1)
	p.rig.position = Vector2(432, 640)
	yard.guard.position = Vector2(371, 640)
	_step(4)
	p.rig.position = gap.get_center()
	_step(3)
	_expect(p.health == 0 and p.motion.descent.active and not group.rescue.target(1),
		"P2 cannot be revived during a lethal fall")
	_step(50)
	_expect(not gap.has_point(p.rig.position) and group.rescue.target(1) == 2,
		"P2 is reachable on the bank after a fatal descent")
	group.join(3)
	var third: Dictionary = group.guests[3]
	third.rig.position = p.rig.position
	group.command([3, "action", "interact"])
	_step(12)
	_expect(group.rescue.progress(2) > 0 and not group.rescue.begin(1), "One helper per patient")
	group.leave(3)
	_expect(group.rescue.progress(2) == 0 and yard.request_interaction(),
		"A disconnect releases the patient immediately")
	_step(45)
	_expect(arena.trap_hit(-1, 5) and group.rescue.progress(2) == 0 and p.health == 0,
		"Damage interrupts a rescue without granting health")
	_step(56)
	yard.set_autoplay(true)
	_step(185)
	yard.set_autoplay(false)
	_expect(p.health == 33 and p.mana == 6 and not arena.cleared() and not gap.has_point(yard.guard.position),
		"Host Auto can finish a full rescue safely by a pit while an enemy lives")
	yard._stage.plan.pits.clear()
	arena.start_room(yard._stage.plan.bounds, [])


func _check_wipe(p: Dictionary) -> void:
	yard._enter_house()
	var look: StringName = p.rig.equipped_hairstyle()
	var run_seed: int = yard._street_stage.run_seed
	yard._unlock_advanced_gear()
	p.pack.collect(&"blacksteel", &"armor")
	p.pack.collect(&"rifle")
	p.pack.collect(&"dagger")
	p.pack.collect(&"healing_potion", &"consumable", 3)
	group.equip(p, &"rifle")
	yard.learn_lightning()
	yard._gold = 13
	yard._encounter.trap_hit(-1, 1000)
	group.training_hit(p)
	_step(1)
	_expect(yard._in_crypt and p.health == 0 and yard._health.player == 0,
		"A wipe allows the falling poses to finish")
	_step(150)
	_expect(not yard._in_crypt and yard._stage.plan.number == 1 and yard._stage.run_seed != run_seed
		and yard.guard.position == yard._spawn.player and not yard.knows_lightning and not yard._gold,
		"A wipe inside a house discards both the house and the parked street")
	_expect(group.guests[2].rig == p.rig and p.rig.equipped_hairstyle() == look
		and p.health == 100 and group._vitals(p).gold == 0 and p.mana == 90 and yard.mana == 90
		and not p.pack.advanced_gear and not yard.inventory.pack.advanced_gear,
		"The Web session, guest and look survive the new run")
	_check_starter(1, yard.guard, yard.motion, yard.inventory.pack)
	_check_starter(2, p.rig, p.motion, p.pack)
	_expect(yard.request_interaction() and yard.contracts.visible, "P1 can open the board at the fresh spawn")
	group.command([1, "action", "key", "Enter"])
	_expect(group.doors.ready.is_empty() and yard._in_crypt and yard._encounter._party.size() == 2
		and yard._floor.world_rect() == yard._stage.plan.bounds and yard._encounter.living_count() > 0,
		"The same guests start the fresh first street with P1 on its full-sized floor")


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
