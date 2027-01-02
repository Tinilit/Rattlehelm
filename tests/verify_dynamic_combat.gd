extends SceneTree
## Public input routes, contact feedback and arena objects in the actual game.

const MAIN := preload("res://game/Main.tscn")
const STEP := 1.0 / 60.0
var _yard
var _failed := 0
var _hits: Array[StringName] = []
var _shots: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_yard = MAIN.instantiate()
	root.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.set_loadout(&"near")
	_expect(not _yard.knows_lightning and _yard.snapshot().selected_spell.is_empty(),
		"No palm spell without the book")
	_yard.learn_lightning()
	_expect(is_equal_approx(_yard._encounter.critical_chance, 0.05), "Combat starts with a five percent critical chance")
	var pack = _yard.inventory.pack
	pack.collect(EmberGuard.CRIT_MEDALLION, &"amulet")
	_expect(pack.equip(pack.entry(EmberGuard.CRIT_MEDALLION).index, &"amulet")
		and is_equal_approx(_yard.guard.critical_rate(_yard._encounter.critical_chance), 0.25)
		and _yard.max_mana() == 90, "The critical medallion gives its wearer 25 percent critical chance")
	_expect(pack.remove(&"amulet") and is_equal_approx(_yard.guard.critical_rate(), 0.05),
		"Taking the medallion off restores the five percent chance")
	_yard._encounter.critical_chance = 0.0
	_check_numbers()
	_check_sprint()
	_yard.motion.attack_started.connect(func(id, _side, _serial): _hits.append(id))
	_yard.motion.spell_released.connect(func(kind, _point, _facing, _delta): _shots.append(kind))
	_check_input()
	_check_buffer()
	_check_transitions()
	_check_props()
	_check_feedback()
	_check_crowd_hits()
	_check_reward()
	_check_mid_swing_turn()
	_check_firearm_impacts()
	_check_critical_hand()
	_yard.set_combat_effects(false)
	_yard.free()
	_check_execution_deaths()
	print("Combat integration failures: %d" % _failed)
	quit(int(_failed != 0))


