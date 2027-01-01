extends SceneTree
## Play both caster fights with the actual tenth-street rigs and host damage path.
const Main := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Arena := preload("res://game/crypt_encounter.gd")
var yard
var arena: Arena
var lord
var boss
var index: int
var hits: Array[StringName] = []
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
	for frame in frames:
		yard.tick(1.0 / 60.0, Vector2.ZERO, false)


func _strike(slot: int, damage: int) -> void:
	arena.spell_hit(slot, {damage = damage, reaction = &"hit_reaction", pause = 0.0}, Vector2.RIGHT)


func _stage(skin: StringName) -> void:
	yard = Main.instantiate()
	yard.show_controls = false
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	for run_seed in 80:
		var plan := Plan.new(Plan.SECOND_PORTAL, run_seed)
		if Arena.GATE_LORDS[posmod(plan.room_seed, Arena.GATE_LORDS.size())] == skin:
			plan.props.clear()
			yard._stage.plan = plan
			break
	yard.guard.position = yard.YARD_DOOR
	_check(yard.request_passage(), "Enter the second portal")
	arena = yard._encounter
	arena.critical_chance = 0.0
	for wave in 5:
		for slot in arena.live_positions():
			_strike(slot, 10000)
		arena._next_spawn = 0
		_step(1)
	index = arena.progress().boss_index
	boss = arena._enemies[index]
	lord = arena._lord
	_check(boss.skin == skin and arena.living_count() == 1, "%s arrives alone" % skin)
	boss.rig.position = arena._bounds.get_center()
	yard.guard.position = boss.rig.position - Vector2(180, 0)
	arena.player_hit.connect(func(kind, _dir, _amount, _fatal): hits.append(kind))
	hits.clear()


func _cast(expected: StringName) -> void:
	lord.delay = 0
	boss.cooldown = 10
	_step(1)
	_check(lord.action == expected, "Start %s" % expected)


func _velzar() -> void:
	_check(boss.health == 2800 and boss.health_max == 2800, "Velzar starts with 2800 HP")
	boss.health -= 100
	var hp: int = boss.health
	_cast(&"drain")
	_step(32)
	_check(hits.size() == 1 and boss.health > hp, "Drain transfers health")
	yard.guard.position = boss.rig.position - Vector2(510, 0)
	_step(1)
	_check(lord.action.is_empty(), "Distance breaks drain")
	hits.clear()
	yard.motion.reset(1)
	_cast(&"dance")
	_step(10)
	_check(yard.motion.request_dash(Vector2.LEFT), "Dash into the first strike")
	_step(110)
	_check(hits.size() == 4 and lord.action.is_empty(), "All four strikes connect despite the dash")
	boss.health = roundi(boss.health_max * 0.7)
	_cast(&"mirrors")
	_step(61)
	var killed := int(arena.progress().killed)
	var copies := 0
	for slot in arena.live_positions():
		var copy := arena._enemies[slot]
		if copy.mirror and copy.health_max < boss.health_max:
			copies += 1
			_strike(slot, 10000)
	_check(copies == 2 and arena.progress().killed == killed and arena.living_count() == 1,
		"Both fragile mirrors die without advancing the portal count")
	boss.health = roundi(boss.health_max * 0.48)
	_cast(&"statue")
	hp = boss.health
	_strike(index, 100)
	_check(lord.targets.nodes.size() == 3 and boss.health == hp, "Three crystals guard the statue")
	_step(60)
	_check(boss.health > hp, "Intact crystals heal Velzar")
	for crystal in lord.targets.nodes.keys():
		_strike(crystal, 1000)
	_step(1)
	_check(lord.action.is_empty() and lord.targets.nodes.is_empty(), "Last crystal releases the statue")
	_strike(index, boss.health - 421)
	_check(not lord.rage and boss.health == 421, "Velzar stays in normal form just above 15 percent")
	_strike(index, 1)
	_check(lord.rage and boss.health == 420, "Velzar enters shadow form at exactly 15 percent")
	hp = boss.health
	_strike(index, 100)
	_step(1)
	_check(lord.rage and boss.health == hp - 50 and lord._blink > 0, "Shadow form halves damage and blinks")


func _gornox() -> void:
	_check(boss.health == 5390 and boss.health_max == 5390, "Gornox starts with 5390 HP")
	var origin: Vector2 = boss.rig.position
	_cast(&"furnace_windup")
	_step(100)
	_check(lord.action == &"furnace" and boss.rig.position.x < origin.x and not hits.is_empty(),
		"The moving furnace burns targets in its lane")
	yard.motion.cheats_enabled = true
	var rig: EmberGuard = boss.rig
	var torso := rig.get_part(&"torso")
	var attached := true
	var clear := true
	var mounts := {}
	for frame in 96:
		_step(1)
		for side: String in ["near", "far"]:
			var plate := rig.get_part(side + "_pauldron")
			var arm := rig.get_part(side + "_upper_arm")
			var stack := torso.to_local(plate.to_global(plate.get_rect().get_center()))
			if frame == 0:
				mounts[side] = stack
			attached = attached and plate.global_position.distance_to(arm.global_position) < 0.01 \
				and stack.distance_to(mounts[side]) < 0.1
		var elbow := rig.to_local(rig.get_part(&"near_forearm").global_position)
		var shoulder := rig.to_local(rig.get_part(&"near_upper_arm").global_position)
		clear = clear and elbow.x > shoulder.x - 15.0 \
			and rig.get_grip_point(&"far").global_position.y < lord._socket(&"furnace").y - 35
	_check(attached, "Both furnace stacks stay fixed to the cuirass above the arms")
	_check(clear, "Elbow stays under its plate and sword hand clears the jet")
	_step(44)
	_cast(&"heat")
	_step(90)
	for swing in 4:
		lord.sword_strike()
	_check(lord._hot == 0 and lord._trails.size() == 3, "Exactly three heated strokes")
	yard.guard.position = boss.rig.position + Vector2(340, 0)
	_cast(&"magnet")
	_step(90)
	_check(yard.guard.position.distance_to(boss.rig.position) < 280, "Magnet pulls before detonation")
	_step(83)
	yard.motion.cheats_enabled = false
	hits.clear()
	_step(12)
	_check(lord.action == &"blast" and &"knockdown" in hits, "Magnetic blast knocks down the hero")
	_step(36)
	_cast(&"overheat")
	_step(219)
	_check(lord.action == &"kneel" and lord._trails.is_empty(), "Eruption exposes the furnace")
	var hp: int = boss.health
	_strike(index, 20)
	_step(290)
	_check(lord.action == &"kneel" and hp - boss.health == 60, "Triple damage for the full recovery")
	_step(12)
	_strike(index, 20)
	_check(lord.action.is_empty() and hp - boss.health == 80, "Normal damage after five seconds")
	_strike(index, boss.health - 808)
	_check(not lord.rage and boss.health == 808, "Gornox keeps his furnace cycle below 15 percent")


func _run() -> void:
	seed(137)
	for skin in [&"velzar", &"gornox"]:
		_stage(skin)
		if skin == &"velzar":
			_velzar()
		else:
			_gornox()
		_strike(index, boss.health_max * 3)
		_step(72)
		_check(lord.action == &"death" and boss.rig.visible and boss.execution == null,
			"%s plays his own death" % skin)
		_step(75)
		_check(boss.dispersed and arena._lord == null and arena.cleared(),
			"%s retires without leaving effects or a locked gate" % skin)
		yard.free()
	quit(int(failures > 0))
