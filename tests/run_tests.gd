extends SceneTree

const WATCH_GATE := preload("res://content/rooms/watch_gate/WatchGate.tscn")
const GATE_ROSTER := preload("res://content/rooms/watch_gate/gate_watch.tres")
const YARD := preload("res://content/rooms/training/TrainingYard.tscn")
const GUARD := preload("res://content/enemies/gatekeeper/Gatekeeper.tscn")
const KEEPER := preload("res://content/enemies/gatekeeper/gatekeeper.tres")
const SWORD := preload("res://content/weapons/sword/sword.tres")
const CLUB := preload("res://content/enemies/gatekeeper/club.tres")
const SHIELD_BASH := preload("res://content/weapons/shield/offhand_bash.tres")
const ART := preload("res://actors/ironpass/ironpass_art.gd")
const GAITS := preload("res://actors/ironpass/gait_profiles.gd")
const GAIT_SOLVER := preload("res://actors/ironpass/gait_solver.gd")
const PARTS := preload("res://actors/ironpass/wardrobe/parts.gd")
const MAIN := preload("res://game/Main.tscn")

var _room: RoomController
var _input_source: PlayerCommandSource
var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Input.use_accumulated_input = false
	_input_source = PlayerCommandSource.new()
	root.add_child(_input_source)
	_input_source.enabled = true
	_catalog()
	_ironpass_rig()
	await _keyboard_walk_and_run()
	await _idle_and_tap()
	await _targets_and_combo()
	await _throwing_knife(1)
	await _throwing_knife(-1)
	await _dual_wield_sequence()
	await _dual_wield_combo(1)
	await _dual_wield_combo(-1)
	await _shield_combo(1)
	await _shield_combo(-1)
	_dual_wield_trajectory()
	await _blade_reach(1)
	await _blade_reach(-1)
	await _blade_reach(1, true)
	await _blade_reach(-1, true)
	await _kick()
	await _wall_and_charge()
	await _jump_and_action_priority()
	await _same_tick_trade()
	await _hurt_steps(1, -1)
	await _hurt_steps(-1, 1)
	await _hurt_steps(1, 1)
	await _hurt_respects_wall()
	await _depth_dodge_counter(1)
	await _depth_dodge_counter(-1)
	await _goblin_reinforcements()
	await _pause_and_heal()
	await _death_settles_before_summary()
	await _offhand_pickups()
	await _outfitter()
	_drop_room()
	_input_source.queue_free()
	print("Rattlehelm: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _catalog() -> void:
	var catalog := ContentCatalog.new()
	_check(catalog.build([ContentCatalog.FORTRESS]), "Base catalog", [], catalog.errors)
	_check(catalog.weapons.has(&"sword") and catalog.rooms.has(&"watch_gate"),
		"Catalog path", "sword and watch_gate", catalog.rooms.keys())
	_check(catalog.weapons.has_all([&"slat", &"branch", &"broken_sword"]),
		"Starter weapons are all registered in the Fortress pack", true, catalog.weapons.keys())
	var pack := ContentCatalog.FORTRESS.duplicate() as ContentPackDef
	pack.weapons = pack.weapons.duplicate()
	pack.weapons.append(SWORD)
	var accepted := catalog.build([pack])
	_check(not accepted and "duplicate ID 'sword'" in " ".join(catalog.errors),
		"Duplicate weapon fixture", "reported sword.id", catalog.errors)


func _ironpass_rig() -> void:
	var hero := ContentCatalog.WARDEN.instantiate() as Combatant
	hero.weapon = SWORD
	root.add_child(hero)
	var rig := hero.rig
	var body := rig.get_node_or_null(^"Facing/Body") as Node2D
	_check(body != null, "The player spawns with the modular Ironpass body", true, body != null)
	if body == null:
		hero.free()
		return
	var torso := rig.get_part(&"torso")
	var left_boot := rig.get_part(&"leg_screen_left")
	var right_boot := rig.get_part(&"leg_screen_right")
	var sword := rig.get_part(&"weapon")
	var fingers := rig.get_part(&"grip_fingers")
	var arm := rig.get_part(&"arm_screen_right")
	var shield := rig.get_part(&"shield")
	var torso_pivot := torso.get_parent()
	var left_pivot := left_boot.get_parent() as Node2D
	var right_pivot := right_boot.get_parent() as Node2D
	var arm_pivot := arm.get_parent()
	var sword_pivot := sword.get_parent()
	var finger_pivot := fingers.get_parent() as Node2D
	var approved_region := Rect2(511, 436, 230, 326)
	var boot_regions := [(left_boot.texture as AtlasTexture).region, (right_boot.texture as AtlasTexture).region]
	var boots_match := boot_regions == [approved_region, approved_region]
	var mounts_match := left_boot.position.is_equal_approx(right_boot.position)
	mounts_match = mounts_match and left_boot.scale.is_equal_approx(right_boot.scale)
	var sockets_match := left_pivot.position.is_equal_approx(Vector2(-10.75, 8.0))
	sockets_match = sockets_match and right_pivot.position.is_equal_approx(Vector2(17.75, 8.0))
	_check(boots_match and mounts_match and sockets_match and not shield.visible,
		"Both leather boots use the approved alternate art at their own sockets, with no shield by default",
		[[approved_region, approved_region], true, Vector2(-10.75, 8), Vector2(17.75, 8), false],
		[boot_regions, mounts_match, left_pivot.position, right_pivot.position, shield.visible])
	var rigid_boots := left_pivot.get_parent() == torso_pivot and right_pivot.get_parent() == torso_pivot
	rigid_boots = rigid_boots and body.find_children("*", "Bone2D", true, false).is_empty()
	_check(rigid_boots, "Each boot is a whole limb on one torso socket", true, rigid_boots)
	var layers_ok := arm_pivot.get_parent() == torso_pivot and sword_pivot.get_parent() == arm_pivot
	layers_ok = layers_ok and finger_pivot.get_parent() == arm_pivot
	layers_ok = layers_ok and arm_pivot.get_index() < right_pivot.get_index()
	layers_ok = layers_ok and arm_pivot.get_index() < left_pivot.get_index()
	layers_ok = layers_ok and arm_pivot.get_index() < torso.get_index()
	layers_ok = layers_ok and arm.get_index() < sword_pivot.get_index()
	layers_ok = layers_ok and sword_pivot.get_index() < finger_pivot.get_index()
	_check(layers_ok, "Arm, sword and fingers share a layered grip behind legs and torso", true, layers_ok)
	_check(GAITS.WALK.stride == 19.5 and GAITS.WALK.duration == 0.79
		and GAITS.RUN.stride == 31.0 and GAITS.RUN.duration == 0.52,
		"Movement uses the approved march profiles", [19.5, 0.79, 31.0, 0.52],
		[GAITS.WALK.stride, GAITS.WALK.duration, GAITS.RUN.stride, GAITS.RUN.duration])

	var grip_ok := true
	var floor_ok := true
	var idle_contact := true
	var observed_flight := false
	for facing: int in [1, -1]:
		var revision := 1
		for clip: StringName in [&"idle", &"walk", &"run", &"charge"]:
			var move_speed := 81.0 if clip == &"walk" else CombatSpace.SPEED.x
			for tick: int in 48:
				rig.sample(clip, revision, facing, 0.0, CombatSpace.STEP,
					null, tick, move_speed, 0.0)
				var bottom: float = body.call(&"lowest_visible_point")
				grip_ok = grip_ok and rig.weapon_socket().global_position.is_equal_approx(finger_pivot.global_position)
				floor_ok = floor_ok and bottom <= 59.49 + 0.15
				if clip == &"idle" and tick > 6:
					var left_floor := _boot_floor(body, left_pivot)
					var right_floor := _boot_floor(body, right_pivot)
					idle_contact = idle_contact and absf(left_floor - 59.49) <= 0.15
					idle_contact = idle_contact and absf(right_floor - 59.49) <= 0.15
				elif clip == &"run" and tick > 6:
					observed_flight = observed_flight or bottom < 58.9
			revision += 1
		var tip := rig.weapon_tip() - rig.weapon_socket().global_position
		grip_ok = grip_ok and tip.x * facing > 0.0
	_check(grip_ok, "Sword and fingers stay at the same grip on both facings", true, grip_ok)
	_check(floor_ok and idle_contact and observed_flight,
		"Idle stays planted and march poses clear the floor with a running flight phase",
		[true, true, true], [floor_ok, idle_contact, observed_flight])
	_grounded_sword_foot(rig, body, left_pivot)
	_offhand_shoulders_stay_seated(rig)
	_knife_retraces_wrist_path(rig)
	hero.free()


func _offhand_shoulders_stay_seated(rig: FighterRig) -> void:
	var rear := rig.get_part(&"arm_screen_right").get_parent() as Node2D
	var front := rig.get_part(&"arm_screen_left").get_parent() as Node2D
	var torso := rig.get_part(&"torso")
	var head := rig.get_part(&"head").get_parent()
	var rear_rest: Vector2 = ART.PARTS[&"arm_screen_right"][3]
	var front_rest: Vector2 = ART.PARTS[&"arm_screen_left"][3]
	var max_shift := 0.0
	var layer_errors := 0
	var revision := 200
	var attacks: Array[AttackDef] = [SWORD.opener, SWORD.opener.follow_up,
		SWORD.opener.follow_up.follow_up, SWORD.aerial, SHIELD_BASH]
	for armor in [0, 2]:
		rig.equip_appearance(PackedInt32Array([armor, 0, 0, 0, 0, 0, 0]))
		for facing: int in [1, -1]:
			for attack: AttackDef in attacks:
				rig.equip_offhand(&"shield" if attack == SHIELD_BASH else &"sword")
				revision += 1
				var height := 35.0 if attack == SWORD.aerial else 0.0
				for tick in attack.duration():
					rig.sample(&"attack", revision, facing, height, CombatSpace.STEP,
						attack, tick, 0.0, 0.0, &"", true)
					max_shift = maxf(max_shift, rear.position.distance_to(rear_rest))
					max_shift = maxf(max_shift, front.position.distance_to(front_rest))
					if rear.get_index() >= torso.get_index() or front.get_index() <= head.get_index():
						layer_errors += 1
	_check(max_shift < 0.01 and layer_errors == 0,
		"Off-hand attacks keep both shoulders seated with fixed draw order",
		[0.0, 0], [max_shift, layer_errors])


func _knife_retraces_wrist_path(rig: FighterRig) -> void:
	const KNIFE := preload("res://actors/combat/knife_throw_timing.gd")
	const SAMPLES_PER_TICK := 4
	var ready := KNIFE.READY_TICK * SAMPLES_PER_TICK
	var turn := KNIFE.RETRACT_TICK * SAMPLES_PER_TICK
	var release := KNIFE.RELEASE_TICK * SAMPLES_PER_TICK
	var revision := 250
	var ordered := true
	var longest_deviation := 0.0
	var shortest_pull := INF
	var shortest_throw := INF
	rig.equip_offhand(&"")
	for boots: int in [0, 1, PARTS.BARE_FEET]:
		rig.equip_appearance(PackedInt32Array([PARTS.LOINCLOTH_ARMOR, boots, 0, 0, 0, 0, 0]))
		for facing: int in [1, -1]:
			revision += 1
			var wrists := PackedVector2Array()
			for index in range(release + 1):
				rig.sample(&"knife", revision, facing, 0.0, CombatSpace.STEP / SAMPLES_PER_TICK)
				wrists.append(rig.knife_release_point())
			var forward := (wrists[release] - wrists[turn]).normalized()
			shortest_pull = minf(shortest_pull, (wrists[ready] - wrists[turn]).dot(forward))
			shortest_throw = minf(shortest_throw, (wrists[release].x - wrists[turn].x) * facing)
			for index in range(ready + 1, release + 1):
				var deviation := absf((wrists[index] - wrists[turn]).cross(forward))
				longest_deviation = maxf(longest_deviation, deviation)
				var along := (wrists[index] - wrists[index - 1]).dot(forward)
				ordered = ordered and along * (-1.0 if index <= turn else 1.0) >= -0.01
	_check(ordered and longest_deviation < 0.1 and shortest_pull > 20.0 and shortest_throw > 20.0,
		"Knife hand pulls back and retraces the same line at every facing and boot fit",
		[true, "at most 0.1 px off the path", "two strokes over 20 px"],
		[ordered, longest_deviation, shortest_pull, shortest_throw])


func _grounded_sword_foot(rig: FighterRig, body: Node2D, rear_boot: Node2D) -> void:
	var error := 0.0
	var revision := 20
	for facing: int in [1, -1]:
		for previous: StringName in [&"idle", &"run"]:
			for tick: int in 17:
				rig.sample(previous, revision, facing, 0.0, CombatSpace.STEP,
					null, tick, CombatSpace.SPEED.x)
			revision += 1
			var attack := SWORD.opener
			while attack != null:
				for tick: int in attack.duration():
					rig.sample(&"attack", revision, facing, 0.0, CombatSpace.STEP, attack, tick)
					var sole := _boot_floor(body, rear_boot)
					error = maxf(error, absf(sole - GAIT_SOLVER.FLOOR_Y))
				attack = attack.follow_up
				revision += 1
	_check(error < 0.01, "Rear boot stays on the floor across the grounded sword combo",
		"within 0.01 actor units", error)


func _boot_floor(body: Node2D, pivot: Node2D) -> float:
	var boot := body.global_transform.affine_inverse() * pivot.global_transform
	var sole := -INF
	for point: Vector2 in GAIT_SOLVER.SOLE_OUTLINE:
		sole = maxf(sole, (boot * point).y)
	return sole


func _keyboard_walk_and_run() -> void:
	_load_room(YARD)
	var hero := _room.hero
	_key(KEY_C, true)
	_key(KEY_D, true)
	var walking_input := _input_source.movement()
	await _until(func() -> bool: return hero.rig.current_clip() == &"walk", 6)
	_check(walking_input.is_equal_approx(Vector2(0.3, 0.0)) and hero.rig.current_clip() == &"walk",
		"Hold C while moving to walk", [Vector2(0.3, 0.0), &"walk"],
		[walking_input, hero.rig.current_clip()])
	_key(KEY_C, false)
	var running_input := _input_source.movement()
	await _until(func() -> bool: return hero.rig.current_clip() == &"run", 6)
	_check(running_input == Vector2.RIGHT and hero.rig.current_clip() == &"run",
		"Release C to resume full-speed movement", [Vector2.RIGHT, &"run"],
		[running_input, hero.rig.current_clip()])
	_key(KEY_D, false)


func _idle_and_tap() -> void:
	_load_room(YARD)
	var hero := _room.hero
	var before := hero.position
	await _until(func() -> bool: return _room.clock >= 600, 610)
	_check(hero.position.is_equal_approx(before) and hero.last_action == &"",
		"600-tick idle", [before, &""], [hero.position, hero.last_action])
	var response := PlayerCommandSource.radial_response(Vector2(0.25, 0.0), 0.2)
	_check(absf(response.length() - 0.0625) < 0.001,
		"Small analog deflection", 0.0625, response.length())
	_check(PlayerCommandSource.radial_response(Vector2(0.09, 0.09), 0.2) == Vector2.ZERO,
		"Radial drift below threshold", Vector2.ZERO, Vector2(0.09, 0.09))
	var normalized := CombatSpace.velocity_for(Vector2(1, 1), 270.0) / CombatSpace.SPEED
	_check(is_equal_approx(normalized.length(), 1.0), "Diagonal magnitude", 1.0, normalized.length())
	_tap(KEY_J)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.ATTACK, 4)
	_check(hero.last_action == &"slash_1", "Press/release between ticks", &"slash_1", hero.last_action)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FREE, 24)
	_check(_room.players_hits == 0 and _room.sound.cue_count == 1, "Empty swing cue without impact", [0, 1],
		[_room.players_hits, _room.sound.cue_count])


