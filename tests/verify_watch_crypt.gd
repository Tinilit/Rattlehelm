extends SceneTree
## Play the Yard-to-Crypt flow through the same room, controls and sweep APIs.

const MAIN := preload("res://game/Main.tscn")
const STEP := 1.0 / 60.0
const MOVEMENT := [&"idle", &"walk", &"run"]
const CRYPT_APPROACH := Vector2(174.0, 548.0)

var _failures := 0
var _checks := 0
var _received: Array[StringName] = []
var _scored: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var yard = MAIN.instantiate()
	root.add_child(yard)
	yard.guard.set_body_type(&"ember_guard")
	yard.set_physics_process(false)
	yard.damage_event.connect(func(target: StringName, kind: StringName, _direction: Vector2, _amount: int, _fatal: bool) -> void:
		if target == &"player":
			_received.append(kind))
	yard.strike_contact.connect(func(side: StringName, _attack_id: int, _position: Vector2) -> void:
		_scored.append(side))
	var reached_workshop := _walk_to(yard, Vector2(510, 523))
	var workshop = yard.equipment_stand
	var opened: bool = reached_workshop and workshop.try_open()
	var dressed: bool = opened and workshop.select_item(&"head", yard.guard.head_ids().back()) \
		and workshop.select_item(&"hairstyle", &"long_hair") and workshop.select_item(&"hair_color", &"silver") \
		and workshop.select_item(&"armor", &"hauberk") \
		and workshop.select_item(&"helmet", &"blacksteel_helmet") and workshop.select_item(&"near", &"falchion") \
		and workshop.select_item(&"beard", &"short_boxed") and workshop.select_item(&"moustache", &"trimmed") \
		and workshop.select_item(&"far", &"dagger")
	_check(dressed and yard.guard.armor_id() == &"hauberk" and yard.guard.helmet_id() == &"blacksteel_helmet" \
		and yard.guard.equipped_beard() == &"short_boxed" and yard.guard.equipped_moustache() == &"trimmed",
		"Workshop fits Hauberk, a Blacksteel helmet, both blades and facial hair together")
	workshop.close()
	var before: Array = _equipment(yard.guard)
	var jumped: bool = yard.request_jump(Vector2(0, -1), true)
	var rise := 0.0
	for frame in 90:
		yard.tick(STEP, Vector2(0, -1), frame < 48)
		rise = maxf(rise, float(yard.snapshot().visual_height))
	_check(jumped and rise > 30.0 and yard.snapshot().state in MOVEMENT,
		"Jump in the Yard reaches visual height and lands into steering")
	_check(not yard._can_read_board(yard.guard), "The workshop is outside the board's interaction range")
	yard.set_training_health(&"player", 73)
	_check(_walk_to(yard, Vector2(920, 594)) and _walk_to(yard, yard.Contracts.BOARD)
		and yard.request_interaction() and yard.contracts.visible,
		"Walking up to the guild board opens the contract map")
	yard.contracts.close()
	# Start at the portal with an empty actor pool so the slot reuse checks
	# below count only demons summoned by this encounter.
	yard._stage.plan = yard.Stage.Plan.new(yard.Stage.Plan.PORTAL_STREET, yard._stage.run_seed)
	yard._set_room(true)
	var check: Dictionary = yard.snapshot()
	_check(check.room == &"watch_crypt" and check.encounter.size() == 1
		and check.player_health == 73 and _equipment(yard.guard) == before and not check.active,
		"The portal encounter keeps the same equipped player and current health")
	var encounter = yard.get_node(^"CryptEncounter")
	encounter.critical_chance = 0.0
	_check(encounter.spawn_interval == 1.5 and encounter.max_demons == 15 and check.encounter[0].outfit == &"fiend"
		and yard.get_node(^"WatchCrypt/DemonPortal").visible and not yard.has_node(^"Skeleton1"),
		"The portal opens with one demon on arrival")
	_check(not workshop.try_open(), "The Workshop stays in the Yard")
	var first: Vector2 = check.encounter[0].position
	for frame in 89:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(encounter.living_count() == 1 and first.x - encounter.target_position(0).x > 80.0,
		"The first demon immediately pursues without an early second spawn")
	yard.tick(STEP, Vector2.ZERO, false)
	_check(encounter.living_count() == 2 and encounter.snapshot()[1].outfit == &"imp",
		"The next type emerges at the 1.5 second mark")
	for frame in 350:
		yard.tick(STEP, Vector2.ZERO, false)
		if not _received.is_empty():
			break
	_check(not _received.is_empty() and yard.snapshot().player_health < 73,
		"An enemy blade sweep deals damage from actual contact")
	var resumed := false
	for frame in 150:
		if yard.snapshot().state == &"grounded":
			yard.request_training_get_up(&"player")
		yard.tick(STEP, Vector2(-1, -0.22), false)
		if yard.snapshot().state == &"walk":
			resumed = true
			break
	_check(resumed and yard.snapshot().player_health > 0, "The player recovers control after a real enemy hit")
	_check(yard.restart_encounter() and _equipment(yard.guard) == before,
		"Encounter restart preserves equipped gear")
	_check_airborne_contact(yard, &"near", &"overhead", 19)
	encounter.critical_chance = 1.0
	_check_airborne_contact(yard, &"far", &"horizontal", 27, 6)
	_check(encounter._enemies[0].execution != null and not yard.motion.execution_invulnerable,
		"An airborne critical finishes the demon without planting the player mid-jump")
	encounter.critical_chance = 0.0
	yard.restart_encounter()
	_check_arena(yard, encounter)
	_check_integration(yard, encounter)
	_check_boss_combat(yard, encounter)
	_check_guardian(yard, encounter)
	var crypt_health: int = yard.snapshot().player_health
	_check(_walk_to(yard, CRYPT_APPROACH) and yard.request_passage() and yard.snapshot().room == &"training_yard"
		and yard.snapshot().player_health == crypt_health and _equipment(yard.guard) == before,
		"The west passage returns to the Yard with health and equipment")
	_check(not yard.get_node(^"WatchCrypt/DemonPortal").visible and encounter.living_count() == 0,
		"Returning to the Yard deactivates the pool and portal")
	_check(yard._near_board(yard.guard) and _take_contract(yard)
		and yard.snapshot().cleared and encounter.living_count() == 0 and encounter.progress().portal_broken,
		"Victory and the broken arch persist on returning from the Yard")
	_check(yard.restart_encounter() and not encounter.cleared() and encounter.living_count() == 1
		and not encounter.progress().portal_broken and encounter.progress().killed == 0
		and encounter.snapshot()[0].outfit == &"fiend"
		and yard.get_node(^"Demon1").two_handed_item().is_empty(),
		"Explicit restart restores the portal and regular equipment in the reused boss slot")
	yard._set_room(false)
	var fatal: bool = yard.apply_training_hit(&"player", &"death")
	for frame in 180:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(fatal and yard.snapshot().state == &"idle" and yard.snapshot().player_health == 100
		and yard._stage.plan.number == 1 and yard.guard.held_item(&"near") == &"dagger"
		and yard.guard.armor_rating() == 0 and _equipment(yard.guard).slice(2, 7) == before.slice(2, 7),
		"A fatal solo hit starts fresh with the same customized face and hair")
	yard.free()
	print("Watch Crypt scenario checks: %d passed, %d failed." % [_checks - _failures, _failures])
	quit(1 if _failures else 0)


