extends SceneTree
## Host and guest kicks, interceptions, bounded transfers, and room credit.

const Encounter := preload("res://game/crypt_encounter.gd")
const Guard := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const FLOOR := Rect2(60, 472, 1200, 382)
const STEP := 1.0 / 60.0
const HEAVY := {&"reaction": &"knockdown", &"damage": 5}

var _stage := Node2D.new()
var _arena := Encounter.new()
var _player := Guard.instantiate() as EmberGuard
var _motion: Motion
var _failures := 0
var _crits := 0
var _numbers: Array[int] = []
var _feedback: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(_stage)
	var room := Node2D.new()
	room.name = "WatchCrypt"
	_stage.add_child(room)
	_stage.add_child(_arena)
	_stage.add_child(_player)
	_motion = Motion.new(_player)
	_motion.configure_player(1.35, 0.18, 0.6, 800)
	_motion.strike_sampled.connect(_arena.player_sweep)
	_arena.setup(_player, _motion, FLOOR)
	_arena.demon_types = 1
	_arena.critical_chance = 0.0
	_arena.damage_number.connect(func(_rig, amount, _crit): _numbers.append(amount))
	_arena.feedback.connect(func(kind, _point, _direction): _feedback.append(kind))
	_arena.critical_kill.connect(func(_slot): _crits += 1)
	_check_kick()
	_check_guest()
	_check_interception()
	_check_chase()
	_check_heavy_target()
	_check_transfer()
	_check_walls()
	_check_knight_balance()
	_stage.free()
	quit(1 if _failures else 0)


func _arrange(points: PackedVector2Array) -> void:
	_motion.reset(1)
	_motion.clear_aim()
	_player.position = Vector2(320, 640)
	_arena.set_obstacles([])
	_arena.start_room(FLOOR, points)
	_arena.set_active(true, 100)
	_feedback.clear()
	_numbers.clear()


func _check_kick() -> void:
	_arrange([Vector2(372, 640)])
	var enemy := _arena._enemies[0]
	_check(_motion.request_kick(Vector2.UP) and not _motion.request_kick(Vector2.LEFT),
			"A deliberate kick works from idle and cannot start twice")
	_motion.aim_at(Vector2(120, 640))
	_motion.advance_2d(0.4, Vector2.DOWN, true, _arena._floor)
	var push := enemy.motion.plane_knockback_velocity()
	_check(_numbers == [5] and push.x > 0 and push.y < 0 and enemy.motion.combat_state() == &"airborne_knockback",
			"The foot connects once and keeps its original up-right launch")
	_arrange([Vector2(372, 640)])
	_motion.aim_at(Vector2(120, 640))
	_motion.request_kick(Vector2.ZERO)
	_motion.advance_2d(0.4, Vector2.ZERO, false, _arena._floor)
	_check(_numbers.is_empty(), "An enemy behind the planted boot takes no damage")
	_motion.reset()
	_player.equip_hand(&"near", &"oak_buckler")
	_motion.set_blocking(true)
	_check(_motion.is_blocking() and not _motion.request_kick(Vector2.ZERO), "A raised shield excludes a kick")
	_motion.set_blocking(false)
	_player.equip_hand(&"near", &"falchion")
	_check(_motion.request_jump() and not _motion.request_kick(Vector2.ZERO), "No kick from a jump")
	_motion.reset()
	_check(_motion.request_attack(&"kick") and _motion.kick_direction().is_zero_approx(),
			"The ordinary combo kick has no manual launch")


func _check_guest() -> void:
	var guest := Guard.instantiate() as EmberGuard
	_stage.add_child(guest)
	guest.position = Vector2(720, 640)
	var controller := Motion.new(guest)
	controller.configure_player(1.35, 0.18, 0.6, 800)
	var entry := {&"rig": guest, &"motion": controller, &"slot": 2, &"health": 100}
	_arena.set_allies([entry])
	var relay := func(side, serial, previous, current):
		_arena.ally_sweep(entry, side, serial, previous, current)
	controller.strike_sampled.connect(relay)
	_arrange([Vector2(668, 640)])
	controller.aim_at(Vector2(320, 640))
	controller.request_kick(Vector2.DOWN)
	controller.advance_2d(0.4, Vector2.ZERO, false, _arena._floor)
	var push := _arena._enemies[0].motion.plane_knockback_velocity()
	_check(_numbers == [5] and push.x < 0 and push.y > 0, "The guest aims left and pushes downstage")
	controller.strike_sampled.disconnect(relay)
	_arena.set_allies([])
	guest.free()


