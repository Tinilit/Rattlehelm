extends SceneTree
## Exercise seeded walkable space, linked rooms and co-op input in world units.
const Main := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Hero := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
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
		if not plan.bounds.encloses(box) or box.size.y != 46.0:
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
				shapes[Array(plan.platform_heights)] = true
	_check(shapes.has_all([[], [Plan.LOW_STEP], [Plan.SINGLE_DECK], [Plan.LOW_STEP, Plan.UPPER_DECK]]),
		"Open floor, each single and both pieces together are all reachable layouts")
	var designs := {}
	for run_seed in 300:
		for depth in range(2, 11):
			var street := Plan.new(depth, run_seed)
			var district: String = Plan.DISTRICTS[street.scenery].id
			var design: int = Plan.WORKSHOPS[district]
			if not street.barriers.is_empty():
				_check(street.platform_id == design or (street.barriers.size() == 1
					and street.platform_id in Plan.SINGLES[design]), "Matching outdoor trade for " + district)
				designs[street.platform_id] = true
			if not street.house.is_zero_approx() and not street.special_house and not street.merchant_house:
				var house := Plan.new(0, street.room_seed, street.scenery)
				if not house.barriers.is_empty():
					_check(house.platform_id == design + 1 or (house.barriers.size() == 1
						and house.platform_id in Plan.SINGLES[design + 1]), "Matching workshop for " + district)
					designs[house.platform_id] = true
	_check(designs.size() == 40, "Every design appears before the tenth street ends")
	for safe in [Plan.new(0, 2, 0, true), Plan.new(3, 2).special_plan(),
			Plan.new(5, 2).special_plan(), Plan.new(9, 2).special_plan()]:
		_check(safe.bounds.size.y == 178 and safe.barriers.is_empty(), "Peaceful interiors stay compact")


func _jump(motion: Motion, area: GuardWalkableArea, direction: Vector2, twice: bool, second_frame := 23) -> void:
	_check(motion.request_jump(direction, true), "Jump launches from planted boots")
	for frame in 110:
		if twice and frame == second_frame:
			_check(motion.request_jump(direction, true), "Second impulse near the apex")
		motion.advance_2d(STEP, direction, true, area)
		if not motion.is_jumping():
			break
	_check(not motion.is_jumping(), "Landing resets the jump budget")


func _test_decks(actor: EmberGuard, motion: Motion, plan: Plan, area: GuardWalkableArea) -> void:
	var first := plan.barriers[0]
	actor.position = Vector2(first.position.x - BOOTS.x, first.get_center().y)
	for i in plan.barriers.size():
		var h := plan.platform_heights[i]
		_jump(motion, area, Vector2.RIGHT, h > 45.0)
		for tick in 15:
			motion.advance_2d(STEP, Vector2.ZERO, false, area)
		_check(motion.visual_height() == h and actor.diagnostics().visual_lift == h
			and actor.z_index == 1 and actor.get_node(^"GroundShadow").position.y == -h and area.contains(actor.position, h)
			and not area.contains(actor.position), "Standing on deck at %d, real rig and shadow agree" % h)
	var stepped := false
	var lane := actor.position.y
	var continuous := true
	for tick in 90:
		var previous := actor.position
		motion.advance_2d(STEP, Vector2.RIGHT, true, area)
		continuous = continuous and actor.position.distance_to(previous) < 340.0 * STEP \
			and is_equal_approx(actor.position.y, lane)
		if motion.visual_height() > 0 and motion.visual_height() < plan.platform_heights[-1]:
			stepped = true
	_check(continuous and stepped and motion.visual_height() == 0 and actor.diagnostics().visual_lift == 0
		and actor.z_index == 0 and actor.position.x > plan.barriers[-1].end.x,
		"Walking off the edge keeps the same lane without snapping and restores normal depth")


func _jump_in_depth(actor: EmberGuard, motion: Motion, plan: Plan, area: GuardWalkableArea) -> void:
	var box := plan.barriers[0]
	var height := plan.platform_heights[0]
	var shadow := actor.get_node(^"GroundShadow") as Node2D
	for direction in [Vector2.UP, Vector2.DOWN]:
		motion.reset(1)
		actor.position = box.get_center() - direction * (box.size.y * 0.5 + BOOTS.y)
		_jump(motion, area, direction, height > Plan.LOW_STEP)
		motion.advance_2d(STEP, Vector2.ZERO, false, area)
		_check(motion.visual_height() == height and shadow.position.y == -height,
			"Landing from either side of the lane plants the shadow on the lid")
		_check(motion.request_jump(Vector2.ZERO, false), "Jump from the newly landed surface")
		for tick in 10:
			motion.advance_2d(STEP, Vector2.ZERO, false, area)
		_check(shadow.position.y == -height and shadow.modulate.a * shadow.self_modulate.a > 0.9,
			"The dark jump shadow stays below the rising actor")


