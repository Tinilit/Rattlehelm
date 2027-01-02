extends SceneTree
## Joined graveyard tiles, stable banks, jumps and independent party rescues.

const Main := preload("res://game/Main.tscn")
const Encounter := preload("res://game/crypt_encounter.gd")
const Plan := preload("res://game/depth_room.gd")
const STEP := 1.0 / 60.0
const TILE := Plan.Chasm.TILE
const ROW := Plan.Chasm.ROW
const GAP := Rect2(530, 632, 216, 72)
const P1 := Vector2(405, 622)
const P2 := Vector2(825, 645)
var yard
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_layout()
	root.size = Vector2i(1280, 720)
	yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard._set_room(true)
	var arena: Encounter = yard._encounter
	yard._stage.plan.pits.assign([GAP])
	yard._stage.plan.barriers.clear()
	yard._stage.plan.platform_heights.clear()
	arena.start_room(yard._stage.plan.bounds, [], yard._stage.plan.pits)
	yard.guard.position = P1
	yard.start_coop()
	yard.party.join(2)
	var hero: Dictionary = yard.party.guests[2]
	var sounds: Array[StringName] = []
	yard.sound_event.connect(func(id, _where): sounds.append(id))
	# Entry takes a tick of its own, then allow the fall and rescue to finish.
	var rescue_frames := ceili(Plan.Chasm.FALL_TIME / STEP) + 4
	hero.rig.position = P2
	hero.motion.reset(-1)
	# The guest's cursor sets facing again on the next simulation tick.
	yard.party.command([2, "input", 0.0, 0.0, 0.1, 0.8, 0])
	_step(2)
	hero.rig.position = GAP.get_center()
	_step(12, Vector2.LEFT)
	_check(hero.motion.descent.active and hero.health == 76 and yard._health.player == 100
		and yard.guard.position.x < P1.x, "A guest drops independently while P1 keeps moving")
	_step(16)
	_check(hero.rig.clip_children == CanvasItem.CLIP_CHILDREN_ONLY and not hero.rig.get_node(^"GroundShadow").visible
		and hero.rig.get_node(^"Skeleton").position.y > 75.0 and hero.rig.position == GAP.get_center()
		and hero.rig.transform.x.x < 0 and sounds.count(&"chasm_drop") == 1 and not sounds.has(&"attack_impact"),
		"The reflected guest sinks behind the bank with one falling sound and no camera displacement")
	_step(rescue_frames - 28)
	_check(hero.rig.position.distance_to(P2) < 1 and not hero.motion.descent.active and hero.health == 76
		and hero.rig.transform.x.length() > 0.99 and hero.rig.modulate.a == 1.0
		and hero.rig.get_node(^"GroundShadow").visible and hero.rig.get_node(^"PaintedParts").modulate == Color.WHITE
		and hero.rig.clip_children == CanvasItem.CLIP_CHILDREN_DISABLED,
		"Restore P2 on their own last bank once, with normal size and visibility")
	yard.guard.position = P1
	_step(1)
	yard.guard.position = GAP.get_center()
	yard.party.command([2, "input", 1.0, 0.0, 0.9, 0.8, 0])
	_step(14)
	_check(yard._stage.falling and yard._health.player == 76 and hero.rig.position.x > P2.x,
		"A falling host does not freeze the guest")
	yard.party.command([2, "input", 0.0, 0.0, 0.9, 0.8, 0])
	_step(rescue_frames - 14)
	_check(not yard._stage.falling and yard.guard.position.distance_to(P1) < 1 and hero.rig.position.x > P2.x,
		"Restoring P1 does not relocate the party")
	yard.guard.position = P1
	hero.rig.position = P2
	_step(3)
	yard.guard.position = GAP.get_center() - Vector2(45, 0)
	hero.rig.position = GAP.get_center() + Vector2(45, 0)
	_step(rescue_frames)
	_check(yard.guard.position.distance_to(P1) < 1 and hero.rig.position.distance_to(P2) < 1
		and yard._health.player == 52 and hero.health == 52 and sounds.count(&"chasm_drop") == 4,
		"Simultaneous falls use independent safe points and deal damage once each")
	yard.guard.position = Vector2(GAP.get_center().x, GAP.position.y - 34)
	_step(2)
	yard.motion.request_jump(Vector2.DOWN, true)
	_step(10, Vector2.DOWN)
	yard.guard.position = GAP.get_center()
	_step(3)
	_check(not yard._stage.falling and yard._health.player == 52, "Airborne boots clear the opening")
	yard.guard.position = Vector2(GAP.get_center().x, GAP.end.y + 38)
	_step(36)
	_check(not yard._stage.falling and yard._health.player == 52, "Landing beyond the rim is safe")
	_crossings(hero)
	_horde(hero)
	_memorials()
	yard.free()
	quit(int(failures > 0))


