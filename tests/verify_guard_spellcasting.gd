extends SceneTree

const MAIN := preload("res://game/Main.tscn")
const BOOK := preload("res://game/spell_book.gd")
const CAST := preload("res://actors/ember_guard/guard_cast.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const STEP := 1.0 / 120.0

var _failures := 0
var _releases: Array[Dictionary] = []
var _impacts: Array[Vector2] = []
var _strikes: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var yard := MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	await process_frame
	yard.motion.spell_released.connect(func(kind: StringName, palm: Vector2, heading: int, _remaining: float) -> void:
		_releases.append({&"kind": kind, &"palm": palm, &"facing": heading,
			&"origin": yard.guard.spell_origin() if BOOK.SPELLS.has(kind) else
				yard.guard.pistol_origin(yard.motion.firing_side())}))
	yard.motion.strike_started.connect(func(_attack, hand, _serial): _strikes.append(hand))
	yard.sound_event.connect(func(id: StringName, at: Vector2) -> void:
		if id == &"spell_impact":
			_impacts.append(at))

	yard.set_loadout(&"near")
	_check(yard.snapshot().selected_spell.is_empty() and not yard.request_spell() and not yard.knows_lightning,
		"The free hand needs a grimoire")
	_check(yard.learn_lightning() and BOOK.SPELLS.keys() == [&"lightning"], "Only lightning can be learned")
	for facing: int in [1, -1]:
		for kind: StringName in BOOK.SPELLS:
			_ready_case(yard, kind, facing, Vector2(155.0, 0.0))
			_press(KEY_E)
			_check(yard.inventory.pack.active_preset == 1 and yard.motion.cast_hand().is_empty()
				and yard._inputs.is_empty() and "Hold E" not in yard._actions.text,
				"E switches weapons without casting, even after learning lightning")
			_press(KEY_E)
			_check(yard.request_spell(), "A learned palm cast is available to autoplay")
			for frame in 7:
				yard.tick(0.17, Vector2.ZERO, false)
				_press(KEY_E, true)
			_check(yard.inventory.pack.active_preset == 0 and yard.snapshot().loadout == &"near",
				"Repeated key events cannot switch the restored preset during a cast")
			var spec: Dictionary = BOOK.SPELLS[kind]
			_check(_releases.size() == 1 and _releases[0].kind == kind and _releases[0].facing == facing
				and _releases[0].palm.is_equal_approx(_releases[0].origin)
				and _impacts.size() == 1 and yard.snapshot().opponent_health == 100 - spec.damage,
				"%s releases from its actual palm and hits once facing %d at low FPS" % [kind, facing])
			_ready_case(yard, kind, facing, Vector2(145, 49))
			yard.request_spell()
			yard.tick(1.45, Vector2.ZERO, false)
			_check(yard.snapshot().opponent_health == 100 and _releases.size() == 1,
				"%s respects the launch lane facing %d" % [kind, facing])
			_ready_case(yard, kind, facing, Vector2(200, 0))
			var wall: float = yard._floor.wall_x(facing)
			yard.guard.position.x = wall - facing * 16.0
			yard.opponent.position.x = wall + facing * 36.0
			yard.request_spell()
			yard.tick(1.45, Vector2.ZERO, false)
			_check(yard.snapshot().opponent_health == 100 and _impacts.size() == 1
				and (_impacts[0].x - wall) * facing < 0.0,
				"%s cannot spawn through the wall facing %d" % [kind, facing])

	for weapon: StringName in [&"greatsword", &"battle_axe"]:
		for facing: int in [1, -1]:
			_ready_case(yard, &"lightning", facing, Vector2(170, 0))
			yard.set_loadout(weapon)
			var rig: EmberGuard = yard.guard
			var motion = yard.motion
			motion.set_stance(&"combat" if facing > 0 else &"relaxed")
			var stance: StringName = motion.get_stance()
			yard.tick(0.22, Vector2.ZERO, false)
			var original := rig.to_local(rig.two_hand_socket(&"far"))
			var starts: bool = yard.request_spell()
			yard.tick(CAST.RELEASE + STEP, Vector2.ZERO, false)
			var hand: Dictionary = rig.diagnostics().hands.far
			var freed: bool = hand.pose == &"support" and rig.to_global(hand.grip).distance_to(rig.two_hand_socket(&"far")) > 6.0
			var retained := _grip_error(rig, &"near") < 0.04
			yard.tick(CAST.DURATION - CAST.RELEASE + yard.spell_pause, Vector2.ZERO, false)
			_check(starts and freed and retained and motion.get_stance() == stance
				and _grip_error(rig, &"far") < 0.04 and rig.held_item(&"near") == weapon
				and rig.to_local(rig.two_hand_socket(&"far")).distance_to(original) < 0.8,
				"%s releases the offhand and restores its %s socket facing %d" % [weapon, stance, facing])

	for running: bool in [false, true]:
		_ready_case(yard, &"lightning", 1, Vector2(185, 0))
		yard.tick(0.24, Vector2.RIGHT, running)
		var anchor: Vector2 = yard.guard.position
		var started: bool = yard.request_spell()
		yard.tick(0.28, Vector2.LEFT, running)
		var moving_cast: bool = yard.guard.position.x < anchor.x and yard.snapshot().state == &"cast"
		yard.tick(0.48, Vector2.RIGHT, running)
		_check(started and moving_cast and yard.guard.position.x > anchor.x,
			"Cast permits a direction change and returns to its %s input" % ("run" if running else "walk"))

	_ready_case(yard, &"lightning", 1, Vector2(155, 0))
	yard.set_loadout(&"mixed")
	var rig: EmberGuard = yard.guard
	var blade := rig.get_part(&"far_item")
	yard.request_spell()
	yard.tick(CAST.RELEASE, Vector2.ZERO, false)
	var stowed: bool = blade.visible and blade.global_position.distance_to(rig.get_grip_point(&"far").global_position) > 20.0
	yard.tick(0.4, Vector2.ZERO, false)
	_check(stowed and blade.visible and blade.global_position.distance_to(rig.get_grip_point(&"far").global_position) < 0.05
		and rig.held_item(&"far") == &"dagger", "The same offhand blade stays visible and returns from the hip")

	_ready_case(yard, &"lightning", 1, Vector2(155, 0))
	yard.request_spell()
	yard.tick(0.63, Vector2.ZERO, false)
	var rejects_repeat: bool = not yard.request_spell()
	yard.tick(0.18, Vector2.ZERO, false)
	var can_recast: bool = yard.request_spell()
	yard.tick(0.7, Vector2.ZERO, false)
	_check(rejects_repeat and can_recast and _releases.size() == 2 and _releases[0].kind == &"lightning"
		and _releases[1].kind == &"lightning", "The cooldown applies between casts")

	for after_release: bool in [false, true]:
		_ready_case(yard, &"lightning", 1, Vector2(220, 0))
		yard.set_loadout(&"greatsword")
		yard.request_spell()
		yard.tick(0.28 if after_release else 0.14, Vector2.ZERO, false)
		var attack_blocked: bool = not yard.request_attack() and not yard.motion.request_jump()
		yard.motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT)
		yard.tick(0.77, Vector2.ZERO, false)
		_check(attack_blocked and _releases.size() == int(after_release)
			and yard.snapshot().opponent_health == (84 if after_release else 100)
			and _grip_error(yard.guard, &"far") < 0.04,
			"Interrupting %s release restores the grip and preserves only an existing projectile" %
			("after" if after_release else "before"))

	_check_parallel_casts(yard)
	_check_channel(yard)
	_check_firearm_aim(yard)
	_ready_case(yard, &"lightning", 1, Vector2(600, 0))
	yard._stage.plan = yard.Stage.Plan.new(yard.Stage.Plan.PORTAL_STREET, yard._stage.run_seed)
	yard._set_room(true)
	if yard._in_crypt:
		yard._encounter.critical_chance = 0.0
		for frame in roundi(1.5 / STEP):
			yard.tick(STEP, Vector2.ZERO, false)
		var target := yard.get_node(^"Demon1") as EmberGuard
		var near_target := yard.get_node(^"Demon2") as EmberGuard
		near_target.position = target.position - Vector2(62.0, 0.0)
		yard.guard.position = target.position - Vector2(232.0, 0.0)
		yard.request_spell()
		for frame in 43:
			yard.tick(STEP, Vector2.ZERO, false)
		var enemies: Array = yard.snapshot().encounter
		_check(enemies[0].health == enemies[0].health_max and enemies[1].health == enemies[1].health_max - 16
			and _impacts.size() == 1,
			"Lightning uses encounter damage and stops at the first live target")
		_check_retarget(yard)
		_check_arc_cover(yard)
		_check_tesla_retarget(yard)
		_check_tesla_crowd(yard)
		_check_demon_contacts(yard)
	else:
		_check(false, "Reach the Watch Crypt")
	yard.free()
	print("Spellcasting verification: %d failures." % _failures)
	quit(0 if _failures == 0 else 1)


