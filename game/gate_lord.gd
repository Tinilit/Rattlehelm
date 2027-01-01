extends RefCounted
## The tenth street has a single authoritative ability clock. The pooled
## demon still owns gait, sword combat, health and ordinary hit reporting.
const Effects := preload("res://game/gate_lord_effects.gd")
const Poses := preload("res://game/gate_lord_poses.gd")
const Targets := preload("res://game/gate_targets.gd")
const Combat := preload("res://game/combat_contact.gd")
const Sweep := preload("res://game/blade_sweep.gd")
const Area := preload("res://actors/ember_guard/guard_walkable_area.gd")
const VITALITY := {&"kragmol": 4410, &"velzar": 2800, &"gornox": 5390}
const FINAL_PHASE_PERCENT := 15
const EXTRA_PLAYER := 0.8
const RAIL_DAMAGE := 120
const ROTATION := {
	&"kragmol": [&"twirl", &"rush", &"gaze", &"shackle"],
	&"velzar": [&"drain", &"dance"],
	&"gornox": [&"furnace_windup", &"heat", &"magnet", &"overheat"],
}
const HINT := {
	&"twirl": "Meat hook · Dodge", &"hook": "Meat hook", &"pull": "Reeling in",
	&"cleave_windup": "Cleaver · Dodge", &"cleave": "Cleaver",
	&"rush": "Grab · Evade", &"lift": "Break grip · Melee ×3", &"throw": "Throw",
	&"gaze": "Eye · Tracking", &"beam": "Cyclops beam", &"shackle": "Shackles",
	&"drain": "Drain · Run away", &"mirrors": "Mirror images", &"dance": "Death dance",
	&"statue": "Break the crystals", &"furnace_windup": "Furnace · Dodge",
	&"furnace": "Furnace jet", &"heat": "Heating blade", &"magnet": "Magnet · Run",
	&"blast": "Magnetic blast", &"overheat": "Overheat · Run", &"eruption": "Eruption",
	&"kneel": "Exposed · Damage ×3",
}
const FLOOR_SCALE := Vector2(1.0, 0.42)
const DEATH_TIME := 2.4

var arena
var boss
var rig: EmberGuard
var effects: Effects
var targets: Targets
var action: StringName
var rage := false
var elapsed := 0.0
var duration := 1.0
var clock := 0.0
var delay := 2.0
var _next := 0
var _focus
var _facing := 1
var _aim := Vector2.ZERO
var _start := Vector2.ZERO
var _end := Vector2.ZERO
var _held
var _ground := Vector2.ZERO
var _landing := Vector2.ZERO
var _throw_target
var _strikes := 0
var _hits := {}
var _pulse := 0.0
var _blink := 0.0
var _from := Vector2.ZERO
var _blink_delay := 0.0
var _mirrored := false
var _reborn := false
var _healing := 0.0
var _hot := 0
var _trails: Array[Dictionary] = []
var _state := {}
var _party_scale: float
var movement := Vector2.ZERO


static func health(skin: StringName, players: int) -> int:
	return roundi(VITALITY[skin] * (1.0 + EXTRA_PLAYER * (players - 1)))


func _init(owner, enemy) -> void:
	arena = owner
	boss = enemy
	rig = enemy.rig
	_party_scale = 1.0 + EXTRA_PLAYER * (arena._party.size() - 1)
	targets = Targets.new(arena)
	effects = Effects.new()
	arena.get_parent().add_child(effects)


func _release() -> void:
	if _held != null:
		_held.motion.rooted = false
		if is_instance_valid(_held.rig):
			_held.rig.position = _ground
		_held = null
		arena._floor_dirty = true


func _cleanup() -> void:
	_release()
	targets.clear()
	_trails.clear()
	_hot = 0
	_blink = 0.0
	boss.special.breath_voice.stop()
	for foe in arena._enemies:
		if foe.mirror and not foe.dispersed:
			foe.health = 0
			arena._disperse(foe)
	arena._floor_dirty = true
	effects.clear()


