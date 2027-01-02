extends RefCounted
## A guest follows the party rather than steering everyone through a door.
## Use the solo route planner and the guest's own controls, equipment and mana.
const Solo := preload("res://game/autoplay.gd")
const Route := preload("res://game/autoplay_route.gd")
const Book := preload("res://game/spell_book.gd")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const FORMATION := [Vector2(88, 24), Vector2(-88, 24), Vector2(0, -60)]

var _party
var _yard
var _hero: Dictionary
var _rig: EmberGuard
var _motion: Motion
var _route: Route
var _next := 0.0
var _waypoint := Vector2.ZERO
var _target := -1
var _channel := 0.0


func _init(group, guest: Dictionary) -> void:
	_party = group
	_yard = group.yard
	_hero = guest
	_rig = guest.rig
	_motion = guest.motion
	_route = Route.new(_yard.FOOTPRINT_HALF_EXTENT)


func drive(delta: float) -> Vector2:
	_next -= delta
	if _motion.channel_active():
		_channel += delta
		if _channel >= _yard.ARC_INTERVAL + 0.04:
			_party.end_palm(_hero)
	else:
		_channel = 0
	if _target >= 0:
		var aim: Vector2 = _yard._encounter.aim_point(_target) if _yard._in_crypt else Vector2.INF
		if aim.is_finite():
			_motion.aim_at(aim)
		else:
			_next = 0
	if _next <= 0.0:
		_next = Solo.THINK_TIME
		_waypoint = _rig.position
		_decide()
		if _motion.rail_charge() > 0.0 and not _motion.has_aim():
			_motion.cancel_triggers()
	if _motion.is_jumping():
		_next = 0.0
		return Vector2.ZERO
	var travel := (_waypoint - _rig.position) / Route.PROJECTION
	return travel.normalized() if travel.length() > Route.ARRIVAL else Vector2.ZERO


func _terrain() -> Array[Rect2]:
	if not _yard._in_crypt:
		return _yard._yard_obstacles()
	var solids: Array[Rect2] = _yard._room_obstacles()
	if _yard.boss_chest.landed():
		solids.append(_yard.global_transform.affine_inverse() * _yard.boss_chest.footprint())
	solids.append_array(_yard._stage.plan.pits)
	solids.append_array(_yard._stage.plan.spikes)
	return solids


func _go(goal: Vector2) -> void:
	var plan = _yard._stage.plan
	if _yard._in_crypt and not plan.pits.is_empty():
		_waypoint = _route.next_waypoint(_rig.position, goal, plan.bounds, _terrain(), plan.pits, _motion)
	else:
		_waypoint = _route.next_waypoint(_rig.position, goal, _yard._floor.world_rect(), _terrain())


func _decide() -> void:
	if _motion.combat_state() == &"grounded":
		_motion.request_get_up()
		return
	if _motion.is_jumping() or _motion.combat_state() in [&"loot", &"revive", &"finisher", &"dash", &"dead"]:
		return
	var leader_slot: int = _party.doors.leader_slot()
	var leader: Vector2 = _yard.guard.position if leader_slot == 1 else _rig.position
	if leader_slot > 1:
		leader = _party.guests[leader_slot].rig.position
	var door: StringName = _party.doors.ready.get(leader_slot, &"")
	var foes: Dictionary[int, Vector2] = {}
	if _yard._in_crypt and door.is_empty():
		foes = _yard._encounter.combat_targets(_hero.slot)
	_target = -1
	if door.is_empty() and _yard._player_down():
		var goal: Vector2 = _party.rescue.auto_goal(_hero.slot, foes)
		if goal.is_finite():
			_motion.cancel_triggers()
			_motion.clear_aim()
			_party.end_palm(_hero)
			if not _party.rescue.begin(_hero.slot):
				_go(goal)
			return
	var best := INF
	for id in foes:
		var distance := ((foes[id] - _rig.position) / Route.PROJECTION).length()
		if distance < best and (leader_slot == 0 or absf(foes[id].x - leader.x) < Solo.ENGAGE_RANGE or distance < Solo.CROWD_RANGE):
			_target = id
			best = distance
	if _target < 0:
		# A prop may still need another tick of charging in _loot.
		if _motion.rail_charge() <= 0.0:
			_motion.cancel_triggers()
		_motion.clear_aim()
		if _motion.channel_active():
			_party.end_palm(_hero)
	if not door.is_empty():
		if _yard._door_at(_rig) != door:
			_go(_yard._door_point(door))
		return
	if _yard._in_crypt:
		var body: Vector2 = _yard._encounter.grapple.finish_target(_rig)
		if body.is_finite() and (leader_slot == 0 or absf(body.x - leader.x) <= Solo.ENGAGE_RANGE or body.distance_to(_rig.position) <= Solo.CROWD_RANGE):
			_target = -1
			_motion.cancel_triggers()
			_motion.clear_aim()
			_party.end_palm(_hero)
			if not _yard._encounter.grapple.command(_hero, &"kick", false, Vector2.ZERO):
				_go(body)
			return
	if _rig.staff_spell() == &"renewal" and _hero.mana >= Book.RENEWAL_COST and _needs_heal():
		if _motion.request_cast(&"renewal"):
			return
	if _target >= 0:
		if _yard._throws.auto_use(_hero, foes, _target):
			return
		_fight(foes)
		return
	if _motion.drink_item().is_empty():
		_party.use_potion(_hero, true)
	if _yard._in_crypt and _yard._encounter.cleared() and _loot(leader):
		return
	if leader_slot == 0:
		return
	var follow: Vector2 = leader + FORMATION[_hero.slot - 2]
	if follow.distance_to(_rig.position) > 20:
		_go(follow)


