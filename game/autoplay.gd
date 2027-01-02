extends RefCounted
## A touch player's optional controller. It supplies movement, aim and ordinary
## actions to the game. Combat, ammunition, looting and doors still resolve there.

const Route := preload("res://game/autoplay_route.gd")
const Encounter := preload("res://game/crypt_encounter.gd")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Chest := preload("res://game/loot_chest.gd")
const THINK_TIME := 0.10
const CROWD_RANGE := 180.0
const PURSUIT_RANGE := 225.0
const ENGAGE_RANGE := 520.0
const PROJECTION := GuardWalkableArea.GROUND_PROJECTION

var visit_square_house := false
var _yard
var _hero: EmberGuard
var _motion: Motion
var _arena: Encounter
var _route: Route
var _next := 0.0
var _target := -1
var _channel_time := 0.0
var _getting_up := false
var _follow_up := Vector2.ZERO
var _escape_delay := 0.0
var _waypoint := Vector2.ZERO
var _salvage_target := Vector2.INF
var _salvage_best := INF
var _salvage_stalled := 0.0
var _skipped: Array[Vector2] = []
var _trade_wait := 0.0


func _init(yard) -> void:
	_yard = yard
	_route = Route.new(yard.FOOTPRINT_HALF_EXTENT)
	_hero = yard.guard
	_motion = yard.motion
	_arena = yard._encounter


func drive(delta: float) -> Vector2:
	if _arena != _yard._encounter:
		_arena = _yard._encounter
		_target = -1
		_next = 0
	_next -= delta
	_escape_delay -= delta
	# Channel for two paid pulses. The normal cast cooldown governs the next burst.
	if _motion.channel_active():
		_channel_time += delta
		if _channel_time >= _yard.ARC_INTERVAL + 0.04:
			_yard._end_lightning()
	else:
		_channel_time = 0.0
	if _target >= 0:
		var aim := _arena.aim_point(_target)
		if aim.is_finite():
			_motion.aim_at(aim)
		else:
			_release()
			_next = 0.0
	# Two enemies can alternate hits on a downed player. Re-evaluate the
	# flanks on the first legal movement tick after getting back up.
	if _motion.combat_state() == &"get_up":
		_getting_up = true
		return Vector2.ZERO
	if _next <= 0.0 or _getting_up:
		_next = THINK_TIME
		_waypoint = _hero.position
		_decide()
		_getting_up = false
	# Follow the next corner at physics rate so a run cannot overshoot it.
	if _motion.is_jumping():
		# Preserve the takeoff velocity. Steering toward the last waypoint
		# would brake in midair and bring the guard down inside the gap.
		_next = 0.0
		return Vector2.ZERO
	var travel := (_waypoint - _hero.position) / PROJECTION
	return travel.normalized() if travel.length() > Route.ARRIVAL else Vector2.ZERO


func _release() -> void:
	_target = -1
	_yard._cancel_triggers()
	_motion.cancel_cast()
	_yard._end_lightning()
	_motion.clear_aim()


func resume() -> void:
	# Re-evaluate the new reach and loadout before the next movement tick.
	_release()
	_next = 0.0
	_channel_time = 0.0
	_waypoint = _hero.position


