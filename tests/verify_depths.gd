extends SceneTree
## Exercise the town square, east gate and seeded patrol streets in the game scene.
const MAIN := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Chest := preload("res://game/loot_chest.gd")
const Props := preload("res://game/arena_props.gd")
const Encounter := preload("res://game/crypt_encounter.gd")
const LANDMARK_CLEARANCE := 205.0
const FINISH := {&"damage": 100000, &"reaction": &"hit_reaction"}
var yard
var arena
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error(label)


func _step(frames: int) -> void:
	for i in frames:
		yard.tick(1.0 / 60.0, Vector2.ZERO, false)


func _layouts() -> void:
	var widths := {}
	var palettes := {}
	var rewards := {}
	var chest_count := 0
	var home := Plan.new(0, 193)
	var square := Plan.new(5, 193)
	_check(home.indoors and not home.enemies.is_empty() and home.spikes.is_empty() and home.pits.is_empty()
		and square.spikes.is_empty() and square.pits.is_empty(), "Homes and the portal square have continuous floors")
	for index in range(2, 102):
		var plan := Plan.new(index, 193)
		var same := Plan.new(index, 193)
		widths[plan.width] = true
		palettes[plan.theme] = true
		var valid := plan.enemies == same.enemies and plan.props == same.props and plan.width == same.width
		valid = valid and plan.theme == same.theme and plan.pits.is_empty() and plan.spikes.is_empty()
		valid = valid and plan.has_portal == (index in [5, 10]) and plan.bounds.has_point(Plan.ENTRY)
		valid = valid and (plan.enemies.is_empty() if plan.has_portal else plan.enemies.size() >= 5)
		valid = valid and plan.bounds.has_point(plan.exit) and plan.well == same.well and plan.house == same.house
		valid = valid and plan.herbalist_house == (index == Plan.PORTAL_STREET)
		valid = valid and plan.watchman_house == (index >= 9 and index % 8 == 1)
		valid = valid and plan.smithy_house == (index % 8 == 3)
		valid = valid and (plan.house != Vector2.ZERO) == (index % 2 == 0 or plan.special_house)
		valid = valid and (plan.well != Vector2.ZERO) == ((index - 1) % 3 == 0)
		for prop in plan.props:
			valid = valid and plan.bounds.has_point(prop)
			valid = valid and _clear_of_landmarks(plan, prop)
		for spawn in plan.enemies:
			valid = valid and plan.bounds.has_point(spawn) and spawn.x > Plan.BAY and spawn.x < plan.width - Plan.BAY
			var footprint := Rect2(spawn - Encounter.HALF_EXTENT, Encounter.HALF_EXTENT * 2)
			for prop in plan.props:
				valid = valid and not footprint.intersects(Rect2(prop - Props.HALF_SIZE, Props.HALF_SIZE * 2))
		valid = valid and plan.chest_position == same.chest_position and plan.chest_reward == same.chest_reward
		if not plan.chest_reward.is_empty():
			valid = valid and (index > Plan.PORTAL_STREET or plan.chest_reward in Chest.LOOT.BASIC_REWARDS)
			chest_count += 1
			rewards[plan.chest_reward] = true
			valid = valid and _chest_has_clear_ground(plan)
		if not valid:
			_check(false, "Unsafe plan at depth %d" % index)
			return
	_check(widths.size() >= 4 and palettes.size() == 4,
		"100 seeded streets vary, keep landmark approaches clear and spawn patrols without traps or pits")
	_check(square.chest_reward.is_empty() and chest_count in range(20, 56)
		and rewards.size() > Chest.LOOT.BASIC_REWARDS.size(), "Later street chests also offer advanced equipment")
	var early_rewards := {}
	for run_seed in 128:
		early_rewards[Plan.new(2, run_seed).chest_reward] = true
	_check(early_rewards.has_all([&"musket", &"crossbow"]),
		"Street chests can roll the musket and crossbow before the first portal")