func retire() -> void:
	_cleanup()
	effects.queue_free()


func die() -> void:
	_cleanup()
	boss.motion.reset(boss.motion.facing())
	boss.propelled = false
	boss.intent = &"death"
	_begin(&"death", DEATH_TIME)


func speed() -> float:
	return 2.0 if rage and boss.skin == &"kragmol" else 1.0


func incoming(amount: int) -> int:
	if action == &"statue":
		return 0
	if action == &"kneel":
		return amount * 3
	if rage and boss.skin == &"velzar":
		return ceili(amount * 0.5)
	return amount


func in_final_phase() -> bool:
	# Velzar stays in shadow form even if his drain heals him above the threshold.
	return rage or boss.health * 100 <= boss.health_max * FINAL_PHASE_PERCENT


func check_rage() -> void:
	if rage or boss.skin == &"gornox" or not in_final_phase():
		return
	rage = true
	arena.feedback.emit(&"heavy", rig.position - Vector2(0, 115), Vector2.UP)


func melee_contact() -> void:
	if action == &"lift":
		_strikes += 1
		if _strikes >= 3:
			arena.feedback.emit(&"armour", _socket(&"hand"), Vector2.UP)
			_finish(3.0)


func holding(hero) -> bool:
	return action == &"lift" and hero == _held


func _socket(where: StringName) -> Vector2:
	return Effects.socket(rig, where)


func _valid(hero) -> bool:
	return hero != null and hero in arena._party and hero.health > 0 and is_instance_valid(hero.rig)


func _chest(hero) -> Vector2:
	var torso: Sprite2D = hero.rig.get_part(&"torso")
	return torso.to_global(torso.get_rect().get_center())


func _face(hero) -> void:
	_facing = 1 if hero.rig.position.x >= rig.position.x else -1
	boss.motion.aim_at(rig.global_position + Vector2(180 * _facing, 0))


func _area() -> Area:
	return Area.new(arena._bounds, arena._obstacles + arena._pits, arena.HALF_EXTENT)


func _begin(id: StringName, length: float) -> void:
	action = id
	boss.intent = id
	duration = length
	elapsed = 0.0
	_pulse = 0.0
	_hits.clear()
	movement = Vector2.ZERO


func _finish(rest := 5.0) -> void:
	_release()
	if action == &"furnace":
		boss.special.breath_voice.stop()
	if action == &"statue":
		targets.clear()
	action = &""
	_focus = null
	_throw_target = null
	delay = rest
	boss.cooldown = 0.5
	movement = Vector2.ZERO
	boss.motion.movement_multiplier = arena.pursuit_multiplier * arena.PACE[boss.kind]


func _hurt(hero, raw: int, reaction := &"hit_reaction", forced := false) -> int:
	if not _valid(hero) or hero.motion.cheats_enabled:
		return 0
	var direction := Vector2(1 if hero.rig.position.x >= rig.position.x else -1, 0)
	var power := 1.30 if rage and boss.skin == &"velzar" else 1.0
	var amount := maxi(1, roundi(raw * arena.damage_multiplier * power))
	if forced:
		hero.motion.break_dash()
	var hit := Combat.apply_damage(hero.motion, hero.health, reaction, direction, amount, 0.0, true, Combat.Guard.BYPASS)
	if hit.is_empty() and forced:
		# Even the invulnerable frames of a finisher cannot evade Death Dance.
		var wound := mini(hero.health, Combat.mitigated(hero.motion, amount, false))
		if wound == hero.health:
			hero.motion.cancel_for_equipment()
			hit = Combat.apply_damage(hero.motion, hero.health, reaction, direction, amount, 0.0, true, Combat.Guard.BYPASS)
		else:
			hit = {amount = wound, fatal = false}
	if hit.is_empty():
		return 0
	arena._damage_hero(hero, reaction, direction, hit, _chest(hero))
	return hit.amount