func _decide() -> void:
	if _motion.is_jumping() or _motion.combat_state() in [&"loot", &"revive", &"finisher", &"dash", &"dying", &"dead"]:
		return
	if _yard.party and _yard.party.has_fallen_guest():
		var goal: Vector2 = _yard.party.rescue.auto_goal(1, _arena.combat_targets(1) if _yard._in_crypt else {})
		if goal.is_finite():
			_release()
			if not _yard.party.rescue.begin(1):
				_go(goal)
			return
	# Drinking occupies both hands, but still plan a route on this tick.
	var potion: int = _yard.inventory.pack.auto_potion(_yard._health.player, _yard.MAX_HEALTH,
		_yard.mana, _yard.max_mana(), not _yard.selected_spell().is_empty())
	var can_drink: bool = _motion.drink_item().is_empty() and potion >= 0
	if not _yard._in_crypt:
		if can_drink:
			_yard.request_consumable(potion)
		if visit_square_house:
			if _yard._near_house():
				_passage()
			else:
				_go(_yard.Stage.Plan.YARD_HOUSE)
		elif _yard._can_read_board(_hero):
			# Wait on the map for a human to choose the party's destination.
			_yard.request_interaction()
		else:
			_go(_yard.Contracts.BOARD)
		return
	var nearest := -1
	var best := INF
	var foes := _arena.combat_targets(1)
	for index in foes:
		var cost := ((_hero.position - foes[index]) / PROJECTION).length_squared()
		if can_drink and _arena.special_attack(index) != null:
			can_drink = false
		if cost < best:
			best = cost
			nearest = index
	var engaged := best <= ENGAGE_RANGE * ENGAGE_RANGE
	var body := _arena.grapple.finish_target(_hero)
	if body.is_finite() and (nearest < 0 or ((body - _hero.position) / PROJECTION).length() <= CROWD_RANGE):
		_release()
		_follow_up = Vector2.ZERO
		if not _arena.grapple.command({}, &"kick", false, Vector2.ZERO):
			_go(body)
		return
	if _yard._throws.auto_use({}, foes, nearest):
		return
	if not engaged and can_drink:
		_yard.request_consumable(potion)
	if nearest >= 0:
		if engaged:
			_fight(nearest, foes)
		else:
			_follow_up = Vector2.ZERO
			if _target >= 0:
				_release()
			_go(foes[nearest])
		return
	if _target >= 0:
		_release()
	_follow_up = Vector2.ZERO
	if not _arena.cleared():
		_go(_arena.wave_approach(_hero.position))
		return
	var plan = _yard._stage.plan
	if plan.watchman:
		visit_square_house = false
	var box: Chest = _yard._active_chest()
	if plan.has_portal and not box.landed():
		return
	if not plan.stand_items.is_empty():
		if _yard._near_display():
			_yard.request_interaction()
		else:
			var display = _yard._stage.display
			_go(display.approach(1 if _hero.position.x < display.position.x else -1))
		return
	if plan.merchant and _trade_wait < 4.0:
		# Stop in front of the trader long enough to tap Trade on mobile.
		var counter: Vector2 = _yard._stage.merchant.position + Vector2(-96, 32)
		if _hero.position.distance_to(counter) > 14.0:
			_go(counter)
		else:
			_trade_wait += THINK_TIME
		return
	if _scavenge():
		return
	if box != null and box.has_loot():
		_loot(box)
	elif not plan.house.is_zero_approx() and not plan.house_cleared:
		if _yard._near_house():
			_passage()
		else:
			_go(plan.house)
	elif not plan.well.is_zero_approx() and not plan.well_spent and _yard.needs_well():
		if _yard._near_well():
			_passage()
		else:
			_go(plan.well + Vector2(0, 60))
	elif _yard._near_exit():
		_passage()
	else:
		_go(plan.exit)


func _scavenge() -> bool:
	# Once the street is safe, approach each pot, cask or crate from
	# the side. Only an actual weapon hit releases its loot.
	var target := Vector2.INF
	var best := INF
	var smash := false
	var piles: PackedVector2Array = _yard._props.loose_gold()
	for point in piles:
		var cost := ((_hero.position - point) / PROJECTION).length_squared()
		if cost < best and not _skipped.has(point):
			best = cost
			target = point
	for box: Rect2 in _yard._props.footprints():
		var point := box.get_center()
		var cost := ((_hero.position - point) / PROJECTION).length_squared()
		if cost < best and not _skipped.has(point):
			best = cost
			target = point
			smash = true
	if not target.is_finite():
		return false
	# A blocked approach or an empty arsenal must never strand autoplay.
	if target != _salvage_target or best < _salvage_best - 1.0:
		_salvage_target = target
		_salvage_best = best
		_salvage_stalled = 0.0
	else:
		_salvage_stalled += THINK_TIME
		if _salvage_stalled > 3.0:
			_skipped.append(target)
			return true
	if not smash:
		_motion.clear_aim()
		_go(target)
		return true
	var hand := &""
	for side: StringName in EmberGuard.SIDES:
		if not _hero.is_firearm(side) and _hero.held_profile(side) != &"none":
			hand = side
			break
	if hand.is_empty():
		hand = _prepare_weapon()
	var magic: bool = hand.is_empty() and not _motion.is_reloading() \
		and _yard.selected_spell() != &"renewal" and _yard._can_afford_spell(_yard.selected_spell())
	if hand.is_empty() and not magic:
		return true
	var ranged := magic or _hero.is_firearm(hand)
	var reach := 150.0 if ranged else (116.0 if _yard._heavy_only() else 80.0)
	var offset := target - _hero.position
	var facing := 1.0 if offset.x >= 0 else -1.0
	_motion.aim_at(_yard.to_global(target - Vector2(0, 63)))
	if absf(absf(offset.x) - reach) > 12.0 or absf(offset.y) > 9.0:
		_go(target - Vector2(facing * reach, 0))
	elif _hero.held_item(hand) == Motion.GUNS.RAILGUN:
		charge_railgun(_motion, hand)
	elif _motion.can_switch_stance():
		if magic:
			_yard.request_spell()
		else:
			_yard.request_selected_attack(hand, facing)
	return true