func _layout() -> void:
	var valid := true
	var monuments_clear := true
	var pairs := 0
	var required := 0
	var bends := {}
	var shapes := {}
	var widths := {}
	var openings := 0
	var area := 0.0
	var wave_sizes := [0, 5, 0, 10, 10]
	var patrols := [4, 4, 7, 8, 9]
	var rift := preload("res://game/rift_horde.gd").new()
	for seed_id in 60:
		for n in range(1, Plan.LAST_VAULT + 1):
			var plan := Plan.new(n, seed_id, -1, false, &"", true, n)
			var same := Plan.new(n, seed_id, -1, false, &"", true, n)
			monuments_clear = monuments_clear and plan.monuments == same.monuments and _clear_bases(plan)
			if plan.monuments.size() == 2:
				pairs += 1
			rift.select(plan, plan.pits)
			var expected: int = wave_sizes[n - 1] if n <= 5 else 10
			valid = valid and rift.count == expected and rift.rows.is_empty() == (expected == 0)
			if n <= 5:
				valid = valid and plan.enemies.size() == patrols[n - 1]
			if not rift.rows.is_empty():
				for row in rift.rows:
					for sign_x in [-1, 1]:
						var x: float = (row.position.x if sign_x < 0 else row.end.x) + rift.STEP_OUT * sign_x
						var landing := Vector2(x, row.get_center().y)
						valid = valid and plan.bounds.has_point(landing)
						for tile in plan.pits:
							valid = valid and not tile.grow(22).has_point(landing)
			valid = valid and plan.pits == same.pits and (plan.pits.is_empty() if n == 1 else plan.pits.size() >= 3)
			var village := Plan.new(n, seed_id)
			valid = valid and village.pits.is_empty() and village.monuments.is_empty()
			if plan.pits.is_empty():
				continue
			if plan.pits.front().position.y < plan.bounds.position.y + 7:
				required += 1
				valid = valid and plan.pits.size() >= 7 and plan.pits[6].end.y > plan.bounds.end.y - 7
			var last := Rect2()
			var shape := PackedVector2Array()
			var narrow := false
			for i in plan.pits.size():
				var gap: Rect2 = plan.pits[i]
				valid = valid and gap.size.y == ROW and gap.size.x in [2 * TILE, 3 * TILE, 4 * TILE]
				valid = valid and plan.bounds.encloses(gap)
				widths[gap.size.x] = true
				area += gap.get_area()
				var turn := 0.0 if shape.is_empty() else gap.position.x - last.position.x
				if not shape.is_empty():
					var overlap := minf(last.end.x, gap.end.x) - maxf(last.position.x, gap.position.x)
					valid = valid and fmod(turn, TILE) == 0 and overlap >= TILE
					bends[turn] = true
				# Count turns and widths independently of the opening's location.
				shape.append(Vector2(turn, gap.size.x))
				narrow = narrow or gap.size.x == 2 * TILE
				if i + 1 == plan.pits.size() or plan.pits[i + 1].position.y != gap.end.y:
					valid = valid and shape.size() >= 3 and narrow
					shapes[shape] = true
					openings += 1
					shape = PackedVector2Array()
					narrow = false
				last = gap
				for spawn in plan.enemies:
					valid = valid and not gap.grow(34).has_point(spawn)
				for base in plan.monuments:
					monuments_clear = monuments_clear and not base.grow(150).intersects(gap)
				for prop in plan.props:
					valid = valid and not gap.grow(48).has_point(prop)
				for item in [plan.chest_position, plan.house, plan.well]:
					valid = valid and not gap.grow(60).has_point(item)
	_check(monuments_clear and pairs > 0, "Seeded monuments replace decks and leave patrols, graves, loot and banks clear")
	_check(valid and bends.size() >= 3 and required in range(270, 740),
		"Connected rows leave a narrow crossing, clear banks and safe spawns even in full-depth rifts")
	_check(widths.size() == 3 and shapes.size() >= 20 and area >= openings * 14.0 * TILE * ROW,
		"Distinct layouts span two to four tiles per row and average at least fourteen tiles per opening")


