extends RefCounted
## A touch player's optional controller. It supplies movement, aim and ordinary
## actions to the game. Combat, ammunition, looting and doors still resolve there.

const Route := preload("res://game/autoplay_route.gd")
const Encounter := preload("res://game/crypt_encounter.gd")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Chest := preload("res://game/loot_chest.gd")
const THINK_TIME := 0.10
const LAST_RESORT_INTERVAL := 4.0
const PROJECTION := GuardWalkableArea.GROUND_PROJECTION

var visit_square_house := false
var _yard
var _hero: EmberGuard
var _motion: Motion
var _arena: Encounter
var _route: Route
var _next := 0.0
var _target := -1
var _escape_lane := 0.0
var _spell_delay := LAST_RESORT_INTERVAL
var _waypoint := Vector2.ZERO


func _init(yard) -> void:
	_yard = yard
	_route = Route.new(yard.FOOTPRINT_HALF_EXTENT)
	_hero = yard.guard
	_motion = yard.motion
	_arena = yard._encounter


func drive(delta: float) -> Vector2:
	_next -= delta
	_spell_delay -= delta
	if _target >= 0:
		var aim := _arena.aim_point(_target)
		if aim.is_finite():
			_motion.aim_at(aim)
		else:
			_release()
			_next = 0.0
	if _next <= 0.0:
		_next = THINK_TIME
		_waypoint = _hero.position
		_decide()
	# Follow the next corner at physics rate so a run cannot overshoot it.
	var travel := (_waypoint - _hero.position) / PROJECTION
	return travel.normalized() if travel.length() > Route.ARRIVAL else Vector2.ZERO


func _release() -> void:
	_target = -1
	_yard._cancel_triggers()
	_motion.clear_aim()


func _decide() -> void:
	if _motion.is_jumping() or _motion.combat_state() in [&"loot", &"finisher", &"dash", &"dying", &"dead"]:
		return
	if not _yard._in_crypt:
		if visit_square_house and not _yard._yard_house_done:
			if _yard._near_house():
				_passage()
			else:
				_go(_yard.Stage.Plan.YARD_HOUSE)
		elif not _yard._yard_supplies_checked and _yard.chest.has_loot():
			_loot(_yard.chest)
		elif _yard._near_passage() and not _yard._near_house():
			_passage()
		else:
			_go(_yard.YARD_DOOR)
		return
	var nearest := -1
	var best := INF
	var foes := _arena.live_positions()
	for index in foes:
		var cost := ((_hero.position - foes[index]) / PROJECTION).length_squared()
		if cost < best:
			best = cost
			nearest = index
	if nearest >= 0:
		if best <= 520.0 * 520.0:
			_fight(nearest, foes[nearest])
		else:
			if _target >= 0:
				_release()
			_go(foes[nearest])
		return
	if _target >= 0:
		_release()
	if not _arena.cleared():
		# The portal has a short gap between waves, including before the boss.
		_go(_arena.portal_position + Vector2(-324, 42))
		return
	var plan = _yard._stage.plan
	var box: Chest = _yard._active_chest()
	if plan.number == 1 and not box.landed():
		return
	if box.has_loot():
		_loot(box)
	elif not plan.house.is_zero_approx() and not plan.house_cleared:
		if _yard._near_house():
			_passage()
		else:
			_go(plan.house)
	elif not plan.well.is_zero_approx() and not plan.well_spent and _yard.mana < _yard.MAX_MANA:
		if _yard._near_well():
			_passage()
		else:
			_go(plan.well + Vector2(0, 60))
	elif _yard._near_exit():
		_passage()
	else:
		_go(plan.exit)


func _passage() -> void:
	if _yard.request_passage():
		_arena = _yard._encounter
		_waypoint = _hero.position
		_next = 0.0


func _loot(box: Chest) -> void:
	if box.in_reach(_hero.global_position):
		_yard.request_chest()
		return
	var point: Vector2 = _yard.to_local(box.global_position)
	var side := 1 if _hero.position.x >= point.x else -1
	_go(point + Vector2(side * Chest.LOOT.CHEST_OFFSET.x, -Chest.LOOT.CHEST_OFFSET.y))


func _go(point: Vector2) -> void:
	var solids: Array[Rect2] = []
	var hazards: Array[Rect2] = []
	if _yard._in_crypt:
		solids = _yard._room_obstacles()
		hazards = _yard._stage.plan.pits + _yard._stage.plan.spikes
		if _yard.boss_chest.landed():
			solids.append(_yard.global_transform.affine_inverse() * _yard.boss_chest.footprint())
	else:
		solids = _yard._yard_obstacles()
	_waypoint = _route.next_waypoint(_hero.position, point, _yard._floor.world_rect(), solids, hazards)