func _passage() -> void:
	# A co-op door requires each player's explicit interaction, including on touch.
	if _yard.party and not _yard.party.guests.is_empty() and not _yard._near_well():
		_waypoint = _hero.position
		return
	if _yard.request_passage():
		_arena = _yard._encounter
		_trade_wait = 0.0
		_skipped.clear()
		_salvage_target = Vector2.INF
		_follow_up = Vector2.ZERO
		_escape_delay = 0.0
		_waypoint = _hero.position
		_next = 0.0


func _loot(box: Chest) -> void:
	if box.in_reach(_hero.global_position):
		_yard.request_chest()
		return
	var point: Vector2 = _yard.to_local(box.global_position)
	var side := 1 if _hero.position.x >= point.x else -1
	_go(point + Vector2(side * Chest.LOOT.CHEST_OFFSET.x, -Chest.LOOT.CHEST_OFFSET.y))


func _terrain() -> Array[Rect2]:
	if not _yard._in_crypt:
		return _yard._yard_obstacles()
	var solids: Array[Rect2] = _yard._room_obstacles()
	if _yard.boss_chest.landed():
		solids.append(_yard.global_transform.affine_inverse() * _yard.boss_chest.footprint())
	solids.append_array(_yard._stage.plan.pits)
	solids.append_array(_yard._stage.plan.spikes)
	return solids


func _go(point: Vector2) -> void:
	var plan = _yard._stage.plan
	if _yard._in_crypt and not plan.pits.is_empty():
		_waypoint = _route.next_waypoint(_hero.position, point, plan.bounds, _terrain(), plan.pits, _motion)
	else:
		_waypoint = _route.next_waypoint(_hero.position, point, _yard._floor.world_rect(), _terrain())


func _escape_crowd(foes: Dictionary[int, Vector2]) -> bool:
	var second := not _follow_up.is_zero_approx()
	var pincer_size := 2 if _getting_up else 3
	if not second and (_escape_delay > 0.0 or foes.size() < pincer_size):
		return false
	var radius := PURSUIT_RANGE if second else CROWD_RANGE
	var count := 0
	var nearest := INF
	# Treat a wall at our back like an occupied flank. A shielded
	# patrol can otherwise pin the guard there through repeated get-ups.
	var room: Rect2 = _yard._floor.world_rect()
	var left := _hero.position.x - room.position.x < 90.0
	var right := room.end.x - _hero.position.x < 90.0
	for id in foes:
		var delta := (foes[id] - _hero.position) / PROJECTION
		var distance := delta.length()
		if distance <= radius:
			count += 1
			nearest = minf(distance, nearest)
			left = left or delta.x < -12
			right = right or delta.x > 12
	# A pincer or a packed mob starts the escape. Recheck the landing after
	# cooldown. A pair still chasing us warrants the second dash, never a third.
	if second:
		if count < 2 or nearest > 175.0:
			_follow_up = Vector2.ZERO
			return false
	elif nearest > 130.0 or count < pincer_size or (count < 4 and not (left and right)):
		return false
	if _motion.snapshot().dash_cooldown > 0:
		return false
	var reach: float = _yard.dash_duration * _yard.dash_speed * absf(_hero.transform.x.x)
	var axis := _route.escape_axis(_hero.position, reach, _yard._floor.world_rect(), _terrain(), foes, _follow_up)
	_follow_up = Vector2.ZERO
	if axis.is_zero_approx() or not _yard._try_command(&"dash", &"", axis, false):
		return false
	if not second:
		_follow_up = axis
	_escape_delay = 2.0
	return true


