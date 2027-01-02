extends Node2D
## One authority for pickups, hand-off and landing. Once released, a projectile
## can finish its arc even if its owner is staggered, killed or disconnected.
const Pack := preload("res://game/guard_backpack.gd")
const Props := preload("res://game/arena_props.gd")
const Poses := preload("res://actors/ember_guard/guard_grapple.gd")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Grenade := preload("res://game/grenade.gd")
const Jet := preload("res://game/fire_jet.gd")
const FLAME := preload("res://content/effects/oil-flame.svg")
const RANGE := 510.0
const FIRE_RADIUS := 125.0
const WATER_RADIUS := 170.0
const POWDER_RADIUS := 215.0
const BOMB_RADIUS := 175.0
const PROJECTION := Vector2(1, 0.58)

class Payload:
	var slot: int
	var kind: StringName
	var shortcut := -1
	var barrel := -1
	var texture: Texture2D
	var position: Vector2
	var start: Vector2
	var feet: Vector2
	var target := Vector2.INF
	var rotation := 0.0
	var duration := 0.0
	var age := 0.0
	var released := false

var yard
var _ground := Node2D.new()
var _hands: Dictionary[int, Payload] = {}
var _air: Array[Payload] = []
var _effects: Array[Dictionary] = []
var _auto_delay := 0.0


func setup(room: Node2D) -> void:
	yard = room
	z_index = 198
	room.add_child(self)
	# Ground shadows and burning oil belong behind the fighters.
	room.add_child(_ground)
	_ground.draw.connect(_draw_floor)
	yard._props.powder_ignited.connect(_powder)


func _member(slot: int) -> Dictionary:
	if slot == 1:
		return {rig = yard.guard, motion = yard.motion, pack = yard.inventory.pack}
	return yard.party.guests.get(slot, {}) if yard.party else {}


func clear() -> void:
	for slot in _hands:
		var hero := _member(slot)
		if not hero.is_empty():
			hero.motion.end_brawl()
	_hands.clear()
	_air.clear()
	_effects.clear()
	_auto_delay = 0.0
	_refresh()


func overhead(slot: int) -> float:
	var payload: Payload = _hands.get(maxi(1, slot))
	if payload == null:
		return 78.0
	return 0.0 if payload.barrel < 0 else 132.0


func _target(rig: EmberGuard, motion: Motion, slot: int, axis: Vector2) -> Vector2:
	var delta := axis.normalized() * 350.0 * PROJECTION
	if motion.has_aim():
		var cursor := motion.aim_target()
		var hit: Dictionary = yard._encounter.lightning_target(cursor, slot)
		if hit.is_empty():
			hit = yard._props.lightning_target(cursor)
		delta = to_local(hit.get(&"feet", cursor)) - rig.position
	if delta.length() < 16.0:
		delta = Vector2(motion.facing() * 260.0, 0)
	var bounds: Rect2 = yard._stage.plan.bounds.grow(-6.0)
	var goal := (rig.position + delta).clamp(bounds.position, bounds.end)
	return rig.position + ((goal - rig.position) / PROJECTION).limit_length(RANGE) * PROJECTION


func command(guest: Dictionary, action: StringName, axis: Vector2) -> bool:
	if not yard._in_crypt or action not in [&"grab", &"yard_attack", &"yard_main_attack"]:
		return false
	var slot: int = guest.get(&"slot", 1)
	var rig: EmberGuard = guest.get(&"rig", yard.guard)
	var motion: Motion = guest.get(&"motion", yard.motion)
	var loadout: Payload = _hands.get(slot)
	if loadout:
		if motion.combat_state() == &"lift" and not loadout.target.is_finite():
			loadout.target = _target(rig, motion, slot, axis)
		return true
	if action != &"grab" or motion.combat_state() in Poses.MOVES or motion.visual_height() > 0.0:
		return false
	var index: int = yard._props.nearest_barrel(rig.position)
	if index < 0:
		return false
	var barrel: Sprite2D = yard._props._items[index]
	var delta := barrel.position - rig.position
	var victim: int = yard._encounter.grapple._closest(rig, true)
	if victim >= 0:
		var other: Vector2 = yard._encounter._enemies[victim].rig.position
		if ((other - rig.position) / PROJECTION).length_squared() < (delta / PROJECTION).length_squared():
			return false
	if not motion.begin_barrel(1 if delta.x >= 0 else -1):
		return true
	var payload := Payload.new()
	payload.slot = slot
	payload.barrel = index
	payload.kind = &"barrel"
	payload.texture = barrel.texture
	payload.start = barrel.position - Vector2(0, 50)
	payload.position = payload.start
	payload.feet = barrel.position
	_hands[slot] = payload
	yard._props.take_barrel(index)
	yard._encounter.set_obstacles(yard._room_obstacles())
	_refresh()
	return true