func _targets_and_combo() -> void:
	_load_room(WATCH_GATE)
	var hero := _room.hero
	hero.position = Vector2(550, 546)
	var left := _room.spawn_actor(GUARD, CLUB, Vector2(603, 528), 1, 44, -1)
	var right := _room.spawn_actor(GUARD, CLUB, Vector2(605, 564), 1, 44, -1)
	var far := _room.spawn_actor(GUARD, CLUB, Vector2(603, 597), 1, 44, -1)
	_tap(KEY_J)
	await _until(func() -> bool: return _room.players_hits >= 2, 13)
	_check([left.health, right.health, far.health] == [32, 32, 44], "One arc, two targets, depth miss",
		[32, 32, 44], [left.health, right.health, far.health])
	_check(_room.last_impact_tick - _room.last_attack_start_tick == 5, "First active tick", 5,
		_room.last_impact_tick - _room.last_attack_start_tick)
	_check(_room.hitstop == 3, "One shared hitstop", 3, _room.hitstop)
	var animation_time := hero.rig.playback_position()
	var tip := hero.rig.weapon_tip() - hero.position
	_check(absf(animation_time - 5 * CombatSpace.STEP) < 0.001 and tip.x >= 65.0,
		"Blade is out on the first resolved active tick", "forward tip at tick 5", [tip, animation_time])
	var clock := _room.clock
	await physics_frame
	_check(_room.clock == clock and is_equal_approx(animation_time, hero.rig.playback_position()),
		"Pose holds during hitstop", [clock, animation_time], [_room.clock, hero.rig.playback_position()])
	var freeze_left := _room.hitstop
	paused = true
	_room.flush_commands()
	await _physics_frames(10)
	_check(_room.hitstop == freeze_left and _room.clock == clock,
		"Pause holds the remaining hitstop", [freeze_left, clock], [_room.hitstop, _room.clock])
	paused = false
	_tap(KEY_J)
	await _until(func() -> bool: return _room.players_hits == 4, 22)
	_check([left.health, right.health, far.health] == [18, 18, 44], "Buffered chain renews contact list",
		[18, 18, 44], [left.health, right.health, far.health])
	_check(hero.last_action == &"slash_2" and hero.action.impact_index == 1,
		"Combo action index", [&"slash_2", 1], [hero.last_action, hero.action.impact_index])
	await _until(func() -> bool: return hero.action.tick >= 10, 12)
	_tap(KEY_J)
	await _until(func() -> bool: return _room.players_hits == 6, 26)
	_check([left.health, right.health, far.health] == [0, 0, 44],
		"Third swing finishes both in-lane targets", [0, 0, 44], [left.health, right.health, far.health])
	_check(hero.last_action == &"slash_3" and hero.action.impact_index == 2,
		"Finisher action index", [&"slash_3", 2], [hero.last_action, hero.action.impact_index])
	_check(left.rig.current_clip() == &"die" and right.rig.current_clip() == &"die",
		"Lethal contacts immediately enter the death pose", [&"die", &"die"],
		[left.rig.current_clip(), right.rig.current_clip()])


