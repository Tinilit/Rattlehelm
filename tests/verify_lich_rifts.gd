extends SceneTree
## A lich can cut one new opening and wake an existing one once. Exercise
## the real patrol pool, fall geometry and end-of-room accounting.

const Main := preload("res://game/Main.tscn")
const Encounter := preload("res://game/crypt_encounter.gd")
const Plan := preload("res://game/depth_room.gd")
const STEP := 1.0 / 20.0
var yard
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	var plan := Plan.new(3, 0, -1, false, &"", false, 3)
	var caster := plan.enemies[2]
	# Keep a single regular patrol member to test falls. Drive both casts
	# explicitly so timings aren't coupled to the mage's combat decisions.
	plan.enemies.resize(1)
	yard._stage.plan = plan
	yard._set_room(true)
	var arena: Encounter = yard._encounter
	var rift := arena._rift
	var original := plan.pits.duplicate()
	var banks := rift.banks().size()
	var solids := arena._obstacles.duplicate()
	arena.set_obstacles([plan.bounds])
	_check(not rift.cast(arena, true, caster, plan.entry) and plan.pits == original and rift.can_open(),
		"A blocked site consumes neither the spell nor a patrol slot")
	arena.set_obstacles(solids)
	var opened := rift.cast(arena, true, caster, plan.entry)
	_check(opened and rift.banks().size() == banks + 1 and plan.pits.size() > original.size()
		and arena._pits == plan.pits and rift.count == 10 and rift.mist.visible,
		"The new shaft adds connected rows to the same map used for rendering and collisions")
	if not opened:
		yard.free()
		quit(1)
		return
	var safe := true
	for row in rift.rows:
		safe = safe and plan.bounds.encloses(row) and not row.grow(40).has_point(caster)
		for prop in solids:
			safe = safe and not row.grow(30).intersects(prop)
	_check(safe, "New tiles leave both banks and fighters clear")
	var point := rift.rows[1].get_center()
	arena.advance_chasms(STEP, 24)
	yard.guard.position = point
	arena._enemies[0].rig.position = point
	_check(arena.advance_chasms(STEP, 24) and arena._enemy_fell(0) and yard._health.player == 76,
		"A hero and a patrol member can fall into the newly painted opening")
	for frame in 20:
		arena.advance_chasms(STEP, 24)
		arena.tick(STEP)
	_check(yard.guard.position.distance_to(plan.entry) < 1 and not rift.can_rekindle()
		and arena._killed == 1 and not arena.cleared(), "A pending wave keeps the street alive after a rescue")
	yard.motion.cheats_enabled = true
	for frame in 200:
		arena.tick(STEP)
	var mouth := rift.rows.duplicate()
	_check(rift.landed == 10 and not rift.mist.visible and rift.cast(arena, false, caster, plan.entry)
		and rift.rows == mouth and rift.mist.visible and arena.progress().total == 21,
		"Reigniting an exhausted shaft adds exactly ten to the existing street")
	for frame in 150:
		arena.tick(STEP)
	_check(rift.landed == rift.capacity() + 1 and rift.released == rift.landed and rift.mist.visible,
		"A crowded bank waits for a slot instead of reclaiming a climber")
	for frame in 220:
		for id in arena.live_positions():
			arena._finishing_hit(id, &"hit_reaction", Vector2.RIGHT, 1000, 0, arena._enemies[id].rig.global_position)
		arena.tick(STEP)
		if arena.cleared():
			break
	_check(rift.landed == 20 and arena.cleared() and arena.progress().killed == 21
		and not rift.can_open() and not rift.can_rekindle(),
		"All twenty climbers count exactly once, without an unlimited summon loop")
	arena.reset()
	_check(plan.pits == original and arena._pits == original and rift.banks().size() == banks
		and rift.rows.is_empty() and not rift.mist.visible and rift.can_open() and rift.can_rekindle(),
		"Reset restores the seeded street, including the ordinary pit without a wave")
	_check(rift.cast(arena, false, caster, plan.entry) and plan.pits == original and rift.count == 10,
		"The lich can also awaken an unlit third-street pit without excavating")
	_combat(arena)
	var later := Plan.new(5, 0, -1, false, &"", false, 5)
	arena.start_room(later.bounds, [], later.pits, false, later)
	_check(not rift.started and rift.count == 10 and rift.cast(arena, false, later.enemies[2], later.entry)
		and rift.started and rift.count == 20 and arena.progress().total == 20,
		"A distant dormant shaft retains its original wave when awakened by the lich")
	yard.free()
	quit(int(failures > 0))


func _combat(arena: Encounter) -> void:
	# Start under pressure on the player's bank, with a clear route over
	# a narrow gap. Let the AI choose every move, spell and target.
	var plan := Plan.new(3, 0, -1, false, &"", false, 3)
	plan.room_seed = 0
	plan.pits = Plan.Chasm._tiles(["##", "##", "##"], Vector2(735, 594), false)
	plan.props.clear()
	plan.monuments.clear()
	plan.chest_position = Vector2.ZERO
	plan.chest_reward = &""
	plan.enemies = PackedVector2Array([Vector2(360, 575), Vector2(310, 705), Vector2(595, 675)])
	yard._stage._upcoming = plan
	yard._next_room()
	yard._place_player(Vector2(500, 675), 1)
	yard.motion.cheats_enabled = true
	var mage := arena._enemies[2]
	var rift := arena._rift
	var fled := false
	var jumped := false
	var chanting := false
	var opening := false
	for frame in 900:
		arena.tick(1.0 / 30.0)
		fled = fled or (mage.intent == &"flee" and mage.rig.position.x > 615)
		jumped = jumped or (plan.pits[1].has_point(mage.rig.position) and mage.motion.visual_height() > 18)
		chanting = chanting or (mage.intent == &"rekindle" and mage.rig.position.x > plan.pits[1].end.x
			and mage.rig.undead.cast_weight > 0.6 and rift.count == 0)
		opening = opening or (mage.intent == &"open_rift" and rift.landed == 10)
		if rift.count == 20:
			break
	_check(fled and jumped and chanting and rift.landed == 10,
		"The lich retreats across the shaft, channels from cover and calls ten climbers")
	_check(opening and rift.banks().size() == 2 and rift.count == 20 and arena._pits == plan.pits,
		"A later ritual carves a second shaft without erasing the first")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
	else:
		print("PASS ", message)
