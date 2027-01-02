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
		# A point-blank return can already have knocked the gun aside when
		# this second listener runs. Check the barrel pose in the firing range.
		if kind == Guns.SAWED_OFF and not yard._in_crypt:
			var side: StringName = yard.motion.firing_side()
			var lower: bool = yard.motion.ammo(side).loaded == 0
			_check(origin.is_equal_approx(yard.guard.pistol_origin(side, lower)), "Muzzle matches the fired barrel"))
	arena = yard._encounter
	_sawed_off()
	_solo_return()
	_railgun()
	_boss_supply()
	_necroshield()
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
	_check(motion.ammo(&"near").loaded == 0, "A single 50-cell charge is consumed")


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
	yard._set_room(true)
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
	_check(chief.health == 700 and guest.health == 100 and arena._enemies[3].health > 0,
		"Triple damage to the boss, no damage to friendly or off-axis bodies")
	_reload(yard.motion)
	_check(yard.motion.ammo(&"near").reserve == 20, "A loaded charge costs 50 shared cells")
	arena.critical_chance = 1.0
	chief.health_max = 2500
	chief.health = 2500
	_fire(yard.motion, yard.guard, 1)
	_check(chief.health == 700, "A critical doubles the tripled rail damage")
	guest.rig.position = Vector2(1000, 535)
	yard.guard.position = Vector2(724, 535)
	yard.party.friendly_fire = true
	_fire(guest.motion, guest.rig, -1)
	_check(yard._health.player < 100 and chief.health == 700, "With friendly fire on a teammate stops the shot")
	guest.motion.ammunition().collect(&"battery", 80)
	_reload(guest.motion)
	yard.party.friendly_fire = false
	arena.critical_chance = 0.0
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


func _relief() -> Array:
	var supplies := []
	for slot in yard._props._drops:
		var drop = yard._props._drops[slot]
		if slot < 0 and drop.visible:
			supplies.append(drop)
	return supplies


func _boss_supply() -> void:
	var guest: Dictionary = yard.party.guests[2]
	var ammo = yard.motion.ammunition()
	yard.motion.reset(1)
	guest.motion.reset(1)
	yard.guard.position = Vector2(180, 510)
	guest.rig.position = Vector2(420, 575)
	arena.start_room(yard._floor.world_rect(), PackedVector2Array([Vector2(1070, 700)]))
	ammo.take_reserve(&"battery", ammo.reserve(&"battery"))
	ammo.collect(&"battery", 49)
	_check(not yard.motion.request_reload() and not guest.motion.request_reload(),
		"Neither co-op player can start a partial 49-cell reload")
	yard._supply_check = 0.0
	yard.tick(STEP, Vector2.ZERO, false)
	_check(_relief().is_empty(), "An ordinary fight gives no emergency rounds")
	var index: int = arena._spawn(Vector2(1000, 450), arena.BOSS)
	for i in 50:
		yard.tick(STEP, Vector2.ZERO, false)
	var drops := _relief()
	_check(drops.size() == 1 and drops[0].kind == &"battery" and drops[0].count == 50,
		"Two dry players get one sufficient battery drop during a boss fight")
	if drops.is_empty():
		return
	guest.rig.position = drops[0].position
	yard.tick(STEP, Vector2.ZERO, false)
	_check(_relief().is_empty() and ammo.reserve(&"battery") == 99 and yard.motion.request_reload()
		and guest.motion.request_reload(), "A guest pickup reaches the shared reserve once")
	for i in 110:
		yard.tick(STEP, Vector2.ZERO, false)
	var loaded: int = yard.motion.ammo(&"near").loaded + guest.motion.ammo(&"near").loaded
	_check(loaded == 1 and ammo.reserve(&"battery") == 49,
		"Concurrent reloads take one complete charge and leave the remaining cells intact")
	arena.spell_hit(index, Book.RAIL, Vector2.RIGHT, Guns.RAILGUN)
	for drop in _relief():
		drop.hide()
	for i in 24:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(_relief().is_empty(), "Defeating the last boss ends emergency resupplies")