func _leg_point(rig: EmberGuard, side: StringName, pixel: Vector2) -> Vector2:
	var layer := rig.get_lower_leg(side).get_parent() as Node2D
	return layer.to_global(rig.lower_leg_point(side, pixel))


func _check_firearm_aim(yard: Node) -> void:
	# Aim with the actual weapon. An elevated muzzle used to project the
	# shot into the back wall above the head or the front wall before a boot.
	for facing in [1, -1]:
		for part in [&"head", &"shin", &"boot"]:
			_ready_case(yard, &"lightning", facing, Vector2(240, 0))
			yard.set_loadout(&"pistol")
			yard.opponent_motion.reset(-facing)
			var head: Sprite2D = yard.opponent.get_part(&"head")
			var target := head.to_global(head.get_rect().get_center())
			var art: Dictionary = EmberGuard.ART.PARTS.far_lower_leg
			if part == &"shin":
				target = _leg_point(yard.opponent, &"far", art.pivot_px.lerp(art.end_px, 0.55))
			elif part == &"boot":
				target = _leg_point(yard.opponent, &"far", art.toe_px - Vector2(0, 100))
			yard.motion.aim_at(target)
			yard.tick(0.15, Vector2.ZERO, false)
			var fired: bool = yard.request_pistol()
			yard.tick(0.42, Vector2.ZERO, false)
			_check(fired and yard.snapshot().opponent_health == 100 - BOOK.BULLET.damage,
				"A pistol shot at the painted %s hits once facing %d" % [part, facing])