func _take_contract(yard: Node2D) -> bool:
	if not yard.request_interaction() or not yard.contracts.visible or yard.contracts.choice != 1:
		return false
	yard.contracts._accept()
	return yard._in_crypt and not yard._stage.plan.cemetery


func _check_airborne_contact(yard: Node2D, side: StringName, attack: StringName, preparation_frames: int,
		remaining_hp := 0) -> void:
	yard.restart_encounter()
	if remaining_hp > 0:
		yard._encounter._enemies[0].health = remaining_hp
	var first: Dictionary = yard.snapshot().encounter[0]
	# Start this sweep fixture just outside the first demon's reach. Its own AI closes the distance.
	yard.guard.position = first.position - Vector2(90.0, 0.0)
	yard.set_training_stance(&"combat")
	var contacts: Array[Dictionary] = []
	var on_damage := func(target: StringName, _kind: StringName, _direction: Vector2, amount: int, _fatal: bool) -> void:
		if target != &"demon_1":
			return
		var action: Dictionary = yard.snapshot()
		contacts.append({&"amount": amount, &"side": action.attack_side, &"serial": action.attack_id,
			&"height": action.visual_height, &"airborne": action.airborne_attack})
	yard.damage_event.connect(on_damage)
	var jumped: bool = yard.request_jump()
	for frame in preparation_frames:
		yard.tick(STEP, Vector2.ZERO, false)
	var accepted: bool = yard.request_attack(attack, side, 1.0)
	var serial: int = yard.snapshot().attack_id
	var landing_active := false
	var recovered := false
	for frame in 100:
		yard.tick(STEP, Vector2.ZERO, false)
		var motion: Dictionary = yard.snapshot()
		landing_active = landing_active or (motion.jump_phase == &"landing" and motion.active \
			and motion.attack_id == serial and motion.attack_side == side)
		if motion.state in MOVEMENT and not motion.attacking:
			recovered = true
			break
	yard.damage_event.disconnect(on_damage)
	var hit_once := contacts.size() == 1
	var air_hit := false
	if hit_once:
		var hit: Dictionary = contacts[0]
		air_hit = hit.height > 0.2 and hit.airborne and hit.side == side and hit.serial == serial \
			and yard.snapshot().encounter[0].health == first.health - hit.amount
	_check(jumped and accepted and air_hit, "The %s-hand airborne %s damages a real demon before landing" % [side, attack])
	_check(landing_active and hit_once and recovered, "The %s-hand sweep retains one hit across landing and recovers control" % side)


func _walk_to(yard: Node2D, destination: Vector2) -> bool:
	for frame in 440:
		var remaining: Vector2 = destination - yard.guard.position
		if remaining.length_squared() <= 16.0:
			yard.tick(STEP, Vector2.ZERO, false)
			return true
		yard.tick(STEP, remaining.normalized(), remaining.length_squared() > 2304.0)
	return false


