extends SceneTree
## Exercise seeded walkable space, linked rooms and co-op input in world units.
const Main := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Props := preload("res://game/arena_props.gd")
const Chest := preload("res://game/loot_chest.gd")
const Route := preload("res://game/autoplay_route.gd")
const BOOTS := Vector2(14, 7)
const STEP := 1.0 / 60.0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _reachable(plan: Plan, goal: Vector2, solids: Array[Rect2], floor_area: GuardWalkableArea) -> bool:
	var route := Route.new(BOOTS)
	var start := plan.entry
	for i in 28:
		var waypoint := route.next_waypoint(start, goal, plan.bounds, solids)
		var end := floor_area.move(start, waypoint - start)
		if end.distance_to(goal) < 2.0:
			return true
		if end.distance_to(waypoint) > 0.5 or end.is_equal_approx(start):
			return false
		start = end
	return false


func _layout(plan: Plan) -> bool:
	var solids: Array[Rect2] = plan.barriers.duplicate()
	for box in solids:
		if not plan.bounds.encloses(box):
			return false
	var points := Props.PLACEMENT if plan.has_portal else Array(plan.props)
	for p: Vector2 in points:
		var box := Rect2(p - Props.HALF_SIZE, Props.HALF_SIZE * 2)
		for block in plan.barriers:
			if block.intersects(box):
				return false
		solids.append(box)
	var goals := [plan.exit]
	if plan.has_portal:
		goals.append(plan.bounds.get_center())
	if not plan.house.is_zero_approx():
		goals.append(plan.house + Vector2(0, 28))
	if not plan.well.is_zero_approx():
		goals.append(plan.well + Vector2(0, 46))
	if not plan.chest_position.is_zero_approx():
		solids.append(Rect2(plan.chest_position + Chest.FOOTING.position, Chest.FOOTING.size))
		goals.append(plan.chest_position - Chest.LOOT.CHEST_OFFSET)
	var area := GuardWalkableArea.new(plan.bounds, solids, BOOTS)
	for point in plan.enemies:
		if not area.contains(point):
			return false
	for goal in goals:
		if not area.contains(goal) or not _reachable(plan, goal, solids, area):
			return false
	return true


func _check_plans() -> void:
	var shapes := {}
	for run_seed in range(295, 322):
		for index in [0, 1, 2, 3, 5, 9, 10, 15, 20, 25, 31]:
			var plan := Plan.new(index, run_seed)
			var same := Plan.new(index, run_seed)
			_check(plan.barriers == same.barriers and plan.enemies == same.enemies
				and _layout(plan), "Routes and spawns on street %d, seed %d" % [index, run_seed])
			if index == 1:
				var box := plan.barriers[0]
				shapes[[box.position.y == plan.bounds.position.y, box.end.y == plan.bounds.end.y]] = true
	_check(shapes.size() == 3, "The first street can have an island or a projection from either side")
	for safe in [Plan.new(0, 2, 0, true), Plan.new(3, 2).special_plan(),
			Plan.new(5, 2).special_plan(), Plan.new(9, 2).special_plan()]:
		_check(safe.bounds.size.y == 178 and safe.barriers.is_empty(), "Peaceful interiors stay compact")


func _run() -> void:
	_check_plans()
	root.size = Vector2i(1280, 720)
	var yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard._stage.plan = Plan.new(1, 303)
	yard.guard.position = yard.YARD_DOOR
	_check(yard.request_passage(), "Enter the street")
	var stage = yard._stage
	var floor_area: GuardWalkableArea = yard._floor
	var back := floor_area.move(Plan.ENTRY, Vector2.UP * 500)
	var front := floor_area.move(back, Vector2.DOWN * 500)
	_check(back.y == 479 and front.y == 847, "368 units of open depth")
	var stand: Rect2 = stage.plan.barriers[0]
	var start := stand.get_center()
	start.x = stand.position.x - 66
	var stop := floor_area.move(start, Vector2.RIGHT * 500)
	_check(stop.x == stand.position.x - BOOTS.x and not floor_area.contains(stand.get_center()),
		"A single fast sweep stops at the visible side of the stall")
	yard.guard.position = front
	var initial: float = yard._camera.position.y
	stage.advance(STEP, yard.guard, 0, yard._encounter, true)
	var first: float = yard._camera.position.y
	stage.advance(1.0, yard.guard, 0, yard._encounter, true)
	var deep: float = yard._camera.position.y
	stage.advance(1.0, yard.guard, 110, yard._encounter, true)
	_check(initial < first and first < deep and deep <= 578 and yard._camera.position.y == deep,
		"Camera eases toward the front and ignores jumps")
	yard.start_coop()
	var party = yard.party
	party.join(2)
	var guest: Dictionary = party.guests[2]
	guest.rig.position = back
	var focus: float = party.frame_party()
	stage.advance(1.0, yard.guard, 0, yard._encounter, true, focus, party.focus_y)
	var cy: float = yard._camera.position.y
	_check(party.focus_y == (back.y + front.y) * 0.5 and cy - 360 < back.y - 225 and cy + 360 > front.y + 12,
		"Both players fit at opposite edges of the floor")
	var kick := InputEventKey.new()
	kick.physical_keycode = KEY_Z
	kick.pressed = true
	yard._unhandled_input(kick)
	party.command([2, "input", 0, 1, 0.91, 0.6, 0])
	party.command([2, "action", "kick"])
	party.advance(STEP)
	_check(not yard.motion.kick_direction().is_zero_approx() and guest.motion.kick_direction().y > 0,
		"Host and guest can kick simultaneously and choose different directions")
	party.toggle_auto(guest)
	party.command([2, "action", "kick"])
	_check(guest.auto == null and guest.inputs.size() == 1, "A manual kick returns control to the guest")
	yard._enter_house()
	_check(yard._camera.position.y == 510 and not stage._terraces[0].visible,
		"Entering a combat house parks the market and frames the whole room")
	yard._leave_house()
	_check(yard._stage == stage and stage._terraces[0].visible and not yard._floor.contains(stand.get_center()),
		"Returning restores the same geometry and collision")
	yard.free()
	print("Courtyard failures: ", failures)
	quit(int(failures > 0))
