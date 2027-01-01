extends SceneTree
## Exercise host-side pursuit with the same floor, rig and step as a street.
const Encounter := preload("res://game/crypt_encounter.gd")
const Guard := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Plan := preload("res://game/depth_room.gd")
const Chest := preload("res://game/loot_chest.gd")
const Props := preload("res://game/arena_props.gd")
const Approach := preload("res://game/patrol_approach.gd")
const Combat := preload("res://game/combat_contact.gd")
const FLOOR := Rect2(94, 472, 1730, 382)
const STEP := 1.0 / 60.0

var _stage := Node2D.new()
var _arena := Encounter.new()
var _player := Guard.instantiate() as EmberGuard
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(_stage)
	var room := Node2D.new()
	room.name = "WatchCrypt"
	_stage.add_child(room)
	_stage.add_child(_arena)
	_stage.add_child(_player)
	_arena.setup(_player, Motion.new(_player), FLOOR)
	_check_group()
	_check_cover()
	_check_party()
	_check_streets()
	_stage.free()
	print("Patrol failures: %d" % _failures)
	quit(int(_failures > 0))


func _check_group() -> void:
	_player.position = Vector2(500, 660)
	var posts := PackedVector2Array()
	for i in 4:
		posts.append(Vector2(1150 + i * 80, 660))
	_arena.start_room(FLOOR, posts)
	_arena.set_active(true, 10000)
	for i in 105:
		_arena.tick(STEP)
	var p := _arena.live_positions()
	_check(p[1].y > 735 and p[3].y < 585, "Both flanks develop from one line of attackers")
	for i in posts.size():
		_check(p[i].x < posts[i].x - 150.0, "Pursuer %d advances without waiting" % i)
	var intercept := Approach.new()
	var up := intercept.destination(2, posts[2], _player.position, Vector2(0, -130), FLOOR)
	var down := intercept.destination(2, posts[2], _player.position, Vector2(0, 130), FLOOR)
	_check(up.y < _player.position.y and down.y > _player.position.y, "Interception follows a turn")
	_arena.start_room(FLOOR, PackedVector2Array([Vector2(440, 660), Vector2(560, 660)]))
	_arena.tick(STEP)
	_check(_arena._enemies[0].intent == &"attack" and _arena._enemies[1].intent == &"attack",
		"Both melee threats strike immediately, even when assigned a flank")


func _check_cover() -> void:
	_player.position = Vector2(200, 610)
	var island := Rect2(530, 564, 210, 112)
	var wall := Rect2(866, 472, 155, 207)
	var boxes: Array[Rect2] = [island, wall]
	_arena.set_obstacles(boxes)
	_arena.start_room(FLOOR, PackedVector2Array([Vector2(1220, 610)]))
	var area := GuardWalkableArea.new(FLOOR, boxes, Encounter.HALF_EXTENT)
	var passed := false
	var struck := false
	for step in 540:
		_arena.tick(STEP)
		var enemy := _arena._enemies[0]
		if not area.contains(enemy.rig.position):
			_check(false, "Moving feet stay outside solid cover")
			break
		if enemy.rig.position.y > wall.end.y:
			passed = true
		if enemy.intent == &"attack":
			struck = true
			break
	_check(passed and struck, "Pursuit around a projecting wall and a central island ends in melee")
	# The right flank ends behind the island, but the player stands just
	# above its back edge. Commit to the reachable side of the player.
	var target := Vector2(island.get_center().x, island.position.y - 9)
	var flank := Approach.new()
	var goal := flank.destination(1, Vector2(500, 620), target, Vector2.ZERO, FLOOR, boxes)
	_check(goal.y == target.y and goal.x < target.x, "A blocked flank turns into a direct approach")
	_arena.start_room(FLOOR, PackedVector2Array([Vector2(1220, 610)]))
	_arena.tick(STEP)
	_arena.set_obstacles([])
	var before := _arena._enemies[0].rig.position
	for step in 24:
		_arena.tick(STEP)
	var after := _arena._enemies[0].rig.position
	_check(after.x < before.x - 40 and after.y <= before.y, "Removing cover opens the direct path")


func _check_party() -> void:
	var guest := Guard.instantiate() as EmberGuard
	_stage.add_child(guest)
	guest.position = Vector2(1400, 610)
	_arena.set_allies([{&"rig": guest, &"motion": Motion.new(guest), &"health": 100}])
	_arena.start_room(FLOOR, PackedVector2Array([Vector2(1050, 610)]))
	for i in 12:
		_arena.tick(STEP)
	var toward := _arena._enemies[0].rig.position.x
	_arena.set_allies([])
	guest.free()
	for i in 12:
		_arena.tick(STEP)
	_check(toward > 1050.0 and _arena._enemies[0].rig.position.x < toward, "Pursuers retarget a departing guest")


func _check_streets() -> void:
	var in_lane := 0
	var total := 0
	var pressure := 0
	for run_seed in range(301, 311):
		var plan := Plan.new(1, run_seed)
		var boxes: Array[Rect2] = plan.barriers.duplicate()
		for prop in plan.props:
			boxes.append(Rect2(prop - Props.HALF_SIZE, 2.0 * Props.HALF_SIZE))
		if plan.chest_position != Vector2.ZERO:
			boxes.append(Rect2(plan.chest_position + Chest.FOOTING.position, Chest.FOOTING.size))
		_player.position = plan.entry
		_arena.set_obstacles(boxes)
		_arena.start_room(plan.bounds, plan.enemies)
		for step in 120:
			_arena.tick(STEP)
		if _arena._enemies[0].rig.position.x < plan.enemies[0].x - 235:
			pressure += 1
		for point: Vector2 in _arena.live_positions().values():
			total += 1
			if absf(point.y - _player.position.y) <= Combat.PLAYER_LANE_REACH:
				in_lane += 1
	print("First street at 2s: %d/%d aligned in depth, %d/10 vanguards approaching" % [in_lane, total, pressure])
	_check(in_lane * 4 < total * 3 and pressure == 10, "Patrol spreads across the floor while still advancing")


func _check(condition: bool, label: String) -> void:
	if not condition:
		print("FAIL ", label)
		_failures += 1
