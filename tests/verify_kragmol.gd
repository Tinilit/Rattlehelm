extends SceneTree
## Full encounter, both player controllers and real ground/weapon contacts.
const MAIN := preload("res://game/Main.tscn")
const PLAN := preload("res://game/depth_room.gd")
const ARENA := preload("res://game/crypt_encounter.gd")
const DT := 1.0 / 60.0
const HIT := {damage = 100000, reaction = &"hit_reaction"}
var yard
var arena
var lord
var boss
var index: int
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS ", label)
	else:
		failures += 1
		push_error(label)


func _step(count: int, input := Vector2.ZERO) -> void:
	for frame in count:
		yard.tick(DT, input, true)


func _start() -> void:
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	for pick in 80:
		var plan := PLAN.new(10, pick)
		if posmod(plan.room_seed, 3) == 0:
			plan.props.clear()
			yard._stage.plan = plan
			break
	yard.guard.position = yard.YARD_DOOR
	assert(yard.request_passage())
	arena = yard._encounter
	for wave in 5:
		for slot in arena.live_positions():
			arena.spell_hit(slot, HIT, Vector2.RIGHT)
		arena._next_spawn = 0
		_step(1)
	index = arena.progress().boss_index
	lord = arena._lord
	boss = arena._enemies[index]
	arena.critical_chance = 0.0
	_check(boss.skin == &"kragmol" and boss.health == 4410 and boss.health_max == 4410,
		"Kragmol arrives after the waves with solo vitality")
	_check(ARENA.Lord.health(&"kragmol", 2) == 7938, "A second player adds 80 percent of solo vitality")
	_check(arena.spell_hit(index, ARENA.Book.RAIL, Vector2.RIGHT, &"railgun")
		and boss.health == boss.health_max - 900, "Rail shots deal triple damage against a Gate Lord")


func _cast(move: int, distance: float) -> void:
	lord._finish()
	boss.rig.position = arena._bounds.get_center()
	yard.guard.position = boss.rig.position + Vector2(distance, 0)
	boss.motion.reset(signi(int(distance)))
	yard.motion.reset(-signi(int(distance)))
	yard.set_training_health(&"player", 100)
	lord.delay = 0.0
	lord._next = move
	_step(1)


func _hook_and_ray() -> void:
	_cast(0, 387)
	_step(84)
	_check(lord.action == &"pull" and yard.motion.rooted, "A hook catches a stationary target")
	_step(36)
	_check(lord.action == &"cleave_windup" and not yard.motion.rooted
		and yard.guard.position.distance_to(boss.rig.position) < 100, "Pull into melee then release for the cleaver")
	var pulled_to: float = yard.guard.position.x
	_step(62)
	_check(yard._health.player < 100 and yard.guard.position.x > pulled_to + 5.0,
		"Cleaver drives the target away")
	_cast(2, -335)
	_step(48)
	var locked: Vector2 = lord._end
	yard.guard.position.x += 140
	_step(10)
	_check(lord.action == &"gaze" and yard._health.player == 100 and locked == lord._end,
		"Late aim stays locked before the full second")
	_step(2)
	_check(lord.action == &"beam" and lord._end == locked, "Beam launches along the frozen aim")
	_cast(2, 350)
	_step(75)
	_check(yard._health.player == 58, "A stationary player takes the beam once")


func _solo() -> void:
	_cast(3, -340)
	_step(39)
	var pinned: Vector2 = yard.guard.position
	_check(yard.motion.rooted and not yard.motion.request_dash(Vector2.LEFT)
		and not yard.motion.request_jump(Vector2.LEFT), "Shackles prevent dash and jump")
	_step(299, Vector2.RIGHT)
	_check(yard.guard.position == pinned and yard.motion.rooted, "No walking or knockback during solo root")
	_step(1)
	_check(not yard.motion.rooted and lord.targets.nodes.is_empty(), "Solo shackle releases after five seconds")
	_cast(1, 80)
	_step(35)
	_check(lord.action == &"lift" and yard.guard.position.y < boss.rig.position.y - 40, "Grab lifts the hero")
	for frame in 80:
		yard.motion.aim_at(boss.rig.global_position)
		yard.request_selected_attack()
		_step(1)
		if not yard.motion.rooted:
			break
	_check(lord.action.is_empty() and not yard.motion.rooted and lord._strikes == 3 and yard._health.player == 100,
		"Three actual melee swings interrupt the grab above the ground")
	_cast(1, -155)
	_step(181)
	_check(yard._health.player < 100 and not yard.motion.rooted, "A solo victim hits the ground")


func _party() -> void:
	yard.start_coop()
	yard.party.join(2)
	var guest: Dictionary = yard.party.guests[2]
	guest.rig.position = arena._bounds.get_center() + Vector2(420, 0)
	_cast(3, -185)
	_step(39)
	var key: int = lord.targets.nodes.keys()[0]
	var point: Vector2 = arena.aim_point(key)
	_check(not arena.spell_hit(key, HIT, Vector2.RIGHT) and yard.motion.rooted,
		"The prisoner cannot break their own ring")
	_step(315)
	_check(yard.motion.rooted and not arena.combat_targets(1).has(key)
		and arena.combat_targets(2).has(key), "Only the rescuer can target a co-op shackle, beyond five seconds")
	var trace: Dictionary = arena.spell_contact(0, point - Vector2(110, 0), point, 2, true, 2)
	_check(trace.target == key and arena.ally_spell_hit(guest, key, 40, Vector2.RIGHT)
		and not yard.motion.rooted, "A guest's bullet breaks the ring")
	guest.rig.position = arena._bounds.get_center() - Vector2(82, 0)
	guest.motion.reset(1)
	_cast(1, 255)
	_step(35)
	_check(guest.motion.rooted and not yard.motion.rooted, "Grab picks the nearest guest")
	_step(119)
	_check(not guest.motion.rooted and guest.health < 100 and yard._health.player < 100,
		"Throwing the guest at the host damages both")
	guest.rig.position = arena._bounds.get_center() + Vector2(430, 0)
	_cast(3, 117)
	_step(39)
	yard.party.leave(2)
	_step(300)
	_check(not yard.motion.rooted, "A disconnect cannot leave a permanent shackle")


func _run() -> void:
	_start()
	_hook_and_ray()
	_solo()
	_party()
	# 15% of 4410 is 661.5. Rounding up would enrage Kragmol one hit too early.
	boss.health = 662
	_cast(2, -270)
	_check(not lord.rage and lord.speed() == 1.0, "Kragmol stays calm just above 15 percent")
	boss.health = 661
	_step(30)
	_check(lord.rage and lord.speed() == 2.0 and lord.action == &"beam", "Rage halves cast time below 15 percent")
	arena.critical_chance = 1.0
	arena.spell_hit(index, HIT, Vector2.RIGHT, &"pistol")
	_step(60)
	_check(lord.action == &"death" and boss.rig.visible and arena.progress().killed == 31,
		"A lethal critical uses the unique death and counts once")
	_step(90)
	_check(arena._lord == null and not boss.rig.visible and arena.cleared(), "Death effects release the pooled rig")
	yard.free()
	quit(int(failures > 0))