func _choose(target) -> void:
	if boss.skin == &"kragmol" and not targets.nodes.is_empty():
		# Keep pressure on the rescuer, without trying to move the prisoner.
		for hero in arena._party:
			if _valid(hero) and not hero.motion.rooted:
				_focus = hero
				_face(hero)
				_aim = _chest(hero)
				_begin(&"gaze", 1.0)
				break
		return
	_focus = target
	_face(target)
	_aim = _chest(target)
	var rotation: Array = ROTATION[boss.skin]
	var ability: StringName = rotation[_next % rotation.size()]
	if boss.skin == &"velzar" and not _mirrored and boss.health * 4 <= boss.health_max * 3:
		_mirrored = true
		_begin(&"mirrors", 1.0)
		return
	if boss.skin == &"velzar" and not _reborn and boss.health * 2 <= boss.health_max:
		_reborn = true
		_start_statue()
		return
	_next += 1
	match ability:
		&"twirl": _begin(ability, 1.0)
		&"rush": _begin(ability, 2.2)
		&"gaze": _begin(ability, 1.0)
		&"shackle":
			_aim = target.rig.position
			_begin(ability, 0.65)
		&"drain": _begin(ability, 4.0)
		&"dance":
			_strikes = 0
			_dance()
		&"furnace_windup": _begin(ability, 0.8)
		&"heat": _begin(ability, 1.45)
		&"magnet", &"overheat": _begin(ability, 3.0)


func advance(dt: float, target, mobile: bool) -> void:
	clock += dt
	_blink = maxf(0.0, _blink - dt * 3.4)
	movement = Vector2.ZERO
	if action == &"death":
		elapsed += dt
		return
	check_rage()
	targets.advance(dt)
	_burn(dt)
	if not _valid(target):
		return
	if _held != null and not _valid(_held):
		_finish()
		return
	# The player retains the same time to break free, even during rage.
	var step := dt if action == &"lift" else dt * speed()
	if action.is_empty():
		delay -= step
		if not mobile or boss.stun > 0.0:
			return
		if delay <= 0.0:
			_choose(target)
		elif rage and boss.skin == &"velzar":
			_blink_delay -= dt
			if _blink_delay <= 0:
				_teleport(target)
				_blink_delay = 0.95
		return
	elapsed = minf(duration, elapsed + step)
	if duration - elapsed < 0.000001:
		elapsed = duration
	var t := elapsed / duration
	if not _valid(_focus):
		_focus = target
	match boss.skin:
		&"kragmol": _cyclops(t)
		&"velzar": _vampire(t, dt)
		&"gornox": _forge(t, dt)