# The driver reads the live encounter and submits ordinary gameplay input.
static func pursuit(yard: Node2D, scored: Array[StringName]) -> Vector2:
	var state: Dictionary = yard.snapshot()
	if state.state == &"grounded":
		yard.request_training_get_up(&"player")
	if state.state not in MOVEMENT:
		return Vector2.ZERO
	var closest := Vector2.INF
	for enemy: Dictionary in state.encounter:
		if enemy.health > 0:
			var candidate: Vector2 = enemy.position - yard.guard.position
			if candidate.length_squared() < closest.length_squared():
				closest = candidate
	if not closest.is_finite():
		return Vector2.ZERO
	var facing := 1.0 if closest.x >= 0.0 else -1.0
	var side := &"far" if not scored.has(&"far") or scored.size() % 3 == 2 else &"near"
	var reach := 45.0 if side == &"far" else 71.0
	if absf(closest.y) <= 12.0 and absf(closest.x) <= reach:
		if yard.request_attack(&"horizontal" if side == &"far" else &"overhead", side, facing):
			return Vector2.ZERO
	var desired := Vector2(closest.x - facing * (reach - 8.0), closest.y * 1.8)
	return desired.normalized()


func _equipment(rig: EmberGuard) -> Array:
	return [rig.armor_id(), rig.helmet_id(), rig.equipped_head(), rig.equipped_hairstyle(),
		rig.equipped_hair_color(), rig.equipped_beard(), rig.equipped_moustache(), rig.equipped_leg_set(),
		rig.held_item(&"near"), rig.held_item(&"far")]


func _check(ok: bool, detail: String) -> void:
	_checks += 1
	if ok:
		print("PASS ", detail)
	else:
		_failures += 1
		push_error(detail)


func _check_arena(yard: Node2D, arena: Node) -> void:
	var effects: Array[StringName] = []
	arena.feedback.connect(func(kind: StringName, _point: Vector2, _dir: Vector2) -> void: effects.append(kind))
	var obstacles: Array[Rect2] = [Rect2(636, 460, 308, 145)]
	arena.set_obstacles(obstacles)
	arena.max_demons = 3
	arena.spawn_interval = 0.1
	arena.reset()
	_check(arena.living_count() == 0, "A completely blocked portal never spawns into an obstacle")
	obstacles.clear()
	arena.set_obstacles(obstacles)
	yard.guard.position = Vector2(742, 534)
	for frame in 24:
		arena.tick(STEP)
	var bodies: Array = arena.snapshot()
	_check(arena.living_count() == 3 and bodies[0].position.distance_to(yard.guard.position) > 20
		and bodies[2].outfit == &"butcher" and bodies[2].health_max > bodies[0].health_max,
		"An unblocked portal respects player occupancy, configured type rotation and capacity")
	var a := yard.get_node(^"Demon1") as EmberGuard
	var b := yard.get_node(^"Demon2") as EmberGuard
	var c := yard.get_node(^"Demon3") as EmberGuard
	yard.guard.position = Vector2(496, 548)
	arena.reset()
	for frame in 12:
		arena.tick(STEP)
	a.position = Vector2(550, 548)
	b.position = Vector2(440, 548)
	c.position = Vector2(551, 532)
	arena.tick(STEP)
	_check(arena.snapshot().all(func(e: Dictionary) -> bool: return e.state == &"attack"),
		"Three attackers can telegraph simultaneously from both sides")
	var overlap := a.global_position - Vector2(0, 104)
	var front: Dictionary = arena.lightning_target(overlap)
	_check(front.get(&"target", -1) == 0 and front.feet == a.global_position,
		"Lightning chooses the closest visible demon when torsos overlap")
	var bullet := {&"reaction": &"hit_reaction", &"damage": 19}
	arena.spell_hit(0, bullet, Vector2.RIGHT)
	arena.spell_hit(1, {&"reaction": &"hit_reaction", &"damage": 12}, Vector2.LEFT)
	arena.spell_hit(0, bullet, Vector2.RIGHT)
	arena.spell_hit(1, {&"reaction": &"stagger", &"damage": 16}, Vector2.LEFT)
	arena.tick(STEP)
	var wounded: Array = arena.snapshot()
	_check(wounded[0].health == 16 and wounded[1].health == 12,
		"Noncritical hits deal normal damage even at low health")
	arena.critical_chance = 1.0
	_check(arena.spell_hit(0, bullet, Vector2.RIGHT, &"pistol") and not arena.spell_hit(0, bullet, Vector2.RIGHT, &"pistol")
		and effects.has(&"execution") and arena.living_count() == 2 and arena.footprints().size() == 2,
		"A critical executes the struck target once and immediately frees its footprint")
	_check(arena.lightning_target(overlap).get(&"target", -1) == 2,
		"The demon behind a finished victim remains targetable")
	arena.critical_chance = 0.0
	for frame in 12:
		arena.tick(STEP)
	_check(arena.living_count() == 2 and arena.snapshot()[0].visible,
		"A busy portal cannot recycle the victim during a finisher")
	for frame in 136:
		arena.tick(STEP)
	_check(arena.living_count() == 3 and not arena.cleared() and arena.snapshot().size() == 3
		and yard.get_node(^"Demon1") == a and arena.snapshot()[0].health == bodies[0].health_max,
		"A fatality recycles its slot with fresh health, without expanding the pool")
	arena.reset()
	for frame in 12:
		arena.tick(STEP)
	yard.guard.position = Vector2(155, 548)
	a.position = Vector2(516, 548)
	b.position = Vector2(552, 548)
	c.position = Vector2(999, 560)
	var heavy := {&"reaction": &"knockdown", &"damage": 5}
	arena.spell_hit(0, heavy, Vector2.RIGHT)
	arena.spell_hit(2, heavy, Vector2.RIGHT)
	_check(arena.snapshot()[2].knockback_velocity < arena.snapshot()[0].knockback_velocity * 0.7,
		"A butcher resists the same impulse more than an ordinary fiend")
	for frame in 14:
		arena.tick(STEP)
	_check(effects.has(&"collision") and b.position.x > 552 and arena.snapshot()[1].state == &"airborne_knockback",
		"A hard collision transfers momentum and knocks down the next demon")
	arena.max_demons = 1
	arena.reset()
	var east: float = yard._crypt_floor.wall_x(1)
	a.position = Vector2(east - 21, 548)
	arena.spell_hit(0, {&"reaction": &"stumbling_back", &"damage": 5}, Vector2.RIGHT)
	for frame in 18:
		arena.tick(STEP)
	_check(effects.has(&"wall") and a.position.x < east - 14,
		"A wall stops a kick and causes a separate rebound")
	for frame in 110:
		arena.tick(STEP)
	_check(arena.snapshot()[0].state in MOVEMENT and a.position.x < east - 86,
		"Recovery releases the target back into pursuit")
	arena.max_demons = 15
	arena.spawn_interval = 1.5