func _dual_wield_sequence() -> void:
	_load_room(WATCH_GATE)
	var hero := _room.hero
	hero.equip_offhand(&"sword")
	_key(KEY_J, true)
	await _until(func() -> bool: return hero.action.sequence == 1, 6)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FREE, 28)
	await _physics_frames(3)
	_key(KEY_J, false)
	_check(hero.action.sequence == 1 and hero.next_strike_uses_offhand(),
		"Holding the attack key starts one main-hand swing and preserves the next hand",
		[1, true], [hero.action.sequence, hero.next_strike_uses_offhand()])
	hero.equip_offhand(&"sword")
	var openers: Array[bool] = []
	for index: int in 2:
		await _tap_attack(hero)
		openers.append(hero.action.offhand_strike)
		if index == 0:
			_tap(KEY_J)
		await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FREE, 28)
	_check(openers == [true, false] and hero.action.sequence == 3,
		"Separate swings alternate across recovery and expired inputs consume no turn",
		[[true, false], 3], [openers, hero.action.sequence])

	hero.position = Vector2(567, 548)
	_room.spawn_actor(GUARD, CLUB, Vector2(591, 548), 1, 44, -1)
	await _tap_attack(hero)
	var kick := [hero.last_action, hero.action.offhand_strike]
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FREE, 30)
	_tap(KEY_SPACE)
	await _until(func() -> bool: return hero.height > 0.0, 8)
	await _tap_attack(hero)
	var aerial := [hero.last_action, hero.action.offhand_strike]
	_check(kick == [&"kick", false] and aerial == [&"air_slash", true],
		"Kicks preserve the next sword hand and aerial slashes alternate",
		[[&"kick", false], [&"air_slash", true]], [kick, aerial])

	await _until(func() -> bool: return hero.height == 0.0 and hero.action.kind == ActionState.Kind.FREE, 60)
	hero.position = Vector2(400, 548)
	await _tap_attack(hero)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FREE, 30)
	hero.equip_offhand(&"shield")
	await _tap_attack(hero)
	var shield_swing := hero.action.offhand_strike
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FREE, 30)
	hero.equip_offhand(&"sword")
	await _tap_attack(hero)
	_check(not shield_swing and not hero.action.offhand_strike and hero.last_action == &"slash_1",
		"Switching between shield and sword resets both sequences to the main hand",
		[false, false, &"slash_1"], [shield_swing, hero.action.offhand_strike, hero.last_action])


func _dual_wield_combo(facing: int) -> void:
	_load_room(WATCH_GATE)
	var hero := _room.hero
	hero.position = Vector2(640, 550)
	hero.facing = facing
	hero.equip_offhand(&"sword")
	var main_grip := hero.rig.weapon_socket()
	await _tap_attack(hero)
	var first_strike := hero.action.offhand_strike
	await _until(func() -> bool: return hero.action.tick >= SWORD.opener.chain_tick - 2, 16)
	var target := _room.spawn_actor(GUARD, CLUB, Vector2(640 + 76 * facing, 550), 1, 100, -facing)
	var other_lane := _room.spawn_actor(GUARD, CLUB, Vector2(640 + 76 * facing, 598), 1, 100, -facing)
	_tap(KEY_J)
	await _until(func() -> bool: return hero.last_action == &"slash_2", 8)
	var second_strike := hero.action.offhand_strike
	var offhand_attack := SWORD.opener.follow_up
	await _until(func() -> bool: return _room.players_hits > 0, 15)
	var offhand_grip := hero.rig.offhand_socket()
	var blade_root := offhand_grip.get_node(^"Sword/BladeRoot") as Marker2D
	var tip := offhand_grip.get_node(^"Sword/Tip") as Marker2D
	var selected_edge := hero.rig.weapon_edge() == PackedVector2Array([blade_root.global_position, tip.global_position])
	var grip := offhand_grip.global_position
	var main_grip_point := main_grip.global_position
	var selected_grip := hero.rig.point_on_weapon(grip).distance_to(grip) < 0.01
	selected_grip = selected_grip and hero.rig.point_on_weapon(main_grip_point).distance_to(main_grip_point) > 1.0
	var hit_tick := _room.last_impact_tick - _room.last_attack_start_tick
	var hit := [target.health, other_lane.health, hit_tick, _room.hitstop, selected_edge, selected_grip]
	var expected_hit := [100 - offhand_attack.damage, 100, offhand_attack.startup, offhand_attack.hitstop, true, true]
	_check(hit == expected_hit, "Off-hand blade hits within its lane and timing facing %d" % facing, expected_hit, hit)
	await _until(func() -> bool: return hero.action.tick >= offhand_attack.chain_tick - 2, 22)
	_tap(KEY_J)
	await _until(func() -> bool: return hero.last_action == &"slash_3", 8)
	var final_strike := [hero.last_action, hero.action.offhand_strike, hero.action.impact_index]
	_check(not first_strike and second_strike and final_strike == [&"slash_3", false, 2],
		"Buffered combo alternates main, off hand, main facing %d" % facing,
		[false, true, [&"slash_3", false, 2]], [first_strike, second_strike, final_strike])