func _cyclops(t: float) -> void:
	match action:
		&"twirl":
			_face(_focus)
			_aim = _chest(_focus)
			if t >= 1.0:
				_start = _socket(&"hand")
				_end = _start + (_aim - _start).limit_length(830)
				_aim = _start
				_begin(&"hook", 0.36)
		&"hook":
			var last := _aim
			_aim = _start.lerp(_end, t)
			for hero in arena._party:
				if _valid(hero) and not hero.motion.is_dashing() and not hero.motion.rooted \
						and is_finite(Sweep.spell_fraction(hero.rig, last, _aim, 13, 0, 0, true)):
					_hold(hero)
					_start = _ground
					_aim = _chest(hero)
					_begin(&"pull", 0.55)
					return
			if t >= 1.0:
				_finish()
		&"pull":
			var dest := rig.position + Vector2(_facing * 76, 0)
			_ground = _area().move(_ground, _start.lerp(dest, smoothstep(0, 1, t)) - _ground)
			_held.rig.position = _ground
			_aim = _chest(_held)
			if t >= 1.0:
				_release()
				_begin(&"cleave_windup", 0.55)
		&"cleave_windup":
			if t >= 1.0:
				_begin(&"cleave", 0.42)
		&"cleave":
			if t >= 0.45 and _hits.is_empty():
				_hits.done = true
				arena.swing.emit(rig, &"far", _socket(&"sword"))
				for hero in arena._party:
					var diff: Vector2 = hero.rig.position - rig.position
					if diff.x * _facing >= -28 and absf(diff.x) < 218 and absf(diff.y) <= 50:
						_hurt(hero, 28, &"ground_knockback")
			if t >= 1.0:
				_finish()
		&"rush":
			_face(_focus)
			var diff: Vector2 = _focus.rig.position - rig.position
			if absf(diff.x) <= 104 and absf(diff.y) <= 32 and not _focus.motion.is_dashing() \
					and _focus.motion.visual_height() < 36 and not _focus.motion.rooted:
				_hold(_focus)
				_strikes = 0
				_start = _ground
				_begin(&"lift", 2.0)
			elif t >= 1.0:
				_finish()
			else:
				boss.motion.movement_multiplier = 1.85 * arena.pursuit_multiplier
				movement = arena._pursue(rig.position, _focus.rig.position)
		&"lift":
			if t >= 1.0:
				_throw_target = null
				var best := INF
				for other in arena._party:
					if other != _held and _valid(other):
						var distance := rig.position.distance_squared_to(other.rig.position)
						if distance < best:
							_throw_target = other
							best = distance
				_start = _held.rig.position
				_from = _ground
				_landing = rig.position + Vector2(116 * _facing, 0)
				if _throw_target != null:
					_landing = _throw_target.rig.position
				_landing = _area().move(_ground, _landing - _ground)
				_begin(&"throw", 0.48)
		&"throw":
			_ground = _from.lerp(_landing, t)
			_held.rig.position = _start.lerp(_landing, t) - Vector2(0, 78 * sin(PI * t))
			if t >= 1.0:
				var victim = _held
				_release()
				_hurt(victim, 23, &"knockdown")
				if _valid(_throw_target) and _throw_target.rig.position.distance_to(_landing) < 79:
					_hurt(_throw_target, 16, &"knockdown")
				arena.feedback.emit(&"heavy", _landing, Vector2.UP)
				_finish()
		&"gaze":
			if t < 0.75:
				_face(_focus)
				_aim = _chest(_focus)
			else:
				if _hits.is_empty():
					_hits.locked = true
					_end = _socket(&"eye").direction_to(_aim)
				var eye := _socket(&"eye")
				_aim = eye + _end * 1750.0
				if t >= 1.0:
					_begin(&"beam", 0.45)
		&"beam":
			if t >= 1.0:
				_finish()
		&"shackle":
			_aim = _focus.rig.position
			if t >= 1.0:
				targets.add(&"ring", _aim, 28, _focus)
				_finish(4.0)


func _hold(hero) -> void:
	_held = hero
	_ground = hero.rig.position
	hero.motion.rooted = true
	arena.feedback.emit(&"armour", _chest(hero), Vector2.UP)


func _teleport(hero) -> void:
	_from = rig.position
	var offset := 105.0 if hero.rig.position.x >= rig.position.x else -105.0
	var ground := _area()
	var spot: Vector2 = hero.rig.position + Vector2(offset, 0)
	if not ground.contains(spot):
		spot.x -= 2.0 * offset
	rig.position = ground.move(spot, Vector2.ZERO)
	rig.reset_physics_interpolation()
	_face(hero)
	_blink = 1.0
	arena.feedback.emit(&"spawn", rig.position - Vector2(0, 70), Vector2.UP)


func _dance() -> void:
	_teleport(_focus)
	_begin(&"dance", 0.45)