func _check_demon_contacts(yard: Node) -> void:
	var arena = yard._encounter
	var center := Vector2(724, 540)
	var room: Rect2 = yard._floor.world_rect()
	for facing in [-1, 1]:
		yard.guard.position = center - Vector2(240 * facing, 0)
		var source: Vector2 = yard.guard.global_position + Vector2(68 * facing, -190)
		arena.start_room(room, PackedVector2Array([center]))
		var rig: EmberGuard = arena._enemies[0].rig
		var head := rig.get_part(&"head")
		var goals := [head.to_global(head.get_rect().get_center())]
		for side: StringName in EmberGuard.SIDES:
			var art: Dictionary = EmberGuard.ART.PARTS[side + "_lower_leg"]
			var thigh := rig.get_part(side + "_thigh")
			goals.append(thigh.to_global(thigh.get_rect().get_center()))
			goals.append(_leg_point(rig, side, art.pivot_px.lerp(art.end_px, 0.55)))
			goals.append(_leg_point(rig, side, art.sole_px - Vector2(0, 100)))
		for target: Vector2 in goals:
			var contact: Dictionary = yard._spell_contact(190, source, target, 2.5, true)
			_check(contact.target == 0 and contact.fraction <= 1.0,
				"Elevated gun reaches the demon at %s facing %d" % [target, facing])
		var above := head.to_global(head.get_rect().get_center()) + Vector2.UP * 49
		var miss: Dictionary = yard._spell_contact(190, source, above, 2.5, true)
		_check(not is_finite(miss.fraction), "A shot over the horns misses facing %d" % facing)