func _check_interception() -> void:
	_arrange([Vector2(600, 640)])
	var enemy := _arena._enemies[0]
	_arena.spell_hit(0, HEAVY, Vector2.RIGHT)
	_advance(12)
	var height := enemy.motion.visual_height()
	_arena._player_hit(_arena._host, 0, &"stagger", Vector2.LEFT, 3, 0.035, Vector2.ZERO, false, &"near")
	var push := enemy.motion.plane_knockback_velocity()
	_check(height > 0 and is_equal_approx(height, enemy.motion.visual_height()) and push.x < 0,
			"Melee redirects a flying demon without a height discontinuity")
	_arena._player_hit(_arena._host, 0, &"stagger", Vector2.RIGHT, 3, 0.035, Vector2.ZERO, false, &"near")
	_check(_numbers == [5, 3, 3] and enemy.motion.plane_knockback_velocity() == push,
			"A second blade deals damage without a second interception")
	_advance(120)
	_arena.spell_hit(0, HEAVY, Vector2.RIGHT)
	_advance(12)
	_check(enemy.motion.relaunch(Vector2.LEFT, 260, 0.035), "Landing restores the next interception")
	_arrange([Vector2(600, 640)])
	_check(not enemy.propelled and not enemy.damaging_push and enemy.transfers_left == 0,
			"Reusing a demon slot clears momentum and credit")


func _check_chase() -> void:
	_arrange([Vector2(372, 640)])
	var enemy := _arena._enemies[0]
	enemy.stun = 2.0
	_player.equip_hand(&"near", &"falchion")
	_motion.request_kick(Vector2.RIGHT)
	var area := GuardWalkableArea.new(FLOOR)
	for frame in 60:
		if frame == 32:
			_motion.request_attack(&"horizontal", &"near", 1.0)
		area.set_solid_footprints(_arena.footprints())
		_motion.advance_2d(STEP, Vector2.RIGHT, true, area)
		_arena.tick(STEP)
	# The original arc tops out at 42.7. Reaching 50 requires a real
	# second contact after the moving sword catches the airborne target.
	_check(_numbers == [5, 12] and enemy.motion.visual_height() > 50,
			"A running follow-up fits in the kick window with normal speed, reach and footprints")


func _check_heavy_target() -> void:
	for kind in [Encounter.BRUTE, Encounter.BOSS]:
		_arrange([])
		var slot := _arena._spawn(Vector2(600, 640), kind)
		if slot < 0:
			_check(false, "Could not prepare %s" % Encounter.TYPES[kind])
			continue
		var enemy := _arena._enemies[slot]
		_arena.spell_hit(slot, HEAVY, Vector2.RIGHT)
		enemy.motion.advance_2d(0.2, Vector2.ZERO, false, _arena._floor)
		var drift := enemy.motion.plane_knockback_velocity()
		_arena._player_hit(_arena._host, slot, &"stagger", Vector2.LEFT, 3, 0.035, Vector2.ZERO, false, &"near")
		_check(enemy.kind == kind and enemy.motion.visual_height() > 0 and enemy.motion.plane_knockback_velocity() == drift,
				"Heavy target %s resists the interception" % enemy.skin)


func _check_transfer() -> void:
	_arrange([Vector2(520, 640), Vector2(548, 640), Vector2(576, 640), Vector2(604, 640)])
	for enemy in _arena._enemies:
		enemy.stun = 0.5
	_arena.spell_hit(0, HEAVY, Vector2.RIGHT)
	_advance(20)
	_check(_numbers.size() == 3 and _numbers[1] > _numbers[2] and _numbers[2] > 0
			and _feedback.count(&"collision") == 2, "Momentum falls off and stops after two body impacts")
	_check(_arena._enemies[3].health == _arena._enemies[3].health_max
			and _arena._host.health == 100, "The line ends before the fourth target and excludes players")
	_arrange([Vector2(520, 640), Vector2(548, 640)])
	_arena.repel_enemies(_player.position, 210)
	_advance(18)
	_check(_feedback.has(&"collision") and _numbers.is_empty(), "Renewal transfers momentum without damage")