func _start_statue() -> void:
	_begin(&"statue", INF)
	_healing = 0.0
	# Use three separate sectors of the actual arena, even at a wall.
	var room: Rect2 = arena._bounds.grow(-65)
	var ground := _area()
	for i in 3:
		var point := room.position + room.size * Vector2(0.2 + 0.3 * i, 0.22 if i == 1 else 0.79)
		if point.distance_to(rig.position) < 135:
			point.y = room.end.y if i == 1 else room.position.y
		targets.add(&"crystal", ground.move(point, Vector2.ZERO), roundi(70 * _party_scale))


func _vampire(t: float, dt: float) -> void:
	match action:
		&"drain":
			_face(_focus)
			_aim = _chest(_focus)
			if _focus.rig.position.distance_to(rig.position) > 480.0 or t >= 1.0:
				_finish(6.0)
			elif elapsed >= _pulse + 0.5:
				_pulse += 0.5
				var drained := _hurt(_focus, 3)
				boss.health = mini(boss.health_max, boss.health + drained * 2)
		&"mirrors":
			if t >= 1.0:
				var ground := _area()
				for side in [-1, 1]:
					var position := ground.move(rig.position + Vector2(140 * side, 28 * side), Vector2.ZERO)
					arena._spawn_mirror(position, roundi(140 * _party_scale))
				_teleport(_focus)
				_finish()
		&"dance":
			if t >= 0.45 and _hits.is_empty():
				_hits.done = true
				arena.swing.emit(rig, &"far", _socket(&"sword"))
				_hurt(_focus, 4, &"hit_reaction", true)
				_strikes += 1
			if t >= 1.0:
				if _strikes < 4 and arena._party_alive():
					_dance()
				else:
					_finish(8.0)
		&"statue":
			_healing += dt * targets.nodes.size() * 0.005 * boss.health_max
			boss.health = mini(boss.health_max, boss.health + floori(_healing))
			_healing -= floorf(_healing)
			if targets.nodes.is_empty() or boss.health >= boss.health_max:
				_finish()


func _forge(t: float, dt: float) -> void:
	match action:
		&"furnace_windup":
			if t >= 1.0:
				_begin(&"furnace", 3.0)
				arena.breath_started.emit(boss.special.breath_voice, _socket(&"furnace"))
		&"furnace":
			boss.motion.movement_multiplier = 0.35
			movement = Vector2(_facing, 0)
			if t >= 1.0:
				_finish()
		&"heat":
			if t >= 1.0:
				_hot = 3
				_finish()
		&"magnet":
			var ground := _area()
			for hero in arena._party:
				if not _valid(hero) or hero.motion.rooted:
					continue
				var offset: Vector2 = rig.position - hero.rig.position
				var drag := clampf(offset.length() - 40, 0, (67 + 170 * t) * dt)
				hero.rig.position = ground.move(hero.rig.position, offset.normalized() * drag)
			if t >= 1.0:
				_explode(false)
		&"blast":
			if t >= 1.0:
				_finish()
		&"overheat":
			if t >= 1.0:
				_explode(true)
		&"eruption":
			if t >= 1.0:
				_begin(&"kneel", 5.0)
		&"kneel":
			if t >= 1.0:
				_finish()


func _explode(large: bool) -> void:
	_begin(&"eruption" if large else &"blast", 0.6)
	arena.feedback.emit(&"heavy", rig.position, Vector2.UP)
	arena.ground_impact.emit(rig.position, false, &"gate_lord")
	for hero in arena._party:
		var dist: float = ((rig.position - hero.rig.position) / FLOOR_SCALE).length()
		if dist <= (440 if large else 240):
			_hurt(hero, 44 if large else 26, &"knockdown")


func sword_strike() -> void:
	if _hot <= 0:
		return
	_hot -= 1
	var a := rig.position
	var b := _area().move(a, Vector2(boss.motion.facing() * 250, 0))
	_trails.append({a = a, b = b, life = 1.0, tick = 0.0})