func _upper_deck(actor: EmberGuard, motion: Motion, plan: Plan, area: GuardWalkableArea) -> void:
	var tall := plan.barriers[-1]
	motion.reset(-1)
	actor.position = Vector2(tall.end.x + BOOTS.x, tall.get_center().y)
	_jump(motion, area, Vector2.LEFT, false)
	_check(motion.visual_height() == 0 and actor.position.x >= tall.end.x,
		"A single jump still stops at the upper tier")
	for direction: Vector2 in [Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		for frame in [18, 23, 28]:
			motion.reset(-1)
			actor.position = tall.get_center() - direction * (tall.size * 0.5 + BOOTS)
			_jump(motion, area, direction, true, frame)
			_check(motion.visual_height() == Plan.UPPER_DECK and tall.has_point(actor.position)
				and actor.get_node(^"GroundShadow").position.y == -Plan.UPPER_DECK,
				"Direct double jump onto upper tier, %s %s frame %d" % [actor.body_type(), direction, frame])

	motion.reset(1)
	actor.position = Vector2(plan.barriers[0].position.x - BOOTS.x, tall.get_center().y)
	_jump(motion, area, Vector2.RIGHT, true)
	_check(motion.visual_height() == Plan.UPPER_DECK, "A double jump can clear the low step on the way up")
	# A boot touching the rim is enough to land but not enough to stand.
	var rim := Vector2(tall.get_center().x + 14, tall.position.y - BOOTS.y + 1)
	var planted := area.landing_at(rim, Plan.UPPER_DECK)
	_check(planted.z == Plan.UPPER_DECK and tall.has_point(Vector2(planted.x, planted.y))
		and area.support_at(rim, Plan.UPPER_DECK) == 0, "Catch the rim and plant both boots inside the lid")
	actor.position = rim
	for tick in 36:
		motion.advance_2d(STEP, Vector2.ZERO, false, area)
	_check(motion.visual_height() == 0 and area.contains(actor.position)
		and actor.get_node(^"GroundShadow").position.y == 0, "Stopping behind the lid drops to clear ground")


func _check_boot_support() -> void:
	# Try the low gravedigger's chest, narrow props and the widest tables.
	for width in [84, 62, 118, 158]:
		var box := Rect2(480, 700, width, Plan.DECK_DEPTH)
		var area := GuardWalkableArea.new(Rect2(0, 0, 1200, 900), [box], BOOTS)
		area.set_platforms([box], PackedFloat32Array([Plan.LOW_STEP]))
		for side in [-1, 1]:
			for row in [-20, 0, 18]:
				var edge := box.get_center() + Vector2(side * (width * 0.5 - 7), row)
				var planted := area.landing_at(edge, Plan.LOW_STEP)
				var at := Vector2(planted.x, planted.y)
				_check(area.support_at(edge, Plan.LOW_STEP) == 0 and planted.z == Plan.LOW_STEP
					and area.support_at(at, Plan.LOW_STEP) == Plan.LOW_STEP
					and at.x - 34 > box.position.x - 12 and at.x + 34 < box.end.x + 12,
					"Both boots fit after landing on either edge of a %d-wide platform" % width)


func _check_jump_routes() -> void:
	var actor := Hero.instantiate() as EmberGuard
	root.add_child(actor)
	var motion := Motion.new(actor)
	motion.configure_player(1.35, 0.12, 0.45, 770)
	for body in [&"smith", &"ember_guard"]:
		actor.set_body_type(body)
		for run_seed in [302, 303, 304]:
			var plan := Plan.new(1, run_seed)
			var area := GuardWalkableArea.new(plan.bounds, plan.barriers, BOOTS)
			area.set_platforms(plan.barriers, plan.platform_heights)
			motion.reset(1)
			_test_decks(actor, motion, plan, area)
			_jump_in_depth(actor, motion, plan, area)
			if plan.barriers.size() == 2:
				_upper_deck(actor, motion, plan, area)
	actor.free()


func _run() -> void:
	_check_plans()
	_check_boot_support()
	_check_jump_routes()
	root.size = Vector2i(1280, 720)
	var yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard._stage.plan = Plan.new(1, 303)
	yard._set_room(true)
	_check(yard._in_crypt, "Enter the street")
	var stage = yard._stage
	var floor_area: GuardWalkableArea = yard._floor
	var back := floor_area.move(Plan.ENTRY, Vector2.UP * 500)
	var front := floor_area.move(back, Vector2.DOWN * 500)
	_check(back.y == 479 and front.y == 847, "368 units of open depth")
	var stand: Rect2 = stage.plan.barriers[0]
	var terrace = stage._terraces[0]
	_check(terrace._surface.size == Vector2(stand.size.x + 24, 60)
		and is_equal_approx(terrace.position.y, stand.end.y + BOOTS.y - 0.01)
		and is_equal_approx(terrace.position.y + terrace._surface.end.y + terrace._rise, stand.end.y + BOOTS.y),
		"The front lip sorts behind a hero standing in front, but covers boots at the sides")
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
	var unbound := InputEventKey.new()
	unbound.physical_keycode = KEY_Z
	unbound.pressed = true
	yard._unhandled_input(unbound)
	_check(yard.motion.kick_direction().is_zero_approx() and yard._inputs.is_empty(), "Z no longer triggers a kick")
	_check(yard.motion.request_kick(Vector2.RIGHT), "The kick motion remains available to combat actions")
	party.command([2, "input", 0, 1, 0.91, 0.6, 0])
	party.command([2, "action", "kick"])
	party.advance(STEP)
	_check(not yard.motion.kick_direction().is_zero_approx() and guest.motion.kick_direction().y > 0,
		"Host and guest can kick simultaneously and choose different directions")
	party.toggle_auto(guest)
	party.command([2, "action", "kick"])
	_check(guest.auto == null and guest.inputs.size() == 1, "A manual kick returns control to the guest")
	guest.motion.reset(1)
	_test_decks(guest.rig, guest.motion, stage.plan, floor_area)
	yard._enter_house()
	_check(yard._camera.position.y == 510 and not stage._terraces[0].visible,
		"Entering a combat house parks the market and frames the whole room")
	yard._leave_house()
	_check(yard._stage == stage and stage._terraces[0].visible and not yard._floor.contains(stand.get_center()),
		"Returning restores the same geometry and collision")
	yard.free()
	print("Courtyard failures: ", failures)
	quit(int(failures > 0))