func _clear_bases(plan: Plan) -> bool:
	if plan.platform_id != 0 or not plan.barriers.is_empty() or not plan.platform_heights.is_empty():
		return false
	if plan.monuments.size() not in [1, 2]:
		return false
	for base in plan.monuments:
		if not plan.bounds.encloses(base) or base.size != Vector2(68, 28):
			return false
		for spawn in plan.enemies:
			if base.grow(54).has_point(spawn):
				return false
		for prop in plan.props:
			if base.grow(85).has_point(prop):
				return false
		for point in [plan.house, plan.well, plan.chest_position, plan.entry, plan.exit]:
			if base.grow(120).has_point(point):
				return false
	return true


func _crossings(hero: Dictionary) -> void:
	var plan := Plan.new(4, 1, -1, false, &"", true, 4)
	var lanes := plan.pits.size() >= 4 and plan.pits[1].size.x == 3 * TILE \
		and plan.pits[2].size.x == 2 * TILE and plan.pits[3].size.x == 4 * TILE
	_check(lanes, "The crossing fixture has a narrow neck and both broader widths")
	if not lanes:
		return
	var gap: Rect2 = plan.pits[2]
	var west := gap.get_center() - Vector2(217, 0)
	var east := gap.get_center() + Vector2(217, 0)
	plan.enemies = PackedVector2Array([east])
	yard._stage._upcoming = plan
	yard._next_room()
	var arena: Encounter = yard._encounter
	yard.guard.position = west
	hero.rig.position = west - Vector2(65, 0)
	var zombie = arena._enemies.front()
	var airborne := false
	var ran := false
	for frame in 390:
		_step(1)
		ran = ran or zombie.motion.combat_state() == &"run"
		airborne = airborne or (gap.has_point(zombie.rig.position) and zombie.motion.visual_height() > 18)
		if airborne and not zombie.motion.is_jumping():
			break
	_check(airborne and not ran and zombie.rig.position.x < gap.position.x and zombie.health == zombie.health_max,
		"A walking zombie takes off, clears the bend and lands alive on the player's side")
	# The empty crossing checks following, without a new combat target.
	arena.start_room(plan.bounds, [], plan.pits)
	_check(_jump_across(gap, false), "A running jump clears the two-tile neck")
	_check(_jump_across(plan.pits[1], true), "A double jump clears a three-tile row")
	_check(_jump_across(plan.pits[3], true), "A double jump clears the widest four-tile row")
	yard.guard.position = east
	hero.rig.position = west
	hero.motion.reset(1)
	yard.party.toggle_auto(hero)
	airborne = false
	for frame in 265:
		_step(1)
		airborne = airborne or (gap.has_point(hero.rig.position) and hero.motion.visual_height() > 18)
		if airborne and not hero.motion.is_jumping():
			break
	_check(airborne and hero.rig.position.x > gap.end.x and not hero.motion.descent.active,
		"The co-op guest on Auto follows across a mandatory jump")


func _horde(guest: Dictionary) -> void:
	var arena: Encounter = yard._encounter
	var plan := Plan.new(5, 0, -1, false, &"", false, 5)
	arena.set_obstacles([])
	yard.guard.position = Vector2(100, 600)
	guest.rig.position = yard.guard.position
	arena.start_room(plan.bounds, [], plan.pits, false, plan)
	var rift = arena._rift
	for i in 45:
		arena.tick(STEP)
	_check(rift.mist.visible and rift.released == 0 and arena.progress().total == 10
		and not arena.cleared(), "A dormant opening lights up before the party arrives")
	guest.rig.position = arena.wave_approach(guest.rig.position)
	for i in 24:
		arena.tick(STEP)
	_check(rift.released == 1 and arena.live_positions().is_empty() and arena._enemies[0].climb != null,
		"P2 wakes a single shared horde and the first climber is still below the rim")
	guest.rig.position = yard.guard.position
	var last_climbing := false
	for i in 620:
		arena.tick(STEP)
		if rift.released == 10 and rift.landed < 10 and rift.mist.visible:
			last_climbing = true
	_check(last_climbing and not rift.mist.visible and rift.landed == 10 and arena.live_positions().size() == 10
		and not arena.cleared(), "After the tenth climb the glow dies even though every zombie is still alive")
	arena.critical_chance = 1.0
	for id in arena.live_positions():
		arena.spell_hit(id, {damage = 1000, reaction = &"hit_reaction"}, Vector2.RIGHT, &"pistol")
	_check(arena.cleared() and arena.progress().killed == 10, "All ten count toward clearing the street once")
	arena.reset()
	for i in 35:
		guest.rig.position = arena.wave_approach(guest.rig.position)
		arena.tick(STEP)
	arena.start_room(plan.bounds, [P1])
	_check(not rift.mist.visible and arena._enemies[0].climb == null and arena._enemies[0].rig.clip_children
		== CanvasItem.CLIP_CHILDREN_DISABLED, "Leaving mid-climb clears the fog and the reused actor's mask")