func _try_magic(offset: Vector2) -> void:
	if _motion.is_reloading() or not _motion.cast_hand().is_empty():
		return
	if _hero.staff_spell() == &"renewal" and _yard._health.player > _yard.MAX_HEALTH * 0.6:
		return
	if _hero.staff_spell() == &"fire_breath" and offset.length() > _yard.SpellBook.BREATH_RANGE:
		return
	_yard.request_spell(true)


func _fight(index: int, foes: Dictionary[int, Vector2]) -> void:
	var feet := foes[index]
	_target = index
	_motion.aim_at(_arena.aim_point(index))
	if _escape_crowd(foes):
		return
	var offset := feet - _hero.position
	var distance := absf(offset.x)
	var facing := 1.0 if offset.x >= 0 else -1.0
	var boss := _arena.is_boss(index)
	var hand := _prepare_weapon()
	var ranged := _hero.is_firearm(hand)
	var threat := _arena.special_attack(index)
	if threat != null:
		# The projected line stays fixed through the sprint. Read it again
		# on the return pass, when the Sovereign can target another lane.
		var lane := threat.lane_y(_hero.position.x)
		var circular := threat.kind == &"whirlwind"
		if not threat.spin_recovering() and (circular or offset.x * threat.direction < 0.0) and not threat.dealt_damage:
			var room: Rect2 = _yard._floor.world_rect()
			var safe := room.position.y + 12 if lane > room.get_center().y else room.end.y - 12
			# The return warning is shorter. Use a single dash to cross
			# the telegraphed lane if there is room on the other side.
			if circular and threat.return_pass and absf(safe - _hero.position.y) > 85 \
					and threat.spin_time() >= -0.11 and threat.spin_time() <= 0.04:
				_yard._try_command(&"dash", &"", Vector2(0, signf(safe - _hero.position.y)), false)
			_go(Vector2(_hero.position.x, safe))
			if ranged:
				_yard._release_trigger(hand)
			return
	elif boss and _evade_boss(offset, facing, ranged or _motion.is_reloading()):
		return
	if hand.is_empty():
		_try_magic(offset)
		var retreat := feet - Vector2(244.0 * facing, 0)
		if _motion.is_reloading():
			# Reload while changing lanes when the back wall cuts off
			# the retreat. Running into the wall leaves the gunner exposed.
			var room: Rect2 = _yard._floor.world_rect()
			if not room.has_point(retreat):
				retreat.y = room.position.y + 14 if feet.y > room.get_center().y else room.end.y - 14
		_go(retreat)
		return
	var heavy: bool = _yard._heavy_only()
	var reach := 116.0 if heavy else 80.0
	var gun := _hero.held_item(hand)
	var short_range := gun in [Motion.GUNS.SHOTGUN, Motion.GUNS.SAWED_OFF, Motion.GUNS.FLAMETHROWER]
	var space := reach
	if short_range:
		space = 165.0
	elif ranged:
		space = 410.0 if boss else 213.0
	if _hero.staff_spell() == &"fire_breath" and _yard._can_afford_spell(&"fire_breath"):
		space = minf(space, 300.0)
	var goal := feet - Vector2(facing * space, 0)
	# Do not run straight back into the group between evasive dashes.
	var move := goal - _hero.position
	if _follow_up.is_zero_approx() and (absf(move.x) > 19.0 or absf(move.y) > 10.0):
		_go(goal)
	var fire := gun == Motion.GUNS.TESLA or (ranged and absf(offset.y) < 22.0 and distance > 53.0 \
		and (not short_range or distance < 240.0))
	var windup := 128.0 if heavy and not boss else 49.0
	var swing := not ranged and absf(offset.y) <= 24.0 and distance <= reach + windup
	# Keep both hands free for a committed two-handed strike or a clear shot.
	# One-handed attacks and the casting palm can work at the same time.
	if not _hero.two_handed_item().is_empty() and (fire or swing or _motion.combat_state() == &"attack"):
		if _motion.channel_active():
			_yard._end_lightning()
	else:
		_try_magic(offset)
	if ranged:
		if gun == Motion.GUNS.RAILGUN:
			if fire or distance <= 53.0:
				charge_railgun(_motion, hand)
			else:
				_motion.cancel_triggers()
			return
		if fire:
			if not _motion.trigger_held(hand):
				_yard.request_selected_attack(hand, 0.0, true)
			return
		_yard._release_trigger(hand)
		return
	# Start the windup while closing, so the blade arrives before a
	# shorter weapon can interrupt it.
	if swing:
		_yard.request_selected_attack(hand if _hero.has_firearm() else &"", facing)


