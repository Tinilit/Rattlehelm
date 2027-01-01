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
	_rail_charge()
	_air_fire()
	_hand_launcher()
	_flamethrower()
	_automatic_launcher()
	_yard_blast()
	_crowd()
	_cross_lane_cask()
	yard.free()
	print("Launcher and jumping fire failures: %d" % failed)
	quit(int(failed > 0))


func _rail_charge() -> void:
	yard.reset_training()
	_check(yard.set_loadout(Guns.RAILGUN), "Equip the Railgun")
	var motion = yard.motion
	_check(not motion.request_shot() and not motion.set_trigger(&"far", true), "No tap or support-hand bypass")
	for interruption in [&"early", &"early_hit", &"cancel", &"switch", &"dash", &"death"]:
		motion.reset()
		shots.clear()
		_check(motion.set_trigger(&"near", true), "Begin charging before %s" % interruption)
		motion.advance(Guns.RAIL_CHARGE * 0.5, 0.0, false)
		_check(is_equal_approx(motion.snapshot().rail_charge, 0.5), "Half charge on the animation clock")
		if interruption not in [&"early", &"early_hit"]:
			_check(motion.set_trigger(&"near", true), "Repeated held input keeps the existing charge")
			motion.advance(Guns.RAIL_CHARGE * 0.5, 0.0, false)
			_check(motion.rail_charge() == 1.0, "Full charge before %s" % interruption)
		match interruption:
			&"early_hit": motion.receive_hit(GuardDamageProfile.preset(&"hit_reaction"), Vector2.LEFT)
			&"cancel": motion.cancel_triggers()
			&"switch": motion.cancel_for_equipment()
			&"dash": motion.request_dash(Vector2.RIGHT)
			&"death": motion.receive_hit(GuardDamageProfile.preset(&"hit_reaction"), Vector2.LEFT, true)
		motion.set_trigger(&"near", false)
		motion.advance(0.6, 0.0, false)
		_check(shots.is_empty() and motion.rail_charge() == 0.0 and motion.ammo(&"near").loaded == 1,
			"No release or lost cell after %s" % interruption)
	for kind in [&"hit_reaction", &"knockdown"]:
		yard.reset_training()
		_check(yard.set_loadout(Guns.RAILGUN), "Equip the Railgun before %s" % kind)
		shots.clear()
		_check(motion.set_trigger(&"near", true), "Charge before %s" % kind)
		motion.advance(Guns.RAIL_CHARGE * 0.5, 0.0, false)
		_check(motion.receive_hit(GuardDamageProfile.preset(kind), Vector2.LEFT), "Take %s while charging" % kind)
		motion.advance(Guns.RAIL_CHARGE * 0.1, 0.0, false)
		_check(not motion.snapshot().reaction.is_empty() and is_equal_approx(motion.rail_charge(), 0.6),
			"Charge keeps its pace through impact and %s" % kind)
		motion.advance(Guns.RAIL_CHARGE * 0.4, 0.0, false)
		_check(motion.rail_charge() == 1.0 and shots.is_empty(), "Full charge waits for release after %s" % kind)
		_check(motion.set_trigger(&"near", false), "Release after %s" % kind)
		if kind == &"knockdown":
			motion.advance(0.15, 0.0, false)
			_check(shots.is_empty() and motion.ammo(&"near").loaded == 1, "No firing while knocked down")
		motion.advance(2.0, 0.0, false)
		_check(shots.size() == 1 and motion.ammo(&"near").loaded == 0, "Fire once when able after %s" % kind)