func _interiors() -> void:
	var safe := true
	var late_rewards := {}
	for run_seed in 128:
		var room := Plan.new(0, run_seed)
		late_rewards[Plan.new(0, run_seed, -1, false, &"", true).chest_reward] = true
		var plans: Array[Plan] = [room, Plan.new(0, run_seed, 0, true),
			Plan.new(0, run_seed, Plan.WATCHMAN_DISTRICT, false, &"watchman"),
			Plan.new(9, run_seed).special_plan(), Plan.new(Plan.PORTAL_STREET, run_seed).special_plan()]
		for inside in plans:
			var depth := Plan.COMBAT_DEPTH if inside == room else 178.0
			safe = safe and inside.width == 1032 and inside.bounds == Rect2(47, 472, 938, depth) \
				and inside.entry == Vector2(516, 530) and inside.entry == inside.exit
		var approach := Rect2(room.chest_position - Plan.CHEST_CLEARANCE, Plan.CHEST_CLEARANCE * 2)
		safe = safe and room.bounds.encloses(approach) and room.chest_reward in Chest.LOOT.BASIC_REWARDS \
			and not approach.has_point(room.entry) and room.enemies.size() == 4
		for enemy in room.enemies:
			var body := Rect2(enemy - Encounter.HALF_EXTENT, Encounter.HALF_EXTENT * 2)
			safe = safe and room.bounds.encloses(body) and absf(enemy.x - room.entry.x) >= 150 \
				and not approach.intersects(body)
	_check(safe, "Half-width houses keep the central entrance and chest approach clear of the patrol")
	_check(late_rewards.has_all(Chest.REWARDS), "Post-portal house chests can roll every weapon from the loot pool")


func _elite_plans() -> void:
	for run_seed in 16:
		for depth in range(6, 51):
			var plan := Plan.new(depth, run_seed)
			if depth == 10 and plan.has_portal and plan.patrol_size == 0:
				continue
			var tier := floori(depth / 5.0)
			var valid := not plan.has_portal and plan.boss_count >= tier - 1 \
				and plan.brute_count >= tier and plan.summoner_count >= tier
			if depth % 5 == 0:
				valid = valid and plan.boss_count == tier - 1 \
					and plan.brute_count == tier and plan.summoner_count == tier
			if not valid:
				_check(false, "Unexpected elite counts at street %d, seed %d" % [depth, run_seed])
				return
	_check(true, "Street 10 replaces the patrol and later streets retain their tier's elites through street 50")


func _living_elites() -> Vector3i:
	var counts := Vector3i.ZERO
	for enemy in arena._enemies:
		if enemy.health > 0:
			match enemy.kind:
				Encounter.BOSS: counts.x += 1
				Encounter.BRUTE: counts.y += 1
				Encounter.SUMMONER: counts.z += 1
	return counts


func _second_portal() -> void:
	_check(yard._stage.plan.merchant_house and not yard._stage.plan.herbalist_house
		and arena._portal.visible and arena.living_count() == 6 and _living_elites() == Vector3i(0, 1, 0),
		"Street 10 opens with five demons and a brute and retains the trader's house")
	for index in arena.live_positions():
		arena.spell_hit(index, FINISH, Vector2.RIGHT)
	_step(60)
	_check(arena.living_count() == 0 and not arena.cleared() and not yard.snapshot().exit_open
		and not yard._boss_reward_launched, "Clearing a group early leaves the portal and timer active")
	_check(yard.restart_encounter() and arena.progress().killed == 0 and arena.progress().next_wave == 10,
		"Restart resets the siege clock and the first group")
	yard.motion.cheats_enabled = true
	# Leave the entire army alive. Neither the first portal's pool limit nor the
	# mid-wave Sovereign should hold up the next timed group.
	for wave in range(1, 6):
		var state: Dictionary = arena.progress()
		var bosses := int(wave >= 3)
		_check(state.wave_number == wave and state.spawned == wave * 6 and arena.living_count() == wave * 6
			and _living_elites() == Vector3i(bosses, wave - bosses, 0) and not state.gate_lord
			and not state.portal_broken, "Timed group %d has its five swordsmen and correct escort" % wave)
		if wave < 5:
			for step in 99:
				arena.tick(0.1)
			_check(arena.progress().spawned == wave * 6, "Group %d waits the full ten seconds" % (wave + 1))
			arena.tick(0.1)
	arena.tick(0.5)
	_check(arena.living_count() == 30, "All 25 swordsmen arrive before the final boss")
	arena.tick(0.15)
	var final: Dictionary = arena.progress()
	_check(final.gate_lord and final.boss_health == Encounter.Lord.health(arena._gate_lord_skin, 1) and final.total == 31
		and arena.living_count() == 31 and _living_elites() == Vector3i(2, 4, 0),
		"The Gate Lord takes priority over the living Sovereign after wave five")
	if not final.gate_lord:
		yard.motion.cheats_enabled = false
		return
	var original: StringName = arena._enemies[final.boss_index].skin
	arena.spell_hit(final.boss_index, FINISH, Vector2.RIGHT)
	var other: Dictionary = arena.progress()
	_check(other.phase == &"boss" and not other.gate_lord and not arena.cleared(),
		"The surviving Sovereign regains the boss bar")
	arena.spell_hit(other.boss_index, FINISH, Vector2.RIGHT)
	_check(not arena.progress().portal_broken and not yard._boss_reward_launched,
		"Defeating both bosses early leaves the exit locked until the last demon dies")
	for index in arena.live_positions():
		arena.spell_hit(index, FINISH, Vector2.RIGHT)
	var original_room: Plan = yard._stage.plan
	_finish_contract()
	yard.motion.cheats_enabled = false
	_gate_lords(original, original_room)