func _fight(index: int, feet: Vector2) -> void:
	_target = index
	_motion.aim_at(_arena.aim_point(index))
	if _arena.execution_target(_yard.execution_reach) >= 0:
		_release()
		_yard.request_execution()
		return
	var offset := feet - _hero.position
	var distance := absf(offset.x)
	var facing := 1.0 if offset.x >= 0 else -1.0
	var wave := _arena.progress()
	var boss: bool = index == wave.boss_index
	var hand := _prepare_weapon()
	var ranged := _hero.is_firearm(hand)
	if boss and _evade_boss(wave.ability, offset, facing, ranged or _motion.is_reloading()):
		return
	if hand.is_empty():
		if _motion.is_reloading() or not _motion.cast_hand().is_empty():
			_go(feet - Vector2(244.0 * facing, 0))
		return
	var heavy: bool = _yard._heavy_only()
	var reach := 116.0 if heavy else 80.0
	var shotgun := _hero.held_item(hand) == &"shotgun"
	var space := reach
	if shotgun:
		space = 165.0
	elif ranged:
		space = 410.0 if boss else 213.0
	var goal := feet - Vector2(facing * space, 0)
	if boss and wave.ability == &"eruption":
		# Marks stay where the warning first appeared. Commit to a lane
		# until the last strike instead of oscillating across the marks.
		var bounds: Rect2 = _yard._floor.world_rect()
		if _escape_lane == 0.0:
			_escape_lane = bounds.position.y + 16 if _hero.position.y > bounds.get_center().y else bounds.end.y - 16
		goal = Vector2(_hero.position.x, _escape_lane)
	else:
		_escape_lane = 0.0
	if absf(goal.x - _hero.position.x) > 19.0 or absf(goal.y - _hero.position.y) > 10.0:
		_go(goal)
	if ranged:
		if absf(offset.y) < 22.0 and distance > 53.0 and (not shotgun or distance < 240.0):
			if not _motion.trigger_held(hand):
				_yard.request_selected_attack(hand, 0.0, true)
			return
		_yard._release_trigger(hand)
		return
	# Start the windup while closing, so the blade arrives before a
	# shorter weapon can interrupt it.
	var windup := 128.0 if heavy and not boss else 49.0
	if absf(offset.y) <= 24.0 and distance <= reach + windup:
		_yard.request_selected_attack(hand if _hero.has_firearm() else &"", facing)


func _prepare_weapon() -> StringName:
	if _motion.is_reloading():
		return &""
	var blade := &""
	var reserve := false
	for side: StringName in EmberGuard.SIDES:
		if _hero.held_item(side).is_empty():
			continue
		if not _hero.is_firearm(side):
			if blade.is_empty():
				blade = side
			continue
		var rounds := _motion.ammo(side)
		if rounds.loaded > 0:
			return side
		reserve = reserve or rounds.reserve > 0
		_yard._release_trigger(side)
	if reserve:
		_motion.request_reload()
		return &""
	if not blade.is_empty():
		return blade
	# A busy hand may need another tick to reload or swap. Neither is a
	# reason to cast. The starter falchion stays in the pack after looting.
	for id: StringName in [&"greatsword", &"battle_axe", &"near", &"dagger"]:
		if _yard._owns_loadout(id):
			_yard.set_loadout(id)
			return &""
	# Last resort for a completely disarmed character. Never hold a channel.
	if _spell_delay <= 0.0 and _yard._cast(&"lightning"):
		_spell_delay = LAST_RESORT_INTERVAL
	return &""


func _evade_boss(ability: StringName, offset: Vector2, facing: float, retreat: bool) -> bool:
	if ability == &"shockwave":
		var arrival := _arena.shockwave_eta(_hero.position)
		if arrival > 0.0 and arrival <= 0.46:
			_release()
			if arrival <= 0.34:
				_yard.request_jump()
			return true
		return false
	if not ability.is_empty() or absf(offset.x) > 165.0 or absf(offset.y) >= 35.0:
		return false
	# With a blade, slip behind a committed swing to counter. A gun needs
	# space instead. Only take the opposite direction if the floor demands it.
	if not retreat and not _arena.winding_up(_target):
		return false
	var dodge := -facing if retreat else facing
	var room: Rect2 = _yard._floor.world_rect()
	var distance: float = _yard.dash_duration * _yard.dash_speed
	var plan = _yard._stage.plan
	for direction: float in [dodge, -dodge]:
		var end := _hero.position + Vector2(direction * distance, 0)
		if not room.grow(-20).has_point(end):
			continue
		var path := Rect2(_hero.position, end - _hero.position).abs().grow(14)
		var clear := true
		for trap: Rect2 in plan.spikes + plan.pits:
			if path.intersects(trap):
				clear = false
				break
		if clear:
			return _yard._try_command(&"dash", &"", Vector2(direction, 0), false)
	return false