static func charge_railgun(motion: Motion, hand: StringName) -> void:
	if not motion.trigger_held(hand):
		motion.set_trigger(hand, true)
	elif motion.rail_charge() >= 1.0:
		motion.set_trigger(hand, false)


## A shield or staff may be paired with the starter dagger even without
## a corresponding workshop preset. Only use a copy still in this hero's bag.
static func pair_dagger(hero: EmberGuard, pack) -> StringName:
	if not hero.has_shield() and hero.staff_hand().is_empty():
		return &""
	var side := &"far" if hero.has_shield() else &"near"
	for item in pack.items:
		if item.id == &"dagger" and pack.equip(item.index, side):
			return side
	return &""


func _prepare_weapon() -> StringName:
	if _motion.is_reloading() or not _motion.drink_item().is_empty():
		return &""
	var blade := &""
	var reserve := false
	for side: StringName in EmberGuard.SIDES:
		if _hero.held_item(side).is_empty():
			continue
		if not _hero.is_firearm(side):
			if blade.is_empty() and _hero.held_profile(side) != &"none":
				blade = side
			continue
		var rounds := _motion.ammo(side)
		if rounds.loaded > 0:
			return side
		reserve = reserve or rounds.reserve >= Motion.GUNS.shot_cost(rounds.weapon)
		_yard._release_trigger(side)
	if reserve:
		_motion.request_reload()
		return &""
	if not blade.is_empty():
		return blade
	# Renewal cannot deal damage. Keep it alongside a sword where possible.
	if _hero.staff_spell() == &"renewal":
		if _yard._owns_loadout(&"falchion_emerald_staff"):
			_yard.set_loadout(&"falchion_emerald_staff")
			return &""
	elif not _hero.staff_hand().is_empty() and _yard._can_afford_spell(_yard.selected_spell()):
		return &""
	if _motion.can_switch_stance() and _yard.inventory.pack.switch_to_spare_blade():
		_yard._manual_equipment_changed(&"near", _hero.held_item(&"near"))
		return &""
	# Keep the player's shield when the other hand needs a replacement.
	var main := _hero.held_item(&"near")
	if EmberGuard.GRIP_ART.SHIELDS.has(main) and _yard._owns_loadout(main):
		_yard.set_loadout(main)
		return &""
	var paired := pair_dagger(_hero, _yard.inventory.pack)
	if not paired.is_empty():
		_yard._manual_equipment_changed(paired, &"dagger")
		return &""
	# A visit to the trader can leave the pack without any blades.
	for id: StringName in [&"greatsword", &"battle_axe", &"near", &"dagger"]:
		if _yard._owns_loadout(id):
			_yard.set_loadout(id)
			return &""
	for gun: StringName in EmberGuard.GUNS.ITEMS:
		if _yard._owns_loadout(gun):
			var spare := _motion.ammunition().snapshot(&"near", gun)
			if spare.loaded > 0 or spare.reserve >= Motion.GUNS.shot_cost(gun):
				_yard.set_loadout(gun)
				return &""
	return &""


func _evade_boss(offset: Vector2, facing: float, retreat: bool) -> bool:
	if absf(offset.x) > 165.0 or absf(offset.y) >= 35.0:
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
		# A sidestep can end near the upper or lower curb. Only the X
		# clearance changes during a horizontal counter-dash.
		if end.x < room.position.x + 20 or end.x > room.end.x - 20:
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