func _needs_heal() -> bool:
	if _hero.health <= 60:
		return true
	for ally in _party._others(_hero.slot):
		var health: int = _yard._health.player if ally.slot == 1 else ally.health
		if health <= 60 and _rig.position.distance_to(ally.rig.position) <= Book.RENEWAL_RADIUS:
			return true
	return false


func _weapon() -> StringName:
	if _motion.is_reloading() or not _motion.drink_item().is_empty():
		return &""
	var melee := &""
	for side in EmberGuard.SIDES:
		if _rig.is_firearm(side):
			var rounds := _motion.ammo(side)
			if rounds.loaded > 0:
				return side
			if rounds.reserve >= Book.GUNS.shot_cost(rounds.weapon) and _motion.request_reload():
				return &""
		elif _rig.held_profile(side) != &"none":
			melee = side
	if melee.is_empty() and _motion.can_switch_stance():
		if _hero.pack.switch_to_spare_blade():
			_party.refresh_gear(_hero)
			return &""
		# Keep the staff or shield equipped when the matching pistol runs dry.
		var pair := [_rig.held_item(&"near"), _rig.held_item(&"far")]
		pair[1 if _rig.has_shield() else 0] = &"falchion"
		var set_id = _yard.LOADOUTS.find_key(pair)
		if set_id != null and _party.equip(_hero, set_id):
			return &""
		if not Solo.pair_dagger(_rig, _hero.pack).is_empty():
			_party.refresh_gear(_hero)
			return &""
		for id in [&"near", &"dagger", &"greatsword", &"battle_axe"]:
			if _party.equip(_hero, id):
				return &""
		for id in Book.GUNS.ITEMS:
			if _hero.pack.owned_count(id) < 1:
				continue
			var spare := _motion.ammunition().snapshot(&"near", id)
			if (spare.loaded or spare.reserve >= Book.GUNS.shot_cost(id)) and _party.equip(_hero, id):
				break
	return melee


func _ally_in_line(point: Vector2, explosive: bool) -> bool:
	var offset := point - _rig.position
	for ally in _party.friendly_targets(_hero.slot):
		var feet: Vector2 = ally.rig.position
		if explosive and feet.distance_to(point) < Book.BLAST_RADIUS:
			return true
		var delta := feet - _rig.position
		if absf(delta.y) <= 46 and delta.x * offset.x > 0 and absf(delta.x) < absf(offset.x) + 24:
			return true
	return false