func _finish_contract() -> void:
	_step(145)
	_check(arena.progress().portal_destroyed and yard._victory > 0.0
		and not yard._boss_reward_launched and not yard.boss_chest.visible,
		"All 31 kills collapse the final portal and start the victory lap")
	yard.guard.position = yard._stage.plan.exit
	_check(not yard.request_passage(), "The final portal cannot advance directly to street 11")
	for frame in 510:
		_step(1)
		if not yard._in_crypt:
			break
	_check(not yard._in_crypt and yard._near_board(yard.guard)
		and yard.contracts.available(1) and yard.contracts.available(2),
		"The party runs back to the guild board and can replay or visit the cemetery")
	yard._choose_contract(1)


func _gate_lords(original: StringName, original_room: Plan) -> void:
	# Replay the same seed, then use the same rig pool for both other outfits.
	var rooms := {original: original_room}
	for run_seed in 64:
		var room := Plan.new(Plan.SECOND_PORTAL, run_seed)
		var skin: StringName = Encounter.GATE_LORDS[posmod(room.room_seed, Encounter.GATE_LORDS.size())]
		if not rooms.has(skin):
			rooms[skin] = room
		if rooms.size() == 3:
			break
	var faces := {}
	var swords := {}
	for skin: StringName in rooms:
		yard._stage._upcoming = rooms[skin]
		yard._next_room()
		_gate_lord_melee(skin, faces, swords)
	_check(rooms.has_all([&"kragmol", &"velzar", &"gornox"]) and faces.size() == 3 and swords.size() == 3
		and not faces.has(null) and not swords.has(null),
		"Street 10 can spawn all three lords with distinct faces and blades")