func _check_integration(yard: Node2D, arena: Node) -> void:
	yard.restart_encounter()
	var demon := yard.get_node(^"Demon1") as EmberGuard
	demon.position = yard.guard.position + Vector2(64, 0)
	var start: Vector2 = yard.guard.position
	var dashed: bool = yard.motion.request_dash(Vector2.RIGHT)
	for frame in 12:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(dashed and yard.guard.position.x > demon.position.x and yard.guard.position.x - start.x > 128
		and yard.snapshot().player_health == 100, "A dash passes through an attacking demon without taking damage")

	yard.restart_encounter()
	yard.guard.position = Vector2(175, 499)
	demon.position = Vector2(221, 499)
	var prop_count: int = yard._props.footprints().size()
	arena.spell_hit(0, {&"damage": 5, &"reaction": &"stumbling_back"}, Vector2.RIGHT)
	for frame in 18:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(yard._props.footprints().size() == prop_count - 1 and demon.position.x < 250,
		"A kicked demon crashes into the barrel and retires its collision footprint")

	yard.restart_encounter()
	yard.set_training_health(&"player", 70)
	demon.position = yard.guard.position + Vector2(104, 0)
	arena._enemies[0].health = 24
	arena.critical_chance = 1.0
	yard.motion.aim_at(demon.global_position - Vector2(0, 96))
	var started: bool = yard.request_attack(&"horizontal", &"near")
	for frame in 54:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(started and yard.snapshot().player_health == 80 and arena.living_count() == 0 and not arena.cleared(),
		"The player's critical consumes one victim, restores ten HP and leaves the rest of the wave")
	arena.critical_chance = 0.0
	arena.spawn_interval = 0.1
	arena.wave_min = 15
	yard.restart_encounter()
	for frame in 180:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(arena.living_count() == 15 and arena.snapshot().size() == 15 and arena.progress().spawned == 15,
		"The upper limit spawns exactly fifteen regular demons")
	for index in 14:
		arena.spell_hit(index, {&"damage": 100, &"reaction": &"knockdown"}, Vector2.LEFT)
	for frame in 60:
		arena.tick(STEP)
	_check(arena.living_count() == 1 and arena.progress().boss_index == -1 and arena.progress().killed == 14,
		"The portal waits for the last regular demon without replacing casualties")
	arena.spell_hit(14, {&"damage": 100, &"reaction": &"knockdown"}, Vector2.LEFT)
	for frame in 45:
		arena.tick(STEP)
	var boss_index: int = arena.progress().boss_index
	var lethal := {&"damage": 1000, &"reaction": &"stagger"}
	_check(boss_index >= 0 and arena.living_count() == 1 and arena.snapshot().size() == 15
		and arena.spell_hit(boss_index, lethal, Vector2.RIGHT) and arena.cleared()
		and not arena.spell_hit(boss_index, lethal, Vector2.RIGHT),
		"The full wave yields a single boss whose defeat by spell destroys the gate once")
	arena.wave_min = 10
	arena.spawn_interval = 1.5


func _summon(yard: Node2D, arena: Node, player: Vector2, boss: Vector2) -> EmberGuard:
	arena.wave_max = 10
	arena.max_demons = 1
	arena.spawn_interval = 0.1
	yard.restart_encounter()
	for i in 10:
		arena.spell_hit(0, {&"damage": 500, &"reaction": &"stagger"}, Vector2.RIGHT)
		for frame in 6:
			arena.tick(STEP)
	for frame in 35:
		arena.tick(STEP)
	yard.guard.position = player
	var rig := yard.get_node(^"Demon1") as EmberGuard
	rig.position = boss
	var foe = arena._enemies[0]
	foe.special.reset(rig)
	foe.motion.reset(1 if player.x > boss.x else -1)
	foe.cooldown = 0
	arena._last_player_position = player
	return rig