func toss(guest: Dictionary, shortcut: int, goal := Vector2.INF) -> bool:
	var slot: int = guest.get(&"slot", 1)
	var rig: EmberGuard = guest.get(&"rig", yard.guard)
	var motion: Motion = guest.get(&"motion", yard.motion)
	var pack: Pack = guest.get(&"pack", yard.inventory.pack)
	if not yard._in_crypt or _hands.has(slot) or not yard.crafting_allowed(guest) or pack.quick_count(shortcut) <= 0:
		return false
	if not goal.is_finite():
		goal = _target(rig, motion, slot, Vector2.ZERO)
	if not motion.begin_toss(1 if goal.x >= rig.position.x else -1):
		return false
	var payload := Payload.new()
	payload.shortcut = shortcut
	payload.kind = pack.quick_slots[shortcut]
	payload.slot = slot
	payload.texture = Pack.CONSUMABLES[payload.kind].icon
	payload.target = goal
	payload.position = to_local(rig.get_grip_point(&"near").global_position)
	_hands[slot] = payload
	return true


func auto_use(guest: Dictionary, foes: Dictionary, nearest: int) -> bool:
	if nearest < 0 or _auto_delay > 0:
		return false
	var pack: Pack = guest.get(&"pack", yard.inventory.pack)
	var rig: EmberGuard = guest.get(&"rig", yard.guard)
	var target: Vector2 = foes[nearest]
	var distance := ((target - rig.position) / PROJECTION).length()
	for shortcut in pack.quick_slots.size():
		var item := pack.quick_slots[shortcut]
		if pack.quick_count(shortcut) <= 0:
			continue
		if item in Pack.BUFF_POTIONS and distance < 650 and yard.request_consumable(shortcut, guest):
			return true
		if item in Pack.THROWABLES and distance <= RANGE and _safe_throw(guest, item, target, foes):
			if toss(guest, shortcut, target):
				_auto_delay = 3.0
				return true
	return false


func _safe_throw(guest: Dictionary, item: StringName, target: Vector2, foes: Dictionary) -> bool:
	if item == Pack.HOLY_WATER:
		if not yard._encounter.cemetery:
			return false
	else:
		var group := 0
		for feet: Vector2 in foes.values():
			if ((target - feet) / PROJECTION).length_squared() <= FIRE_RADIUS * FIRE_RADIUS:
				group += 1
		if group < 2 and not yard._encounter.fighting_boss():
			return false
	if item == Pack.BOMB and yard.party:
		for other in yard.party.friendly_targets(guest.get(&"slot", 1)):
			if other.rig.position.distance_to(target) < BOMB_RADIUS:
				return false
	return true


func _carry(payload: Payload) -> bool:
	var hero := _member(payload.slot)
	var state: StringName = hero.motion.combat_state() if not hero.is_empty() else &""
	if state not in [&"lift", &"throw"]:
		if payload.barrel >= 0 and not payload.released:
			payload.target = payload.feet
			_launch(payload)
		return false
	var motion: Motion = hero.motion
	var time := motion.brawl_time()
	if state == &"throw" and time >= Poses.RECOVER and payload.released:
		motion.end_brawl()
		return false
	if payload.released:
		return true
	var rig: EmberGuard = hero.rig
	var near := to_local(rig.get_grip_point(&"near").global_position)
	payload.feet = rig.position
	if payload.barrel >= 0:
		var far := to_local(rig.get_grip_point(&"far").global_position)
		payload.position = (near + far) * 0.5 - Vector2(0, 58)
		if state == &"lift":
			payload.position = payload.start.lerp(payload.position, smoothstep(0, Poses.GATHER, time))
			if time >= Poses.OVERHEAD and payload.target.is_finite():
				motion.begin_barrel(1 if payload.target.x >= rig.position.x else -1, true)
			return true
	else:
		payload.position = near
		payload.rotation = motion.facing() * lerpf(-0.9, 0.6, smoothstep(0.075, Poses.RELEASE, time))
	if time >= Poses.RELEASE:
		# Both players can start winding up with the last copy. Commit
		# only once and only if the selected item still matches.
		if payload.barrel < 0 and (hero.pack.quick_slots[payload.shortcut] != payload.kind \
				or not hero.pack.consume_quick(payload.shortcut)):
			motion.end_brawl()
			return false
		_launch(payload)
	return true