func _ready_pair(yard: Node, loadout: StringName, spell: StringName, facing: int) -> void:
	# Keep enemies in a different lane so the action clocks are tested without hitstop.
	_ready_case(yard, spell, facing, Vector2(275, 95))
	yard.set_loadout(loadout)
	yard.set_training_stance(&"combat")
	yard.motion.aim_at(yard.guard.position + Vector2(390 * facing, -94))
	yard.tick(0.23, Vector2.ZERO, false)
	_strikes.clear()


func _count(kind: StringName) -> int:
	var n := 0
	for shot in _releases:
		if shot.kind == kind and shot.palm.is_equal_approx(shot.origin):
			n += 1
	return n


func _check_parallel_casts(yard: Node) -> void:
	var rig: EmberGuard = yard.guard
	for loadout: StringName in [&"near", &"pistol"]:
		var melee := loadout == &"near"
		_ready_case(yard, &"lightning", 1, Vector2(102 if melee else 210, 0))
		yard.set_loadout(loadout)
		yard.set_training_stance(&"combat")
		var target: Vector2 = yard.opponent.position - Vector2(0, 97)
		yard.motion.aim_at(target)
		yard.tick(0.2, Vector2.ZERO, false)
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = yard.get_canvas_transform() * target
		mouse.pressed = true
		if not melee:
			yard.request_spell()
		root.push_input(mouse, true)
		if melee:
			yard.request_spell()
		mouse.pressed = false
		root.push_input(mouse, true)
		for i in 60:
			yard.tick(1.0 / 60.0, Vector2.ZERO, false)
		_check(_count(&"lightning") == 1 and yard.snapshot().opponent_health == (72 if melee else 65),
			"LMB and a palm cast both damage the same opponent once with %s" % loadout)

	for facing in [1, -1]:
		for first in [true, false]:
			var spell := &"lightning"
			var hand := &"near" if facing > 0 else &"far"
			var palm := &"far" if hand == &"near" else &"near"
			_ready_pair(yard, &"mixed" if facing > 0 else &"far", spell, facing)
			var one: bool = yard.request_spell() if first else yard.request_attack(&"horizontal", hand)
			yard.tick(0.09, Vector2.ZERO, false)
			var two: bool = yard.request_attack(&"horizontal", hand) if first else yard.request_spell()
			var start: Vector2 = rig.position
			yard.tick(0.14, Vector2.LEFT, true)
			var pair: Dictionary = yard.snapshot()
			var same_hand: bool = rig.diagnostics().hands[palm].pose == &"support" and not yard.request_attack(&"reverse", palm)
			var clocks := is_equal_approx(pair.cast_time, 0.23 if first else 0.14) and \
				is_equal_approx(pair.time, 0.14 if first else 0.23)
			yard.tick(0.65, Vector2.LEFT, true)
			_check(one and two and pair.attacking and pair.cast_side == palm and pair.attack_side == hand
				and same_hand and clocks and rig.position.x < start.x and _count(spell) == 1
				and _strikes == [hand] and yard.snapshot().spell == &"",
				"%s and %s slash keep separate clocks and contacts while running, spell first %s" % [spell, hand, first])
			_ready_pair(yard, &"pistol_falchion" if facing > 0 else &"far_pistol", spell, facing)
			one = yard.request_spell() if first else yard.request_pistol(hand)
			two = yard.request_pistol(hand) if first else yard.request_spell()
			yard.tick(0.27, Vector2.ZERO, false)
			var pose := rig.diagnostics()
			_check(one and two and _count(&"pistol") == 1 and _count(spell) == 1
				and yard.snapshot().ammo[hand].loaded == 5 and pose.hands[palm].pose == &"support"
				and rig.spell_origin().distance_to(rig.pistol_origin(hand)) > 6.0,
				"%s pistol and %s launch once from independent grips in one long frame" % [hand, spell])

		_ready_pair(yard, &"mixed", &"lightning", facing)
		yard._cast(&"lightning", true)
		yard.tick(0.29, Vector2.ZERO, false)
		yard.motion.combo_kick_chance = 1.0
		var queued: bool = yard.request_attack() and yard.request_attack()
		yard.tick(0.47, Vector2.ZERO, false)
		queued = queued and yard.request_attack()
		var steady := true
		for i in 65:
			if i == 22:
				yard.motion.aim_at(rig.position + Vector2(-360 * facing, -90))
			yard.tick(1.0 / 60.0, Vector2.ZERO, false)
			var beam: Dictionary = yard._magic.arc()
			steady = steady and not beam.is_empty() and beam.start.is_equal_approx(rig.spell_origin()) \
				and yard.snapshot().channeling and is_equal_approx(yard.snapshot().cast_time, CAST.HOLD)
		yard.motion.combo_kick_chance = yard.combo_kick_chance
		_check(queued and steady and _count(&"lightning") == 1 and _strikes == [&"near", &"near", &"near"]
			and yard.motion.facing() == -facing, "Held lightning tracks across a full combo and a turn facing %d" % facing)
		yard._end_lightning()
		yard.tick(0.76, Vector2.ZERO, false)
		_check(not yard._magic.channel_active() and rig.get_part(&"far_item").global_position.distance_to(
			rig.get_grip_point(&"far").global_position) < 0.05, "The stowed dagger regrips after the combo and key release")

		_ready_pair(yard, &"dual_smgs", &"lightning", facing)
		yard.motion.set_trigger(&"near", true)
		yard.motion.set_trigger(&"far", true)
		yard.tick(0.11, Vector2.ZERO, false)
		yard._cast(&"lightning", true)
		yard.tick(0.55, Vector2.RIGHT, false)
		var dual: Dictionary = yard.snapshot()
		_check(dual.channeling and dual.ammo.near.loaded == 7 and dual.ammo.far.loaded == 12
			and _count(&"smg") == 9 and not yard.motion.set_trigger(&"far", true),
			"Only the casting gun is stowed and its ammo stays put during a sustained burst")
		yard._end_lightning()
		yard.tick(0.48, Vector2.ZERO, false)
		_check(yard.snapshot().ammo.near.loaded < 7 and yard.snapshot().ammo.far.loaded == 12
			and not yard._magic.channel_active(), "Ending the channel does not stop the other gun or restart the holstered one")

	for long_gun: StringName in [&"rifle", &"shotgun"]:
		_ready_pair(yard, long_gun, &"lightning", 1)
		yard._cast(&"lightning", true)
		yard.tick(0.34, Vector2.ZERO, false)
		var reserved: bool = yard.snapshot().channeling and not yard.request_pistol() and not yard.request_attack()
		yard._end_lightning()
		yard.tick(0.6, Vector2.ZERO, false)
		_check(reserved and _count(long_gun) == 0 and _count(&"lightning") == 1 and yard.request_pistol(),
			"%s needs both hands and can fire again after lightning ends" % long_gun)

	_ready_pair(yard, &"tesla", &"lightning", 1)
	yard._cast(&"lightning", true)
	yard.tick(0.34, Vector2.ZERO, false)
	yard.motion.set_trigger(&"near", true)
	yard.tick(0.46, Vector2.ZERO, false)
	var both: bool = yard._magic.channel_active() and yard._magic.channel_active(&"near") \
		and _count(&"tesla") == 3 and _count(&"lightning") == 1
	yard.motion.set_trigger(&"near", false)
	yard.tick(STEP, Vector2.ZERO, false)
	_check(both and yard._magic.channel_active() and not yard._magic.channel_active(&"near"),
		"Tesla and lightning sustain independent arcs, letting go of the trigger leaves palm lightning active")
	yard._end_lightning()
	_ready_pair(yard, &"near", &"lightning", 1)
	yard.request_attack()
	yard.request_spell()
	yard.tick(0.1, Vector2.ZERO, false)
	yard.motion.request_dash(Vector2.LEFT)
	yard.tick(0.5, Vector2.ZERO, false)
	_check(_releases.is_empty() and _strikes.is_empty() and yard.snapshot().spell.is_empty()
		and not yard.snapshot().attacking, "A dash cuts both windups without ghost damage")