func _shield_combo(facing: int) -> void:
	_load_room(WATCH_GATE)
	var hero := _room.hero
	hero.position = Vector2(640, 550)
	hero.equip_offhand(&"shield")
	var direction := KEY_D if facing > 0 else KEY_A
	_key(direction, true)
	_key(KEY_J, true)
	_key(direction, false)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.ATTACK, 6)
	var first := [hero.last_action, hero.action.offhand_strike, hero.facing]
	await _until(func() -> bool: return hero.action.tick > SWORD.opener.chain_tick, 17)
	var held_first := hero.action.sequence == 1 and hero.next_strike_uses_offhand()
	_key(KEY_J, false)
	var target := _room.spawn_actor(GUARD, CLUB, Vector2(640 + 50 * facing, 550), 1, 100, -facing)
	var other_lane := _room.spawn_actor(GUARD, CLUB, Vector2(640 + 50 * facing, 598), 1, 100, -facing)
	var outside_rim := _room.spawn_actor(GUARD, CLUB, Vector2(640 + 86 * facing, 550), 1, 100, -facing)
	_tap(KEY_J)
	await _until(func() -> bool: return hero.last_action == &"offhand_bash", 8)
	var second := [hero.last_action, hero.action.offhand_strike, hero.action.impact_index]
	await _until(func() -> bool: return _room.players_hits > 0, 13)
	var rim := hero.rig.shield_edge()
	var rim_leads := rim.size() == 2 and (rim[1].x - rim[0].x) * facing > 0.0
	var hit_tick := _room.last_impact_tick - _room.last_attack_start_tick
	var hit := [target.health, other_lane.health, outside_rim.health, hit_tick, _room.hitstop, rim_leads]
	var expected_hit := [100 - SHIELD_BASH.damage, 100, 100, SHIELD_BASH.startup, SHIELD_BASH.hitstop, true]
	_check(hit == expected_hit,
		"Shield bash hits only inside its visible rim and depth lane facing %d" % facing, expected_hit, hit)
	await _until(func() -> bool: return hero.action.tick >= SWORD.opener.follow_up.chain_tick - 2, 20)
	_tap(KEY_J)
	await _until(func() -> bool: return hero.last_action == &"slash_3", 8)
	var third := [hero.last_action, hero.action.offhand_strike, hero.action.impact_index]
	var expected_chain := [[&"slash_1", false, facing], [&"offhand_bash", true, 1], [&"slash_3", false, 2]]
	_check(held_first and [first, second, third] == expected_chain,
		"A second press links to the shield bash and then the sword finisher facing %d" % facing,
		[true, expected_chain], [held_first, [first, second, third]])


func _dual_wield_trajectory() -> void:
	var main := ContentCatalog.WARDEN.instantiate() as Combatant
	var second := ContentCatalog.WARDEN.instantiate() as Combatant
	for actor: Combatant in [main, second]:
		actor.weapon = SWORD
		root.add_child(actor)
		actor.equip_offhand(&"sword")
	var main_socket := main.rig.weapon_socket()
	var main_root := main_socket.get_node(^"BladeRoot") as Marker2D
	var main_tip := main_socket.get_node(^"Tip") as Marker2D
	var second_socket := second.rig.offhand_socket()
	var second_root := second_socket.get_node(^"Sword/BladeRoot") as Marker2D
	var second_tip := second_socket.get_node(^"Sword/Tip") as Marker2D
	var attacks: Array[AttackDef] = [SWORD.opener, SWORD.opener.follow_up,
		SWORD.opener.follow_up.follow_up, SWORD.aerial]
	var maximum_error := 0.0
	var matching_markers := true
	var worst_sample: Array = []
	var revision := 0
	for facing: int in [1, -1]:
		for attack: AttackDef in attacks:
			revision += 1
			var height := 35.0 if attack == SWORD.aerial else 0.0
			for tick in range(attack.startup, attack.startup + attack.active):
				main.rig.sample(&"attack", revision, facing, height, CombatSpace.STEP, attack, tick)
				second.rig.sample(&"attack", revision, facing, height, CombatSpace.STEP, attack, tick, 0.0, 0.0, &"", true)
				var primary_edge := main.rig.weapon_edge()
				var secondary_edge := second.rig.weapon_edge()
				matching_markers = matching_markers and primary_edge == PackedVector2Array([
					main_root.global_position, main_tip.global_position])
				matching_markers = matching_markers and secondary_edge == PackedVector2Array([
					second_root.global_position, second_tip.global_position])
				if primary_edge.size() != 2 or secondary_edge.size() != 2:
					continue
				var error := maxf(primary_edge[0].distance_to(secondary_edge[0]),
					primary_edge[1].distance_to(secondary_edge[1]))
				if error > maximum_error:
					maximum_error = error
					worst_sample = [attack.id, facing, tick]
	_check(matching_markers and maximum_error < 0.01,
		"Both hands use matching visible blade roots and tips at every active strike tick",
		[true, "endpoint distance below 0.01 pixels"], [matching_markers, maximum_error, worst_sample])
	main.free()
	second.free()


func _tap_attack(hero: Combatant) -> void:
	var sequence := hero.action.sequence
	_tap(KEY_J)
	await _until(func() -> bool: return hero.action.sequence > sequence, 6)


func _blade_reach(facing: int, offhand_strike := false) -> void:
	_load_room(WATCH_GATE)
	var hero := _room.hero
	hero.position = Vector2(640, 550)
	hero.facing = facing
	if offhand_strike:
		hero.equip_offhand(&"sword", true)
	var at_tip := _room.spawn_actor(GUARD, CLUB, Vector2(640 + 112 * facing, 550), 1, 44, -facing)
	var too_far := _room.spawn_actor(GUARD, CLUB, Vector2(640 + 156 * facing, 550), 1, 44, -facing)
	var other_lane := _room.spawn_actor(GUARD, CLUB, Vector2(640 + 112 * facing, 590), 1, 44, -facing)
	await _tap_attack(hero)
	var used_offhand := hero.action.offhand_strike
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FREE, 30)
	var hand := "Off-hand" if offhand_strike else "Main-hand"
	var result := [used_offhand, at_tip.health, too_far.health, other_lane.health]
	var expected := [offhand_strike, 32, 44, 44]
	_check(result == expected, "%s sword reaches the same gap and misses distant or off-lane targets facing %d" % [hand, facing],
		expected, result)


func _kick() -> void:
	_load_room(WATCH_GATE)
	var hero := _room.hero
	hero.position = Vector2(567, 548)
	var guard := _room.spawn_actor(GUARD, CLUB, Vector2(591, 548), 1, 44, -1)
	_tap(KEY_J)
	await _until(func() -> bool: return _room.players_hits == 1, 10)
	_check(hero.last_action == &"kick" and guard.health == 39,
		"Neutral point-blank action is a kick", [&"kick", 39], [hero.last_action, guard.health])
	await _until(func() -> bool: return guard.position.x >= 617.0, 15)
	_check(guard.position.x >= 617.0, "Kick moves the opponent toward sword range", ">= 617", guard.position.x)