func _wait_for_power(yard: Node2D, arena: Node, ability: StringName) -> bool:
	for frame in 100:
		yard.tick(STEP, Vector2.ZERO, false)
		if arena.progress().ability == ability:
			return true
	return false


func _check_whirlwind(yard: Node2D, arena: Node) -> void:
	var center := Vector2(765, 535)
	for phase: int in [1, 2, 3]:
		var side := -1 if phase == 2 else 1
		var rig := _summon(yard, arena, center + Vector2(side * 110, 0), center)
		var boss = arena._enemies[0]
		var move = boss.special
		move._spin_delay = 0.0
		move._fire_delay = 5.0
		# Cross the next HP threshold during windup. The committed attack
		# must keep its original number of passes.
		var hp := 401 if phase == 1 else (201 if phase == 2 else 150)
		boss.health = hp
		var warned := _wait_for_power(yard, arena, &"whirlwind")
		for frame in 29:
			if frame == 14:
				arena.spell_hit(0, {&"damage": 16, &"reaction": &"stagger"}, Vector2(-side, 0))
			yard.tick(STEP, Vector2.ZERO, false)
		_check(warned and not move.spinning() and boss.health == hp - 16 and boss.motion.combat_state() in MOVEMENT
			and rig.position.is_equal_approx(center) and yard.snapshot().player_health == 100,
			"Phase %d windup takes damage without staggering, moving or hitting early" % phase)
		var travel := [0.0, 0.0]
		var ticks := [0, 0]
		var slip := 0.0
		var airborne := false
		var knocked_down := false
		for frame in 190:
			var start := rig.position.x
			yard.tick(STEP, Vector2.ZERO, false)
			airborne = airborne or yard.motion.visual_height() > 5.0
			knocked_down = knocked_down or yard.motion.combat_state() == &"grounded"
			if frame == 0:
				_check(move.spinning(), "Phase %d starts spinning at exactly half a second" % phase)
			if move.kind != &"whirlwind":
				break
			if move.spinning():
				var pass_index := 1 if move.return_pass else 0
				var pose := rig.diagnostics()
				for hand: StringName in EmberGuard.SIDES:
					slip = maxf(slip, pose.hands[hand].grip.distance_to(pose.two_hand_sockets[hand]))
				ticks[pass_index] += 1
				travel[pass_index] += (rig.position.x - start) * side
		_check(slip < 0.1, "Both palms stay attached as the axe turns in depth, max slip %.3f" % slip)
		_check(airborne and knocked_down and (yard.guard.position.x - center.x) * side > 145,
			"Phase %d throws the player away from the axe and onto the ground" % phase)
		if phase == 1:
			_check(ticks == [42, 0] and is_zero_approx(travel[0]) and yard.snapshot().player_health == 88,
				"Phase one spins in place and hits once even when the windup crosses into phase two")
		else:
			_check(ticks == [42, 42] and travel[0] > 110 and travel[1] < -110 and yard.snapshot().player_health == 76,
				"Phase %d spins through the target and back, hitting once per pass" % phase)
		_check(not move.spinning() and not move.return_pass and is_equal_approx(move._spin_delay, 7.0),
			"Phase %d starts the cooldown after the whole whirlwind" % phase)

	# A missed pass must respect solid scenery, then turn towards the
	# player's new lane. The exposed recovery can be interrupted.
	var rig := _summon(yard, arena, center + Vector2(110, 0), center)
	var wall: Array[Rect2] = [Rect2(center + Vector2(230, -110), Vector2(50, 220))]
	arena.set_obstacles(wall)
	var boss = arena._enemies[0]
	boss.health = 300
	boss.special._spin_delay = 0.0
	boss.special._fire_delay = 5.0
	_wait_for_power(yard, arena, &"whirlwind")
	yard.guard.position.y += 95
	for frame in 72:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(is_equal_approx(rig.position.x, wall[0].position.x - arena.HALF_EXTENT.x)
		and boss.special.return_pass and boss.special.axis.x < 0 and boss.special.axis.y > 0
		and yard.snapshot().player_health == 100, "A sidestep dodges the first spin and a prop stops the charge")
	for frame in 60:
		yard.tick(STEP, Vector2.ZERO, false)
	var spent: bool = boss.special.spin_recovering()
	arena.spell_hit(0, {&"damage": 5, &"reaction": &"stagger"}, Vector2.LEFT)
	_check(spent and boss.special.kind.is_empty() and boss.special._spin_delay > 0,
		"Stagger interrupts recovery without skipping the cooldown")
	arena.set_obstacles(yard._props.footprints())

	_summon(yard, arena, center + Vector2(110, 0), center)
	var foe = arena._enemies[0]
	foe.special._spin_delay = 0.0
	var started := _wait_for_power(yard, arena, &"whirlwind")
	arena.spell_hit(0, {&"damage": 1000, &"reaction": &"knockdown"}, Vector2.LEFT)
	for frame in 60:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(started and not foe.special.visible and arena.cleared() and yard.snapshot().player_health == 100,
		"A lethal hit during windup cancels the whirlwind")