func _check_channel(yard: Node) -> void:
	for facing: int in [1, -1]:
		_ready_case(yard, &"lightning", facing, Vector2(235, 0))
		yard._cast(&"lightning", true)
		var start: Vector2 = yard.guard.position
		var follows := true
		for i in 63:
			yard.motion.aim_at(yard.opponent.position - Vector2(0, 105))
			yard.tick(1.0 / 60.0, Vector2.LEFT * facing, false)
			if i >= 16:
				var arc: Dictionary = yard._magic.arc()
				follows = follows and yard.snapshot().channeling and not arc.is_empty() and \
					yard.guard.spell_origin().is_equal_approx(arc.start) and yard._magic._beams.is_empty()
		var health: int = yard.snapshot().opponent_health
		_check(follows and (start.x - yard.guard.position.x) * facing > 35.0 and health == 60
			and _releases.size() == 1 and _impacts.size() == 4,
			"Channeled lightning tracks the moving palm past cooldown and pulses four times facing %d" % facing)
		yard._end_lightning()
		_check(not yard._magic.channel_active() and not yard.snapshot().channeling, "Ending the channel cuts the arc immediately")
		yard.tick(0.65, Vector2.ZERO, false)
		_check(yard.snapshot().opponent_health == health and yard.snapshot().state == &"idle",
			"Release restores the stance with no trailing damage")
	for interrupt: StringName in [&"focus", &"dash", &"damage", &"menu", &"reset"]:
		_ready_case(yard, &"lightning", 1, Vector2(185, 0))
		yard._cast(&"lightning", true)
		yard.tick(0.35, Vector2.ZERO, false)
		match interrupt:
			&"focus": yard.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			&"dash": _press(KEY_SHIFT)
			&"damage": yard.motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT)
			&"menu": yard.set_debug_panel_visible(true)
			&"reset": yard.reset_training()
		yard.tick(0.45, Vector2.ZERO, false)
		_check(not yard._magic.channel_active() and not yard.snapshot().channeling and _impacts.size() == 1,
			"%s stops a live arc" % interrupt)
		yard._end_lightning()
		yard.set_debug_panel_visible(false)