func _fight(foes: Dictionary[int, Vector2]) -> void:
	var point := foes[_target]
	var offset := point - _rig.position
	var facing := 1.0 if offset.x >= 0 else -1.0
	_motion.aim_at(_yard._encounter.aim_point(_target))
	var danger: bool = _yard._encounter.special_attack(_target) != null
	if danger or foes.size() >= 3:
		var close := 0
		for id in foes:
			if foes[id].distance_to(_rig.position) < Solo.CROWD_RANGE:
				close += 1
		if close >= 3 or (close > 0 and danger):
			var reach: float = _yard.dash_speed * _yard.dash_duration
			var escape := _route.escape_axis(_rig.position, reach, _yard._floor.world_rect(), _terrain(), foes, Vector2.ZERO)
			if not escape.is_zero_approx() and _motion.request_dash(escape):
				return
	var hand := _weapon()
	var gun := _rig.is_firearm(hand)
	var reach := 116.0 if not _rig.two_handed_item().is_empty() else 80.0
	var range_x := 190.0 if gun or hand.is_empty() else reach
	if absf(absf(offset.x) - range_x) > 18 or absf(offset.y) > 11:
		_go(point - Vector2(facing * range_x, 0))
	if offset.length() <= Solo.ENGAGE_RANGE and _motion.cast_hand().is_empty() and not _motion.is_reloading():
		var spell := _rig.staff_spell()
		if spell.is_empty() and _yard.knows_lightning:
			_party.cast_palm(_hero)
		elif spell == &"lightning" and _hero.mana >= Book.CHAIN_COST:
			_motion.request_cast(spell)
		elif spell == &"fire_breath" and _hero.mana >= Book.BREATH_COST and offset.length() < Book.BREATH_RANGE:
			_motion.request_cast(spell)
	if hand.is_empty():
		return
	var id := _rig.held_item(hand)
	if id == Book.GUNS.TESLA:
		if not _motion.trigger_held(hand):
			_motion.set_trigger(hand, true)
	elif _ally_in_line(point, Book.GUNS.is_launcher(id)):
		_motion.cancel_triggers()
		# Attack from the other flank instead of shooting through a teammate.
		_go(point + Vector2(facing * range_x, 0))
	elif gun:
		var short_range := id in [Book.GUNS.SHOTGUN, Book.GUNS.SAWED_OFF, Book.GUNS.FLAMETHROWER]
		if absf(offset.y) > 22 or absf(offset.x) > (245 if short_range else Solo.ENGAGE_RANGE):
			_motion.cancel_triggers()
		elif id == Book.GUNS.RAILGUN:
			Solo.charge_railgun(_motion, hand)
		elif _rig.is_automatic(hand):
			if not _motion.trigger_held(hand):
				_motion.set_trigger(hand, true)
		else:
			_motion.request_shot(hand)
	elif absf(offset.y) < 25 and absf(offset.x) < reach + 45:
		_motion.request_attack(&"", hand, facing)


func _loot(leader: Vector2) -> bool:
	# Stay on the shared screen. The leader decides when the room changes.
	var box = _yard._active_chest()
	if box != null and box.has_loot() and absf(box.position.x - leader.x) < 400:
		if box.in_reach(_rig.global_position):
			_yard.guest_interact(_hero)
		else:
			var side := 1 if _rig.position.x > box.position.x else -1
			_go(_yard.to_local(box.global_position) + box.LOOT.CHEST_OFFSET * Vector2(side, -1))
		return true
	if _yard._near_display(_rig) or (_yard._near_well(_rig) and _yard.needs_well()):
		return _yard.guest_interact(_hero)
	if _yard._props.search.nearby(_rig.position) and not _yard._near_passage(_rig):
		return _yard.guest_interact(_hero)
	for point in _yard._props.loose_gold():
		if absf(point.x - leader.x) < 380:
			_go(point)
			return true
	for foot: Rect2 in _yard._props.footprints():
		var point := foot.get_center()
		if absf(point.x - leader.x) >= 340 or _ally_in_line(point, false):
			continue
		var hand := _weapon()
		if hand.is_empty():
			break
		var reach := 150 if _rig.is_firearm(hand) else 80
		var facing := 1 if point.x > _rig.position.x else -1
		var spot := point - Vector2(facing * reach, 0)
		if spot.distance_to(_rig.position) > 10:
			_go(spot)
		else:
			_motion.aim_at(_yard.to_global(point - Vector2(0, 83)))
			if _rig.held_item(hand) == Book.GUNS.RAILGUN:
				Solo.charge_railgun(_motion, hand)
			elif _rig.is_firearm(hand):
				_motion.request_shot(hand)
			else:
				_motion.request_attack(&"", hand, facing)
		return true
	return false