func _check_spin_defense(yard: Node2D, arena: Node) -> void:
	var center := Vector2(765, 535)
	var original: StringName = yard.guard.held_item(&"near")
	var torso: StringName = yard.guard.armor_id()
	var legs: StringName = yard.guard.equipped_leg_set()
	var helmet: StringName = yard.guard.helmet_id()
	for setup: StringName in [&"stagger", &"partial", &"full"]:
		_summon(yard, arena, center - Vector2(110, 0), center)
		var boss = arena._enemies[0]
		boss.special._spin_delay = 0.0
		boss.special._fire_delay = 5.0
		var warned := _wait_for_power(yard, arena, &"whirlwind")
		for frame in 27:
			yard.tick(STEP, Vector2.ZERO, false)
		if setup == &"stagger":
			yard.apply_training_hit(&"player", &"stagger", Vector2.LEFT)
		else:
			if setup == &"full":
				yard.guard.equip_armor(&"plate")
				yard.guard.equip_leg_set(&"plate")
				yard.guard.equip_helmet(&"plate_helmet")
			yard.guard.equip_hand(&"near", &"ram_shield" if setup == &"full" else &"oak_buckler")
			yard.motion.set_blocking(true)
		var before: int = yard.snapshot().player_health
		var ready: bool = yard.motion.combat_state() == &"stagger" if setup == &"stagger" else yard.motion.is_blocking()
		for frame in 65:
			yard.tick(STEP, Vector2.ZERO, false)
		var loss: int = before - yard.snapshot().player_health
		if setup == &"full":
			_check(warned and ready and loss == 0 and yard.motion.is_blocking()
				and is_equal_approx(yard.guard.position.x, center.x - 110), "Full plate guard stops whirlwind")
		elif setup == &"stagger":
			_check(warned and ready and loss == 12 and yard.motion.combat_state() in MOVEMENT
				and yard.motion.resists_stun(), "Whirlwind still deals damage without chaining a knockdown onto stagger")
		else:
			_check(warned and ready and loss == 4 and yard.motion.combat_state() == &"grounded"
				and yard.guard.position.x < center.x - 145, "Whirlwind breaks a partial guard outside stun protection")
		yard.motion.set_blocking(false)
		yard.guard.equip_hand(&"near", original)
		yard.guard.equip_armor(torso)
		yard.guard.equip_leg_set(legs)
		yard.guard.equip_helmet(helmet)


func _check_breath_leap(yard: Node2D, arena: Node) -> void:
	for side: int in [-1, 1]:
		var origin := Vector2(765, 535)
		var rig := _summon(yard, arena, origin + Vector2(side * 41, 0), origin)
		var foe = arena._enemies[0]
		foe.health = 400
		# The first ready tick used to go to the axe on every swing.
		foe.cooldown = 2 * STEP
		var leapt := _wait_for_power(yard, arena, &"breath_leap")
		var height := 0.0
		var retreat := 0.0
		var stable := true
		for frame in 45:
			yard.tick(STEP, Vector2.DOWN if frame < 21 else Vector2.ZERO, true)
			var travel := (origin.x - rig.position.x) * side
			height = maxf(height, foe.motion.visual_height())
			stable = stable and foe.motion.facing() == side and travel >= retreat - 0.01 and travel - retreat < 10 \
				and yard.snapshot().player_health == 100
			retreat = travel
			if arena.progress().ability == &"fire_breath":
				break
		_check(leapt and stable and height > 15 and retreat > 195 and not foe.motion.is_jumping()
			and arena.progress().ability == &"fire_breath",
			"The Sovereign leaps away from a point-blank target, faces it and lands before firing, side %d" % side)
		var aim: float = foe.special.lane_y(yard.guard.position.x)
		_check(absf(aim - yard.guard.position.y) < 1 and aim > origin.y + 30,
			"The breath aims at the lane reached during the leap")
		for frame in 67:
			yard.tick(STEP, Vector2.ZERO, false)
		_check(yard.snapshot().player_health == 82, "One breath hits the new lane exactly once")

	# Keep room bounds and solid props active in flight.
	var center := Vector2(755, 545)
	_summon(yard, arena, center - Vector2(159, 0), center)
	var props: Array[Rect2] = [Rect2(center + Vector2(108, -60), Vector2(60, 120))]
	arena.set_obstacles(props)
	var boss = arena._enemies[0]
	boss.health = 400
	var ready := _wait_for_power(yard, arena, &"fire_breath")
	_check(ready and is_equal_approx(boss.rig.position.x, center.x + 108 - arena.HALF_EXTENT.x)
		and not boss.motion.is_jumping(), "A solid prop clips the retreat without delaying the landing")
	arena.set_obstacles(yard._props.footprints())
	var wall: float = yard._crypt_floor.wall_x(1) - arena.HALF_EXTENT.x
	_summon(yard, arena, Vector2(wall - 190, 548), Vector2(wall - 42, 548))
	boss = arena._enemies[0]
	boss.health = 400
	_check(_wait_for_power(yard, arena, &"fire_breath") and is_equal_approx(boss.rig.position.x, wall),
		"A cornered boss lands at the wall and can still breathe fire")

	_summon(yard, arena, center - Vector2(80, 0), center)
	boss = arena._enemies[0]
	boss.health = 400
	_wait_for_power(yard, arena, &"breath_leap")
	for frame in 16:
		yard.tick(STEP, Vector2.ZERO, false)
	var airborne: bool = boss.motion.visual_height() > 10
	arena.spell_hit(0, {&"damage": 1000, &"reaction": &"hit_reaction"}, Vector2.RIGHT)
	for frame in 90:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(airborne and not boss.special.visible and arena.cleared() and yard.snapshot().player_health == 100,
		"A lethal hit in the air cancels the pending breath")


