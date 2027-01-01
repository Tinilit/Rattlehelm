extends SceneTree
## Exercise actual player dashes against live patrols, including the full floor sweep.
const MAIN := preload("res://game/Main.tscn")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const STEP := 1.0 / 60.0
const PROJECTION := GuardWalkableArea.GROUND_PROJECTION
var yard
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _ring(center: Vector2) -> PackedVector2Array:
	var positions := PackedVector2Array()
	for side in [-1, 1]:
		for lane in [-1, 0, 1]:
			positions.append(center + Vector2(55 * side, lane * 20))
	return positions


func _start(point: Vector2, patrol: PackedVector2Array) -> void:
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	# Use the fixed barrel layout for repeatable corner and landing checks.
	yard._stage.plan = yard.Stage.Plan.new(yard.Stage.Plan.PORTAL_STREET, yard._stage.run_seed)
	yard._set_room(true)
	_check(yard._in_crypt and yard._stage.plan.has_portal, "Use the portal street for the dash fixture")
	# Keep the pursuer count fixed while waiting for the second dash.
	yard._encounter.critical_chance = 0.0
	yard.guard.position = point
	yard._encounter.start_room(yard._stage.plan.bounds, patrol)
	_check(yard._encounter.living_count() == patrol.size(), "All patrol members fit on the floor")
	yard.set_autoplay(true)


func _escape(pursuers: int) -> void:
	var origin := Vector2(1500, 559)
	_start(origin, _ring(origin))
	var starts: Array[int] = []
	var cooldown := roundi(yard.dash_cooldown / STEP)
	var previous := false
	for frame in cooldown * 2:
		yard.tick(STEP, Vector2.ZERO, false)
		var active: bool = yard.motion.is_dashing()
		if active and not previous:
			starts.append(frame)
		if previous and not active and starts.size() == 1:
			# Keep one or two pursuers behind the landing point. Only the
			# patrol changes. The player and the dash clock keep running.
			var center: Vector2 = yard.guard.position
			var back := -1 if center.x >= origin.x else 1
			var patrol := PackedVector2Array([center + Vector2(back * 90, 0)])
			if pursuers == 2:
				patrol.append(center + Vector2(back * 130, 0))
			yard._encounter.start_room(yard._stage.plan.bounds, patrol)
			_check(yard._encounter.living_count() == pursuers, "Pursuers fit on the floor behind the player")
		previous = active
	_check(starts.size() == pursuers and starts[0] < 8 and (pursuers == 1 or starts[1] - starts[0] >= cooldown),
		"Escape dashes once for one pursuer and twice with normal cooldown for two, got %s with %d" % [starts, pursuers])
	yard.free()


func _corner() -> void:
	# The west wall is behind the hero. A solid barrel on the right blocks
	# the horizontal dash. There is room to pass it toward the foreground.
	var origin := Vector2(175, 505)
	_start(origin, _ring(origin))
	var floor_area := GuardWalkableArea.new(yard._stage.plan.bounds, yard._room_obstacles(), yard.FOOTPRINT_HALF_EXTENT)
	var distance: float = yard.dash_speed * yard.dash_duration * yard.guard.scale.x
	_check(floor_area.move(origin, Vector2.RIGHT * distance).x < origin.x + distance - 20,
		"The fixture's barrel obstructs the direct route")
	var dashed := false
	for frame in 24:
		yard.tick(STEP, Vector2.ZERO, false)
		if yard.motion.is_dashing():
			dashed = true
		elif dashed:
			break
	var moved: Vector2 = (yard.guard.position - origin) / PROJECTION
	_check(dashed and moved.y > 40 and moved.length() > distance * 0.9 and floor_area.contains(yard.guard.position),
		"Escape uses open ground instead of dashing into a wall or barrel, moved %s" % moved)
	yard.free()


func _recovery() -> void:
	var origin := Vector2(1300, 560)
	_start(origin, PackedVector2Array([origin + Vector2(600, 0)]))
	_check(yard.motion.receive_hit(DAMAGE.preset(&"knockdown"), Vector2.RIGHT), "Start a real knockdown")
	var rising := false
	for frame in 180:
		yard.tick(STEP, Vector2.ZERO, false)
		if yard.motion.combat_state() == &"get_up":
			rising = true
		elif rising:
			break
	var point: Vector2 = yard.guard.position
	yard._encounter.start_room(yard._stage.plan.bounds, PackedVector2Array([point + Vector2(-68, 0), point + Vector2(68, 0)]))
	yard.tick(STEP, Vector2.ZERO, false)
	_check(rising and yard.motion.is_dashing(), "Escape a pincer on the first available tick after standing up")
	yard.free()


func _sparse() -> void:
	var origin := Vector2(1500, 559)
	for patrol in [PackedVector2Array([origin + Vector2(380, 0)]),
			PackedVector2Array([origin + Vector2(-82, 0), origin + Vector2(84, 0)])]:
		_start(origin, patrol)
		var dashed := false
		for frame in 30:
			yard.tick(STEP, Vector2.ZERO, false)
			dashed = dashed or yard.motion.is_dashing()
		_check(not dashed, "A distant enemy or a pair does not trigger a crowd escape")
		yard.free()


func _run() -> void:
	seed(53)
	_escape(2)
	_escape(1)
	_corner()
	_recovery()
	_sparse()
	print("Autoplay escape failures: %d" % failures)
	quit(int(failures != 0))