func _gate_lord_melee(skin: StringName, faces: Dictionary, swords: Dictionary) -> void:
	# Clear each group before the next one. Skip the waits tested above.
	for wave in 5:
		for index in arena.live_positions():
			arena.spell_hit(index, FINISH, Vector2.RIGHT)
		if wave == 2:
			_check(not arena.cleared() and not arena.progress().portal_broken,
				"Killing the third wave's Sovereign keeps reinforcements coming")
		arena._next_spawn = 0.0
		_step(1)
	var state: Dictionary = arena.progress()
	_check(state.gate_lord and state.killed == 30 and arena.living_count() == 1
		and state.boss_health == Encounter.Lord.health(skin, 1) and state.boss_name == String(skin).capitalize()
		and state.boss_name in yard._room_status.text, "The seed selects %s alone with a named health bar" % skin)
	if not state.gate_lord:
		return
	var lord = arena._enemies[state.boss_index]
	var rig: EmberGuard = lord.rig
	var sword := rig.get_part(&"far_item")
	var cape := rig.get_part(&"back_gear")
	_check((cape != null and cape.visible) == (skin == &"velzar"),
		"%s uses the matching back layer after rig reuse" % skin)
	var collar := rig.get_part(&"neck")
	_check(collar.texture != null and collar.texture.resource_path == "res://actors/demon/art/lords/%s/collar.png" % skin
		and collar.get_index() > rig.get_part(&"head").get_index(),
		"%s tucks the base of the neck behind its own collar" % skin)
	for side: String in ["near", "far"]:
		var cuff := rig.get_part(side + "_bracer")
		var wrist := rig.get_part(side + "_hand").global_position
		var across := cuff.global_position.direction_to(wrist).orthogonal() * 7.0
		_check(cuff.visible and cuff.is_pixel_opaque(cuff.to_local(wrist - across))
			and cuff.is_pixel_opaque(cuff.to_local(wrist + across)),
			"%s centers the %s cuff across the wrist" % [skin, side])
	var furnace := skin == &"gornox"
	var under_chest := rig.get_part(&"belt").get_index() < rig.get_part(&"torso").get_index()
	var fitted := under_chest == furnace
	for part: StringName in [&"pelvis", &"near_thigh", &"far_thigh"]:
		var paint := rig.get_part(part).transform
		var broad := paint.x.length() > 1.2 * paint.y.length()
		fitted = fitted and broad == furnace
	_check(fitted, "%s keeps the wide trousers and overhanging breastplate exclusive to Gornox" % skin)
	faces[rig.get_part(&"head").texture] = true
	swords[sword.texture] = true
	_check(lord.skin == skin and rig.held_item(&"far") == skin and rig.held_item(&"near").is_empty()
		and rig.two_handed_item().is_empty() and rig.primary_weapon_hand() == &"far"
		and rig.weapon_segment(&"far").size() == 2 and rig.weapon_segment(&"near").is_empty()
		and not rig.get_part(&"near_item").visible and sword.texture == rig.held_item_info(skin).icon,
		"%s carries its own blade in the offhand with an empty main hand" % skin)
	var strikes: Array[StringName] = []
	var record := func(_attack, hand, _serial): strikes.append(hand)
	lord.motion.strike_started.connect(record)
	for side: int in [-1, 1]:
		for distance: int in [26, 55, 118, 360]:
			var approaching := distance == 360
			yard.set_training_health(&"player", 100)
			rig.position = Vector2(700, 550)
			yard.guard.position = rig.position + Vector2(side * distance, 0)
			yard.motion.reset(-side)
			lord.motion.reset(side)
			# Keep this probe on the basic swing, independently of the spell rotation.
			arena._lord.delay = 10.0
			lord.health = floori(lord.health_max * 0.15) if approaching else lord.health_max
			arena._lord.rage = false
			lord.cooldown = 0
			arena._last_player_position = yard.guard.position
			strikes.clear()
			var ready := true
			for frame in (20 if approaching else 51):
				_step(1)
				ready = ready and arena.special_attack(state.boss_index) == null and sword.visible \
					and rig.get_part(&"far_fingers").visible \
					and rig.get_part(&"near_hand").get_index() < rig.get_part(&"near_bracer").get_index() \
					and rig.get_part(&"far_hand").get_index() < rig.get_part(&"far_bracer").get_index() \
					and rig.get_part(&"far_bracer").get_index() < sword.get_index() \
					and sword.global_position.distance_to(rig.get_grip_point(&"far").global_position) < 0.05
				if yard._health.player < 100:
					break
			if approaching:
				var closing: Dictionary = arena.progress()
				_check(ready and closing.ability.is_empty() and closing.boss_phase == 3
					and rig.position.distance_to(yard.guard.position) < distance,
					"%s approaches without charging or casting at low HP facing %d" % [skin, side])
			else:
				_check(ready and strikes == [&"far"] and yard._health.player < 100,
					"%s keeps its grip and hits with the offhand at distance %d facing %d" % [skin, distance, side])
	lord.motion.strike_started.disconnect(record)
	arena.spell_hit(state.boss_index, FINISH, Vector2.RIGHT)
	_finish_contract()


func _late_patrols() -> void:
	# Higher synthetic depths still exercise elite scaling independently of
	# the campaign. Street 10 now returns to the guild before the next fixture.
	for depth in [6, 10, 11, 15, 20]:
		if depth != 6:
			yard._stage._upcoming = Plan.new(depth, yard._stage.run_seed)
			yard._next_room()
		if depth == 10:
			_second_portal()
			continue
		var plan: Plan = yard._stage.plan
		var expected := Vector3i(plan.boss_count, plan.brute_count, plan.summoner_count)
		var total: int = arena.living_count()
		_check(_living_elites() == expected and total >= expected.x + expected.y + expected.z + 4
			and not arena.progress().portal_room and not arena._portal.visible,
			"Street %d deploys its bosses, brutes and summoners alongside regular demons" % depth)
		if expected.x > 0:
			var first: int = arena.progress().boss_index
			_check(first >= 0 and yard._boss_health.visible and arena.spell_hit(first, FINISH, Vector2.RIGHT),
				"Street %d has a targetable boss on the HUD" % depth)
			_step(1)
			var wave: Dictionary = arena.progress()
			_check(wave.killed == 1 and not wave.portal_broken and not arena.cleared()
				and not yard._boss_reward_launched and yard.snapshot().exit_open,
				"A street boss counts as one kill without breaking a portal")
			if expected.x > 1:
				var next: int = wave.boss_index
				_check(next >= 0 and next != first and arena._enemies[next].kind == Encounter.BOSS
					and arena._enemies[next].health > 0 and yard._boss_health.visible,
					"The HUD follows another living boss")
			_check(yard.restart_encounter() and arena.progress().killed == 0
				and _living_elites() == expected and arena.living_count() == total,
				"Restart restores the full street %d patrol" % depth)
		for index in arena.live_positions():
			arena.spell_hit(index, FINISH, Vector2.RIGHT)
		_step(55)
		var result: Dictionary = arena.progress()
		_check(result.killed == total and result.total == total and arena.cleared()
			and yard.snapshot().exit_open and not yard._boss_health.visible and not yard.boss_chest.visible,
			"Street %d opens after all patrol kills without a portal reward" % depth)