func _wall_and_charge() -> void:
	_load_room(WATCH_GATE)
	var hero := _room.hero
	hero.position = Vector2(549, 549)
	var target := _room.spawn_actor(GUARD, CLUB, Vector2(611, 549), 1, 44, -1)
	var wall := StaticBody2D.new()
	var wall_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(10, 78)
	wall_shape.shape = rectangle
	wall.add_child(wall_shape)
	wall.position = Vector2(583, 549)
	_room.add_child(wall)
	await physics_frame
	_tap(KEY_J)
	await _until(func() -> bool: return hero.action.tick >= 10, 14)
	_check(target.health == 44, "Strike cannot cross stone", 44, target.health)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FREE, 26)
	hero.position = Vector2(1157, 546)
	_tap(KEY_K)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.CHARGE, 4)
	_check(hero.last_action == &"charge" and hero.rig.current_clip() == &"charge",
		"Charge input enters the braced movement clip", [&"charge", &"charge"],
		[hero.last_action, hero.rig.current_clip()])
	await _until(func() -> bool: return hero.action.tick >= 4, 10)
	_check(hero.protected_from(SWORD.opener), "Charge t3–11 protects against ordinary contact",
		true, hero.protected_from(SWORD.opener))
	var low := AttackDef.new()
	low.reach_height = AttackDef.ReachHeight.LOW
	_check(not hero.protected_from(low), "Charge does not protect against a low wave", false, hero.protected_from(low))
	await _until(func() -> bool: return hero.action.tick >= 13, 14)
	_check(not hero.protected_from(SWORD.opener), "Charge recovery is vulnerable", false, hero.protected_from(SWORD.opener))
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FREE, 26)
	_check(hero.position.x <= 1175.2, "Wall holds during a charge", "<= 1175.2", hero.position.x)


func _jump_and_action_priority() -> void:
	_load_room(WATCH_GATE)
	var hero := _room.hero
	_tap(KEY_SPACE)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.TAKEOFF, 4)
	_check(hero.rig.current_clip() == &"jump" and hero.rig.current_context() == &"takeoff",
		"Jump preparation uses the takeoff phase", [&"jump", &"takeoff"],
		[hero.rig.current_clip(), hero.rig.current_context()])
	await _until(func() -> bool: return hero.height > 25.0, 15)
	_check(hero.rig.current_clip() == &"jump" and hero.rig.current_context() == &"airborne",
		"The physical lift supplies the airborne jump phase", [&"jump", &"airborne"],
		[hero.rig.current_clip(), hero.rig.current_context()])
	_tap(KEY_K)
	_tap(KEY_J)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.ATTACK, 5)
	_check(hero.last_action == &"air_slash", "Invalid air charge leaves a valid attack", &"air_slash", hero.last_action)
	await _until(func() -> bool: return hero.height >= 82.0, 24)
	var low := AttackDef.new()
	low.height_band = Vector2(0, 20)
	var overlaps := ContactResolver.overlaps(hero.position + Vector2.LEFT * 33.0, 0.0, 1, low, hero)
	_check(not overlaps and hero.height <= 95.0, "Jump is above low contact band", "82–95 px; no contact", [hero.height, overlaps])
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.LAND, 50)
	_check(hero.height == 0.0, "Lands on floor", 0, hero.height)
	_check(hero.rig.current_clip() == &"jump" and hero.rig.current_context() == &"land",
		"Landing pose starts on floor contact", [&"jump", &"land"],
		[hero.rig.current_clip(), hero.rig.current_context()])


func _throwing_knife(facing: int) -> void:
	const KNIFE := preload("res://actors/combat/knife_throw_timing.gd")
	const GOBLIN := preload("res://content/enemies/goblin/goblin.tres")
	_load_room(WATCH_GATE)
	var hero := _room.hero
	hero.position = Vector2(640, 550)
	hero.facing = facing
	var nearest := _room.spawn_actor(
		GOBLIN.actor_scene, GOBLIN.weapon, hero.position + Vector2(170 * facing, 0), 1, GOBLIN.health
	)
	var second := _room.spawn_actor(GUARD, CLUB, hero.position + Vector2(236 * facing, 0), 1, 100)
	var next_lane := _room.spawn_actor(GUARD, CLUB, hero.position + Vector2(170 * facing, 45), 1, 100)
	if facing == 1:
		_tap(KEY_L)
	else:
		_tap_pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.KNIFE, 5)
	var cast_started := hero.rig.current_clip() == &"knife" and hero.facing == facing
	var cast_revision := hero.action.revision
	var front_arm := hero.rig.get_part(&"arm_screen_left").get_parent()
	var head := hero.rig.get_part(&"head").get_parent()
	var arm_above_head := true
	for step in KNIFE.RELEASE_TICK + 1:
		arm_above_head = arm_above_head and front_arm.get_index() > head.get_index()
		if hero.action.tick >= KNIFE.RELEASE_TICK:
			break
		await physics_frame
	_check(arm_above_head, "Knife windup keeps the near arm above the head facing %d" % facing, true, arm_above_head)
	var intact_during_windup := nearest.health == GOBLIN.health and _room.players_hits == 0
	_tap(KEY_L)
	await _physics_frames(2)
	var single_cast := hero.action.revision == cast_revision
	await _until(func() -> bool: return _room.players_hits > 0, 20)
	var result := [cast_started, intact_during_windup, single_cast, nearest.health, second.health, next_lane.health]
	var struck_health := GOBLIN.health - KNIFE.ATTACK.damage
	var expected := [true, true, true, struck_health, 100, 100]
	_check(result == expected, "Knife windup releases one projectile that hits the first target in its lane facing %d" % facing,
		expected, result)

	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FREE, KNIFE.DURATION)
	var wall := StaticBody2D.new()
	wall.position = hero.position + Vector2(114 * facing, 0)
	wall.collision_layer = CombatSpace.WALL_LAYER
	var collision := CollisionShape2D.new()
	var bounds := RectangleShape2D.new()
	bounds.size = Vector2(16, 38)
	collision.shape = bounds
	wall.add_child(collision)
	_room.add_child(wall)
	_tap(KEY_L)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.KNIFE, 5)
	var cast_again := hero.action.kind == ActionState.Kind.KNIFE
	await _physics_frames(KNIFE.DURATION + 6)
	_check(cast_again and nearest.health == struck_health and _room.players_hits == 1,
		"Knife stops at a wall before reaching the target facing %d" % facing,
		[true, struck_health, 1], [cast_again, nearest.health, _room.players_hits])


func _same_tick_trade() -> void:
	_load_room(WATCH_GATE)
	var hero := _room.hero
	hero.position = Vector2(560, 545)
	var target := _room.spawn_actor(GUARD, SWORD, Vector2(619, 545), 1, 44, -1)
	for actor: Combatant in [hero, target]:
		actor.action.start(ActionState.Kind.ATTACK, SWORD.opener)
	await _until(func() -> bool: return _room.clock >= SWORD.opener.startup + 1, 10)
	_check([hero.health, target.health] == [88, 32], "Both contacts survive attack interruption in the same tick",
		[88, 32], [hero.health, target.health])
	_check(hero.rig.current_clip() == &"hurt" and target.rig.current_clip() == &"hurt",
		"Hurt pose immediately interrupts the attack on both fighters", [&"hurt", &"hurt"],
		[hero.rig.current_clip(), target.rig.current_clip()])