func _check_retarget(yard: Node) -> void:
	var arena = yard._encounter
	arena.demon_types = 1
	arena.spawn_interval = 0.1
	yard.restart_encounter()
	for i in 10:
		yard.tick(1.0 / 60.0, Vector2.ZERO, false)
	arena.spawn_interval = 1.5
	arena.demon_types = 0
	yard.guard.position = Vector2(565, 547)
	var first := yard.get_node(^"Demon1") as EmberGuard
	var second := yard.get_node(^"Demon2") as EmberGuard
	first.position = Vector2(752, 547)
	second.position = Vector2(918, 581)
	yard._cast(&"lightning", true)
	for i in 19:
		yard.motion.aim_at(second.position - Vector2(0, 102))
		yard.tick(1.0 / 60.0, Vector2.ZERO, false)
	var wave: Array = arena.snapshot()
	_check(wave[0].health == wave[0].health_max and wave[1].health == wave[1].health_max - 16,
		"Hover chooses a demon behind the front rank and in another lane")
	first.position = Vector2(344, 551)
	for i in 15:
		yard.motion.aim_at(first.position - Vector2(0, 105))
		yard.tick(1.0 / 60.0, Vector2.RIGHT, true)
	wave = arena.snapshot()
	_check(wave[0].health == wave[0].health_max - 8 and wave[1].health == wave[1].health_max - 16
		and yard.motion.facing() == -1 and yard.guard.position.x > 576
		and yard._magic.arc().end.distance_to(first.position) < 120.0,
		"Switch across the player while running without restarting the channel or adding a free pulse")
	yard._end_lightning()