func _special_houses() -> void:
	var staves := {}
	var street := Plan.new(Plan.PORTAL_STREET, 191)
	var room: Plan = street.special_plan()
	_check(street.herbalist_house and not street.merchant_house and not street.herbalist
		and room.indoors and room.herbalist and not room.merchant and not room.has_portal
		and room.enemies.is_empty() and room.props.is_empty() and room.chest_reward.is_empty()
		and room.entry == room.exit and room.scenery == 0 and room.stand_items.size() == 1
		and room.location_name() == "Wise Woman's House",
		"The portal street opens a safe herb-filled house with one doorway and an altar")
	room.stand_items.clear()
	_check(street.special_plan() == room and street.special_plan().stand_items.is_empty(),
		"The altar stays empty after a return visit")
	var opening := Plan.new(1, 191)
	_check(not opening.special_house and not opening.merchant_house
		and opening.house == Vector2(1008, 530) and opening.theme == 0 and opening.scenery == -1,
		"Lantern Row retains its doorway for an ordinary patrol house")
	var hut := Plan.new(0, 191, Plan.WATCHMAN_DISTRICT, false, &"watchman")
	_check(hut.indoors and hut.watchman and not hut.herbalist and not hut.merchant
		and hut.enemies.is_empty() and hut.chest_reward.is_empty() and hut.entry == hut.exit
		and hut.scenery == 9 and hut.location_name() == "Watchman's Hut"
		and hut.stand_items == [&"oak_buckler", &"falchion", &"pistol"],
		"The guild's watchman hut offers an oak shield, a sword and a pistol")
	for depth in [9, 17]:
		var later := Plan.new(depth, 191)
		var visit: Plan = later.special_plan()
		_check(later.watchman_house and visit.watchman and visit.stand_items == hut.stand_items,
			"Street %d has its own watchman's rack" % depth)
		visit.stand_items.clear()
		_check(later.special_plan() == visit and later.special_plan().stand_items.is_empty()
			and hut.stand_items.size() == 3, "Re-entry preserves each hut's independent stock")
	var stable := true
	var opening_clear := true
	for run_seed in 32:
		var next: Plan = Plan.new(Plan.PORTAL_STREET, run_seed).special_plan()
		var same: Plan = Plan.new(Plan.PORTAL_STREET, run_seed).special_plan()
		staves[next.stand_items.front()] = true
		stable = stable and next.stand_items.size() == 1 and next.stand_items.front() in EmberGuard.STAFFS \
			and next.stand_items == same.stand_items
		opening_clear = opening_clear and _chest_has_clear_ground(Plan.new(1, run_seed))
	_check(opening_clear, "Lantern Row keeps its guaranteed chest clear of the house and well")
	_check(stable and staves.size() == EmberGuard.STAFFS.size(),
		"A seeded altar rolls one player staff, with both spells available across runs")


func _clear_of_landmarks(plan: Plan, point: Vector2) -> bool:
	for landmark: Vector2 in [plan.house, plan.well]:
		if landmark != Vector2.ZERO and absf(point.x - landmark.x) <= LANDMARK_CLEARANCE:
			return false
	return true