func _air_fire() -> void:
	for gun in Guns.AMMUNITION:
		for facing in [-1, 1]:
			yard.reset_training()
			_check(yard.set_loadout(gun), "Equip %s" % gun)
			yard.guard.position = Vector2(610, 605)
			yard.motion.aim_at(yard.guard.position + Vector2(300 * facing, -80))
			yard.set_training_stance(&"relaxed")
			shots.clear()
			if gun == Guns.RAILGUN:
				_check(yard.request_selected_attack(&"near", 0.0, true), "Charge before takeoff")
				_step(ceili(Guns.RAIL_CHARGE * 60))
				_check(shots.is_empty() and yard.motion.rail_charge() == 1.0, "Wait for release at full charge")
			_check(yard.request_jump(), "Jump with %s" % gun)
			_step(16)
			if gun == Guns.RAILGUN:
				_check(yard.motion.set_trigger(&"near", false), "Release a full charge in the air")
				_check(not yard.motion.set_trigger(&"near", false), "Duplicate release queues no second charge")
			else:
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
			if gun == Guns.RAILGUN:
				_check(not yard.motion.set_trigger(&"near", true) and yard.motion.request_reload(),
					"An empty Railgun requires a manual reload")
				_step(120)
				_check(yard.motion.ammo(&"near").loaded == 1 and yard.motion.rail_charge() == 0.0
					and shots.size() == 1, "Reload does not rearm a dry trigger")
	yard.reset_training()
	yard.set_loadout(&"pistol")
	_check(yard.request_pistol() and yard.request_jump(), "Pending pistol shots allow takeoff")
	_step(14)
	_check(yard.motion.is_jumping() and yard.motion.ammo(&"near").loaded == 5, "Pending shot leaves during jump")