func _launch(payload: Payload) -> void:
	payload.released = true
	payload.start = payload.position
	payload.duration = 0.23 + payload.feet.distance_to(payload.target) / 880.0
	_air.append(payload)


func _impact(payload: Payload) -> void:
	var point := payload.target
	for pit: Rect2 in yard._stage.plan.pits:
		if pit.has_point(point):
			return
	var world := to_global(point)
	match payload.kind:
		&"barrel":
			yard._props.land_barrel(payload.barrel, point, payload.feet.direction_to(point), payload.slot)
			if payload.texture != Props.POWDER:
				yard._encounter.ground_splash(point, 87.0, payload.kind, 38)
		Pack.BOMB:
			_blast(world - Vector2(0, 62), payload.slot, BOMB_RADIUS, 100)
		Pack.MOLOTOV:
			yard._feedback_event(&"ceramic", world, Vector2.UP)
			yard._feedback_event(&"fire", world, Vector2.UP)
			_effects.append({kind = payload.kind, at = point, age = 0.0, life = 5.0, pulses = 0})
			yard._props.blast(world - Vector2(0, 50), FIRE_RADIUS, Grenade.NO_TARGET, payload.slot)
		Pack.HOLY_WATER:
			yard._feedback_event(&"ceramic", world, Vector2.UP)
			_effects.append({kind = payload.kind, at = point, age = 0.0, life = 0.72})
			yard._encounter.ground_splash(point, WATER_RADIUS, payload.kind, 120)


func _powder(world: Vector2, shooter: int) -> void:
	_blast(world, shooter, POWDER_RADIUS, 125)


func _blast(world: Vector2, shooter: int, radius: float, power: int) -> void:
	_effects.append({kind = Pack.BOMB, at = to_local(world), age = 0.0, life = Grenade.LIFE,
			width = Grenade.WIDTH * radius / Grenade.Book.BLAST_RADIUS})
	# A thrown fuse still burns after its owner leaves the session.
	var owner := 1 if _member(shooter).is_empty() else shooter
	yard._on_detonation(world, Grenade.NO_TARGET, owner, radius, power)
	_refresh()


func advance(delta: float) -> void:
	_auto_delay = maxf(0.0, _auto_delay - delta)
	if _air.is_empty() and _hands.is_empty() and _effects.is_empty():
		return
	for i in range(_air.size() - 1, -1, -1):
		var payload := _air[i]
		payload.age += delta
		var t := minf(payload.age / payload.duration, 1.0)
		var height := 49 if payload.barrel >= 0 else 7
		payload.position = payload.start.lerp(payload.target - Vector2(0, height), t)
		payload.position.y -= 4 * t * (1 - t) * (42 + 92 * payload.duration)
		payload.rotation += delta * (6.0 if payload.barrel >= 0 else 12.0) * signf(payload.target.x - payload.feet.x)
		if t >= 1.0:
			_air.remove_at(i)
			_impact(payload)
	for slot in _hands.keys():
		if not _carry(_hands[slot]):
			_hands.erase(slot)
	for i in range(_effects.size() - 1, -1, -1):
		var effect := _effects[i]
		effect.age += delta
		if effect.kind == Pack.MOLOTOV:
			while effect.pulses < 10 and effect.age >= effect.pulses * 0.5:
				effect.pulses += 1
				yard._encounter.ground_splash(effect.at, FIRE_RADIUS, Pack.MOLOTOV, 15)
		if effect.age >= effect.life:
			_effects.remove_at(i)
	_refresh()