func _chest_has_clear_ground(plan: Plan) -> bool:
	var box := Rect2(plan.chest_position - Plan.CHEST_CLEARANCE, Plan.CHEST_CLEARANCE * 2)
	if not plan.bounds.encloses(box) or box.position.x < Plan.BAY or box.end.x > plan.width - Plan.BAY:
		return false
	if not _clear_of_landmarks(plan, plan.chest_position):
		return false
	for prop in plan.props:
		if box.intersects(Rect2(prop - Props.HALF_SIZE, Props.HALF_SIZE * 2)):
			return false
	for enemy in plan.enemies:
		if box.grow(24.0).has_point(enemy):
			return false
	return plan.chest_reward in Chest.REWARDS


func _choose_village() -> bool:
	if not yard.request_interaction() or not yard.contracts.visible or yard.contracts.choice != 1:
		return false
	yard.contracts._accept()
	return yard._in_crypt and not yard._stage.plan.cemetery


func _check_first_chest_and_well() -> void:
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	_check(_choose_village(), "Choose Lantern Row at the board for the first street chest")
	var stage = yard._stage
	for i in yard._encounter.live_positions():
		yard._encounter.spell_hit(i, FINISH, Vector2.RIGHT)
	_step(80)
	var amulet: Dictionary = yard.inventory.pack.entry(EmberGuard.MANA_AMULET)
	yard.guard.position = stage.room_chest.position - Chest.LOOT.CHEST_OFFSET
	_check(amulet.stock == 0 and yard.request_chest(), "Open the Lantern Row chest with an empty amulet slot")
	_step(80)
	var medallion: Dictionary = yard.inventory.pack.entry(EmberGuard.CRIT_MEDALLION)
	_check(amulet.stock == 0 and medallion.stock == 0 and yard.guard.amulet_id().is_empty()
		and not yard._loot_popups._live.any(func(card): return card.icon in [amulet.icon, medallion.icon])
		and not stage.room_chest.has_loot(), "The first street chest gives no accessories or accessory popups")
	yard.inventory.pack.collect(amulet.id, amulet.slot)
	_check(yard.inventory.pack.equip(amulet.index, &"amulet"), "Equip a separately acquired amulet")
	yard.mana = 95
	yard.guard.position = stage.well.position + Vector2(0, 60)
	_check(yard.request_passage() and yard.mana == 180 and stage.well.spent,
		"A well fills the extra capacity even above the original maximum")
	yard.restart_encounter()
	_check(yard.mana == 180 and yard.guard.amulet_id() == amulet.id and amulet.stock == 1
		and not stage.room_chest.has_loot(), "Restart preserves the accessory and its looted chest")
	yard.free()