func _check_walls() -> void:
	_arrange([Vector2(FLOOR.end.x - 18, 640)])
	var enemy := _arena._enemies[0]
	_arena.spell_hit(0, {&"reaction": &"stagger", &"damage": 2}, Vector2.RIGHT)
	_advance(18)
	_check(_feedback.has(&"wall") and _numbers == [2], "A slow wall contact does not cost extra health")
	_arrange([Vector2(FLOOR.end.x - 18, 640)])
	_arena.spell_hit(0, HEAVY, Vector2.RIGHT)
	_advance(18)
	_check(_numbers.size() == 2 and _numbers[1] > 0 and _numbers[1] <= 24
			and _feedback.count(&"wall") == 1 and enemy.motion.plane_knockback_velocity().x < 0,
			"A hard airborne wall strike damages once and reverses the horizontal drift")
	_arrange([Vector2(600, 640)])
	_arena.set_obstacles([Rect2(619, 600, 76, 82)])
	enemy.health = 8
	_arena.spell_hit(0, HEAVY, Vector2.RIGHT)
	_advance(18)
	_check(_arena.cleared() and enemy.health == 0 and _numbers == [5, 3] and _crits == 0,
			"A lethal obstacle impact clears the room with no execution or extra credit")


func _check_knight_balance() -> void:
	var street := Encounter.Street.new(3, 12, -1, false, &"", false, 3)
	_motion.reset(1)
	_player.position = Vector2(320, 640)
	_arena.set_obstacles([])
	_arena.start_room(FLOOR, [Vector2(1070, 640), Vector2(380, 640)], [], false, street)
	var knight := _arena._enemies[1]
	_check(knight.kind == Encounter.KNIGHT and knight.health == 486 and knight.health_max == 486,
			"An unscaled vampire knight starts at 486 HP")
	_arena.grapple.command({}, &"grab", false, Vector2.ZERO)
	_check(_motion.combat_state() != &"lift", "A living knight cannot be lifted to force a fall")
	_arena.detonate(_arena.aim_point(1), 1, 1, 215.0, 125)
	_check(knight.health == 361 and knight.motion.combat_state() == &"ground_knockback",
			"A powder keg damages the knight and pushes it without a launch")
	_advance(32)
	_motion.apply_tonic(&"titan_potion")
	_arena._player_hit(_arena._host, 1, &"airborne_knockback", Vector2.RIGHT, 24, 0, _arena.aim_point(1), false, &"near", false)
	_check(knight.health == 337 and knight.motion.plane_knockback_velocity().x > 600.0
			and knight.motion.combat_state() == &"ground_knockback", "Titan strikes retain their horizontal force")
	_motion.clear_tonics()
	_advance(32)
	knight.health = 6
	_arena._hit(1, &"knockdown", Vector2.RIGHT, 5, 0.02, _arena.aim_point(1))
	var upright := knight.health == 1
	for frame in 32:
		_advance(1)
		upright = upright and not knight.motion.is_prone() and knight.motion.visual_height() == 0.0
	_check(upright, "One HP is enough to stay on foot through the whole hit reaction")
	_arena.trap_hit(1, 1)
	_advance(50)
	_check(knight.health == 0 and knight.motion.is_prone() and knight.downed_time > 0,
			"The last HP opens the normal stake window")
	_player.position = knight.rig.position - Vector2(52, 0)
	_arena.grapple.command({}, &"grab", false, Vector2.ZERO)
	_check(_motion.combat_state() == &"lift", "Fallen knights can still be carried")
	_arena.grapple.clear()

	# Check the collision path that bypasses the weapon presets.
	_arena.start_room(FLOOR, [Vector2(520, 640), Vector2(548, 640)], [], false, street)
	_player.position = Vector2(290, 640)
	_feedback.clear()
	for enemy in _arena._enemies:
		enemy.stun = 0.5
	_arena.spell_hit(0, HEAVY, Vector2.RIGHT)
	_advance(16)
	_check(_feedback.has(&"collision") and knight.health < knight.health_max
			and knight.motion.combat_state() == &"ground_knockback", "A launched zombie cannot topple a knight")


func _advance(frames: int) -> void:
	for i in frames:
		_arena.tick(STEP)


func _check(ok: bool, detail: String) -> void:
	if not ok:
		_failures += 1
	print("PASS " if ok else "FAIL ", detail)