func _refresh() -> void:
	queue_redraw()
	_ground.queue_redraw()


func _draw_item(payload: Payload) -> void:
	var factor := 0.43 if payload.barrel >= 0 else 0.29
	draw_set_transform(payload.position, payload.rotation, Vector2.ONE * factor)
	var texture := payload.texture
	# The painted contact shadow stays on the ground when the cask spins.
	var rect := Rect2(Vector2.ZERO, texture.get_size())
	if payload.barrel >= 0:
		rect.size.y -= 19
	draw_texture_rect_region(texture, Rect2(-rect.size * 0.5, rect.size), rect)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	for payload in _hands.values():
		if not payload.released:
			_draw_item(payload)
	for payload in _air:
		_draw_item(payload)
	for effect in _effects:
		if effect.kind == Pack.BOMB:
			Grenade.draw_blast(self, effect.at, effect.age, effect.width)
		elif effect.kind == Pack.HOLY_WATER:
			_splash(effect.at, effect.age / effect.life)


func _draw_floor() -> void:
	for payload in _air:
		var at := payload.feet.lerp(payload.target, payload.age / payload.duration)
		_ground.draw_set_transform(at, 0.0, Vector2(1, 0.35))
		_ground.draw_circle(Vector2.ZERO, 36 if payload.barrel >= 0 else 11, Color("130e1dc4"), true, -1, true)
	_ground.draw_set_transform(Vector2.ZERO)
	for effect in _effects:
		if effect.kind == Pack.MOLOTOV:
			_burn(effect.at, effect.age)


func _burn(at: Vector2, age: float) -> void:
	var fade := smoothstep(0, 0.14, age) * (1.0 - smoothstep(4.45, 5, age))
	var tint := Color(1.0, 0.32, 0.035, 0.95 * fade)
	_ground.draw_texture_rect(Jet.AURA, Rect2(at - Vector2(153, 90), Vector2(306, 180)), false, tint)
	for i in 27:
		var angle := i * 2.4
		var base := at + Vector2.from_angle(angle) * PROJECTION * sqrt(i / 27.0) * (FIRE_RADIUS - 9.0)
		var phase := age * 11 + i * 3.7
		var height := (79.0 - (i % 5) * 8.0) * (1.0 + 0.26 * sin(phase)) * fade
		var width := (49.0 + 8.0 * cos(phase * 0.69)) * fade
		var sway := 0.19 * sin(phase * 0.62)
		_ground.draw_set_transform(base, sway, Vector2(-1 if i % 2 == 0 else 1, 1))
		_ground.draw_texture_rect(FLAME, Rect2(-width * 0.5, -height + 6.0, width, height), false)
		var spark := fposmod(phase * 0.12, 1.0)
		var start := Vector2(sin(angle) * 11.0, -height * 0.65 - 55.0 * spark)
		_ground.draw_line(start, start + Vector2(1, -6), Color(1, 0.74, 0.1, fade * sin(PI * spark)), 2, true)
	_ground.draw_set_transform(Vector2.ZERO)


func _splash(at: Vector2, t: float) -> void:
	var fade := 1.0 - smoothstep(0.34, 1.0, t)
	var light := Color(0.34, 0.86, 1.0, 0.82 * fade)
	var gold := Color(1.0, 0.94, 0.60, fade)
	draw_texture_rect(Jet.AURA, Rect2(at - Vector2(180,173), Vector2(360,260)), false, light)
	for i in 32:
		var p := Vector2.from_angle(i * 2.4) * PROJECTION * WATER_RADIUS * sqrt(i / 32.0)
		p = at + p * (1.0 - pow(1.0 - t, 4)) - Vector2(0, (60 + 30 * (i % 4)) * sin(t * PI))
		draw_line(p, p + Vector2(1, 9), gold if i % 3 == 0 else light, 3, true)
	var center := at - Vector2(0, 58 + 54 * t)
	draw_line(center - Vector2(0,21), center + Vector2(0,34), gold, 7, true)
	draw_line(center - Vector2(15,0), center + Vector2(15,0), gold, 6, true)