func _memorials() -> void:
	var plan := Plan.new(2, 37, -1, false, &"", false, 2)
	yard._stage._upcoming = plan
	yard._next_room()
	var props = yard._props
	var base := plan.monuments[0]
	var statue: Sprite2D = props._monuments[0]
	var floor_area: GuardWalkableArea = yard._floor
	_check(statue.visible and statue.position == base.get_center() and yard._room_obstacles().has(base)
		and not props.footprints().has(base), "A solid monument stays out of Auto's list of breakable loot")
	yard.guard.position = base.get_center() - Vector2(74, 0)
	yard.motion.reset(1)
	var twice: bool = yard.motion.request_jump(Vector2.RIGHT, true)
	for frame in 100:
		if frame == 20:
			twice = twice and yard.motion.request_jump(Vector2.RIGHT, true)
		yard.motion.advance_2d(STEP, Vector2.RIGHT, true, floor_area)
	_check(twice and yard.guard.position.x < base.position.x and yard.motion.visual_height() == 0
		and floor_area.landing_at(base.get_center(), 250).z == 0, "A double jump cannot cross or perch on stone statuary")
	props.blast(statue.global_position, 60, -100)
	_check(statue.visible and yard._room_obstacles().has(base), "Explosions leave a permanent monument intact")
	var grave: Sprite2D = props._items[1]
	var p := grave.global_position
	var hit: Dictionary = props.contact(60, p - Vector2(85, 60), p, 2, INF, true)
	_check(grave.texture == props.STONE and hit.target == -2 and props.nearest_barrel(grave.position) == -1,
		"Headstones have a projectile silhouette and cannot be thrown")
	var breaks: Array[StringName] = []
	var record := func(kind, _at, _dir): breaks.append(kind)
	props.broken.connect(record)
	var before := PackedVector2Array([p - Vector2(46, 70), p - Vector2(9, 70)])
	var after := PackedVector2Array([p - Vector2(46, 47), p + Vector2(12, -47)])
	props.sweep(p - Vector2(62, 0), before, after, 2)
	props.sweep(p - Vector2(62, 0), before, after, 1)
	props.broken.disconnect(record)
	_check(not grave.visible and breaks == [&"stone"] and props._gold[1].visible
		and not is_finite(props.contact(60, p - Vector2(85, 60), p, 2, INF, true).fraction),
		"Co-op sweeps shatter the headstone once and remove it from shot tests")
	yard._enter_house()
	_check(not statue.visible and not yard._room_obstacles().has(base), "No memorials inside the refuge")
	yard._leave_house()
	_check(statue.visible and not grave.visible and yard._room_obstacles().has(base)
		and yard._floor.contains(grave.position), "The statue returns and the shattered headstone leaves open floor")
	yard._stage._upcoming = Plan.new(1, 37)
	yard._next_room()
	_check(not statue.visible and grave.texture == props.URN and not grave.region_enabled and not grave.shade.visible,
		"Reused village sprites regain their original shape without a stone shadow")


func _jump_across(gap: Rect2, twice: bool) -> bool:
	yard.guard.position = Vector2(gap.position.x - 18, gap.get_center().y)
	yard.motion.reset(1)
	var hp: int = yard._health.player
	if not yard.motion.request_jump(Vector2.RIGHT, true):
		return false
	for frame in 90:
		if twice and frame == 24 and not yard.motion.request_jump(Vector2.RIGHT, true):
			return false
		yard.tick(STEP, Vector2.RIGHT, true)
		if not yard.motion.is_jumping():
			break
	return not yard.motion.is_jumping() and yard.guard.position.x > gap.end.x \
		and not yard.motion.descent.active and hp == yard._health.player


func _step(frames: int, axis := Vector2.ZERO) -> void:
	for i in frames:
		yard.tick(STEP, axis, false)


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
	else:
		print("PASS ", detail)
