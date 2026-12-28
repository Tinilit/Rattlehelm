extends SceneTree
## Exercise real weapon releases, including enemy overlap, cover and co-op.
const Main := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Guns := preload("res://actors/ember_guard/guard_firearms.gd")
const Book := preload("res://game/spell_book.gd")
const STEP := 1.0 / 60
var yard
var arena
var failed := 0
var reports: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)


func _run() -> void:
	yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard.sound_event.connect(func(kind: StringName, _point: Vector2): reports.append(kind))
	yard.motion.spell_released.connect(func(kind: StringName, origin: Vector2, _dir: int, _time: float):
		if kind == Guns.SAWED_OFF:
			var side: StringName = yard.motion.firing_side()
			var lower: bool = yard.motion.ammo(side).loaded == 0
			_check(origin.is_equal_approx(yard.guard.pistol_origin(side, lower)), "Muzzle matches the fired barrel"))
	arena = yard._encounter
	_sawed_off()
	_railgun()
	yard.free()
	print("Railgun and Sawed-Off failures: %d" % failed)
	quit(int(failed > 0))


func _sawed_off() -> void:
	for side: StringName in EmberGuard.SIDES:
		yard.reset_training()
		yard.set_training_target(&"straw")
		_check(yard.set_loadout(Guns.SAWED_OFF if side == &"near" else &"far_sawed_off"), "Equip Sawed-Off")
		yard.guard.position = Vector2(550, 615)
		yard.motion.aim_at(Vector2(1180, 520))
		for i in 18:
			yard.tick(STEP, Vector2.ZERO, false)
		reports.clear()
		for shot in 2:
			_check(yard.request_selected_attack(side, 0.0, true), "Fire barrel %d" % (shot + 1))
			for i in 15:
				yard.tick(STEP, Vector2.ZERO, false)
				if not yard._magic._shots.is_empty():
					break
			var shots: Array = yard._magic._shots
			_check(shots.size() == 8, "Eight pellets per barrel")
			if not shots.is_empty():
				_check(shots[0].remaining <= Book.SAWED_OFF_RANGE and shots[0].range_limited,
					"Shorter effective range than the pump shotgun")
			for i in 44:
				yard.tick(STEP, Vector2.ZERO, false)
			_check(yard.motion.ammo(side).loaded == 1 - shot and shots.is_empty(), "One shell per press")
		_check(reports.count(&"shotgun_shot") == 2 and not yard.request_selected_attack(side), "Two shots then dry")
		_check(yard.motion.request_reload(), "Reload both barrels")
		for i in 120:
			yard.tick(STEP, Vector2.ZERO, false)
		_check(yard.motion.ammo(side).loaded == 2 and yard.motion.ammo(side).reserve == 28, "Two shells from reserve")


func _fire(motion, rig: EmberGuard, dir: int) -> void:
	motion.aim_at(rig.global_position + Vector2(dir * 800, -95))
	_check(motion.set_trigger(&"near", true), "Hold the trigger")
	for i in 66:
		motion.advance_2d(STEP, Vector2.ZERO, false, yard._floor)
	_check(motion.rail_charge() == 1.0 and motion.ammo(&"near").loaded == 1
		and "Ready" in yard.ammo_label(motion.snapshot(), false), "Full charge waits for release")
	motion.set_trigger(&"near", false)
	motion.advance_2d(STEP, Vector2.ZERO, false, yard._floor)
	_check(motion.ammo(&"near").loaded == 0, "A single cell is consumed")


func _reload(motion) -> void:
	for i in 42:
		motion.advance_2d(STEP, Vector2.ZERO, false, yard._floor)
	_check(not motion.set_trigger(&"near", true) and motion.request_reload(), "Manual reload required")
	for i in 110:
		motion.advance_2d(STEP, Vector2.ZERO, false, yard._floor)


func _railgun() -> void:
	yard.reset_training()
	yard.start_coop()
	yard.party.join(2)
	var guest: Dictionary = yard.party.guests[2]
	_check(yard.set_loadout(Guns.RAILGUN) and yard.party.equip(guest, Guns.RAILGUN, true), "Both players equip railguns")
	var plan := Plan.new(1, 42)
	plan.props.clear()
	plan.enemies = PackedVector2Array([Vector2(313, 535), Vector2(520, 535), Vector2(860, 535), Vector2(635, 535)])
	yard._stage.plan = plan
	yard.guard.position = yard.YARD_DOOR
	guest.rig.position = yard.YARD_DOOR
	_check(yard.guest_interact(guest) and yard.request_passage(), "Enter test street")
	yard.guard.position = Vector2(250, 535)
	guest.rig.position = Vector2(435, 535)
	yard.party.friendly_fire = false
	arena.critical_chance = 0.0
	var boss: int = arena._spawn(Vector2(366, 535), arena.BOSS)
	var chief = arena._enemies[boss]
	chief.health_max = 1600
	chief.health = 1600
	arena._enemies[3].rig.position.y += 200
	reports.clear()
	_fire(yard.motion, yard.guard, 1)
	_check(reports.count(&"railgun_shot") == 1 and yard._magic._rail._impacts.size() == 4,
		"One discharge, each enemy in line hit once, including the one inside the barrel")
	for index in 3:
		_check(arena._enemies[index].health == 0, "Pierce enemy %d" % index)
	_check(chief.health == 800 and guest.health == 100 and arena._enemies[3].health > 0,
		"Half maximum boss health, no damage to friendly or off-axis bodies")
	_reload(yard.motion)
	arena.critical_chance = 1.0
	chief.health = 1600
	_fire(yard.motion, yard.guard, 1)
	_check(chief.health == 800, "A guaranteed critical cannot one-shot a boss")
	guest.rig.position = Vector2(1000, 535)
	yard.guard.position = Vector2(724, 535)
	yard.party.friendly_fire = true
	_fire(guest.motion, guest.rig, -1)
	_check(yard._health.player < 100 and chief.health == 800, "With friendly fire on a teammate stops the shot")
	_reload(guest.motion)
	yard.party.friendly_fire = false
	_fire(guest.motion, guest.rig, -1)
	_check(chief.health == 0, "With friendly fire off P2 can finish the boss through P1")
	plan.props = PackedVector2Array([Vector2(630, 535)])
	plan.enemies = PackedVector2Array([Vector2(479, 535), Vector2(890, 535)])
	yard._reset_room_props(true)
	yard._start_street()
	arena.critical_chance = 0.0
	yard.guard.position = Vector2(250, 535)
	if yard.motion.ammo(&"near").loaded == 0:
		_reload(yard.motion)
	_fire(yard.motion, yard.guard, 1)
	_check(arena._enemies[0].health == 0 and yard.snapshot().breakables == 0 and arena._enemies[1].health > 0,
		"Breakable cover stops the beam after it pierces the first enemy")
