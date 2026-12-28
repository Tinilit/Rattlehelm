extends SceneTree
## Real rig and projectiles. Include muzzle overlap, flight, splash and reuse.
const Main := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Guns := preload("res://actors/ember_guard/guard_firearms.gd")
var yard
var arena
var failed := 0
var blasts: Array[Vector2] = []
var shots: Array[Vector2] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		push_error(what)


func _step(frames: int) -> void:
	for i in frames:
		yard.tick(1.0 / 60, Vector2.ZERO, false)


func _run() -> void:
	yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	arena = yard._encounter
	arena.critical_chance = 0.0
	yard._magic.detonated.connect(func(at: Vector2, _target: int): blasts.append(at))
	yard.motion.spell_released.connect(func(_kind: StringName, point: Vector2, _facing: int, _left: float):
		shots.append(Vector2(yard.motion.visual_height(), point.distance_to(yard.guard.pistol_origin()))))
	_air_fire()
	_yard_blast()
	_crowd()
	yard.free()
	print("Launcher and jumping fire failures: %d" % failed)
	quit(int(failed > 0))


func _air_fire() -> void:
	for gun in Guns.AMMUNITION:
		for facing in [-1, 1]:
			yard.reset_training()
			_check(yard.set_loadout(gun), "Equip %s" % gun)
			yard.guard.position = Vector2(610, 605)
			yard.motion.aim_at(yard.guard.position + Vector2(300 * facing, -80))
			yard.set_training_stance(&"relaxed")
			shots.clear()
			_check(yard.request_jump(), "Jump with %s" % gun)
			_step(16)
			_check(yard.request_selected_attack(&"near"), "Fire %s in the air" % gun)
			_step(9)
			_check(yard.request_jump(), "Double jump during a %s shot" % gun)
			_step(4)
			_check(shots.size() == 1 and shots[0].x > 25.0 and shots[0].y < 0.01
				and yard.motion.facing() == facing and yard.motion.snapshot().jump_count == 2
				and yard.motion.ammo(&"near").loaded == Guns.AMMUNITION[gun].x - 1,
				"%s fires once from the raised muzzle facing %d" % [gun, facing])
			_step(65)
			_check(not yard.motion.is_jumping(), "Land without interrupting the %s jump" % gun)
	yard.reset_training()
	yard.set_loadout(&"pistol")
	_check(yard.request_pistol() and yard.request_jump(), "Pending pistol shots allow takeoff")
	_step(14)
	_check(yard.motion.is_jumping() and yard.motion.ammo(&"near").loaded == 5, "Pending shot leaves during jump")


func _yard_blast() -> void:
	yard.reset_training()
	yard.set_training_target(&"opponent")
	yard.set_loadout(Guns.LAUNCHER)
	yard.guard.position = Vector2(640, 545)
	yard.opponent.position = Vector2(718, 545)
	yard.motion.aim_at(Vector2(860, 450))
	yard.set_training_stance(&"combat")
	_step(16)
	blasts.clear()
	_check(yard.request_pistol(), "Fire at point blank")
	_step(5)
	_check(blasts.size() == 1 and yard.snapshot().opponent_health == 8 and not yard.request_pistol(),
		"Only one detonation and damage sample when the target overlaps the barrel")
	_check(yard.motion.ammo(&"near").loaded == 3 and yard.motion.ammo(&"near").reserve == 8,
		"Single press spends exactly one grenade")
	yard.reset_training()
	yard.set_training_target(&"straw")
	yard.guard.position = Vector2(yard._floor.wall_x(1) - 20, 608)
	yard.motion.aim_at(yard.guard.position + Vector2(500, -90))
	blasts.clear()
	yard.request_pistol()
	_step(20)
	_check(blasts.size() == 1 and blasts[0].x < yard._floor.wall_x(1), "Near wall detonates the grenade once inside the room")


func _crowd() -> void:
	yard.reset_training()
	var plan := Plan.new(1, 42)
	plan.props.clear()
	plan.enemies = PackedVector2Array([Vector2(651, 530), Vector2(706, 506), Vector2(745, 567), Vector2(988, 601)])
	yard._stage.plan = plan
	yard.guard.position = yard.YARD_DOOR
	_check(yard.request_passage() and arena.living_count() == 4, "Enter a street with four enemies")
	yard.guard.position = Vector2(305, 530)
	for enemy in arena._enemies:
		enemy.intent = &"guard"
	arena._enemies[1].health = 1
	arena._enemies[2].health = 120
	arena._enemies[2].health_max = 120
	var distant: int = arena._enemies[3].health
	yard.motion.aim_at(arena.aim_point(0))
	yard.set_training_stance(&"combat")
	_step(18)
	blasts.clear()
	_check(yard.request_pistol(), "Launch into a group")
	_step(4)
	_check(yard._magic._shots.size() == 1 and blasts.is_empty(), "The grenade has visible flight before impact")
	for i in 40:
		_step(1)
		if not blasts.is_empty():
			break
	_check(blasts.size() == 1 and arena.living_count() == 2 and yard._remains.size() == 2
		and not arena._enemies[0].rig.visible and not arena._enemies[1].rig.visible,
		"One explosion scatters two defeated enemies and retires their live rigs")
	var survivor = arena._enemies[2]
	_check(survivor.health < 120 and survivor.motion.combat_state() == &"airborne_knockback"
		and arena._enemies[3].health == distant and yard.snapshot().player_health == 100,
		"Splash launches survivors, sparing the shooter and distant enemies")
	var landed := false
	for frame in 82:
		_step(1)
		landed = landed or survivor.motion.combat_state() == &"knockdown"
	_check(landed, "Survivor falls to the ground after the blast")
	_check(yard._remains.size() == 2 and yard._remains[0].settled, "Pieces land and rest on the street")
	_step(110)
	_check(yard._remains.is_empty(), "Pieces expire after resting")
	arena.critical_chance = 1.0
	yard.mana = 0
	arena.detonate(arena.aim_point(2), 2)
	_check(not yard._remains.is_empty() and survivor.execution == null and yard.mana >= 30,
		"Lethal critical scatter replaces the finisher and keeps its reward")
	arena.detonate(arena.aim_point(3), 3)
	_check(arena.cleared(), "Blast kills count towards the exit")
	yard.restart_encounter()
	_check(yard._remains.is_empty() and arena.living_count() == 4, "Restart clears pieces and reuses intact rigs")