func _automatic_launcher() -> void:
	yard.reset_training()
	yard.set_training_target(&"straw")
	yard.set_loadout(Guns.LAUNCHER)
	yard.set_training_stance(&"combat")
	yard.motion.aim_at(yard.guard.position + Vector2(400, -90))
	_step(16)
	shots.clear()
	_check(yard.motion.ammo(&"near").loaded == 6, "The Ember Launcher starts with six grenades")
	_check(yard.request_selected_attack(&"near", 0.0, true), "Hold the main trigger to fire grenades")
	var releases: Array[int] = []
	for frame in 300:
		var previous := shots.size()
		_step(1)
		if shots.size() != previous:
			releases.append(frame)
	_check(shots.size() == 6 and yard.motion.ammo(&"near").loaded == 0
		and yard.motion.ammo(&"near").reserve == 16, "Held launcher stops at six shots until manual reload")
	for i in range(1, releases.size()):
		_check(releases[i] - releases[i - 1] == 45, "Grenades leave the muzzle 0.75 seconds apart: %s" % [releases])
	_check(yard.motion.request_reload(), "Reload the six-round launcher with the trigger held")
	for frame in 150:
		_step(1)
		if shots.size() > 6:
			break
	yard.motion.set_trigger(&"near", false)
	_step(60)
	_check(shots.size() == 7 and yard.motion.ammo(&"near").loaded == 5
		and yard.motion.ammo(&"near").reserve == 10, "Fire after reload and stop on release")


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
	_check(yard.motion.ammo(&"near").loaded == 5 and yard.motion.ammo(&"near").reserve == 16,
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


func _cross_lane_cask() -> void:
	var cask := Vector2(620, 499)
	var plan := Plan.new(1, 303)
	plan.enemies.clear()
	plan.props = PackedVector2Array([cask])
	yard._stage.plan = plan
	if yard._in_crypt:
		yard._start_street()
	else:
		yard.guard.position = yard.YARD_DOOR
		_check(yard.request_passage(), "Enter the street with the cask")
	var targets: Array[int] = []
	yard._magic.detonated.connect(func(_point: Vector2, target: int): targets.append(target))
	for facing in [-1, 1]:
		_check(yard.restart_encounter() and yard.snapshot().breakables == 1, "Reset the cask")
		var launcher := Guns.HAND_LAUNCHER if facing == -1 else Guns.LAUNCHER
		_check(yard.set_loadout(launcher), "Equip %s" % launcher)
		# Shoot diagonally from the foreground through the wood on the back row.
		yard.guard.position = cask + Vector2(-172 * facing, 116)
		yard.motion.aim_at(cask + Vector2(100 * facing, -90))
		yard.set_training_stance(&"combat")
		_step(16)
		blasts.clear()
		targets.clear()
		_check(yard.request_pistol(), "Shoot across lanes facing %d" % facing)
		_step(45)
		_check(targets == [-1] and blasts.size() == 1 and (blasts[0].x - cask.x) * facing < -37
			and yard.snapshot().breakables == 0 and yard._magic._shots.is_empty(),
			"One direct detonation on the incoming side of the cask: %s at %s" % [targets, blasts])
	yard.restart_encounter()
	var start := cask + Vector2(110, -60)
	var end := cask + Vector2(-110, -60)
	var hit: Dictionary = yard._world_contact(130.0, start, end, 2.0, true)
	_check(hit.target == -1 and is_equal_approx(start.lerp(end, hit.fraction).x, cask.x + 44 * yard._props.SIZE[yard._props.CASK] + 2),
		"A fast round crossing the entire cask stops at the outer staves")
	_check(is_inf(yard._world_contact(130.0, start, end, 2.0).fraction), "Magic retains its floor lane")
	var above := Vector2(0, 53)
	_check(is_inf(yard._world_contact(130.0, start - above, end - above, 2.0, true).fraction),
		"Shots above the lid pass freely")


func _hand_launcher() -> void:
	for side: StringName in EmberGuard.SIDES:
		yard.reset_training()
		yard.set_training_target(&"opponent")
		var facing := 1 if side == &"near" else -1
		yard.set_loadout(&"hand_launcher" if side == &"near" else &"far_hand_launcher")
		yard.guard.position = Vector2(640, 545)
		yard.opponent.position = yard.guard.position + Vector2(225 * facing, 0)
		yard.motion.aim_at(yard.opponent.position - Vector2(0, 95))
		blasts.clear()
		_check(not yard.motion.set_trigger(side, true), "The Hand Launcher stays single-shot in either hand")
		_check(yard.request_selected_attack(side), "Fire single-shot launcher from %s" % side)
		_step(65)
		_check(blasts.size() == 1 and yard.snapshot().opponent_health == 8 and yard.motion.ammo(side).loaded == 0
			and not yard.request_selected_attack(side), "One grenade, one explosion and no shot when dry")
		_check(yard.motion.request_reload(), "Manually reload the hand launcher")
		_step(120)
		_check(yard.motion.ammo(side).loaded == 1 and yard.motion.ammo(side).reserve == 15,
			"Exactly one grenade leaves the shared reserve")
		yard.set_loadout(Guns.LAUNCHER)
		_check(yard.motion.ammo(&"near").reserve == 15, "Both launchers share the same grenades")


func _flamethrower() -> void:
	yard.reset_training()
	yard.set_training_target(&"straw")
	yard.set_loadout(Guns.FLAMETHROWER)
	yard.guard.position = yard.practice_target.position - Vector2(245, 0)
	yard.motion.aim_at(yard.practice_target.contact_center())
	_check(yard.request_selected_attack(&"near", 0.0, true), "Start the flamethrower")
	_step(42)
	var fuel: int = yard.motion.ammo(&"near").loaded
	var hits: int = yard.practice_target.hits
	_check(yard._stream.visible and hits == 50 - fuel and hits >= 5 and yard.mana == 90
		and yard._stream.origin.is_equal_approx(yard.guard.pistol_origin()),
		"One pulse per fuel unit from the moving muzzle, no mana cost")
	yard.motion.aim_at(yard.guard.position + Vector2(-310, -130))
	_step(19)
	_check(yard._stream.axis.x < -0.8 and yard.motion.ammo(&"near").loaded < fuel
		and yard.practice_target.hits == hits, "Turn the jet away from the old target without releasing")
	yard.motion.set_trigger(&"near", false)
	fuel = yard.motion.ammo(&"near").loaded
	_step(15)
	_check(not yard._stream.visible and yard.motion.ammo(&"near").loaded == fuel, "Stop fuel use on release")
	yard.motion.set_trigger(&"near", true)
	_step(14)
	_check(yard._stream.visible and yard.motion.request_reload(), "Reload during a burst")
	_step(3)
	_check(not yard._stream.visible, "Reload shuts off the jet")