func _check_arc_cover(yard: Node) -> void:
	var arena = yard._encounter
	arena.demon_types = 1
	yard.restart_encounter()
	var target := yard.get_node(^"Demon1") as EmberGuard
	# Test cover independently of the random powder blast, which can kill
	# the demon behind the barrel before the second lightning pulse.
	yard._props._items[0].container(yard._props.CASK)
	var barrel: Vector2 = yard._props.PLACEMENT[0]
	yard.guard.position = barrel - Vector2(130, 0)
	target.position = barrel + Vector2(175, 0)
	var initial: int = yard.snapshot().breakables
	yard._cast(&"lightning", true)
	for i in 80:
		yard.motion.aim_at(target.position - Vector2(0, 95))
		yard.tick(1.0 / 60.0, Vector2.ZERO, false)
		if i == 17:
			_check(yard.snapshot().breakables == initial - 1 and arena.snapshot()[0].health == arena.HEALTH[0],
				"A barrel intercepts the first pulse directed at a hovered demon")
		if i == 33:
			_check(arena.snapshot()[0].health == arena.HEALTH[0] - 8, "The next pulse reaches the demon through the cleared path")
	yard._end_lightning()


func _check_tesla_retarget(yard: Node) -> void:
	var arena = yard._encounter
	arena.demon_types = 1
	yard.restart_encounter()
	# Isolate the lanes so portal arrivals cannot bridge them with a bounce.
	arena.start_room(yard._floor.world_rect(), PackedVector2Array([Vector2(800, 547), Vector2(985, 581)]))
	yard.set_loadout(&"tesla")
	yard.set_training_stance(&"combat")
	yard.guard.position = Vector2(565, 547)
	for i in 17:
		yard.tick(1.0 / 60.0, Vector2.ZERO, false)
	var first := yard.get_node(^"Demon1") as EmberGuard
	var second := yard.get_node(^"Demon2") as EmberGuard
	first.position = Vector2(696, 547)
	second.position = Vector2(850, 581)
	yard.motion.aim_at(second.position - Vector2(0, 102))
	yard.motion.set_trigger(&"near", true)
	yard.tick(1.0 / 60.0, Vector2.ZERO, false)
	var wave: Array = arena.snapshot()
	_check(wave[0].health == wave[0].health_max - 8 and wave[1].health == wave[1].health_max,
		"Tesla hits the nearest enemy even when the cursor is on a farther one")
	second.position = Vector2(474, 545)
	first.position = Vector2(950, 547)
	for i in 6:
		yard.motion.aim_at(first.position - Vector2(0, 100))
		yard.tick(1.0 / 60.0, Vector2.RIGHT, true)
	wave = arena.snapshot()
	var beam: Dictionary = yard._magic.arc(&"near")
	_check(wave[0].health == wave[0].health_max - 8 and wave[1].health == wave[1].health_max and not beam.is_empty()
		and beam.end.distance_to(second.position) < 120 and yard.guard.position.x > 565,
		"Tesla tracks a new target while running before the next damage tick")
	for i in 7:
		yard.motion.aim_at(first.position - Vector2(0, 100))
		yard.tick(1.0 / 60.0, Vector2.RIGHT, true)
	wave = arena.snapshot()
	_check(wave[0].health == wave[0].health_max - 8 and wave[1].health == wave[1].health_max - 8,
		"Only the newly closest demon takes the next tick")
	yard.motion.set_trigger(&"near", false)