func _solo_return() -> void:
	yard.reset_training()
	_check(yard.set_loadout(&"pistol"), "Equip a pistol for a solo return")
	var plan := Plan.new(3, 42, -1, false, &"", false, 3)
	plan.pits.clear()
	plan.props.clear()
	plan.enemies = PackedVector2Array([Vector2(900, 535), Vector2(650, 535)])
	yard._stage.plan = plan
	yard._set_room(true)
	yard.guard.position = Vector2(250, 535)
	yard.set_training_health(&"player", 1)
	arena.tick(STEP)
	yard.motion.aim_at(Vector2(1150, 440))
	_check(arena.knight_blocking(1) and yard.motion.request_shot(), "Fire at a guarding knight in solo")
	for frame in 15:
		yard.motion.advance_2d(STEP, Vector2.ZERO, false, yard._floor)
	_check(yard._magic._shots.size() == 1 and yard._health.player == 1, "Shot in flight before the lethal return")
	seed(13) # Force the shield to aim for the shooter.
	yard._magic.advance(0.15)
	_check(yard._magic._shots.is_empty() and yard._health.player == 0 and yard.motion.combat_state() == &"dying",
		"The fatal return resolves once and releases the shot from the flight list")
	for frame in 180:
		yard.tick(STEP, Vector2.ZERO, false)
		if not yard._in_crypt:
			break
	_check(not yard._in_crypt and yard._health.player == 100 and yard._magic._tracers.is_empty(),
		"Solo defeat after a ricochet starts a clean run")


func _necroshield() -> void:
	var guest: Dictionary = yard.party.guests[2]
	yard.heal_training(&"player")
	yard.motion.reset(1)
	guest.health = 100
	yard.party.friendly_fire = false
	yard.guard.position = Vector2(340, 535)
	guest.rig.position = Vector2(250, 535)
	guest.motion.reset(1)
	guest.motion.reset_ammo()
	guest.effects.clear()
	yard._magic.clear()
	var plan := Plan.new(4, 42, -1, false, &"", false, 4)
	plan.pits.clear()
	# List the enemy behind the knight first. The ray must stop by distance,
	# even if the covered target was registered before the shield.
	var posts := PackedVector2Array([Vector2(900, 535), Vector2(650, 535), Vector2(475, 535)])
	arena.start_room(yard._floor.world_rect(), posts, plan.pits, false, plan)
	arena.tick(STEP)
	var rear = arena._enemies[0]
	var knight = arena._enemies[1]
	_check(arena.knight_blocking(1), "A knight raises its shield against the firing line")
	# Advance only the shooter, keeping the knight in the blocking pose.
	reports.clear()
	seed(13) # A return towards P2, with P1 in the way.
	_fire(guest.motion, guest.rig, 1)
	var rail = guest.effects._rail
	_check(arena._enemies[2].health == 0 and rail != null and rail._impacts.size() == 2
		and knight.health == knight.health_max and rear.health == rear.health_max,
		"The guest railgun pierces the first enemy and stops at the shield")
	var returns: Array = guest.effects._tracers
	_check(returns.size() == 1 and returns[0].get(&"reflected", false) and returns[0].kind == Guns.RAILGUN
		and returns[0].position.x < returns[0].origin.x and rail != null
		and returns[0].origin.is_equal_approx(rail._origin + Vector2.from_angle(rail._angle) * rail._length)
		and yard._magic._tracers.is_empty(), "Only P2 draws the returning bolt from the beam endpoint")
	_check(yard._health.player == 25 and arena._player_health == 25 and guest.health == 100,
		"The return hits P1 before P2 with friendly fire off (host %d/%d, guest %d)"
			% [yard._health.player, arena._player_health, guest.health])
	_check(knight.shield_hp == 500 - Book.RAIL.damage and not reports.has(&"necroshield_break"),
		"A reflected rail charge wears one base hit off a fresh shield")
	yard.heal_training(&"player")
	yard.motion.reset(1)
	guest.motion.ammunition().collect(&"battery", 50)
	_reload(guest.motion)
	guest.effects.clear()
	seed(13)
	_fire(guest.motion, guest.rig, 1)
	var last_return: Array = guest.effects._tracers
	_check(knight.shield_hp == 0 and not arena.knight_blocking(1) and not knight.rig.has_shield()
		and knight.health == knight.health_max and rear.health == rear.health_max
		and last_return.size() == 1 and last_return[0].get(&"reflected", false)
		and reports.count(&"necroshield_break") == 1,
		"The breaking rail shot still reflects, protects the rear rank and plays one shatter")
	yard._on_spell_struck(1, &"pistol", Vector2(598, 440), Vector2.RIGHT, {})
	_check(knight.health == knight.health_max - Book.BULLET.damage and knight.shield_hp == 0
		and reports.count(&"necroshield_break") == 1, "The next round hits the knight without a second shatter")
	_check(arena.spell_hit(1, Book.RAIL, Vector2.RIGHT, Guns.RAILGUN)
		and knight.health == 486 - Book.BULLET.damage - Book.RAIL.damage
		and knight.downed_time == 0.0 and not knight.motion.is_prone(),
		"The exposed knight takes full rail damage and stays upright with positive HP")

	for gun: StringName in [&"pistol", Guns.SAWED_OFF]:
		var close := gun == Guns.SAWED_OFF
		yard.heal_training(&"player")
		guest.rig.position.y = 712
		yard.guard.position.x = 585 if close else 250
		yard.motion.reset(1)
		yard.motion.reset_ammo()
		yard._magic.clear()
		_check(yard.set_loadout(gun), "Equip %s for a shield shot" % gun)
		arena.start_room(yard._floor.world_rect(), posts.slice(0, 2), plan.pits, false, plan)
		arena.tick(STEP)
		yard.motion.aim_at(Vector2(1150, 440))
		_check(arena.knight_blocking(1) and yard.motion.request_shot(), "Fire %s at a raised shield" % gun)
		for frame in 15:
			yard.motion.advance_2d(STEP, Vector2.ZERO, false, yard._floor)
		if close:
			_check(yard._magic._shots.is_empty(), "The shield already crosses the sawed-off barrel")
		else:
			_check(yard._magic._shots.size() == 1, "The pistol round flies before reaching the shield")
			seed(13)
			for frame in 20:
				yard._magic.advance(STEP)
				if yard._magic._shots.is_empty():
					break
			_check(yard._health.player == 95, "A reflected pistol round can hit the shooter")
			yard._magic.advance(0.075)
			_check(yard._magic._tracers.size() == 1, "A ricochet outlasts the direct tracer")
		var reflected := 0
		for trace: Dictionary in yard._magic._tracers:
			if trace.get(&"reflected", false) and trace.kind == gun and trace.position.x < trace.origin.x:
				reflected += 1
		_check(reflected == (Book.spread(gun).size() if close else 1)
			and knight.health == knight.health_max and rear.health == rear.health_max,
			"The shield returns each %s projectile exactly once and protects both enemies" % gun)
		_check(knight.shield_hp == 500 - reflected * Book.projectile(gun).damage,
			"Each reflected %s projectile spends its base damage exactly once" % gun)
	_ricochet_victims(plan, posts, guest)