func _run() -> void:
	_layouts()
	_elite_plans()
	_interiors()
	_special_houses()
	_check_first_chest_and_well()
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	_check(_choose_village(), "Enter the first patrol street from the guild board")
	# Seed a pistol and light rounds on street two, then another chest on three.
	yard._stage.run_seed = 971
	arena = yard._encounter
	_check(not arena.progress().portal_room and arena.living_count() >= 4, "The opening patrol has no portal")
	var stage = yard._stage
	yard.guard.position = stage.plan.exit
	_step(24)
	_check(yard._near_passage() and yard.snapshot().exit_open and yard._camera.position.x > 1300,
		"The camera tracks right and the exit is ready during a live patrol")
	_check(stage.gate.visible and not stage._entry.visible, "Only the nearby door is drawn at the east wall")
	_check(yard._floor.move(yard.guard.position, Vector2(1000, 0)).x < stage.plan.bounds.end.x,
		"The new east wall stops the player past the door")
	yard.guard.position = Plan.ENTRY
	for i in arena.live_positions():
		arena.spell_hit(i, FINISH, Vector2.RIGHT)
	_step(12)
	yard.guard.position = stage.plan.exit
	_check(not stage.gate.visible and stage._upcoming != null, "The next street is prepared off-screen")
	_check(stage.gate.lift == 1.0 and yard._near_passage(), "An early victory leaves the door open")
	var original: Plan = stage.plan
	var prepared: Plan = stage._upcoming
	_step(16)
	_check(stage._background._plan == original and prepared != null and prepared.number == 2,
		"Preparing the next patrol leaves the square visible while its gate is open")
	_step(104)
	_check(yard.snapshot().exit_open and yard.request_passage(), "The gate remains usable after the patrol")
	_check(yard.snapshot().depth == 2 and not arena.progress().portal_room and not arena._portal.visible
		and arena.living_count() == stage.plan.enemies.size() and not yard.boss_chest.visible
		and yard._camera.position.x == 640 and yard.guard.position == Plan.ENTRY,
		"Entering room 2 resets the camera, retires the reward chest and deploys the patrol")
	_check(stage.plan == prepared and stage._background._plan == stage.plan,
		"The backdrop and the encounter switch to the same prepared street")
	_check(not stage.gate.visible and stage._entry.visible, "Room entry restores the west door")
	var placements: PackedVector2Array = stage.plan.enemies
	yard.restart_encounter()
	_check(stage._background._plan == prepared and stage.plan == prepared, "Restart retains the street and its scenery")
	_check(stage.plan.enemies == placements and not arena._portal.visible, "Restart reuses the plan without a portal")
	for id in arena.live_positions():
		if id != 0:
			arena.spell_hit(id, FINISH, Vector2.RIGHT)
	yard.guard.position = stage.plan.exit
	_step(42)
	_check(yard._near_passage() and arena.living_count() == 1, "A surviving sentry leaves the next room open")
	arena.spell_hit(0, FINISH, Vector2.RIGHT)
	_step(49)
	_check(yard.snapshot().exit_open and not yard.boss_chest.visible, "No boss reward after the last sentry falls")
	_cross_street()
	_check_depth_chest()
	yard.guard.position = stage.plan.exit
	_step(2)
	var hp: int = yard.snapshot().player_health
	_check(yard.request_passage() and yard.snapshot().depth == 3 and yard.snapshot().exit_open
		and yard.snapshot().player_health == hp and not arena._portal.visible,
		"The next plan preserves health, keeps the exit open and spawns no portal")
	var next_chest: Chest = stage.room_chest
	_check(next_chest != null and next_chest.has_loot() and next_chest.position == stage.plan.chest_position
		and next_chest.reward() == stage.plan.chest_reward, "The next chest follows its own room plan")
	_check(yard.request_passage() and next_chest != null and not next_chest.visible,
		"West door returns to the Yard and hides the street chest")
	_check(yard._near_board(yard.guard) and _choose_village()
		and yard.snapshot().depth == 3 and not arena.progress().portal_room,
		"Choosing the same contract at the board resumes the current floor")
	_check(next_chest != null and stage.room_chest == next_chest and next_chest.has_loot(),
		"Returning from the Yard keeps the same chest")
	_restart_street()
	for depth in [3,4]:
		_check(stage.plan.number == depth and not arena.progress().portal_room, "No early boss")
		for id in arena.live_positions():
			arena.spell_hit(id, FINISH, Vector2.RIGHT)
		_step(55)
		yard.guard.position = stage.plan.exit
		_check(yard.request_passage(), "Advance from street %d" % depth)
	_check(stage.plan.number == 5 and arena._portal.visible and arena.progress().portal_room
		and yard.snapshot().exit_open, "The fifth street starts the portal encounter with an open exit")
	yard.guard.position = stage.plan.exit
	_check(yard.request_passage() and not yard._boss_reward_launched, "Bypassing the portal grants no boss chest")
	_check(stage.plan.number == 6 and not arena._portal.visible and arena.living_count() > 0,
		"Street patrols resume beyond the portal")
	_late_patrols()
	_solo_defeat()
	yard.free()
	print("Room failures: ", failures)
	quit(int(failures > 0))