func _check_boss_combat(yard: Node2D, arena: Node) -> void:
	for side: int in [-1, 1]:
		var center := Vector2(632, 548)
		var rig := _summon(yard, arena, center + Vector2(side * 26, 0), center)
		var hits := _received.size()
		for frame in 35:
			yard.tick(STEP, Vector2.ZERO, false)
		_check(_received.size() == hits + 1 and arena.snapshot()[0].facing == side
			and absf(rig.position.x - center.x) < 1 and arena.progress().boss_phase == 1,
			"The active haft connects once at touching distance without backing up, facing %d" % side)
	_summon(yard, arena, Vector2(480, 548), Vector2(316, 548))
	for frame in 180:
		yard.tick(STEP, Vector2.RIGHT, true)
		if yard.snapshot().player_health < 100:
			break
	_check(yard.snapshot().player_health < 100 and yard.guard.position.x < 1100,
		"The guardian catches a running player and hits before the wall")

	_check(yard.guard.armor_rating() == 26, "Hauberk and Blacksteel helmet together mitigate 26% of each hit")
	_check_whirlwind(yard, arena)
	_check_spin_defense(yard, arena)
	_check_breath_leap(yard, arena)
	var to_phase_two := {&"damage": 200, &"reaction": &"hit_reaction"}
	for dodge: bool in [false, true]:
		_summon(yard, arena, Vector2(875, 535), Vector2(487, 535))
		var warned := _wait_for_power(yard, arena, &"charge")
		for frame in 20:
			yard.tick(STEP, Vector2.DOWN if dodge else Vector2.ZERO, true)
		_check(warned and arena.progress().boss_phase == 1 and yard.snapshot().player_health == 100,
			"The crowned Brute braces before its first charge")
		for frame in 54:
			yard.tick(STEP, Vector2.ZERO, false)
		_check(yard.snapshot().player_health == (100 if dodge else 80),
			"A sidestep beats the charge" if dodge else "The shoulder strikes just once")

		_summon(yard, arena, Vector2(915, 535), Vector2(515, 535))
		arena.spell_hit(0, to_phase_two, Vector2.LEFT)
		warned = _wait_for_power(yard, arena, &"fire_breath")
		for frame in 10:
			yard.tick(STEP, Vector2.DOWN if dodge else Vector2.ZERO, true)
		_check(warned and arena.progress().boss_phase == 2 and yard.snapshot().player_health == 100,
			"Phase two locks its lane before breathing fire")
		for frame in 66:
			yard.tick(STEP, Vector2.DOWN if dodge else Vector2.ZERO, true)
		_check(yard.snapshot().player_health == (100 if dodge else 82),
			"Leaving the cone avoids the fire" if dodge else "The longer breath hits once at 400 pixels")

	_summon(yard, arena, Vector2(920, 535), Vector2(555, 535))
	arena.spell_hit(0, {&"damage": 400, &"reaction": &"hit_reaction"}, Vector2.LEFT)
	_check(_wait_for_power(yard, arena, &"charge") and arena.progress().boss_phase == 3,
		"The final phase opens with a charge")
	yard.guard.position.y += 70
	for frame in 110:
		yard.tick(STEP, Vector2.ZERO, false)
		if arena.progress().return_pass:
			break
	var returning = arena.special_attack(0)
	_check(arena.progress().return_pass and returning.axis.x < 0 and returning.axis.y > 0
		and yard.snapshot().player_health == 100, "A missed charge turns and warns before tracking the new lane")
	for frame in 100:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(yard.snapshot().player_health == 80 and not arena.progress().return_pass,
		"The returning charge hits once and ends")

	_summon(yard, arena, Vector2(733, 548), Vector2(540, 548))
	arena.spell_hit(0, to_phase_two, Vector2.LEFT)
	_wait_for_power(yard, arena, &"fire_breath")
	arena.spell_hit(0, {&"damage": 1000, &"reaction": &"stagger"}, Vector2.LEFT)
	var cancelled: bool = arena.progress().ability.is_empty() and not arena.progress().portal_destroyed
	for frame in 74:
		arena.tick(STEP)
	_check(cancelled and arena.cleared() and not arena.progress().portal_destroyed and yard.snapshot().player_health == 100,
		"A lethal hit cancels the inhale and starts the gate collapse")
	arena.tick(STEP)
	_check(arena.progress().portal_destroyed, "The portal reports destruction only after the last stone falls")
	for leave: bool in [false, true]:
		_summon(yard, arena, CRYPT_APPROACH, Vector2(540, 548))
		arena.spell_hit(0, to_phase_two, Vector2.LEFT)
		var started := _wait_for_power(yard, arena, &"fire_breath")
		var move = arena.special_attack(0)
		var reset: bool = yard.request_passage() if leave else yard.restart_encounter()
		_check(started and reset and arena.progress().ability.is_empty() and not move.visible,
			"Leaving clears the breath" if leave else "Restart clears the breath")
		if leave:
			_check(_take_contract(yard) and yard._stage.plan.has_portal,
				"The board resumes the portal encounter after leaving during a breath")
	arena.wave_max = 15