func _ricochet_victims(plan, posts: PackedVector2Array, guest: Dictionary) -> void:
	yard.heal_training(&"player")
	yard.motion.reset(1)
	guest.motion.reset(1)
	guest.health = 100
	yard.guard.position = Vector2(250, 535)
	guest.rig.position = Vector2(375, 535)
	arena.start_room(yard._floor.world_rect(), posts, plan.pits, false, plan)
	arena.tick(STEP)
	var front = arena._enemies[2]
	var start := Vector2(598, 440)
	seed(13)
	yard._on_spell_struck(1, &"pistol", start, Vector2.RIGHT, {})
	_check(front.health == front.health_max - Book.BULLET.damage and guest.health == 100
		and yard._health.player == 100, "The first intervening enemy takes the full returning bullet")
	arena.start_room(yard._floor.world_rect(), posts.slice(0, 2), plan.pits, false, plan)
	arena.tick(STEP)
	seed(13)
	yard._on_spell_struck(1, &"pistol", start, Vector2.RIGHT, {})
	_check(guest.health == 95 and yard._health.player == 100, "P2 can intercept P1's ricochet with friendly fire off")

	# A fatal return during muzzle contact must cancel the other queued hand.
	yard.guard.position.x = 585
	yard.motion.reset(1)
	yard.motion.reset_ammo()
	yard._magic.clear()
	yard.set_training_health(&"player", 1)
	_check(yard.set_loadout(&"dual_pistols"), "Prepare two shots at the same shield")
	yard.motion.aim_at(Vector2(1150, 440))
	_check(yard.motion.request_shot(&"near") and yard.motion.request_shot(&"far"), "Queue both hands")
	seed(13)
	for frame in 15:
		yard.motion.advance_2d(STEP, Vector2.ZERO, false, yard._floor)
	_check(yard._health.player == 0 and yard.motion.combat_state() == &"dying"
		and yard.motion.ammo(&"far").loaded == 6 and not yard._resolve_defeat(),
		"A fatal point-blank return interrupts the second shot while a teammate survives")

	guest.motion.reset(1)
	guest.motion.reset_ammo()
	guest.effects.clear()
	guest.health = 1
	seed(13)
	_fire(guest.motion, guest.rig, 1)
	_check(guest.health == 0 and guest.motion.combat_state() == &"dying" and not yard._resolve_defeat(),
		"The guest can fall to a reflected charge, and both death animations play")
	for frame in 180:
		yard.tick(STEP, Vector2.ZERO, false)
		if not yard._in_crypt:
			break
	_check(not yard._in_crypt and yard._health.player == 100 and guest.health == 100
		and yard._magic._tracers.is_empty() and guest.effects._tracers.is_empty(),
		"The party restarts in the guild with no stale reflections")