func _depth_dodge_counter(direction: int) -> void:
	var fixture := EncounterDef.new()
	fixture.roster.append(KEEPER)
	_load_room(WATCH_GATE, fixture)
	var hero := _room.hero
	var enemy := _room.living_enemy()
	var approach := KEY_D if direction > 0 else KEY_A
	var counter := KEY_A if direction > 0 else KEY_D
	hero.position = Vector2(640 - 58 * direction, 550)
	hero.facing = direction
	enemy.position = Vector2(640, 550)
	enemy.facing = -direction
	await _until(func() -> bool: return enemy.action.kind == ActionState.Kind.ATTACK, 50)
	var was_left := enemy.facing == -1
	_key(KEY_W, true)
	await _until(func() -> bool: return hero.position.y <= 513.0, 24)
	_key(KEY_W, false)
	await _until(func() -> bool: return _room.enemy_misses == 1, 42)
	_check(hero.health == 100 and _room.last_enemy_miss_depth > 23.0 and was_left == (direction > 0),
		"Depth dodge direction %d" % direction, "100 HP, correct facing and depth > 23",
		[hero.health, _room.last_enemy_miss_facing, _room.last_enemy_miss_depth])
	_key(approach, true)
	_tap(KEY_K)
	_key(approach, false)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.CHARGE, 5)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FREE, 30)
	_check((hero.position.x - enemy.position.x) * direction > 10.0,
		"Charge crosses the sentry direction %d" % direction, "opposite side", [hero.position.x, enemy.position.x])
	_key(KEY_S, true)
	_key(counter, true)
	await _until(func() -> bool:
		var difference := hero.position - enemy.position
		return absf(difference.y) <= 14.0 and absf(difference.x) <= 64.0, 28)
	_tap(KEY_J)
	_key(KEY_S, false)
	_key(counter, false)
	await _until(func() -> bool: return _room.players_hits > 0, 20)
	_check(_room.players_hits == 1 and _room.last_attack_facing == -direction and enemy.health == 32,
		"Counter after dodge and charge direction %d" % direction, [1, -direction, 32],
		[_room.players_hits, _room.last_attack_facing, enemy.health])


func _goblin_reinforcements() -> void:
	var interval := roundi(5.0 / CombatSpace.STEP)
	_load_room(YARD)
	_room.clock = interval - 1
	await _physics_frames(3)
	_check(_room.goblins_spawned == 0 and _room.living_goblin() == null,
		"Training never receives Watch Gate reinforcements", 0, _room.goblins_spawned)

	_load_room(WATCH_GATE, GATE_ROSTER)
	var hero := _room.hero
	await _until(func() -> bool: return _room.clock >= interval - 1, interval + 2)
	_check(_room.goblins_spawned == 0 and not _room.cleared and _room.living_enemy() == null,
		"Watch Gate starts empty with its gate shut", [0, false, null],
		[_room.goblins_spawned, _room.cleared, _room.living_enemy()])
	var before_spawn := _room.clock
	paused = true
	await _physics_frames(8)
	var paused_spawn := _room.goblins_spawned
	paused = false
	_room.hitstop = 3
	await _physics_frames(3)
	_check(_room.clock == before_spawn and paused_spawn == 0 and _room.goblins_spawned == 0,
		"Pausing and hitstop suspend the reinforcement timer", [before_spawn, 0, 0],
		[_room.clock, paused_spawn, _room.goblins_spawned])

	await _until(func() -> bool: return _room.goblins_spawned == 1, 5)
	var goblin := _room.living_goblin()
	var arrival := [_room.clock, _room.goblins_spawned, _room.living_enemy() == goblin]
	_check(goblin != null and arrival == [interval, 1, true],
		"The first goblin arrives after five active seconds as the only enemy",
		[interval, 1, true], arrival)
	if goblin == null:
		return

	var arrival_x := goblin.position.x
	hero.position = goblin.position + Vector2(-94, 0)
	await _until(func() -> bool: return hero.health < 100, 105)
	var damage := [hero.health, goblin.last_action, goblin.rig.weapon_edge().size(), goblin.position.x < arrival_x - 25]
	_check(damage == [90, &"goblin_slash", 2, true] and goblin.rig.goblin_skin,
		"Goblin pursues and deals damage with its visible sword", [90, &"goblin_slash", 2, true], damage)
	hero.invulnerable_ticks = interval + 60

	var finishing_attack := AttackDef.new()
	finishing_attack.damage = goblin.health
	var finishing_contact := CombatContact.new()
	finishing_contact.attack = finishing_attack
	goblin.take_contact(finishing_contact)
	await _physics_frames(12)
	_check(goblin.visible and _room.actor_list.has(goblin) and _room.fx.get("_smoke").is_empty(),
		"The falling goblin remains visible throughout the death animation", true, goblin.visible)
	await _until(func() -> bool: return _room.marks.gate_open, 45)
	hero.position = _room.exit.position
	_check(_room.can_exit() and _room.living_goblin() == null,
		"Defeating the first goblin opens the exit", true, _room.can_exit())
	var corpse: WeakRef = weakref(goblin)
	await _until(func() -> bool: return corpse.get_ref() == null, 55)
	var corpse_removed := corpse.get_ref() == null
	var smoke_count: int = _room.fx.get("_smoke").size()
	_check(corpse_removed and smoke_count == 1,
		"The fallen goblin despawns with one smoke burst", [true, 1], [corpse_removed, smoke_count])

	await _until(func() -> bool: return _room.clock >= 2 * interval - 1, interval + 15)
	var before_second := _room.goblins_spawned
	await _until(func() -> bool: return _room.goblins_spawned == 2, 5)
	_check(before_second == 1 and _room.goblins_spawned == 2 and _room.clock == 2 * interval,
		"Another goblin arrives five active seconds later even after the gate opens",
		[1, 2, 2 * interval], [before_second, _room.goblins_spawned, _room.clock])
	var exits: Array[bool] = []
	_room.exit_requested.connect(func() -> void: exits.append(true))
	_tap(KEY_E)
	await _until(func() -> bool: return not exits.is_empty(), 6)
	_check(exits == [true], "The open exit remains usable during a reinforcement wave", [true], exits)


func _hurt_steps(facing: int, push_direction: int) -> void:
	_load_room(YARD)
	var hero := _room.hero
	hero.position = Vector2(358, 548)
	var movement := KEY_D if facing > 0 else KEY_A
	_key(movement, true)
	await _until(func() -> bool: return hero.velocity.x * facing > 200.0, 8)
	var before := hero.position
	var contact := CombatContact.new()
	contact.attack = SWORD.opener
	contact.push = Vector2(push_direction * contact.attack.knockback, 0.0)
	hero.take_contact(contact)
	_key(movement, false)
	var body := hero.rig.get_node(^"Facing/Body") as Node2D
	var rear := hero.rig.get_part(&"leg_screen_left").get_parent() as Node2D
	var front := hero.rig.get_part(&"leg_screen_right").get_parent() as Node2D
	var rear_peak := Vector2.ZERO
	var front_peak := Vector2.ZERO
	var support_error := 0.0
	await physics_frame
	var first_travel := (hero.position.x - before.x) * push_direction
	for tick: int in contact.attack.stun_ticks - 1:
		var rear_gap := GAIT_SOLVER.FLOOR_Y - _boot_floor(body, rear)
		var front_gap := GAIT_SOLVER.FLOOR_Y - _boot_floor(body, front)
		support_error = maxf(support_error, absf(minf(rear_gap, front_gap)))
		if rear_gap > rear_peak.x:
			rear_peak = Vector2(rear_gap, tick)
		if front_gap > front_peak.x:
			front_peak = Vector2(front_gap, tick)
		await physics_frame
	var has_stagger := hero.action.kind == ActionState.Kind.STAGGER
	await physics_frame
	var recovered := hero.action.kind == ActionState.Kind.FREE
	var travel := (hero.position.x - before.x) * push_direction
	var stepped_in_order := (rear_peak.y < front_peak.y) == (push_direction != facing)
	var feet_alternate := rear_peak.x > 4.0 and front_peak.x > 4.0 and stepped_in_order
	_check(feet_alternate and support_error < 0.15,
		"Recoiling toward %d alternates lifted boots while one sole remains planted facing %d" % [push_direction, facing],
		"two ordered lifts above 4 units and floor gap below 0.15", [rear_peak, front_peak, support_error])
	_check(first_travel > 0.0 and travel >= 6.0 and has_stagger and recovered and hero.facing == facing,
		"Contact halts the run and starts recoil in the push direction for the authored stun",
		"immediate travel in push direction and unchanged recovery/facing",
		[first_travel, travel, has_stagger, recovered, hero.facing])