func _check_guardian(yard: Node2D, arena: Node) -> void:
	var fatal := {&"damage": 1000, &"reaction": &"knockdown"}
	var effects: Array[StringName] = []
	arena.feedback.connect(func(kind: StringName, _point: Vector2, _dir: Vector2) -> void: effects.append(kind))
	arena.max_demons = 1
	arena.spawn_interval = 0.1
	yard.restart_encounter()
	var total: int = arena.progress().total
	var wave_ok := total >= 10 and total <= 15
	for i in total:
		wave_ok = wave_ok and arena.progress().total == total and arena.living_count() == 1 \
			and not arena.snapshot()[0].boss and arena.progress().spawned == i + 1
		arena.spell_hit(0, fatal, Vector2.RIGHT)
		if arena.spell_hit(0, fatal, Vector2.RIGHT):
			wave_ok = false
		for frame in 7:
			arena.tick(STEP)
	_check(wave_ok and arena.progress().killed == total and not arena.cleared(),
		"Every regular death counts once through the same pooled slot, including the last one")
	var blocked: Array[Rect2] = [Rect2(636, 460, 308, 145)]
	arena.set_obstacles(blocked)
	for frame in 50:
		arena.tick(STEP)
	_check(arena.progress().boss_index == -1 and not arena.cleared(), "A blocked boss spawn retries without declaring victory")
	arena.set_obstacles(yard._props.footprints())
	for frame in 14:
		arena.tick(STEP)
	var boss: Dictionary = arena.snapshot()[0]
	var rig := yard.get_node(^"Demon1") as EmberGuard
	var state: Dictionary = arena.progress()
	_check(state.phase == &"boss" and state.boss_index == 0 and state.boss_health == state.boss_health_max
		and boss.boss and boss.health >= 2 * arena.HEALTH[arena.BRUTE] and rig.armor_id() == &"plate" and rig.two_handed_item() == &"battle_axe"
		and rig.get_part(&"head").texture == arena.DemonSkin.SKINS.boss.head
		and absf(rig.scale.x) > arena.DemonSkin.SKINS.brute.size and effects.count(&"spawn") == total + 1,
		"One crowned, armoured guardian emerges with his own health and battle axe")
	var torso := rig.get_part(&"torso")
	var aimed := torso.to_global(torso.get_rect().get_center())
	var target: Dictionary = arena.lightning_target(aimed)
	_check(target.get(&"target", -1) == 0 and target.feet == rig.global_position
		and target.point.distance_to(aimed) < 1.0 and arena.lightning_target(Vector2(60, 60)).is_empty(),
		"Lightning resolves the boss's painted torso and floor position without selecting empty space")
	var leg := rig.get_lower_leg(&"near").get_parent() as Node2D
	var sole := leg.to_global(rig.lower_leg_point(&"near", EmberGuard.ART.PARTS.near_lower_leg.sole_px))
	_check(arena.lightning_target(sole).get(&"target", -1) == 0,
		"Lightning reaches the scaled boss's visible boot")
	rig.position = yard.guard.position + Vector2(139, 0)
	for frame in 90:
		yard.tick(STEP, Vector2.ZERO, false)
		if yard.snapshot().player_health < 100:
			break
	_check(yard.snapshot().player_health < 100, "The axe connects with the player at the guardian's chosen distance")
	arena.critical_chance = 1.0
	arena.spell_hit(0, {&"damage": 8, &"reaction": &"knockdown"}, Vector2.RIGHT, &"shotgun")
	_check(arena.progress().boss_health == boss.health - 16 and not effects.has(&"execution"),
		"The guardian takes double damage even at full health")
	arena.spell_hit(0, {&"damage": arena.progress().boss_health - 3, &"reaction": &"stagger"}, Vector2.RIGHT)
	arena.spell_hit(0, {&"damage": 1, &"reaction": &"stagger"}, Vector2.RIGHT, &"pistol")
	_check(arena.progress().boss_health == 1 and not effects.has(&"execution"),
		"The guardian survives a critical that leaves a single HP")
	aimed = torso.to_global(torso.get_rect().get_center())
	_check(arena.lightning_target(aimed).get(&"target", -1) == 0
		and arena.spell_hit(0, {&"damage": 1, &"reaction": &"stagger"}, Vector2.RIGHT, &"lightning")
		and arena.lightning_target(aimed).is_empty() and effects.count(&"execution") == 1,
		"A lethal critical finishes the guardian exactly once")
	arena.critical_chance = 0.0
	for frame in 120:
		yard.tick(STEP, Vector2.ZERO, false)
	state = arena.progress()
	_check(state.phase == &"cleared" and state.portal_broken and state.boss_health == 0 and arena.cleared()
		and state.portal_destroyed and arena.living_count() == 0 and effects.count(&"spawn") == total + 1 and arena.footprints().is_empty(),
		"The arch shatters on the boss's death and stays empty past the next spawn interval")
	arena.max_demons = 15
	arena.spawn_interval = 1.5
