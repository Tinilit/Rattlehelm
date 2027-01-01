extends SceneTree
## Joined graveyard tiles, stable banks, jumps and independent party rescues.

const Main := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const STEP := 1.0 / 60.0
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
	var arena = yard._encounter
	yard._stage.plan.pits.assign([GAP])
	yard._stage.plan.barriers.clear()
	yard._stage.plan.platform_heights.clear()
	arena.start_room(yard._stage.plan.bounds, [], yard._stage.plan.pits)
	yard.guard.position = P1
	yard.start_coop()
	yard.party.join(2)
	var hero: Dictionary = yard.party.guests[2]
	hero.rig.position = P2
	hero.motion.reset(-1)
	_step(2)
	hero.rig.position = GAP.get_center()
	_step(12, Vector2.LEFT)
	_check(hero.motion.descent.active and hero.health == 76 and yard._health.player == 100
		and yard.guard.position.x < P1.x, "A guest drops independently while P1 keeps moving")
	_step(25)
	_check(hero.rig.position.distance_to(P2) < 1 and not hero.motion.descent.active and hero.health == 76
		and hero.rig.transform.x.length() > 0.99 and hero.rig.modulate.a == 1.0,
		"Restore P2 on their own last bank once, with normal size and visibility")
	yard.guard.position = P1
	_step(1)
	yard.guard.position = GAP.get_center()
	yard.party.command([2, "input", 1.0, 0.0, 0.9, 0.8, 0])
	_step(14)
	_check(yard._stage.falling and yard._health.player == 76 and hero.rig.position.x > P2.x,
		"A falling host does not freeze the guest")
	yard.party.command([2, "input", 0.0, 0.0, 0.9, 0.8, 0])
	_step(24)
	_check(not yard._stage.falling and yard.guard.position.distance_to(P1) < 1 and hero.rig.position.x > P2.x,
		"Restoring P1 does not relocate the party")
	yard.guard.position = P1
	hero.rig.position = P2
	_step(3)
	yard.guard.position = GAP.get_center() - Vector2(45, 0)
	hero.rig.position = GAP.get_center() + Vector2(45, 0)
	_step(36)
	_check(yard.guard.position.distance_to(P1) < 1 and hero.rig.position.distance_to(P2) < 1
		and yard._health.player == 52 and hero.health == 52,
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
	yard.free()
	quit(int(failures > 0))


func _layout() -> void:
	var valid := true
	var required := 0
	var bends := {}
	for seed_id in 60:
		for n in range(1, Plan.LAST_VAULT + 1):
			var plan := Plan.new(n, seed_id, -1, false, &"", true, n)
			var same := Plan.new(n, seed_id, -1, false, &"", true, n)
			valid = valid and plan.pits == same.pits and plan.pits.size() >= 3
			valid = valid and Plan.new(n, seed_id).pits.is_empty()
			if plan.pits.is_empty():
				continue
			if plan.pits.front().position.y < plan.bounds.position.y + 7:
				required += 1
				valid = valid and plan.pits[6].end.y > plan.bounds.end.y - 7
			var last := Rect2()
			for gap in plan.pits:
				valid = valid and gap.size.y == Plan.Chasm.ROW and gap.size.x in [Plan.Chasm.TILE, 2 * Plan.Chasm.TILE]
				valid = valid and plan.bounds.encloses(gap)
				if gap.position.y == last.end.y:
					valid = valid and minf(last.end.x, gap.end.x) - maxf(last.position.x, gap.position.x) >= Plan.Chasm.TILE
					bends[gap.position.x - last.position.x] = true
				last = gap
				for spawn in plan.enemies:
					valid = valid and not gap.grow(34).has_point(spawn)
				for barrier in plan.barriers:
					valid = valid and not barrier.grow(80).intersects(gap)
				for prop in plan.props:
					valid = valid and not gap.grow(48).has_point(prop)
				for item in [plan.chest_position, plan.house, plan.well]:
					valid = valid and not gap.grow(60).has_point(item)
	_check(valid and bends.size() >= 3 and required in range(270, 740),
		"Joined rows turn both ways, leave clear banks and sometimes span the entire combat floor")


func _crossings(hero: Dictionary) -> void:
	var plan := Plan.new(4, 3, -1, false, &"", true, 4)
	var gap: Rect2 = plan.pits[3]
	var west := gap.get_center() - Vector2(217, 0)
	var east := gap.get_center() + Vector2(217, 0)
	plan.enemies = PackedVector2Array([east])
	yard._stage._upcoming = plan
	yard._next_room()
	var arena = yard._encounter
	yard.guard.position = west
	hero.rig.position = west - Vector2(65, 0)
	var zombie = arena._enemies.front()
	var airborne := false
	var ran := false
	for frame in 390:
		_step(1)
		ran = ran or zombie.motion.combat_state() == &"run"
		airborne = airborne or (zombie.motion.is_jumping() and zombie.motion.visual_height() > 18)
		if airborne and not zombie.motion.is_jumping():
			break
	_check(airborne and not ran and zombie.rig.position.x < gap.position.x and zombie.health == zombie.health_max,
		"A walking zombie takes off, clears the bend and lands alive on the player's side")
	arena.start_room(plan.bounds, [], plan.pits, false, plan)
	# A normal running jump can clear the full two-tile width without boosts.
	yard.guard.position = Vector2(gap.position.x - 18, gap.get_center().y)
	yard.motion.reset(1)
	var hp: int = yard._health.player
	yard.motion.request_jump(Vector2.RIGHT, true)
	for frame in 60:
		yard.tick(STEP, Vector2.RIGHT, true)
		if not yard.motion.is_jumping():
			break
	_check(yard.guard.position.x > gap.end.x and not yard.motion.descent.active and hp == yard._health.player,
		"A player can cross the wide row in one uninterrupted jump")
	yard.guard.position = east
	hero.rig.position = west
	hero.motion.reset(1)
	yard.party.toggle_auto(hero)
	airborne = false
	for frame in 265:
		_step(1)
		airborne = airborne or hero.motion.is_jumping()
		if airborne and not hero.motion.is_jumping():
			break
	_check(airborne and hero.rig.position.x > gap.end.x and not hero.motion.descent.active,
		"The co-op guest on Auto follows across a mandatory jump")


func _step(frames: int, axis := Vector2.ZERO) -> void:
	for i in frames:
		yard.tick(STEP, axis, false)


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
	else:
		print("PASS ", detail)