func _hurt_respects_wall() -> void:
	_load_room(YARD)
	var hero := _room.hero
	hero.position = Vector2(112, 548)
	var contact := CombatContact.new()
	contact.attack = CLUB.opener
	contact.push = Vector2(-contact.attack.knockback, 0.0)
	hero.take_contact(contact)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FREE, 27)
	_check(hero.position.x >= 104.9 and hero.position.x < 108.0,
		"Knockback stops against the room's wall", "wall contact near x=105", hero.position.x)


func _pause_and_heal() -> void:
	_load_room(WATCH_GATE)
	var hero := _room.hero
	hero.health = 65
	_tap(KEY_U)
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FLASK, 4)
	var clock := _room.clock
	paused = true
	_room.flush_commands()
	_input_source.enabled = false
	await _physics_frames(24)
	_check(_room.clock == clock and hero.flasks == 1 and hero.health == 65,
		"Pause holds the flask before its effect tick", [clock, 1, 65], [_room.clock, hero.flasks, hero.health])
	paused = false
	_input_source.enabled = true
	await _until(func() -> bool: return hero.flasks == 0, 25)
	_check(hero.health == 95 and hero.flasks == 0, "Flask commits effect and charge together", [95, 0],
		[hero.health, hero.flasks])


func _death_settles_before_summary() -> void:
	_load_room(YARD)
	var hero := _room.hero
	var final_samples: Array[Vector2] = []
	_room.hero_defeated.connect(func() -> void:
		final_samples.append(Vector2(hero.rig.playback_position(), hero.height))
	)
	hero.health = 1
	hero.height = 42.0
	hero.vertical_speed = 15.0
	var lethal := CombatContact.new()
	lethal.attack = SWORD.opener
	hero.take_contact(lethal)
	await _until(func() -> bool: return not final_samples.is_empty(), 75)
	var finished := not final_samples.is_empty()
	finished = finished and final_samples[0].x >= FighterRig.DEATH_DURATION and final_samples[0].y == 0.0
	_check(finished, "Defeat waits for the landed final death pose", [FighterRig.DEATH_DURATION, 0.0], final_samples)
	var smoke_count: int = _room.fx.get("_smoke").size()
	_check(not hero.visible and smoke_count == 1,
		"The hero vanishes in one smoke burst before the defeat summary", [false, 1], [hero.visible, smoke_count])


func _offhand_pickups() -> void:
	_drop_room()
	var catalog := ContentCatalog.new()
	if not catalog.build([ContentCatalog.FORTRESS]):
		_check(false, "Off-hand pickup fixture catalog", [], catalog.errors)
		return
	var director := RunDirector.new()
	director.preferences = PlayPreferences.new()
	root.add_child(director)
	director.start(catalog, _input_source, false)
	var yard := director.room
	var hero := yard.hero
	var shield := yard.get_node(^"Actors/ShieldPickup") as OffhandPickup
	var sword := yard.get_node(^"Actors/SwordPickup") as OffhandPickup
	_tap(KEY_E)
	await _physics_frames(2)
	_check(hero.offhand_equipment.is_empty() and yard.nearby_offhand_pickup() == null,
		"Off-hand pickup requires nearby interaction", &"", hero.offhand_equipment)

	hero.position = shield.position + Vector2(-24, 0)
	_tap(KEY_E)
	await _until(func() -> bool: return hero.offhand_equipment == &"shield", 6)
	var shield_state := [hero.offhand_equipment, hero.rig.current_offhand(), shield.visible]
	_check(shield_state == [&"shield", &"shield", false],
		"Keyboard pickup equips the shield and clears its stand", [&"shield", &"shield", false], shield_state)

	hero.position = sword.position + Vector2(-24, 0)
	_tap(KEY_E)
	await _until(func() -> bool: return hero.offhand_equipment == &"sword", 6)
	var sword_state := [hero.offhand_equipment, hero.rig.current_offhand(), sword.equipment, hero.weapon.id]
	_check(sword_state == [&"sword", &"sword", &"shield", RunState.STARTER_WEAPON],
		"Swapping leaves the old item on the stand and keeps the main weapon",
		[&"sword", &"sword", &"shield", RunState.STARTER_WEAPON], sword_state)

	await _carry_offhand_through_gate(director, &"sword", &"slash_1")

	director.start(catalog, _input_source, false)
	var shield_yard := director.room
	var shield_pickup := shield_yard.get_node(^"Actors/ShieldPickup") as OffhandPickup
	shield_yard.hero.position = shield_pickup.position + Vector2(-24, 0)
	_tap(KEY_E)
	await _until(func() -> bool: return shield_yard.hero.offhand_equipment == &"shield", 6)
	await _carry_offhand_through_gate(director, &"shield", &"offhand_bash")

	director.start(catalog, _input_source, true)
	var training := director.room
	var training_shield := training.get_node(^"Actors/ShieldPickup") as OffhandPickup
	var reset_state := [training.hero.offhand_equipment, training_shield.equipment]
	_check(reset_state == [&"", &"shield"], "A new run resets the off hand and the stands",
		[&"", &"shield"], reset_state)
	training.hero.position = training_shield.position + Vector2(-24, 0)
	_tap_pad(JOY_BUTTON_Y)
	await _until(func() -> bool: return training.hero.offhand_equipment == &"shield", 6)
	_check(training.hero.offhand_equipment == &"shield", "Gamepad pickup works in Training",
		&"shield", training.hero.offhand_equipment)
	director.dispose()
	director.free()


func _carry_offhand_through_gate(director: RunDirector, equipment: StringName, strike: StringName) -> void:
	var yard := director.room
	var hero := yard.hero
	await _tap_attack(hero)
	var next_strike_offhand := hero.next_strike_uses_offhand()
	await _until(func() -> bool: return hero.action.kind == ActionState.Kind.FREE, 30)
	hero.position = yard.exit.position
	var yard_id := yard.get_instance_id()
	_tap(KEY_E)
	await _until(func() -> bool: return director.room.get_instance_id() != yard_id, 8)
	var gate_hero := director.room.hero
	var gate_state := [director.state.route_index, gate_hero.offhand_equipment, gate_hero.rig.current_offhand()]
	_check(gate_state == [1, equipment, equipment], "%s carries through the gate" % equipment,
		[1, equipment, equipment], gate_state)
	await _tap_attack(gate_hero)
	var carried_strike := [next_strike_offhand, gate_hero.action.offhand_strike, gate_hero.last_action]
	_check(carried_strike == [true, true, strike], "%s keeps its next off-hand strike through the gate" % equipment,
		[true, true, strike], carried_strike)