func _step(count: int) -> void:
	for _frame in count:
		_yard.tick(STEP, Vector2.ZERO, false)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _click(button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = Vector2(995, 435)
	event.button_index = button
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _check_numbers() -> void:
	var numbers = _yard._feedback.numbers
	_yard.set_training_target(&"straw")
	var center: Vector2 = _yard.practice_target.contact_center()
	var blade := PackedVector2Array([center - Vector2(35, 0), center + Vector2(20, 0)])
	var miss := PackedVector2Array([blade[0] - Vector2(0, 90), blade[1] - Vector2(0, 90)])
	_yard._on_strike_sampled(&"near", 300, miss, miss)
	_expect(numbers._live.is_empty(), "Missed swings never produce damage numbers")
	_yard._on_strike_sampled(&"near", 300, blade, blade)
	_yard._on_strike_sampled(&"near", 300, blade, blade)
	_expect(numbers._live.size() == 1 and numbers._live[0].center.y < center.y
		and numbers._live[0].text == str(_yard.Combat.melee_damage(&"hit_reaction", _yard.guard.held_impact_scale(&"near"))),
		"Repeated samples on the straw stand display the equivalent melee damage once")
	_step(48)
	_expect(numbers._live.is_empty(), "Damage numbers expire independently of the impact flash")
	for item: StringName in [&"pistol", &"lightning", &"tesla"]:
		_yard.reset_training()
		_yard.set_training_target(&"opponent")
		_yard.set_loadout(&"near" if item == &"lightning" else item)
		_yard.guard.position = Vector2(530, 548)
		_yard.opponent.position = Vector2(741, 548)
		_yard.motion.aim_at(_yard.opponent.position - Vector2(0, 100))
		var started: bool = _yard.request_spell() if item == &"lightning" else _yard.request_pistol()
		for frame in 70:
			_step(1)
			if not numbers._live.is_empty():
				break
		var lost: int = 100 - _yard.snapshot().opponent_health
		_expect(started and lost > 0 and numbers._live.size() == 1 and numbers._live[0].text == str(lost),
			"%s displays the actual damage dealt to the sparring guard" % item)
	_yard.reset_training()
	_yard.set_training_health(&"opponent", 3)
	_yard.apply_training_hit(&"opponent", &"stagger")
	_yard.apply_training_hit(&"opponent", &"stagger")
	_yard.apply_training_hit(&"player", &"hit_reaction")
	_expect(numbers._live.size() == 2 and numbers._live[0].text == "3" and numbers._live[1].text == "−12"
		and numbers._live[0].color != numbers._live[1].color,
		"Overkill is capped at remaining HP, corpses stay silent and incoming damage has its own color and sign")
	_yard.set_combat_effects(false)
	_yard.reset_training()
	_yard.apply_training_hit(&"player", &"stagger")
	_expect(numbers._live.is_empty(), "Disabling combat effects clears and suppresses numbers")
	_yard.set_combat_effects(true)
	_yard.reset_training()
	_yard.set_training_target(&"straw")
	_yard.set_loadout(&"near")


func _shift(pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_SHIFT
	event.pressed = pressed
	event.echo = echo
	root.push_input(event, true)


func _check_sprint() -> void:
	# Compare steady speeds in the clear lane below the practice stand.
	_yard.guard.position = Vector2(425, 606)
	for i in 12:
		_yard.tick(STEP, Vector2.RIGHT, true)
	var run_speed: float = _yard.motion.snapshot().plane_velocity.x
	_shift(true)
	_expect(_yard.motion.is_dashing(), "Shift starts a dash on press, before release")
	for i in 45:
		_yard.tick(STEP, Vector2.RIGHT, true)
	_shift(true, true)
	_expect(not _yard.motion.snapshot().sprinting and _yard._sprint_trail.visible_count() == 0
		and is_zero_approx(_yard.motion.snapshot().dash_cooldown)
		and absf(_yard.motion.snapshot().plane_velocity.x - run_speed) < 0.05,
		"Holding Shift past cooldown neither repeats the dash nor increases run speed")
	_shift(false)
	_expect(not _yard.motion.is_dashing(), "Releasing Shift does not dash again")
	_yard.set_loadout(&"falchion_crystal_staff")
	for i in 20:
		_yard.tick(STEP, Vector2.LEFT, true)
	_expect(not _yard.motion.snapshot().sprinting and _yard._sprint_trail.visible_count() == 0,
		"Carrying the crystal without landing a bolt grants no sprint")
	var start: Vector2 = _yard.guard.position
	_expect(_yard.request_spell(), "Cast a bolt at the practice target")
	_step(45)
	_expect(_yard.guard.position.is_equal_approx(start) and _yard.motion.snapshot().lightning_sprint_left > 0.0
		and _yard._sprint_trail.visible_count() == 0, "A hit starts the clock without moving an idle player")
	_key(KEY_CAPSLOCK)
	for i in 24:
		_yard.tick(STEP, Vector2.RIGHT, _yard._run_requested())
	var state: Dictionary = _yard.motion.snapshot()
	_expect(state.sprinting and run_speed > 0 and absf(state.plane_velocity.x / run_speed - 3.0) < 0.01
		and is_zero_approx(state.dash_cooldown) and _yard._sprint_trail.visible_count() > 0,
		"A hit automatically triples run speed and leaves a trail without Shift even in walk mode")
	for i in 6:
		_yard.tick(STEP, Vector2.LEFT, _yard._run_requested())
	_expect(_yard.motion.snapshot().plane_velocity.x < 0, "Automatic sprint follows a reversal")
	# Wait out most of the four seconds in place to stay clear of the walls.
	_step(156)
	for i in 18:
		_yard.tick(STEP, Vector2.LEFT, _yard._run_requested())
	_expect(_yard.motion.snapshot().sprinting, "Moving again resumes the boost just before expiry")
	for i in 18:
		_yard.tick(STEP, Vector2.LEFT, _yard._run_requested())
	state = _yard.motion.snapshot()
	_expect(not state.sprinting and is_zero_approx(state.lightning_sprint_left) and state.locomotion_state == &"walk"
		and is_zero_approx(state.dash_cooldown) and _yard._sprint_trail.visible_count() == 0,
		"Expiry restores Caps Lock pace and clears the trail without a dash")
	_key(KEY_CAPSLOCK)

	_yard.reset_training()
	_yard.request_spell()
	_step(45)
	for i in 20:
		_yard.tick(STEP, Vector2.LEFT, true)
	_expect(_yard.motion.snapshot().sprinting and _yard.set_loadout(&"near")
		and _yard._sprint_trail.visible_count() == 0, "Stowing the staff clears the trail during sprint")
	_yard.set_loadout(&"falchion_crystal_staff")
	_yard.tick(STEP, Vector2.LEFT, true)
	_expect(not _yard.motion.snapshot().sprinting, "Re-equipping the crystal never restores an old charge")
	_yard.reset_training()
	_yard.request_spell()
	_step(45)
	for i in 20:
		_yard.tick(STEP, Vector2.LEFT, true)
	_yard.set_combat_effects(false)
	_yard.tick(STEP, Vector2.LEFT, true)
	_expect(_yard.motion.snapshot().sprinting and _yard._sprint_trail.visible_count() == 0
		and _yard.apply_training_hit(&"player", &"hit_reaction"), "Sprint works without effects and does not grant immunity")
	_yard.set_combat_effects(true)
	_yard.reset_training()
	for i in 15:
		_yard.tick(STEP, Vector2.LEFT, true)
	_expect(not _yard.motion.snapshot().sprinting and _yard._sprint_trail.visible_count() == 0,
		"Reset cancels the lightning boost")
	_yard.set_training_target(&"opponent")
	_yard.set_training_health(&"opponent", 1)
	_yard.apply_training_hit(&"opponent", &"stagger")
	_expect(_yard.request_spell(), "Fire a bolt after the last opponent dies")
	_step(45)
	_expect(is_zero_approx(_yard.motion.snapshot().lightning_sprint_left), "A missed bolt grants no sprint")
	_yard.set_training_target(&"straw")
	_yard.reset_training()
	_shift(true)
	_step(45)
	_expect(is_zero_approx(_yard.motion.snapshot().lightning_sprint_left)
		and is_zero_approx(_yard.motion.snapshot().dash_cooldown), "Holding Shift with the staff never charges sprint")
	_yard.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_shift(false)
	_expect(is_zero_approx(_yard.motion.snapshot().dash_cooldown), "Release after focus loss cannot trigger another dash")
	_yard.reset_training()
	_yard.set_loadout(&"near")


func _check_input() -> void:
	var interact := InputEventKey.new()
	interact.physical_keycode = KEY_F
	_expect(interact.is_action(&"yard_passage") and not interact.is_action(&"yard_hit_opponent"),
		"F interacts without triggering a training hit")
	var test_hit := InputEventKey.new()
	test_hit.physical_keycode = KEY_Y
	_expect(test_hit.is_action(&"yard_hit_opponent"), "Y triggers the training hit")
	test_hit.physical_keycode = KEY_O
	_expect(test_hit.is_action(&"yard_hit_player"), "O triggers a self-hit in training")
	test_hit.physical_keycode = KEY_E
	_expect(test_hit.is_action(&"yard_preset") and not test_hit.is_action(&"yard_hit_player"),
		"E switches weapon sets without triggering a training hit")
	_expect(is_equal_approx(_yard.motion.combo_kick_chance, 0.05), "Player has a 5% combo finisher chance")
	_expect(_yard._run_requested(), "Run is the initial movement mode")
	_key(KEY_CAPSLOCK)
	_expect(not _yard._run_requested(), "Caps Lock toggles walking")
	_key(KEY_CAPSLOCK)
	_yard.guard.position = Vector2(590, 606)
	_yard.motion.combo_kick_chance = 1.0
	Input.action_press(&"yard_down")
	_click()
	Input.action_release(&"yard_down")
	_expect(_hits == [&"horizontal"], "S + LMB still starts a normal melee attack")
	_click()
	for i in 60:
		_step(1)
		if _hits.size() == 2:
			_click()
			break
	_step(92)
	_expect(_hits == [&"horizontal", &"reverse", &"kick"], "Only the last strike can become a kick")
	_yard.motion.combo_kick_chance = 0.05
	_yard.reset_training()
	_key(KEY_SHIFT)
	_step(4)
	_expect(_yard.motion.is_dashing() and _yard._run_requested() and not _yard._feedback._ghosts.is_empty(),
		"Tapping Shift dashes with a visible afterimage and leaves run mode unchanged")
	_step(21)
	_expect(_yard._feedback._ghosts.is_empty(), "Ghosts expire without changing the player rig")
	_yard.reset_training()
	# Give the legacy bindings valid targets so missing gear can't mask a switch.
	var pack = _yard.inventory.pack
	for weapon in [&"battle_axe", &"rifle", &"shotgun", &"greatsword", &"smg", &"falchion", &"dagger"]:
		pack.collect(weapon)
	_key(KEY_3)
	_expect(_yard.snapshot().loadout == &"near", "Training number keys leave both hands unchanged")
	_click(MOUSE_BUTTON_WHEEL_DOWN)
	_expect(_yard.snapshot().loadout == &"near", "Scrolling in training leaves both hands unchanged")
	_key(KEY_E)
	_expect(pack.active_preset == 1 and _yard.guard.held_item(&"near").is_empty()
		and _yard.guard.held_item(&"far").is_empty(), "E selects the empty second weapon preset")
	_yard.set_loadout(&"rifle")
	_key(KEY_E)
	_expect(pack.active_preset == 0 and _yard.snapshot().loadout == &"near", "E restores the first preset")
	_yard.set_loadout(&"battle_axe")
	_yard._stage.plan = _yard.Stage.Plan.new(_yard.Stage.Plan.PORTAL_STREET, _yard._stage.run_seed)
	_yard._set_room(true)
	_expect(_yard._in_crypt, "Enter the portal street")
	_yard._encounter.demon_types = 0
	_yard.restart_encounter()
	for i in 10:
		_key(KEY_0 + i)
		_expect(_yard.snapshot().loadout == &"battle_axe", "Arena ignores weapon shortcut %d" % i)
	_click(MOUSE_BUTTON_WHEEL_UP)
	_expect(_yard.snapshot().loadout == &"battle_axe" and _yard.snapshot().buffered_inputs == 0
		and "Wheel Weapons" not in _yard._actions.text and "4 Rifle" not in _yard._actions.text,
		"Scrolling in combat cannot switch weapons and old shortcuts are absent from the HUD")
	_yard.guard.position = Vector2(640, 548)
	_key(KEY_F)
	_expect(not InputMap.has_action(&"yard_execute") and not "Execute" in _yard._actions.text
		and _yard.snapshot().buffered_inputs == 0, "No manual finisher binding, prompt or queued input")


func _check_buffer() -> void:
	_yard.restart_encounter()
	_click()
	# Queue at contact even when an axe has a longer wind-up than a sword.
	var active: Vector2 = _yard.motion.snapshot().profile.active
	_step(roundi((active.x + active.y) * 0.5 / STEP))
	_yard.motion.hitstop(0.035)
	_key(KEY_4)
	_click(MOUSE_BUTTON_WHEEL_DOWN)
	_expect(_yard.snapshot().attacking and _yard.snapshot().hitstop > 0.0 and _yard.snapshot().loadout == &"battle_axe",
		"Legacy shortcuts leave the paused swing intact")
	_key(KEY_E)
	_click()
	_expect(_yard.snapshot().loadout == &"rifle" and _yard.snapshot().buffered_inputs == 0
		and not _yard.snapshot().attacking and _yard.motion.snapshot().shot_pending,
		"E restores the rifle saved in training, cancels a frozen swing and lets the next press fire immediately")
	_step(37)
	_expect(_yard.snapshot().loadout == &"rifle" and _shots == [&"rifle"],
		"A released trigger after the swap fires once and never starts an endless burst")
	_yard.set_loadout(&"pistol")
	_key(KEY_E)
	_expect(_yard.snapshot().loadout == &"battle_axe" and _yard.motion.cast_hand().is_empty()
		and _yard.request_spell(), "E restores the axe without casting and the spell API still works")
	_step(3)
	_key(KEY_SHIFT)
	_step(24)
	_expect(_shots == [&"rifle"], "Dash cancels the cast before release")
	_yard.set_loadout(&"shotgun")
	_click()
	_key(KEY_E)
	_yard.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_step(48)
	_expect(_yard.snapshot().loadout == &"pistol" and _yard.snapshot().buffered_inputs == 0 and _shots == [&"rifle"],
		"Switching immediately cancels an unfired shotgun shell and focus loss leaves no pending attacks")


func _check_transitions() -> void:
	_yard.restart_encounter()
	var count := 0
	for previous: StringName in _yard.LOADOUTS:
		for next: StringName in _yard.LOADOUTS:
			if not _yard.set_loadout(previous) or not _yard.set_loadout(next):
				continue
			var pair: Array = _yard.LOADOUTS[next]
			if _yard.guard.held_item(&"near") == pair[0] and _yard.guard.held_item(&"far") == pair[1]:
				count += 1
	_expect(count == _yard.LOADOUTS.size() ** 2, "All %d ordered loadout pairs keep the requested hands" % count)
	_yard._encounter.demon_types = 1
	_yard.restart_encounter()
	_yard.set_training_health(&"player", 96)
	_yard.set_loadout(&"rifle")
	var victim = _yard.get_node(^"Demon1")
	_yard.guard.position = Vector2(640, 548)
	victim.position = _yard.guard.position + Vector2(68, 0)
	_yard._encounter.spell_hit(0, {&"damage": 41, &"reaction": &"hit_reaction"}, Vector2.RIGHT)
	_step(1)
	var releases := _shots.size()
	var rounds: int = _yard.motion.ammo(&"near").loaded
	_key(KEY_F)
	_expect(not _yard.motion.execution_invulnerable and _yard._encounter.snapshot()[0].health == 13,
		"F cannot finish a wounded enemy in reach")
	_yard._encounter.critical_chance = 1.0
	_yard.motion.aim_at(victim.global_position - Vector2(0, 95))
	_expect(_yard.request_pistol(), "Fire one rifle round")
	_step(24)
	var labels = _yard._feedback.numbers._live
	_expect(_yard.snapshot().player_health == 100 and _yard._encounter.living_count() == 0
		and not _yard.motion.execution_invulnerable and _shots.size() == releases + 1
		and _yard.motion.ammo(&"near").loaded == rounds - 1
		and not labels.is_empty() and labels.back().text == "CRIT! 13",
		"A rifle critical shows actual damage, caps healing and consumes only the original round")
	_yard._encounter.critical_chance = 0.0
	_yard._encounter.demon_types = 0


func _check_props() -> void:
	_yard.restart_encounter()
	var initial: int = _yard.snapshot().breakables
	var cask: Vector2 = _yard._props.PLACEMENT[0]
	var scale: float = _yard._props.SIZE[_yard._props.CASK]
	var stop: float = _yard.FOOTPRINT_HALF_EXTENT.x + _yard._props.HALF_SIZE.x * scale
	_yard.guard.position = cask - Vector2(112, 0)
	_yard.motion.aim_at(cask - Vector2(0, 100 * scale))
	_key(KEY_SHIFT)
	_step(15)
	_expect(_yard.guard.position.x <= cask.x - stop + 0.001 and _yard.snapshot().breakables == initial,
		"Dash cannot bypass or damage a barrel")
	_yard.set_loadout(&"near")
	_click()
	_step(48)
	_expect(_yard.snapshot().breakables == initial - 1 and _yard._floor.contains(cask),
		"A painted blade sweep frees the prop's footprint")
	for mode: StringName in [&"pistol", &"rifle", &"lightning"]:
		_yard.restart_encounter()
		_yard.guard.position = cask - Vector2(55 if mode == &"rifle" else 137, 0)
		_yard.motion.aim_at(cask - Vector2(0, 103 * scale))
		if mode in [&"pistol", &"rifle"]:
			_yard.set_loadout(mode)
			_yard.request_pistol()
		else:
			_yard.request_spell()
		_step(55)
		_expect(_yard.snapshot().breakables == initial - 1 and _yard._magic._shots.is_empty(),
			"%s hits destructible scenery once, including point-blank fire" % mode)
	_expect(_yard.snapshot().gold_piles == 1, "Barrels drop one gold pile alongside any ammunition")
	_yard.restart_encounter()
	var urn: Vector2 = _yard._props.PLACEMENT[1]
	_yard.guard.position = urn - Vector2(142, 0)
	_yard.motion.aim_at(urn - Vector2(0, 90 * _yard._props.SIZE[_yard._props.URN]))
	_yard.request_spell()
	_step(55)
	var drop: Dictionary = _yard.snapshot()
	_expect(drop.gold_piles == 1 and drop.gold == 0 and not _yard._props.break_object(1, Vector2.RIGHT),
		"Smashing an urn leaves one collectible pile")
	for i in 45:
		_yard.tick(STEP, Vector2.RIGHT, true)
	_step(24)
	_expect(_yard.snapshot().gold == 10 and _yard.snapshot().gold_piles == 0,
		"Running over the pile collects its ten coins exactly once")
	_yard._props.crash(_yard._props.PLACEMENT[3], Vector2.LEFT)
	_expect(_yard.snapshot().gold_piles == 1, "Crashing into the other urn also drops gold")
	_yard.restart_encounter()
	_expect(_yard.snapshot().breakables == initial and _yard.snapshot().gold == 10
		and _yard.snapshot().gold_piles == 0, "Restart restores the props and keeps only collected coins")
	_expect(_yard.request_passage() and _yard.snapshot().gold == 10 and _yard.request_interaction(),
		"Collected gold follows the player back to the guild board")
	_yard.contracts._accept()
	_expect(_yard._in_crypt and _yard.snapshot().gold == 10, "Resuming the quest keeps the gold")


func _check_feedback() -> void:
	var fx = _yard._feedback
	var voice: int = fx._next_voice
	for i in 60:
		_yard._feedback_event(&"wood", Vector2(300, 486), Vector2.RIGHT)
	_expect(fx._live.size() == fx.MAX_FLECKS and fx._voices.size() == 10, "Debris and spatial audio stay bounded")
	_step(1)
	_expect(fx._next_voice == (voice + 1) % fx._voices.size(), "Simultaneous wood impacts share one voice")
	_step(8)
	_expect(_yard._camera.offset == Vector2.ZERO, "Camera rests after the configured shake")
	_step(42)
	_expect(fx._live.is_empty() and fx._free.size() == fx.MAX_FLECKS, "All debris returns to the pool")
	_yard.motion.hitstop(0.08)
	_yard.motion.hitstop(0.025)
	_expect(is_equal_approx(_yard.snapshot().hitstop, 0.08), "Multiple contacts keep only the longest pause")


func _check_crowd_hits() -> void:
	var arena = _yard._encounter
	arena.demon_types = 7
	arena.wave_min = 15
	arena.spawn_interval = 0.1
	_yard.restart_encounter()
	_yard.set_loadout(&"greatsword")
	_yard.motion.execution_invulnerable = true
	_yard.guard.position = Vector2(355, 554)
	_step(180)
	_expect(arena.living_count() == 15, "The portal can field the full fifteen-demon wave")
	if arena.living_count() != 15:
		return
	# Three in one sample, a fourth after the pause, all others outside
	# the lane. Repeat the sweep across the first three on both samples.
	_yard.guard.position = Vector2(430, 550)
	for i in 15:
		var demon = arena._enemies[i]
		demon.motion.reset(-1)
		demon.rig.position = Vector2(480 + 42 * i, 550) if i < 4 else Vector2(500 + i * 20, 610)
	var impacts: Array[Vector2] = []
	var hits: Array[StringName] = []
	_yard.sound_event.connect(func(id, point):
		if id == &"attack_impact":
			impacts.append(point))
	arena.enemy_hit.connect(func(id, _kind, _direction, _amount, _fatal): hits.append(id))
	var first := PackedVector2Array([Vector2(442, 461), Vector2(575, 461)])
	var last := PackedVector2Array([first[0], Vector2(635, 461)])
	_yard._on_strike_sampled(&"near", 700, first, first)
	_expect(hits.size() == 3 and is_equal_approx(_yard.motion.snapshot().hitstop, _yard.two_hand_pause),
		"Three simultaneous hits apply the configured pause once")
	_yard.motion.advance(_yard.two_hand_pause, 0.0, false)
	_yard._on_strike_sampled(&"near", 700, first, last)
	_yard._on_strike_sampled(&"near", 700, last, last)
	_expect(hits.size() == 4 and impacts.size() == 1 and is_zero_approx(_yard.motion.snapshot().hitstop),
		"A later target takes damage without restarting hitstop, feedback or previous hits")
	var numbers = _yard._feedback.numbers
	_expect(numbers._live.size() == 4 and numbers._live[0].center.distance_to(numbers._live[1].center) > 25,
		"A cleave displays one separately positioned number for each damaged demon")
	_yard._on_strike_sampled(&"near", 701, first, first)
	_expect(hits.size() == 7 and impacts.size() == 2 and _yard.motion.snapshot().hitstop > 0,
		"The next swing has its own target list and impact pause")


func _check_reward() -> void:
	var arena = _yard._encounter
	var chest = _yard.boss_chest
	var center: Vector2 = _yard._crypt_floor.world_rect().get_center()
	arena.wave_min = 10
	arena.wave_max = 10
	arena.max_demons = 1
	arena.demon_types = 1
	arena.spawn_interval = 0.1
	_yard.restart_encounter()
	for i in 10:
		arena.spell_hit(0, {&"reaction": &"hit_reaction", &"damage": 500}, Vector2.RIGHT)
		_step(7)
	_step(85)
	_expect(arena.progress().phase == &"boss" and _yard._boss_ability.visible
		and "Phase 1" in _yard._boss_ability.text, "Boss health and phase appear together")
	arena.spell_hit(arena.progress().boss_index, {&"reaction": &"hit_reaction", &"damage": arena.boss_health + 1}, Vector2.RIGHT)
	var numbers = _yard._feedback.numbers
	_expect(numbers._live.size() == 1 and numbers._live[0].text == str(arena.progress().boss_health_max),
		"Even a fatal blow displays only the boss's remaining health")
	_yard.guard.position = center
	_step(55)
	_expect(not chest.visible and not _yard.request_chest(), "No loot before the gate finishes collapsing")
	_step(28)
	_expect(arena.progress().portal_destroyed and chest.visible and not chest.landed()
		and chest.position.y < arena.portal_position.y - 120 and not chest.has_loot(),
		"The gate launches a chest above the arena, with no midair pickup")
	_step(59)
	_expect(chest.landed() and chest.position.is_equal_approx(center)
		and _yard.guard.position.distance_to(center) < 0.01, "Landing at the center never displaces a player underneath")
	_yard.guard.position = center + Vector2(-66, 4)
	var drop: StringName = chest.reward()
	var held := [_yard.guard.held_item(&"near"), _yard.guard.held_item(&"far")]
	var prior: int = _yard.inventory.pack.owned_count(drop)
	_key(KEY_F)
	_step(39)
	_expect(chest.is_open() and chest._lift > 0.95 and chest.has_loot(),
		"The lid opens and reveals the item before the handoff")
	_step(55)
	_expect(drop in chest.REWARDS and [_yard.guard.held_item(&"near"), _yard.guard.held_item(&"far")] == held
		and _yard.inventory.pack.owned_count(drop) == prior + 1
		and not chest.has_loot() and not _yard.request_chest(), "The boss reward goes to the bag once")
	_yard.guard.position = _yard.CRYPT_DOOR
	_key(KEY_F)
	_expect(not chest.visible and _yard._active_chest() == null and not _yard.request_chest(),
		"Returning to Market Square leaves no accessible chest")
	_key(KEY_F)
	_expect(_yard.contracts.visible, "F opens the board before resuming the quest")
	_key(KEY_F)
	_step(3)
	_expect(chest.landed() and chest.is_open() and not chest.has_loot(), "A return trip cannot duplicate boss loot")
	_key(KEY_BACKSPACE)
	_step(1)
	_expect(not chest.visible and not arena.cleared(), "Restart clears the old chest and starts a new wave")


func _expect(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		_failed += 1
		push_error(message)


func _check_mid_swing_turn() -> void:
	var yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_training_target(&"opponent")
	yard.set_combat_effects(true)
	for direction in [-1, 1]:
		yard.reset_training()
		yard.set_loadout(&"near")
		yard.set_training_stance(&"combat")
		yard.guard.position = Vector2(570, 548)
		yard.opponent.position = yard.guard.position - Vector2(direction * 92, 0)
		var origin: Vector2 = yard.guard.global_position - Vector2(0, 95)
		yard.motion.aim_at(origin + Vector2(direction * 210, 0))
		yard.tick(STEP, Vector2.ZERO, false)
		var started: bool = yard.request_attack(&"horizontal", &"near")
		var serial: int = yard.motion.attack_id()
		var active: Vector2 = yard.motion.snapshot().profile.active
		for frame in floori(active.x * 0.5 / STEP):
			yard.tick(STEP, Vector2.ZERO, false)
		var away: bool = yard.motion.facing() == direction and yard.snapshot().impact_count == 0
		yard.motion.aim_at(yard.opponent.global_position - Vector2(0, 95))
		yard.tick(STEP, Vector2.ZERO, false)
		var turned: bool = yard.motion.facing() == -direction and yard.motion.attack_id() == serial
		for frame in 54:
			yard.tick(STEP, Vector2.ZERO, false)
		var result: Dictionary = yard.snapshot()
		_expect(started and away and turned and result.impact_count == 1
			and result.last_impact_attack == serial and result.opponent_health < 100,
			"Turning in windup from facing %d strikes the guard behind exactly once" % direction)

	# Turn again with a blade already in flight. The collision sweep and
	# visible trail must both restart on the new side of the same attack.
	yard.reset_training()
	yard.set_loadout(&"greatsword")
	yard.set_training_stance(&"combat")
	yard.guard.position = Vector2(570, 548)
	yard.opponent.position = Vector2(940, 548)
	yard.motion.aim_at(Vector2(900, 450))
	yard.tick(STEP, Vector2.ZERO, false)
	var spans: Array[float] = []
	yard.motion.strike_sampled.connect(func(_side, _id, previous, current):
		spans.append(previous[1].distance_to(current[1])))
	yard.request_attack(&"heavy", &"near")
	var swing: int = yard.motion.attack_id()
	for frame in 90:
		yard.tick(STEP, Vector2.ZERO, false)
		if yard._trail.size() >= 2 and not spans.is_empty():
			break
	var old_tip: Vector2 = yard._trail.back().tip if not yard._trail.is_empty() else Vector2.ZERO
	var previous_count := spans.size()
	yard.motion.aim_at(Vector2(220, 450))
	yard.tick(STEP, Vector2.ZERO, false)
	_expect(previous_count > 0 and spans.size() > previous_count and is_zero_approx(spans[previous_count])
		and yard.motion.attack_id() == swing and yard.motion.facing() == -1
		and yard._trail.size() == 1 and old_tip.distance_to(yard._trail[0].tip) > 100.0,
		"An active greatsword reversal leaves no sweep or trail through the player")
	yard.tick(STEP, Vector2.ZERO, false)
	_expect(yard._trail.size() > 1 and spans.size() > previous_count and spans.back() > 0.0,
		"The active sweep and trail continue on the new side")
	yard.free()


func _check_firearm_impacts() -> void:
	var yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.learn_lightning()
	var arena = yard._encounter
	var fx = yard._magic
	arena.demon_types = 1
	arena.health_multiplier = 2.0
	arena.critical_chance = 0.0
	yard._stage.plan = yard.Stage.Plan.new(yard.Stage.Plan.PORTAL_STREET, yard._stage.run_seed)
	yard._set_room(true)
	var room: Rect2 = yard._floor.world_rect()
	var center := Vector2(700, 548)
	var blockers: Array[Rect2] = []
	for weapon: StringName in [&"pistol", &"smg", &"rifle"]:
		var axis := Vector2.LEFT if weapon == &"smg" else Vector2.RIGHT
		var gunner := center - axis * 350.0
		var muzzle := gunner + axis * 90.0 - Vector2(0, 95)
		# A single long frame spans both guards. Stop damage and light at
		# the first body, including when the farther target has slot zero.
		arena.start_room(room, PackedVector2Array([center + axis * 90.0, center]))
		fx.release(weapon, muzzle, axis, gunner, room, blockers, 0.11, true)
		var pair: Array = arena.snapshot()
		var damage: int = yard.SpellBook.projectile(weapon).damage
		_expect(pair[0].health == pair[0].health_max and pair[1].health == pair[1].health_max - damage
			and pair[1].reaction == &"ground_knockback" and pair[1].knockback_velocity * axis.x > 180
			and fx._shots.is_empty() and fx._tracers.size() == 1 and fx._tracers[0].origin == muzzle
			and (fx._tracers[0].position.x - center.x) * axis.x < 25,
			"%s sweeps to the first demon and drives it back in the shot direction" % weapon)
		fx.advance(0.15)
		arena.tick(0.15)
		_expect(fx._tracers.is_empty() and (arena.target_position(1) - center).dot(axis) > 10.0
			and arena.snapshot()[1].health == pair[1].health,
			"%s leaves only a short, non-damaging afterimage" % weapon)

	yard.mana = 0
	yard.set_training_health(&"player", 60)
	arena.critical_chance = 1.0
	for kind: StringName in [&"pistol", &"smg", &"rifle", &"lightning"]:
		arena.start_room(room, PackedVector2Array([center]))
		yard._feedback.numbers.clear()
		yard._on_spell_struck(0, kind, center - Vector2(0, 95), Vector2.RIGHT, {})
		var amount: int = yard.SpellBook.projectile(kind).damage * 2
		var enemy = arena._enemies[0]
		var labels = yard._feedback.numbers._live
		_expect(enemy.health == enemy.health_max - amount and enemy.execution == null
			and labels.size() == 1 and labels[0].text == "CRIT! %d" % amount
			and yard.mana == 0 and yard.snapshot().player_health == 60,
			"A nonlethal %s critical displays double damage and grants no resources" % kind)
	arena.critical_chance = 0.0
	arena.start_room(room, PackedVector2Array([center]))
	var launches: Array[StringName] = []
	arena._enemies[0].motion.reaction_started.connect(func(state, _direction, _fatal): launches.append(state))
	fx.release(&"shotgun", center - Vector2(70, 95), Vector2.RIGHT, center - Vector2(170, 0),
		room, blockers, 0.11, true)
	var victim: Dictionary = arena.snapshot()[0]
	_expect(victim.health_max - victim.health == 49 and launches == [&"airborne_knockback"]
		and victim.reaction == &"knockdown", "A close shell lands seven pellets but launches the victim only once")
	for frame in 55:
		arena.tick(STEP)
	_expect(arena.snapshot()[0].state == &"grounded" and arena.target_position(0).x > center.x + 55
		and is_equal_approx(arena.target_position(0).y, center.y),
		"Shotgun knockback ends with the demon lying on the floor")
	# Flip the chance after the first pellet. Each shell must preserve
	# both positive and negative rolls, even at muzzle contact.
	fx.struck.connect(func(_id, kind, _at, _axis, _rolls):
		if kind == &"shotgun":
			arena.critical_chance = 1.0 - arena.critical_chance)
	for distance: float in [40.0, 170.0]:
		for chance: int in [0, 1]:
			arena.start_room(room, PackedVector2Array([center]))
			arena.critical_chance = chance
			fx.release(&"shotgun", center + Vector2(90 - distance, -95), Vector2.RIGHT,
				center - Vector2(distance, 0), room, blockers, 0.11, true)
			_expect(arena.snapshot()[0].health == arena.HEALTH[0] * 2 - 49 * (1 + chance),
				"All pellets share one roll at distance %d, critical chance %d" % [distance, chance])
	arena.start_room(room, PackedVector2Array([center]))
	arena._enemies[0].health = 54
	arena.critical_chance = 1.0
	yard._feedback.numbers.clear()
	fx.release(&"shotgun", center + Vector2(50, -95), Vector2.RIGHT,
		center - Vector2(40, 0), room, blockers, 0.11, true)
	var hits = yard._feedback.numbers._live.map(func(hit): return hit.text)
	_expect(hits == ["CRIT! 14", "CRIT! 14", "CRIT! 14", "CRIT! 12"] and arena.living_count() == 0
		and arena._enemies[0].execution != null and yard.mana == 30 and yard.snapshot().player_health == 70,
		"The lethal pellet alone executes, caps the displayed damage and grants one reward")
	arena.start_room(room, PackedVector2Array([center]))
	var arc := {&"damage": 8, &"reaction": &"hit_reaction"}
	arena.critical_chance = 0.0
	arena.spell_hit(0, arc, Vector2.RIGHT, &"lightning")
	arena.critical_chance = 1.0
	arena.spell_hit(0, arc, Vector2.RIGHT, &"lightning")
	_expect(arena.snapshot()[0].health == arena.HEALTH[0] * 2 - 16, "Simultaneous arcs cannot reroll a critical")
	arena.tick(0.61)
	arena.spell_hit(0, arc, Vector2.RIGHT, &"lightning")
	_expect(arena.snapshot()[0].health == arena.HEALTH[0] * 2 - 32,
		"After the shared interval a sustained arc can deal double damage")
	arena.tick(0.61)
	arena._enemies[0].health = 16
	arena.spell_hit(0, arc, Vector2.RIGHT, &"lightning")
	_expect(arena.living_count() == 0 and arena._enemies[0].execution != null,
		"A sustained arc finishes a target when its doubled damage is lethal")
	arena.critical_chance = 0.0
	arena.wave_max = 10
	arena.max_demons = 1
	arena.spawn_interval = 0.1
	arena.start_portal_room(room)
	for i in 10:
		arena.spell_hit(0, {&"damage": 500, &"reaction": &"hit_reaction"}, Vector2.RIGHT)
		arena.tick(0.11)
	for frame in 42:
		arena.tick(STEP)
	var boss: Vector2 = arena.target_position(0)
	fx.release(&"shotgun", boss - Vector2(70, 95), Vector2.RIGHT, boss - Vector2(170, 0),
		room, blockers, 0.11, true)
	var guardian: Dictionary = arena.snapshot()[0]
	_expect(guardian.boss and guardian.health_max - guardian.health == 49 and guardian.reaction == &"stagger",
		"The guardian takes the full shell without being knocked off his feet")
	yard.free()


func _check_critical_hand() -> void:
	var yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.learn_lightning()
	yard.set_loadout(&"pistol_falchion")
	yard._stage.plan = yard.Stage.Plan.new(yard.Stage.Plan.PORTAL_STREET, yard._stage.run_seed)
	yard._set_room(true)
	var arena = yard._encounter
	arena.critical_chance = 1.0
	arena.demon_types = 1
	for restart: bool in [true, false]:
		yard.restart_encounter()
		yard.mana = 0
		var enemy = arena._enemies[0]
		enemy.health = 24
		var rounds: int = yard.motion.ammo(&"near").loaded
		enemy.rig.position = yard.guard.position + Vector2(104, 0)
		yard.motion.aim_at(enemy.rig.global_position - Vector2(0, 95))
		yard.request_attack(&"horizontal", &"far")
		for frame in 36:
			yard.tick(STEP, Vector2.ZERO, false)
			if yard.motion.execution_invulnerable:
				break
		_expect(yard.motion.execution_invulnerable and yard.motion._finisher_hand == &"far"
			and enemy.health == 24 and not arena.spell_hit(0, {&"damage": 4,
				&"reaction": &"stagger"}, Vector2.RIGHT, &"lightning"),
			"The offhand blade reserves its victim until impact without involving the pistol")
		if restart:
			yard.restart_encounter()
			yard.mana = 0
		for frame in 42:
			yard.tick(STEP, Vector2.ZERO, false)
		_expect(not yard.motion.execution_invulnerable and yard.motion.ammo(&"near").loaded == rounds
			and arena.living_count() == int(restart) and yard.mana == (0 if restart else 30),
			"Restart clears the pending critical" if restart else "Only the executing blade restores mana")
	yard.restart_encounter()
	yard.mana = 0
	yard.guard.equip_hand(&"near", &"oak_buckler")
	arena._enemies[0].rig.position = yard.guard.position + Vector2(104, 0)
	yard.set_autoplay(true)
	var finished := false
	for frame in 72:
		yard.tick(STEP, Vector2.ZERO, false)
		finished = finished or (yard.motion.execution_invulnerable and yard.motion._finisher_hand == &"far")
		if arena.living_count() == 0:
			break
	_expect(finished and yard.mana == 30 and yard.guard.held_item(&"near") == &"oak_buckler"
		and yard.guard.held_item(&"far") == &"falchion", "Autoplay executes with the blade and keeps its shield")
	yard.free()


func _check_execution_deaths() -> void:
	# A new game starts with the head variant. Put pressure on a single
	# pooled rig so an early reuse cannot masquerade as a normal cleanup.
	_yard = MAIN.instantiate()
	root.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.learn_lightning()
	var arena = _yard._encounter
	arena.demon_types = 1
	arena.max_demons = 1
	arena.spawn_interval = 0.1
	_yard._stage.plan = _yard.Stage.Plan.new(_yard.Stage.Plan.PORTAL_STREET, _yard._stage.run_seed)
	_yard._set_room(true)
	var enemy = arena._enemies[0]
	var head: Sprite2D = enemy.rig.get_part(&"head")
	var arm: Sprite2D = enemy.rig.get_part(&"near_forearm")
	arena.spell_hit(0, {&"damage": 100, &"reaction": &"knockdown"}, Vector2.RIGHT)
	_expect(enemy.health == 0 and enemy.execution == null and head.visible and arm.visible,
		"An ordinary lethal knockdown keeps every body part and consumes no execution variant")
	_yard.restart_encounter()
	arena.critical_chance = 1.0
	var spark := {&"damage": 8, &"reaction": &"hit_reaction"}
	for i in 4:
		var cut := &"head" if i % 2 == 0 else &"arm"
		var facing := 1 if i in [0, 3] else -1
		var down := i >= 2
		var name := "%s, facing %d, %s" % [cut, facing, "downed" if down else "standing"]
		var axis := Vector2(facing, 0)
		enemy.rig.position = Vector2(700, 548)
		enemy.motion.reset(-facing)
		_yard.guard.position = enemy.rig.position - axis * 56
		if down:
			arena.spell_hit(0, {&"damage": 41, &"reaction": &"knockdown"}, axis)
			for frame in 72:
				_step(1)
				if enemy.motion.combat_state() == &"grounded":
					break
			_yard.guard.position = enemy.rig.position - axis * 56
		else:
			arena.spell_hit(0, {&"damage": 41, &"reaction": &"hit_reaction"}, axis)
		_step(1)
		var ready: bool = (enemy.motion.combat_state() == &"grounded") == down
		_expect(ready and arena.spell_hit(0, spark, axis, &"lightning"),
			"A spell critical finishes the actual target on contact (%s)" % name)
		var piece = enemy.execution
		_expect(is_instance_valid(piece) and piece.cut == cut and enemy.health == 0
			and arena.living_count() == 0,
			"A critical removes one victim and alternates the detached part at impact (%s)" % name)
		if not is_instance_valid(piece):
			break
		var paint: Node2D = piece._part.paint
		var start: Vector2 = paint.global_position
		var rest := 0
		var intact := true
		var at_rest := Vector2.INF
		var landed := Transform2D.IDENTITY
		for frame in 180:
			if enemy.execution == null:
				break
			intact = (intact and enemy.execution == piece and paint.is_visible_in_tree() and paint.get_child_count() > 0
				and enemy.rig.is_visible_in_tree() and head.visible == (cut != &"head")
				and arm.visible == (cut != &"arm") and enemy.health == 0)
			if piece.settled and enemy.motion.combat_state() == &"dead":
				if rest == 0:
					at_rest = enemy.rig.position
					landed = paint.global_transform
					_expect((landed.origin - start).dot(axis) > 90.0, "Loose part flies away from the blow (%s)" % name)
					var dropped: Sprite2D = piece._weapon.paint.get_child(0)
					_expect(absf(dropped.global_transform.x.normalized().y) < 0.02,
						"The weapon comes to rest flat on the floor (%s)" % name)
					if cut == &"arm":
						var pose: Dictionary = enemy.rig.diagnostics()
						_expect(pose.hands.far.grip.distance_to(pose.joints.near_forearm) < 1.5,
							"The far hand holds the injured elbow through landing (%s)" % name)
				intact = intact and enemy.rig.position.is_equal_approx(at_rest) and paint.global_transform.is_equal_approx(landed)
				rest += 1
			_step(1)
		_expect(intact and rest >= 57 and rest <= 63,
			"Body and part rest together for one second after both land (%s, %d frames)" % [name, rest])
		_expect(enemy.execution == null and not enemy.rig.visible and head.visible and arm.visible
			and _retired(piece),
			"Cleanup retires the loose part and restores the hidden sprite (%s)" % name)
		_step(7)
		_expect(arena._enemies[0] == enemy and enemy.health == enemy.health_max
			and enemy.rig.visible and head.visible and arm.visible and enemy.execution == null,
			"The next portal spawn reuses the complete demon (%s)" % name)
	enemy.rig.position = _yard.guard.position + Vector2(56, 0)
	enemy.health = 16
	arena.spell_hit(0, spark, Vector2.RIGHT, &"lightning")
	_step(18)
	var interrupted = enemy.execution
	var in_flight: bool = is_instance_valid(interrupted) and not interrupted.settled
	_yard.restart_encounter()
	_expect(in_flight and enemy.execution == null and _retired(interrupted) and head.visible and arm.visible
		and enemy.health == enemy.health_max, "Restart removes the airborne piece and restores the complete rig")
	var pit := Rect2(750, 478, 160, 154)
	var pits: Array[Rect2] = [pit]
	_yard.guard.position = Vector2(640, 548)
	arena.start_room(Rect2(100, 470, 1400, 180), PackedVector2Array([Vector2(700, 548)]), pits)
	enemy.health = 1
	_expect(arena.spell_hit(0, spark, Vector2.RIGHT, &"lightning"), "A critical can finish a victim beside a pit")
	for frame in 90:
		arena.tick(STEP)
	_expect(enemy.execution != null and enemy.execution.settled and not pit.has_point(enemy.rig.position)
		and not pit.has_point(enemy.execution._part.global_position), "Both land on the bank before disappearing")
	arena.set_active(false, 100)
	_expect(enemy.execution == null and not enemy.rig.visible and head.visible and arm.visible,
		"Leaving a room clears a resting execution without waiting for its timer")
	pits.clear()
	arena.start_room(Rect2(100, 470, 1400, 180), PackedVector2Array([Vector2(1360, 550), Vector2(950, 550)]), pits, true)
	arena.set_active(true, 100)
	for frame in 73:
		arena.tick(STEP)
	var mage = arena._enemies[1]
	var casting: bool = mage.motion.combat_state() == &"summon"
	# Close the gap before firing. A long-range shot would trigger the ward.
	_yard.guard.position = mage.rig.position - Vector2(90, 0)
	mage.health = 16
	arena.spell_hit(1, spark, Vector2.RIGHT, &"lightning")
	for frame in 90:
		arena.tick(STEP)
	var drop = mage.execution._weapon if mage.execution != null else null
	_expect(casting and not mage.magic.circle.visible and arena.progress().spawned == 2 and drop != null
		and absf(drop.paint.get_child(0).global_transform.y.normalized().y) < 0.02,
		"A critical interrupts summoning and drops the offhand staff flat on the floor")
	_yard.free()


func _retired(piece: Variant) -> bool:
	return not is_instance_valid(piece) or piece.is_queued_for_deletion() or not piece.is_inside_tree()