func _burn(dt: float) -> void:
	for i in range(_trails.size() - 1, -1, -1):
		var strip := _trails[i]
		strip.life -= dt / 4.0
		if strip.life <= 0:
			_trails.remove_at(i)
			continue
		strip.tick -= dt
		if strip.tick > 0:
			continue
		strip.tick += 0.52
		for hero in arena._party:
			var p: Vector2 = hero.rig.position
			if hero.motion.visual_height() < 23 and p.distance_to(Geometry2D.get_closest_point_to_segment(
					p, strip.a, strip.b)) <= 22:
				_hurt(hero, 4)


func hint() -> String:
	if action.is_empty() and not targets.nodes.is_empty() and boss.skin == &"kragmol":
		return "Break the ring" if arena._party.size() > 1 else "Shackled · 5s"
	if action == &"gaze" and elapsed >= 0.75:
		return "Eye locked · Dodge"
	var text: String = HINT.get(action, "Burning blade ×%d" % _hot if _hot else "Sword strike")
	if rage:
		return ("Rage · " if boss.skin == &"kragmol" else "Shadow · ") + text
	return text


func tint() -> Color:
	if action == &"death":
		var t := elapsed / DEATH_TIME
		var shade := Color("3e1626") if boss.skin == &"velzar" else Color("6c5260")
		var color := Color.WHITE.lerp(shade, smoothstep(0.2, 0.9, t))
		color.a = 1.0 - smoothstep(0.79, 1.0, t)
		return color
	if action == &"statue":
		return Color(1.65, 0.13, 0.22)
	if action == &"overheat" or action == &"eruption":
		var heat := 1.0 if action == &"eruption" else elapsed / duration
		return Color.WHITE.lerp(Color(2.45, 0.25, 0.10), heat)
	if rage:
		return Color(1.68, 0.53, 0.32) if boss.skin == &"kragmol" else Color(0.21, 0.15, 0.30)
	return Color.WHITE


func _pose(base: Dictionary, _rig: EmberGuard) -> Dictionary:
	return Poses.pose(base, _state)


func present() -> void:
	if action != &"death" and not arena._party_alive():
		# Never restart a looping sound while the defeat screen is visible.
		effects.clear()
		return
	_state = {skin = boss.skin, action = action, clock = clock, rage = rage,
		t = clampf(elapsed / duration, 0, 1), aim = _aim, start = _start,
		facing = boss.motion.facing(), blink = _blink, from = _from, hot = _hot,
		trails = _trails, objects = targets.nodes.values()}
	if action.is_empty():
		boss.motion.flush_paint()
	else:
		boss.motion.flush_paint(_pose)
	# Resolve contacts against the same painted sockets that emit the effects.
	if action == &"lift" and _valid(_held):
		var reach := smoothstep(0, 0.17, elapsed)
		var hold := _socket(&"hand") + Vector2(0, 102)
		_ground = _area().move(_start, Vector2((hold.x - _start.x) * reach, 0))
		_held.rig.position = _start.lerp(Vector2(_ground.x, minf(hold.y, _ground.y)), reach)
	elif action == &"beam":
		var eye := _socket(&"eye")
		_aim = eye + _end * 1750.0
		for hero in arena._party:
			if not _hits.has(hero.id) and _valid(hero) and is_finite(
					Sweep.spell_fraction(hero.rig, eye, _aim, 22, 0, 0, true)):
				_hits[hero.id] = true
				_hurt(hero, 42, &"ground_knockback")
	elif action in [&"furnace_windup", &"furnace"]:
		var source := _socket(&"furnace")
		_aim = source + Vector2(535 * _facing, 0)
		if action == &"furnace" and elapsed >= _pulse:
			_pulse += 0.4
			for hero in arena._party:
				if _valid(hero) and absf(hero.rig.position.y - rig.position.y) <= 53 \
						and is_finite(Sweep.spell_fraction(hero.rig, source - Vector2(_facing * 65, 0), _aim, 50, 0, 0, true)):
					_hurt(hero, 6)
	_state.aim = _aim
	effects.present(rig, _state)