func _outfitter() -> void:
	_input_source.enabled = false
	var main := MAIN.instantiate()
	root.add_child(main)
	var director := main.get_node(^"Run") as RunDirector
	await _physics_frames(2)
	_tap(KEY_ENTER)
	await _until(func() -> bool: return director.room != null, 6)
	if director.room == null:
		_check(false, "Outfitter fixture starts through Play", true, false)
		main.queue_free()
		return
	var yard := director.room
	var hero := yard.hero
	var starter := PackedInt32Array(PARTS.STARTER)
	_check(hero.appearance == starter and hero.weapon.id == RunState.STARTER_WEAPON,
		"Play begins barefoot in a loincloth with a nailed slat",
		[starter, RunState.STARTER_WEAPON], [hero.appearance, hero.weapon.id])
	_tap(KEY_E)
	await _physics_frames(2)
	_check(not paused and not yard.nearby_outfitter(), "Cannot open the outfitter from the entry point", false, paused)

	var station := yard.get_node(^"Actors/Outfitter") as Node2D
	hero.position = station.position + Vector2(24, 12)
	_tap(KEY_E)
	await _until(func() -> bool: return paused, 6)
	var fitting_tick := yard.clock
	await _physics_frames(3)
	_check(paused and yard.clock == fitting_tick, "Outfitter pauses the yard", fitting_tick, yard.clock)
	var torso := hero.rig.get_part(&"torso")
	var original_armor := torso.texture
	_tap(KEY_RIGHT)
	_tap(KEY_RIGHT)
	var first_armor := torso.texture
	_tap(KEY_RIGHT)
	var armor_distinct := torso.texture != first_armor and first_armor != original_armor and torso.texture != original_armor
	_check(hero.appearance[PARTS.Slot.ARMOR] == 2 and armor_distinct, "Alternate armor sets change the visible torso",
		[2, true], [hero.appearance[PARTS.Slot.ARMOR], armor_distinct])
	_tap(KEY_DOWN)
	var boot := hero.rig.get_part(&"leg_screen_left")
	var bare := boot.texture
	_tap(KEY_RIGHT)
	var leather := boot.texture
	_tap(KEY_RIGHT)
	var wears_iron := boot.texture != leather
	var other_boot := hero.rig.get_part(&"leg_screen_right")
	_check(hero.appearance[PARTS.Slot.BOOTS] == 1 and boot.texture == other_boot.texture
		and (boot.texture as AtlasTexture).region == Rect2(0, 0, 230, 326),
		"Both iron boots use the iron art cut to the alternate boot shape", Rect2(0, 0, 230, 326), boot.texture)
	_tap(KEY_RIGHT)
	_check(hero.appearance[PARTS.Slot.BOOTS] == PARTS.BARE_FEET and wears_iron and boot.texture == bare,
		"Removing iron boots restores bare feet", [PARTS.BARE_FEET, true, true],
		[hero.appearance[PARTS.Slot.BOOTS], wears_iron, boot.texture == bare])
	_tap(KEY_LEFT)
	_tap(KEY_DOWN)
	var visited_heads := PackedInt32Array()
	var head := hero.rig.get_part(&"head")
	var seen_heads: Array[Texture2D] = [head.texture]
	for _step in 3:
		_tap(KEY_RIGHT)
		visited_heads.append(hero.appearance[PARTS.Slot.HEAD])
		if not seen_heads.has(head.texture):
			seen_heads.append(head.texture)
	_check(visited_heads == PackedInt32Array([1, 2, 0]) and seen_heads.size() == 3,
		"The three bare heads apply distinct sprites", [[1, 2, 0], 3], [visited_heads, seen_heads.size()])
	_tap(KEY_LEFT)
	var grooming := [PARTS.Slot.HAIR, PARTS.Slot.BEARD, PARTS.Slot.MUSTACHE]
	for slot: int in grooming:
		_tap(KEY_DOWN)
		_tap(KEY_RIGHT)
		var equipped := hero.rig.appearance_feature_visible(slot)
		_tap(KEY_LEFT)
		_check(equipped and not hero.rig.appearance_feature_visible(slot),
			"Each grooming layer can be worn or removed independently", [slot, true], [slot, equipped])
		_tap(KEY_RIGHT)
	_tap(KEY_DOWN)
	var helmet := head.get_parent().get_node(^"FittedHelmet") as Sprite2D
	_tap(KEY_RIGHT)
	var first_helmet := helmet.texture
	var first_helmet_visible := helmet.visible
	var open_visibility := _grooming_visibility(hero.rig)
	_tap(KEY_RIGHT)
	var second_helmet_visible := helmet.visible and helmet.texture != first_helmet
	var closed_visibility := _grooming_visibility(hero.rig)
	_tap(KEY_RIGHT)
	_check(hero.appearance[PARTS.Slot.HELMET] == 0 and first_helmet_visible and second_helmet_visible and not helmet.visible,
		"Both helmet sprites can be fitted and removed", [0, true, true, false],
		[hero.appearance[PARTS.Slot.HELMET], first_helmet_visible, second_helmet_visible, helmet.visible])
	_check(open_visibility == [false, true, true] and closed_visibility == [false, false, false]
		and _grooming_visibility(hero.rig) == [true, true, true],
		"Open and closed helmets cover the appropriate layers and removing them restores the chosen style",
		[[false, true, true], [false, false, false], [true, true, true]],
		[open_visibility, closed_visibility, _grooming_visibility(hero.rig)])
	_tap(KEY_LEFT)
	var selection := PackedInt32Array([2, 1, 2, 1, 1, 1, 2])
	_check(hero.appearance == selection and director.state.appearance == selection,
		"Outfitter applies changes immediately to the hero and run", selection, hero.appearance)
	_tap(KEY_DOWN)
	var weapons: Array[StringName] = [hero.weapon.id]
	for step in 3:
		_tap(KEY_RIGHT)
		weapons.append(hero.weapon.id)
	_check(weapons == [&"slat", &"branch", &"broken_sword", &"sword"],
		"Outfitter can switch among the three starter weapons and the Warden sword",
		[&"slat", &"branch", &"broken_sword", &"sword"], weapons)
	_tap(KEY_LEFT)
	_tap(KEY_E)
	await _physics_frames(2)
	_check(not paused, "Closing the outfitter resumes the yard", false, paused)

	hero.position = yard.exit.position
	var yard_id := yard.get_instance_id()
	_tap(KEY_E)
	await _until(func() -> bool: return director.room.get_instance_id() != yard_id, 8)
	var carried := [director.state.route_index, director.room.hero.appearance, director.room.hero.weapon.id]
	_check(carried == [1, selection, &"broken_sword"],
		"Outfit and weapon survive the room transition", [1, selection, &"broken_sword"], carried)
	main.call(&"_start", true)
	var reset := [director.room.hero.appearance, director.room.hero.weapon.id]
	_check(reset == [starter, RunState.STARTER_WEAPON], "A new run resets outfit and weapon",
		[starter, RunState.STARTER_WEAPON], reset)
	var training := director.room
	var training_station := training.get_node(^"Actors/Outfitter") as Node2D
	training.hero.position = training_station.position + Vector2(24, 12)
	_tap_pad(JOY_BUTTON_Y)
	await _until(func() -> bool: return paused, 6)
	_tap_pad(JOY_BUTTON_DPAD_RIGHT)
	_tap_pad(JOY_BUTTON_B)
	var training_armor := training.hero.appearance[PARTS.Slot.ARMOR]
	_check(not paused and training_armor == 0,
		"Gamepad opens, adjusts and closes the outfitter in Training", [false, 0], [paused, training_armor])
	paused = false
	(main.get_node(^"Sound") as SoundStage).stop_all()
	director.dispose()
	main.queue_free()
	await process_frame


func _grooming_visibility(rig: FighterRig) -> Array[bool]:
	return [
		rig.appearance_feature_visible(PARTS.Slot.HAIR),
		rig.appearance_feature_visible(PARTS.Slot.BEARD),
		rig.appearance_feature_visible(PARTS.Slot.MUSTACHE),
	]


func _load_room(scene: PackedScene, encounter: EncounterDef = null) -> void:
	_drop_room()
	_room = scene.instantiate() as RoomController
	_room.process_mode = Node.PROCESS_MODE_PAUSABLE
	root.add_child(_room)
	_room.begin(encounter, SWORD, 100, 1, _input_source)
	_input_source.clear()


func _drop_room() -> void:
	if _room != null:
		root.remove_child(_room)
		_room.queue_free()
		_room = null


func _until(condition: Callable, limit: int) -> void:
	for frame: int in limit:
		if condition.call():
			return
		await physics_frame


func _physics_frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _tap_pad(code: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var button := InputEventJoypadButton.new()
		button.button_index = code
		button.pressed = pressed
		Input.parse_input_event(button)
		Input.flush_buffered_events()


func _key(code: Key, held: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _check(condition: bool, claim: String, expected: Variant, actual: Variant) -> void:
	_checks += 1
	if condition:
		return
	_failures += 1
	var tick := _room.clock if _room != null else 0
	var context := _room.name if _room != null else &"catalog"
	printerr("FAIL %s tick %d: %s. Expected %s, got %s." % [context, tick, claim, expected, actual])