func _check_tesla_crowd(yard: Node) -> void:
	var arena = yard._encounter
	var feet := Vector2(500, 548)
	yard._magic.stop_channel(&"near")
	yard.motion.reset(1)
	yard.motion.reset_ammo()
	yard.guard.position = feet
	var points := PackedVector2Array([feet + Vector2(175, 0), feet + Vector2(277, 0),
		feet + Vector2(381, 0), feet + Vector2(608, 0)])
	arena.start_room(yard._floor.world_rect(), points)
	var mana: int = yard.mana
	var loaded: int = yard.motion.ammo(&"near").loaded
	yard.motion.aim_at(arena.aim_point(0))
	yard.motion.set_trigger(&"near", true)
	# Reset lowers the gun. Wait for the actual shot, not a single pose tick.
	for i in 30:
		yard.tick(STEP, Vector2.ZERO, false)
		if yard.motion.ammo(&"near").loaded < loaded:
			break
	var beam: Dictionary = yard._magic.arc(&"near")
	var wave: Array = arena.snapshot()
	_check(beam.get(&"bounces", []).size() == BOOK.TESLA_BOUNCES and wave[0].health_max - wave[0].health == 10
		and wave[1].health_max - wave[1].health == 12 and wave[2].health_max - wave[2].health == 8
		and wave[3].health == wave[3].health_max,
		"One cell reaches three nearby enemies, returns to earlier targets and skips the distant fourth")
	_check(yard.motion.ammo(&"near").loaded == loaded - 1 and yard.mana == mana,
		"All Tesla jumps share the original battery pulse")
	for i in 24:
		yard.tick(STEP, Vector2.ZERO, false)
	yard.motion.set_trigger(&"near", false)
	yard.tick(STEP, Vector2.ZERO, false)
	_check(not yard._magic.channel_active(&"near") and yard.motion.ammo(&"near").loaded == loaded - 2,
		"Release ends the main arc and all returns")
	for i in 3:
		var demon = arena._enemies[i]
		_check(demon.stun > 0.47 and demon.intent == &"stunned" and demon.health < wave[i].health,
			"Second pulse refreshes the stun on demon %d" % i)
	for frame in 57:
		arena.tick(STEP)
	_check(arena._enemies[0].stun > 0.0 and arena._enemies[0].intent == &"stunned",
		"Stun lasts until half a second after the last pulse")
	for frame in 4:
		arena.tick(STEP)
	_check(arena._enemies[0].stun == 0.0 and arena._enemies[0].intent != &"stunned",
		"Enemies resume pursuit after the last shock")
	arena.start_room(yard._floor.world_rect(), PackedVector2Array([points[3]]))
	yard.motion.aim_at(arena.aim_point(0))
	yard.motion.set_trigger(&"near", true)
	for i in 30:
		yard.tick(STEP, Vector2.ZERO, false)
		if yard.motion.ammo(&"near").loaded == loaded - 3:
			break
	beam = yard._magic.arc(&"near")
	var far = arena._enemies[0]
	_check(not beam.is_empty() and beam.end.is_equal_approx(arena.aim_point(0))
		and beam.bounces.is_empty() and far.health == far.health_max - 8 and far.stun > 0.0,
		"Tesla reaches a distant lone enemy without extending the bounce radius")
	arena.start_room(yard._floor.world_rect(), PackedVector2Array([points[0], points[1]]))
	arena._enemies[0].health = 1
	yard.motion.aim_at(arena.aim_point(0))
	for i in 30:
		yard.tick(STEP, Vector2.ZERO, false)
		if yard.motion.ammo(&"near").loaded == loaded - 4:
			break
	_check(arena._enemies[0].health <= 0 and arena._enemies[1].stun > 0.47 and yard._magic._beams.size() >= 2,
		"Killing the first enemy keeps the visible jump to its neighbour")
	yard.motion.set_trigger(&"near", false)


func _ready_case(yard: Node, kind: StringName, facing: int, offset: Vector2) -> void:
	yard.reset_training()
	yard.set_training_target(&"opponent")
	yard.motion.reset(facing)
	yard.guard.position = Vector2(600, 548)
	yard.opponent.position = yard.guard.position + Vector2(offset.x * facing, offset.y)
	assert(yard.snapshot().selected_spell == kind)
	_releases.clear()
	_impacts.clear()


func _grip_error(rig: EmberGuard, side: StringName) -> float:
	return rig.two_hand_socket(side).distance_to(rig.get_grip_point(side).global_position)


func _press(key: Key, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	event.echo = echo
	root.push_input(event)
	if not echo:
		event = event.duplicate()
		event.pressed = false
		root.push_input(event)


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		_failures += 1
		push_error(message)