func _check_depth_chest() -> void:
	var stage = yard._stage
	var chest: Chest = stage.room_chest
	_check(chest != null and chest.landed() and chest.has_loot()
		and chest.get_parent() == yard and chest.position == stage.plan.chest_position,
		"A generated chest is grounded and sorts with the player")
	if chest == null:
		return
	var sounds: Array[StringName] = []
	yard.sound_event.connect(func(id, _point): sounds.append(id))
	var approach := chest.position + Chest.LOOT.CHEST_OFFSET * Vector2(-1, -1)
	yard.guard.position = approach
	_step(1)
	_check(yard._floor.contains(approach) and not yard._floor.contains(chest.position)
		and yard.request_chest(), "The floor blocks the chest and leaves its pickup point accessible")
	_step(40)
	_check(yard._loot_popups.active_count() == 0 and not sounds.has(&"loot_pickup"),
		"The lid alone does not award anything")
	_step(85)
	var cards: Dictionary = {}
	for item in yard._loot_popups._live:
		cards[item.icon] = item.count
	var weapon: Dictionary = yard.guard.held_item_info(chest.reward())
	var ammo: Dictionary = yard.AmmoDrop.TYPES.light
	_check(cards.size() == 4 and cards.get(Chest.GRIMOIRE) == 1 and cards.get(weapon.icon) == 1
		and cards.get(ammo.icon) == ammo.count and sounds.count(&"loot_pickup") == 1,
		"Four distinct rewards use their own art and quantities with one chest sound")
	var extras := 0
	for item: Dictionary in yard.inventory.pack.items:
		if item.slot in yard.inventory.pack.OUTFIT and item.stock and not yard.inventory.pack.is_base_outfit(item):
			extras += item.stock
			_check(cards.get(item.icon) == 1 and yard.inventory.pack.worn[item.slot] == item.index and item.available == 0,
				"The chest popup matches the new armor on the player")
	_check(yard.knows_lightning and extras == 1 and yard.guard.armor_rating() > 0
		and yard.guard.held_item(&"near") == &"dagger" and yard.inventory.pack.owned_count(chest.reward()) == 1,
		"The seeded chest equips the armor upgrade and packs the new weapon")
	_check(chest.reward() == &"pistol" and ammo.count == 40 and yard.inventory.pack.item_count(&"light") == ammo.count
		and yard.set_loadout(&"pistol") and yard.motion.ammo(&"near").reserve == 112 + ammo.count,
		"Opening the chest adds loose rounds and equipping its pistol grants the starting reserve once")
	_check(not chest.has_loot() and not yard.request_chest(), "The usual chest interaction claims the reward once")
	stage._configure_room_chest(true)
	_check(not chest.has_loot() and chest.landed(), "Reconfiguring the same room never refills its chest")


func _restart_street() -> void:
	var plan = yard._stage.plan
	yard.set_training_health(&"player", 1)
	yard.guard.position = plan.enemies[0] - Vector2(60, 0)
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_BACKSPACE
		event.pressed = pressed
		root.push_input(event, true)
	_step(2)
	var state: Dictionary = yard.snapshot()
	_check(state.player_health == yard.MAX_HEALTH and yard._stage.plan == plan
		and yard.guard.position == Plan.ENTRY and yard.guard.modulate.a == 1.0
		and arena.living_count() == plan.enemies.size(),
		"Backspace while alive restores the original patrol, entry point and full HP in the same room")


func _solo_defeat() -> void:
	yard.restart_encounter()
	var previous_seed: int = yard._stage.run_seed
	yard.mana = 1
	_check(arena.trap_hit(-1, 1000) and yard.snapshot().player_health == 0,
		"Solo defeat starts the death animation in the current street")
	for frame in 240:
		_step(1)
		if not yard._in_crypt:
			break
	var state: Dictionary = yard.snapshot()
	_check(state.room == &"training_yard" and state.player_health == yard.MAX_HEALTH
		and state.mana == yard.MAX_MANA and yard._stage.plan.number == 1
		and yard._stage.run_seed != previous_seed,
		"Solo defeat automatically starts a fresh run in the guild with full HP and mana")
	_check(not yard.knows_lightning and not yard.inventory.pack.advanced_gear
		and yard.inventory.pack.owned_count(&"pistol") == 0 and yard._active_chest() == null
		and yard.guard.held_item(&"near") == &"dagger" and yard.guard.held_item(&"far").is_empty()
		and yard.guard.armor_rating() == 0, "The new run starts unarmored with one dagger and no learned spell")


func _cross_street() -> void:
	var stage = yard._stage
	var before: int = yard.snapshot().player_health
	# Follow the new bends on foot, including any stands across the old lane.
	var route := preload("res://game/autoplay_route.gd").new(yard.FOOTPRINT_HALF_EXTENT)
	var goal := Vector2(stage.plan.exit.x + 24, stage.plan.exit.y)
	yard.guard.position = Vector2(Plan.ENTRY.x, 562)
	for frame in 1100:
		var to := route.next_waypoint(yard.guard.position, goal, stage.plan.bounds, yard._room_obstacles())
		var axis: Vector2 = (to - yard.guard.position) / GuardWalkableArea.GROUND_PROJECTION
		yard.tick(1.0 / 60.0, axis.normalized(), true)
		if stage.falling or yard.guard.position.x >= stage.plan.exit.x:
			break
	_check(yard.guard.position.x >= stage.plan.exit.x and not stage.falling
		and stage.traps.is_empty() and yard.snapshot().player_health == before,
		"Cross a cleared street on foot without spikes, a jump, a fall or damage")
