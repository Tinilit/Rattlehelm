extends Node
## Portal waves, patrols and reinforcements share the same rig pool.

signal impact(position: Vector2, attack: StringName)
signal terrain_changed
signal chasm_drop(origin: Vector2)
signal shield_broken(origin: Vector2)
signal breath_started(voice: AudioStreamPlayer, origin: Vector2)
signal knight_exhale(voice: AudioStreamPlayer2D, origin: Vector2)
signal swing(actor: EmberGuard, side: StringName, position: Vector2)
signal ground_impact(position: Vector2, fatal: bool, target: StringName)
signal player_hit(kind: StringName, direction: Vector2, amount: int, fatal: bool)
signal ally_hit(rig: EmberGuard, kind: StringName, direction: Vector2, amount: int, fatal: bool)
signal enemy_hit(target: StringName, kind: StringName, direction: Vector2, amount: int, fatal: bool)
signal damage_number(actor: EmberGuard, amount: int, critical: bool)
signal critical_kill(slot: int)
signal shattered(actor: EmberGuard, origin: Vector2)
signal feedback(kind: StringName, point: Vector2, direction: Vector2)
signal obstacle_hit(point: Vector2, direction: Vector2)

const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Damage := preload("res://actors/ember_guard/guard_damage_profile.gd")
const WalkableArea := preload("res://actors/ember_guard/guard_walkable_area.gd")
const Route := preload("res://game/autoplay_route.gd")
const Approach := preload("res://game/patrol_approach.gd")
const Grapple := preload("res://game/grapple.gd")
const DemonSkin := preload("res://actors/demon/demon_skin.gd")
const NightWard := preload("res://actors/undead/knights/night_ward.gd")
const Necroshield := preload("res://actors/undead/knights/necroshield.gd")
const LastBreath := preload("res://actors/undead/knights/last_breath.gd")
const Portal := preload("res://game/demon_portal.gd")
const Horde := preload("res://game/rift_horde.gd")
const Climb := preload("res://game/rift_climb.gd")
const Brute := preload("res://game/brute_ability.gd")
const Lord := preload("res://game/gate_lord.gd")
const Street := preload("res://game/depth_room.gd")
const Vitals := preload("res://game/enemy_vitals.gd")
const Magic := preload("res://game/summoner_magic.gd")
const HexFire := preload("res://game/hex_fire.gd")
const LichTactics := preload("res://game/lich_tactics.gd")
const LichMagic := preload("res://game/lich_magic.gd")
const Execution := preload("res://game/execution_remains.gd")
const Flame := preload("res://game/flame_stream.gd")
const Book := preload("res://game/spell_book.gd")
const Grenade := preload("res://game/grenade.gd")
const Combat := preload("res://game/combat_contact.gd")
const Guns := preload("res://actors/ember_guard/guard_firearms.gd")
const Sweep := preload("res://game/blade_sweep.gd")
const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const HALF_EXTENT := Vector2(14, 7)
const SOLID_HALF_EXTENT := Vector2(11, 6)
const CROWD_SPACING := Vector2(69, 32)
const TYPES := [&"fiend", &"imp", &"butcher", &"boss", &"summoner", &"brute", &"knight", &"lich_54"]
const FIEND := 0
const BUTCHER := 2
const BOSS := 3
const SUMMONER := 4
const BRUTE := 5
const KNIGHT := 6
const LICH := 7
const NECRO_IMPACT := 1.2
const KNIGHT_WARD_DURATION := 5.0
const KNIGHT_WARD_RECOVERY := 7.0
const LICH_GUARD_GAP := Street.LICH_GUARD_GAP
const RICOCHET_PLAYER_SCALE := 0.25
const UNDEAD_RECOVERY := 5.0
enum ImpactMode { NORMAL, KICK, FINISH, TITAN }
const TITAN_PUSH := 900.0
const GATE_LORDS := [&"kragmol", &"velzar", &"gornox"]
const ESCORTS := [BRUTE, BRUTE, BOSS, BRUTE, BRUTE]
const BURST_SIZE := 6 # Five swordsmen and their escort.
const BURST_INTERVAL := 10.0
const FINAL_ARRIVAL := 0.65
const GATE_ARMY := BURST_SIZE * len(ESCORTS) + 1
const SUMMON_LIMIT := 4
const SUMMON_RECOVERY := 0.85
const CAST_RANGE := 730.0
const SUMMONER_MANA := 100
const SUMMON_COST := 15
const PILLAR_COST := 12
const BLINK_COST := 20
const WARD_COST := 15
const SOUL_MANA := 25
const BLINK_RANGE := 145.0
const WARD_RANGE := 180.0
const RETREAT_RANGE := 260.0
const SAFE_RANGE := 340.0
const PILLAR_DAMAGE := 16
const PILLAR_RECOVERY := 0.45
const PREPARE_INTERVAL := 4
const ARC_CRIT_INTERVAL := 0.6
const BOSS_ATTACKS := [&"horizontal", &"heavy", &"reverse"]
# A fiend survives a full greatsword hit (48) or a close shotgun blast (49).
const BASE_HEALTH := 54
const HEALTH := [BASE_HEALTH, 40, 88, 0, 68, 280, BASE_HEALTH * 9, 68] # The Sovereign uses boss_health.
const PACE := [1.0, 1.23, 0.83, 1.08, 1.08, 1.06, 1.23, 1.0]
const RESISTANCE := [1.0, 1.15, 0.52, 0.21, 1.0, 0.32, 0.85, 1.0]
const MAX_TRANSFERS := 2
const HARD_IMPACT_SPEED := 168.0
const DAMAGE_SCALE := [0.80, 0.65, 1.0, 0.95, 0.0, 0.72, 0.80, 0.0]
const SPAWN_OFFSETS := [
	Vector2(-38, 30), Vector2(58, 10), Vector2(-84, 55), Vector2(38, 66),
	Vector2(-72, -10), Vector2(95, 42), Vector2(-4, 0), Vector2(-24, 63),
	Vector2(14, 33), Vector2(-109, 24), Vector2(102, -6), Vector2(82, 78),
]

@export_group("Demon portal")
@export var portal_position := Vector2(780, 504)
@export_range(0.1, 15.0, 0.05) var spawn_interval := 1.5
@export_range(1, 40, 1) var max_demons := 15
@export_range(10, 15, 1) var wave_min := 10
@export_range(10, 15, 1) var wave_max := 15
@export_flags("Fiend", "Imp", "Butcher") var demon_types := 7
@export_group("Demon difficulty")
@export_range(100, 2000, 10) var boss_health := 600
@export_range(0.25, 3.0, 0.05) var health_multiplier := 1.0
@export_range(0.25, 3.0, 0.05) var damage_multiplier := 1.0
@export_range(0.25, 2.0, 0.05) var pursuit_multiplier := 1.0
@export_range(0.0, 1.0, 0.01) var attack_recovery := 0.10
@export_range(0.0, 1.0, 0.01) var critical_chance := EmberGuard.BASE_CRIT
@export_range(0.3, 0.6, 0.01) var execution_duration := 0.45
@export_range(0.001, 0.11, 0.001) var execution_pause := 0.100
@export_range(0.25, 2.0, 0.05) var knockback_multiplier := 1.0


# The host owns combat for every player. Guest health is shared with the
# room controller so healing, disconnects and hit events see the same state.
class Hero:
	var id: int
	var rig: EmberGuard
	var motion: Motion
	var stats: Dictionary
	var health: int:
		get: return stats.health
		set(value): stats.health = value
	var previous: Vector2
	var velocity := Vector2.ZERO

	func _init(entry: Dictionary) -> void:
		stats = entry
		rig = entry.rig
		id = rig.get_instance_id()
		motion = entry.motion
		previous = rig.position


class Demon:
	var rig: EmberGuard
	var special: Brute
	var magic: Magic
	var hex: LichMagic
	var ward: NightWard
	var last_breath: LastBreath
	var shaft := PackedVector2Array()
	var arc_crit_delay := 0.0
	var execution: Execution
	var motion: Motion
	var solid_index := -1
	var painted_bounds := Rect2()
	var health := 0
	var health_max := 0
	# Zero HP removes a zombie from ordinary attacks, but not from the room.
	# While on the floor its motion controller owns the recovery clock.
	var downed_time := 0.0
	var mana := 0
	var mana_max := 0
	# Different players can have the same attack serial.
	var last_received: Dictionary[int, int] = {}
	var last_dealt: Dictionary[int, int] = {}
	var special_hits: Dictionary[int, bool] = {}
	var last_swing := -1
	var intent: StringName = &"idle"
	var kind := -1
	var skin: StringName
	var necro_sword := false
	var shield_hp := 0
	var fracture: Necroshield
	var climb: Climb
	var mirror := false
	var gate_lord: bool:
		get: return not mirror and skin in GATE_LORDS
	var formation := 0
	var approach: Approach
	var cooldown := 0.0
	var block_time := 0.0
	var block_cooldown := 0.0
	var antimagic_time := 0.0
	var antimagic_cooldown := 0.0
	var flash := 0.0
	var emerging := 0.0
	var pending_time := 0.0
	var last_paint_frame := -1
	var propelled := false
	var transfers_left := 0
	var damaging_push := false
	var repel := Vector2.ZERO
	var stun := 0.0
	var shocked := false
	var dispersed := true
	var prepared := false
	var summoned := false

	func alive() -> bool:
		return health > 0 or downed_time > 0.0

	func propel(transfers: int, harmful: bool) -> void:
		propelled = true
		transfers_left = transfers
		damaging_push = harmful


var _enemies: Array[Demon] = []
var _spares: Array[Demon] = []
var _last_prepare_frame := -PREPARE_INTERVAL
var _player: EmberGuard
var _player_motion: Motion
var _active := false
var _party: Array[Hero] = []
var _host: Hero
var _solid_heroes := 0
var _player_health := 100:
	get: return _host.health if _host != null else _player_health
	set(value):
		if _host != null:
			_host.health = value
		else:
			_player_health = value
var _portal: Portal
var _bounds: Rect2
var _portal_room := true
var _gate_lord_skin: StringName
var _lord: Lord
var _second_portal: bool:
	get: return not _gate_lord_skin.is_empty()
var _room_positions := PackedVector2Array()
var _room_slots := 0
var cemetery := false
var _vault := 0
var _vault_seed := 0
var _knight_posts := PackedInt32Array()
var _lich_post := -1
var props: LichMagic.Props
var hex_fire: HexFire
var _lich: LichTactics
var _with_elites := false
var _roster: Array[int] = []
var _vitals: Vitals
var _mages: Array[Demon] = []
var _pits: Array[Rect2] = []
var _rift := Horde.new()
var _rims: Array[Rect2] = []
var _crossing_floor: WalkableArea
var _execution_banks: WalkableArea
var _obstacles: Array[Rect2] = []
var _prop_bounds: Array[Rect2] = []
var _route := Route.new(HALF_EXTENT)
var _avoid: Array[Rect2] = []
var _floor: WalkableArea
var _floor_dirty := true
var _centers := PackedVector2Array()
var _next_spawn := 0.0
var _spawned := 0
var _total := 0
var _killed := 0
var _boss_index := -1
var _last_player_position: Vector2
var _cleared := false
# Victim index → owner. Several players can be mid-finisher at the same time.
var _reserved: Dictionary[int, Hero] = {}
var grapple := Grapple.new(self)
var _next_cut := &"head"
var _tick := 0


func setup(actor: EmberGuard, controller: Motion, bounds: Rect2, pits: Array[Rect2] = []) -> void:
	if _portal != null:
		return
	_player = actor
	_player_motion = controller
	_host = Hero.new({&"rig": actor, &"motion": controller, &"health": _player_health})
	_party.append(_host)
	_set_floor(bounds, pits)
	_portal = Portal.new()
	_portal.name = "DemonPortal"
	_portal.position = portal_position
	_portal.hide()
	get_parent().get_node(^"WatchCrypt").add_child(_portal)
	_vitals = Vitals.new()
	_vitals.name = "EnemyVitals"
	get_parent().add_child(_vitals)
	hex_fire = HexFire.new()
	get_parent().add_child(hex_fire)
	_lich = LichTactics.new()
	get_parent().add_child(_lich)


func set_allies(allies: Array) -> void:
	if _host == null:
		return
	var next: Array[Hero] = [_host]
	for entry: Dictionary in allies:
		if not is_instance_valid(entry.get(&"rig")) or entry.rig == _player:
			continue
		var member := _guest(entry)
		if member == null or member.motion != entry.motion:
			member = Hero.new(entry)
		else:
			member.stats = entry
		if not next.has(member):
			next.append(member)
	# A long-lived room may see many different guests in the same slot.
	for old in _party:
		if next.has(old):
			continue
		grapple.detach(old)
		# The strike already landed. Settle a departing player's victim
		# without rewarding a future player reusing the slot.
		var index = _reserved.find_key(old)
		if index != null:
			_finish_critical(index, true)
		for enemy in _enemies:
			enemy.last_received.erase(old.id)
			enemy.last_dealt.erase(old.id)
			enemy.special_hits.erase(old.id)
	_party = next
	_floor_dirty = true


func _guest(entry: Dictionary) -> Hero:
	if not is_instance_valid(entry.get(&"rig")):
		return null
	for member in _party:
		if member != _host and member.rig == entry.rig:
			return member
	return null


func _party_alive() -> bool:
	for hero in _party:
		if hero.health > 0:
			return true
	return false


func _nearest_hero(point: Vector2) -> Hero:
	if _party.size() == 1:
		return _host
	var nearest := _host
	var best := INF
	for hero in _party:
		if hero.health <= 0 or hero.motion.descent.active:
			continue
		var distance := ((hero.rig.position - point) / WalkableArea.GROUND_PROJECTION).length_squared()
		if distance < best:
			nearest = hero
			best = distance
	return nearest


# The scrolling camera does not move the floor. All layout and trap geometry
# is in the actors' shared parent space, including when the scene is translated.
func start_room(bounds: Rect2, positions: PackedVector2Array, pits: Array[Rect2] = [],
		with_elites := false, street: Street = null) -> void:
	_portal_room = false
	_gate_lord_skin = &""
	if street != null:
		cemetery = street.cemetery
	_vault = street.number if cemetery and street != null else 0
	_lich_post = 2 if street != null and street.has_lich and positions.size() >= 3 else -1
	_knight_posts.clear()
	if _vault > 0 and street.knight_count > 0:
		_vault_seed = street.room_seed
		if _lich_post >= 0:
			_knight_posts.append(0)
		_knight_posts.append(1)
		if street.knight_count > 1 and _lich_post < 0:
			_knight_posts.append(5)
	_with_elites = with_elites and not cemetery
	_roster.clear()
	if not cemetery and street != null and street.number > Street.PORTAL_STREET:
		_build_patrol(street)
	_room_positions = positions.duplicate()
	_rift.select(street, pits)
	_set_floor(bounds, pits)
	reset()


func start_portal_room(bounds: Rect2, pits: Array[Rect2] = [], second := false, room_seed := 0) -> void:
	_portal_room = true
	cemetery = false
	_vault = 0
	_lich_post = -1
	_knight_posts.clear()
	# The same run always meets the same lord, including after a restart.
	_gate_lord_skin = GATE_LORDS[posmod(room_seed, GATE_LORDS.size())] if second else &""
	_with_elites = false
	_roster.clear()
	_room_positions.clear()
	_rift.select(null, pits)
	_set_floor(bounds, pits)
	reset()


func _set_floor(bounds: Rect2, pits: Array[Rect2]) -> void:
	_bounds = bounds
	_floor = WalkableArea.new(bounds, [], HALF_EXTENT)
	_pits = pits.duplicate()
	_avoid.assign(_obstacles)
	_avoid.append_array(_pits)
	_execution_banks = null if pits.is_empty() else WalkableArea.new(bounds, pits, HALF_EXTENT)
	_crossing_floor = null if pits.is_empty() else WalkableArea.new(bounds, _obstacles, HALF_EXTENT)
	_rims.clear()
	for pit in pits:
		_rims.append(pit.grow(18.0))


func set_obstacles(boxes: Array[Rect2]) -> void:
	_obstacles = boxes.duplicate()
	if _crossing_floor != null:
		_crossing_floor.set_solid_footprints(_obstacles)
	_avoid.assign(_obstacles)
	_avoid.append_array(_pits)
	for enemy in _enemies:
		enemy.approach.route_until = 0
	_prop_bounds.clear()
	for box in boxes:
		_prop_bounds.append(Rect2(box.position - HALF_EXTENT, box.size + HALF_EXTENT * 2.0))
	_floor_dirty = true


func reset() -> void:
	grapple.clear()
	_retire_lord()
	_clear_magic()
	if _vitals != null:
		_vitals.update_vitals([])
	_room_slots = 0
	_clear_finishers()
	_spawned = 0
	_total = _room_positions.size()
	if _portal_room:
		_total = GATE_ARMY if _second_portal else randi_range(mini(wave_min, wave_max), maxi(wave_min, wave_max))
	_killed = 0
	_boss_index = -1
	_last_player_position = _player.position if _player != null else Vector2.ZERO
	_cleared = false
	_tick = 0
	_next_spawn = 0.0
	for enemy in _enemies:
		enemy.health = 0
		_disperse(enemy)
	if _portal != null:
		_portal.reset()
		_portal.visible = _active and _portal_room
	_rift.restore(self)
	_rift.hide()
	if _active:
		if _portal_room:
			_try_spawn()
		else:
			_place_patrol()
			if not _rift.rows.is_empty():
				_rift.reset(get_parent().get_node(^"WatchCrypt"))
				_total += _rift.count
				_cleared = false


func set_active(active: bool, player_health: int) -> void:
	_player_health = player_health
	if active == _active:
		return
	_active = active
	if active and not _cleared:
		reset()
	elif _portal != null:
		# The ruin survives a trip back to the Yard. Only restart repairs it.
		_portal.visible = active and _portal_room
		if not active:
			_rift.hide()
			grapple.clear()
			_retire_lord()
			_clear_magic()
			_vitals.update_vitals([])
			_clear_finishers()
			for enemy in _enemies:
				enemy.health = 0
				_disperse(enemy)


func update_player_health(health: int) -> void:
	_player_health = health
	if health <= 0 and not _party_alive():
		_clear_magic()
		_cancel_brutes()


func _acquire_slot() -> int:
	# Lifetime summon counts can grow without increasing the rig budget.
	var capacity := max_demons if _portal_room else _room_positions.size() + SUMMON_LIMIT
	if not _rift.rows.is_empty():
		capacity = _room_positions.size() + _rift.capacity()
	if _second_portal:
		capacity = GATE_ARMY + 2 # Velzar's mirrors are outside the portal count.
	var pool_size := mini(_enemies.size(), capacity)
	for i in pool_size:
		if _enemies[i].dispersed:
			return i
	# At capacity the portal can reclaim an ordinary death pose, but a
	# finisher owns its rig through the last second on the ground.
	if _enemies.size() >= capacity or _killed == _total:
		for i in pool_size:
			if not _enemies[i].alive() and _enemies[i].execution == null and _enemies[i].last_breath == null \
					and _enemies[i].climb == null and not _enemies[i].motion.descent.active:
				return i
		return -1
	var index := _enemies.size()
	if _spares.is_empty():
		_enemies.append(_new_slot(index))
	else:
		_enemies.append(_spares.pop_front())
	return index


func _new_slot(index: int) -> Demon:
	var enemy := Demon.new()
	enemy.rig = GUARD.instantiate() as EmberGuard
	enemy.rig.name = "Demon%d" % (index + 1)
	enemy.rig.hide()
	enemy.rig.show_ground_shadow = true
	get_parent().add_child(enemy.rig)
	enemy.motion = Motion.new(enemy.rig, &"combat", false)
	enemy.motion.preserve_two_handed_patterns = true
	enemy.motion.simulation_step = 1.0 / 30.0
	enemy.motion.defer_paint = true
	enemy.motion.strike_sampled.connect(_enemy_strike.bind(index))
	enemy.motion.ground_impact.connect(_enemy_landed.bind(index))
	return enemy


# Spread expensive scene instantiation over quiet render frames. A spare is
# not yet an encounter slot: no tick, collision, signal or snapshot entry.
func prepare_slots(target: int) -> void:
	var frame := Engine.get_process_frames()
	if frame - _last_prepare_frame < PREPARE_INTERVAL:
		return
	_last_prepare_frame = frame
	var index := _enemies.size() + _spares.size()
	# The rig and its equipment each have an expensive setup pass. Keep
	# them on different frames, with synchronous fallback on early entry.
	if not _spares.is_empty() and not _spares.back().prepared:
		var kinds := _demon_kinds()
		if not kinds.is_empty():
			var ordinal := _spawned if _active and _portal_room and not _cleared else index - 1
			var kind := kinds[ordinal % kinds.size()]
			if _active and _second_portal and not _cleared:
				# Spare rigs enter in queue order. Stage the escort with its own weapon.
				ordinal = mini(_spawned + _spares.size() - 1, GATE_ARMY - 1)
				kind = _burst_kind(ordinal, kinds)
			_prepare_pose(_spares.back(), kind, -1, ordinal)
	elif index < target and demon_types != 0:
		if _active and _portal_room and not _second_portal and not _cleared:
			for enemy in _enemies:
				if enemy.dispersed:
					return  # The portal will reuse this slot before it needs another rig.
		_spares.append(_new_slot(index))
	elif _cleared:
		# Between rooms also reset at most one retired rig per interval.
		# Never truncate death poses or re-equip the defeated guardian.
		for i in mini(target, _enemies.size()):
			var enemy := _enemies[i]
			if enemy.dispersed and not enemy.prepared and i != _boss_index:
				_prepare_pose(enemy, enemy.kind, -1, enemy.formation)
				break


func _demon_kinds() -> Array[int]:
	var kinds: Array[int] = []
	for i in BOSS:
		if demon_types & (1 << i):
			kinds.append(i)
	return kinds


func _build_patrol(street: Street) -> void:
	var kinds := _demon_kinds()
	if kinds.is_empty():
		return
	var guards := street.patrol_size - street.brute_count - street.summoner_count - street.boss_count
	# Interleave the ranks so the extra bosses don't all start on top of one another.
	for i in maxi(street.brute_count, guards):
		if i < guards:
			_roster.append(kinds[i % kinds.size()])
		if i < street.summoner_count:
			_roster.append(SUMMONER)
		if i < street.brute_count:
			_roster.append(BRUTE)
		if i < street.boss_count:
			_roster.append(BOSS)


func _place_patrol() -> void:
	_next_spawn = INF
	var kinds := _demon_kinds()
	var area := WalkableArea.new(_bounds, _obstacles, HALF_EXTENT)
	for point in _room_positions:
		if kinds.is_empty() or not area.contains(point) or _inside_any(point, _pits):
			continue
		var kind := kinds[_spawned % kinds.size()]
		if _spawned in _knight_posts:
			kind = KNIGHT
		elif _spawned == _lich_post:
			kind = LICH
		elif not _roster.is_empty():
			kind = _roster[_spawned]
		elif _with_elites:
			if _spawned == 1:
				kind = SUMMONER
			elif _spawned == 4:  # Only street patrols have a fifth sentry.
				kind = BRUTE
		if _spawn(point, kind) >= 0:
			_spawned += 1
	# Invalid layout points must never leave an unreachable objective.
	_total = _spawned if _roster.is_empty() or _spawned == 0 else _roster.size()
	_cleared = _total == 0
	if _total > _spawned:
		_next_spawn = 0.35


func _refill_patrol() -> void:
	_next_spawn = 0.35
	if living_count() >= _room_positions.size():
		return
	# A summon increments both counters, so it cannot consume a future elite.
	var next := _roster.size() - (_total - _spawned)
	var floor_area := WalkableArea.new(_bounds, _obstacles, HALF_EXTENT)
	for i in _room_positions.size():
		var point := _room_positions[-1 - i]
		if not floor_area.contains(point) or _occupied(point) or _inside_any(point, _pits):
			continue
		if _nearest_hero(point).rig.position.distance_to(point) < 200:
			continue
		if _spawn(point, _roster[next]) >= 0:
			_spawned += 1
			feedback.emit(&"spawn", get_parent().to_global(point), Vector2.UP)
		return


# Search two rows at the threshold first. If players or earlier waves camp
# the portal, fan out into the surrounding lanes without stacking bodies.
func _burst_site(area: WalkableArea) -> Vector2:
	for column in 13:
		var dx := ((column + 1) >> 1) * (1 if column % 2 else -1) * 64
		for lane in [12, 48, 84, 120]:
			if column < 3 and lane > 48:
				continue
			var point := portal_position + Vector2(dx, lane)
			if area.contains(point) and not _occupied(point) and not _inside_any(point, _pits):
				return point
	return Vector2.INF


func _burst_kind(ordinal: int, kinds: Array[int]) -> int:
	if ordinal == GATE_ARMY - 1:
		return BOSS
	if (ordinal + 1) % BURST_SIZE == 0:
		return ESCORTS[ordinal / BURST_SIZE]
	return kinds[ordinal % kinds.size()]


func _spawn_burst() -> void:
	var wave := _spawned / BURST_SIZE
	var final := wave == ESCORTS.size()
	var end := mini((wave + 1) * BURST_SIZE, GATE_ARMY)
	var area := WalkableArea.new(_bounds, _obstacles, HALF_EXTENT)
	var kinds := _demon_kinds()
	var arrival := Vector2.ZERO
	while _spawned < end and not kinds.is_empty():
		var point := _burst_site(area)
		if not point.is_finite():
			break
		var slot := _spawn(point, _burst_kind(_spawned, kinds))
		if slot < 0:
			break
		if final:
			_boss_index = slot
		_spawned += 1
		arrival = _enemies[slot].rig.global_position
	if not arrival.is_zero_approx():
		_portal.burst(arrival)
		feedback.emit(&"spawn", arrival, Vector2.UP)
	if _spawned < end:
		_next_spawn = 0.10 # Resume this group without duplicating its first arrivals.
	elif final:
		_next_spawn = INF
	else:
		_next_spawn += FINAL_ARRIVAL if wave == ESCORTS.size() - 1 else BURST_INTERVAL


func _try_spawn() -> void:
	if _second_portal:
		_spawn_burst()
		return
	var boss := _killed == _total
	if _boss_index >= 0 or (_spawned >= _total and not boss):
		_next_spawn = INF
		return
	# Retry a congested portal without advancing the wave.
	_next_spawn = 0.10
	if living_count() >= max_demons:
		return
	var kinds := _demon_kinds()
	if not boss and kinds.is_empty():
		return
	var floor_area := WalkableArea.new(_bounds, _obstacles, HALF_EXTENT)
	for attempt in SPAWN_OFFSETS.size() + int(boss):
		var offset: Vector2 = SPAWN_OFFSETS[(_spawned + attempt) % SPAWN_OFFSETS.size()]
		if boss and attempt == 0:
			offset = Vector2(0, 42)
		var point := portal_position + offset
		if not floor_area.contains(point) or _occupied(point) or _inside_any(point, _pits):
			continue
		var kind := BOSS if boss else kinds[_spawned % kinds.size()]
		var slot := _spawn(point, kind)
		if slot < 0:
			return
		if boss:
			_boss_index = slot
			_last_player_position = _player.position
			_next_spawn = INF
		else:
			_spawned += 1
			_next_spawn = spawn_interval if _spawned < _total else INF
		var world_point := _enemies[slot].rig.global_position
		_portal.burst(world_point)
		feedback.emit(&"spawn", world_point, Vector2.UP)
		return


func _prepare_pose(enemy: Demon, kind: int, facing: int, ordinal: int) -> bool:
	# Pick by spawn order so recycling a pool slot never locks it to one costume.
	var skin: StringName = &"smith" if kind == FIEND and ordinal % 2 == 1 else TYPES[kind]
	var necro := false
	if kind == KNIGHT:
		var post := _knight_posts.find(ordinal)
		skin = DemonSkin.KNIGHTS[posmod(_vault - 1 + post, DemonSkin.KNIGHTS.size())]
		# A room retains the same weapons when the party comes back from the guild.
		necro = hash(Vector2i(_vault_seed, ordinal)) % 4 == 0
	elif cemetery and kind != LICH:
		# Rotate all five shamblers around reserved knight and lich posts.
		var rank := ordinal - int(_lich_post >= 0 and ordinal > _lich_post)
		for post in _knight_posts:
			if post < ordinal:
				rank -= 1
		skin = DemonSkin.UNDEAD[posmod(_vault - 1 + rank, DemonSkin.UNDEAD.size())]
	elif _second_portal and kind == BOSS and ordinal == GATE_ARMY - 1:
		skin = _gate_lord_skin
	var carry_shield := kind == KNIGHT or (not cemetery and kind < BOSS and ordinal % 4 == 2)
	if enemy.prepared and enemy.skin == skin and enemy.kind == kind and enemy.necro_sword == necro \
			and enemy.motion.facing() == facing and enemy.rig.has_shield() == carry_shield:
		return true
	if enemy.hex != null and kind != LICH:
		# A fresh patrol can reclaim a caster's pool slot before the last
		# impact has faded. Never leave its spell attached to a new occupant.
		enemy.hex.clear()
		enemy.hex.queue_free()
		enemy.hex = null
	if enemy.skin != skin:
		if not DemonSkin.apply(enemy.rig, skin):
			push_error("Unable to equip demon variant %s." % skin)
			return false
		enemy.skin = skin
	enemy.kind = kind
	enemy.necro_sword = necro
	# A pooled swordsman can rotate between patrol and shield duty.
	if carry_shield != enemy.rig.has_shield():
		if not enemy.rig.equip_hand(&"near", &"oak_buckler" if carry_shield else &"falchion") \
				or not enemy.rig.equip_hand(&"far", &"falchion" if carry_shield else &""):
			return false
	if kind == KNIGHT:
		DemonSkin.knight_weapon(enemy.rig, necro)
		if enemy.ward == null:
			enemy.ward = NightWard.new()
			enemy.rig.add_child(enemy.ward)
	elif enemy.ward != null:
		enemy.ward.hide()
	enemy.motion.reset(facing)
	enemy.prepared = true
	return true


func _spawn_mirror(point: Vector2, health: int) -> void:
	var slot := _spawn(point, BOSS, true, true)
	if slot >= 0:
		var copy := _enemies[slot]
		copy.health_max = health
		copy.health = health
		_floor_dirty = true
		feedback.emit(&"spawn", point, Vector2.UP)


func _retire_lord() -> void:
	if _lord != null:
		_lord.retire()
		_lord = null


func _spawn(point: Vector2, kind: int, summoned := false, mirror := false) -> int:
	var boss := kind == BOSS
	var slot := _acquire_slot()
	if slot < 0:
		return -1
	var enemy := _enemies[slot]
	enemy.motion.descent.restore(enemy.rig)
	enemy.rig.position = point
	enemy.mirror = mirror
	var ordinal := GATE_ARMY - 1 if mirror else _spawned
	if not _prepare_pose(enemy, kind, -1 if _nearest_hero(point).rig.position.x < point.x else 1, ordinal):
		return -1
	enemy.prepared = false
	enemy.shaft.clear()
	if kind in [BOSS, BRUTE]:
		if enemy.special == null:
			enemy.special = Brute.new()
			enemy.special.breath_started.connect(breath_started.emit)
			get_parent().add_child(enemy.special)
		enemy.special.reset(enemy.rig)
	_room_slots = maxi(_room_slots, slot + 1)
	enemy.summoned = summoned
	enemy.painted_bounds = Rect2()
	enemy.arc_crit_delay = 0.0
	enemy.motion.movement_multiplier = (enemy.rig.undead.fit.pace if enemy.rig.is_undead() else PACE[kind]) * pursuit_multiplier
	enemy.rig.reset_physics_interpolation()
	var base_health: int = boss_health if boss else HEALTH[kind]
	if enemy.gate_lord:
		base_health = Lord.health(enemy.skin, _party.size())
		_lord = Lord.new(self, enemy)
	enemy.health_max = maxi(1, roundi(base_health * health_multiplier))
	enemy.health = enemy.health_max
	enemy.downed_time = 0.0
	enemy.mana_max = SUMMONER_MANA if kind in [SUMMONER, LICH] else 0
	enemy.mana = enemy.mana_max
	if kind == LICH:
		if enemy.hex == null:
			enemy.hex = LichMagic.new()
			get_parent().add_child(enemy.hex)
		else:
			enemy.hex.clear()
		enemy.rig.undead.cast_weight = 0.0
	elif kind == SUMMONER:
		_mages.append(enemy)
		if enemy.magic == null:
			enemy.magic = Magic.new()
			get_parent().add_child(enemy.magic)
			get_parent().get_node(^"WatchCrypt").add_child(enemy.magic.circle)
	enemy.formation = _spawned
	enemy.approach = Approach.new()
	enemy.last_received.clear()
	enemy.last_dealt.clear()
	enemy.special_hits.clear()
	enemy.last_swing = -1
	enemy.cooldown = 0.0
	enemy.block_time = 0.0
	enemy.block_cooldown = 0.0
	enemy.shield_hp = Necroshield.DURABILITY if kind == KNIGHT else 0
	if kind == KNIGHT:
		_end_knight_stance(enemy)
	enemy.flash = 0.0
	enemy.propelled = false
	enemy.transfers_left = 0
	enemy.damaging_push = false
	enemy.repel = Vector2.ZERO
	enemy.stun = 0.0
	enemy.shocked = false
	enemy.intent = &"approach"
	enemy.dispersed = false
	enemy.emerging = 0.18 if _portal_room or summoned else 0.0
	enemy.pending_time = 0.0
	enemy.last_paint_frame = -1
	enemy.rig.modulate = Color(1.8, 0.65, 0.45, 0.55) if enemy.emerging > 0 else Color.WHITE
	enemy.rig.show()
	return slot


func _occupied(point: Vector2) -> bool:
	var spacing := Vector2(58, 26)
	for hero in _party:
		if hero.health > 0 and ((hero.rig.position - point) / spacing).length_squared() < 1.0:
			return true
	for enemy in _enemies:
		if (enemy.health > 0 or enemy.climb != null) and ((enemy.rig.position - point) / spacing).length_squared() < 1.0:
			return true
	return false


# Build the floor once per tick. Preserve sequential movement by replacing
# each actor's recorded position as soon as its own move has resolved.
func _prepare_floor() -> int:
	var solids: Array[Rect2] = []
	_centers.clear()
	for enemy in _enemies:
		enemy.solid_index = -1
		if enemy.health <= 0 or enemy.motion.combat_state() == &"carried":
			continue
		enemy.solid_index = _centers.size()
		var center := enemy.rig.position
		_centers.append(center)
		solids.append(Rect2(center - SOLID_HALF_EXTENT, SOLID_HALF_EXTENT * 2.0))
	solids.append_array(_obstacles)
	_solid_heroes = 0
	for hero in _party:
		if hero.health > 0 and not hero.motion.is_dashing() and not hero.motion.descent.active:
			solids.append(Rect2(hero.rig.position - SOLID_HALF_EXTENT, SOLID_HALF_EXTENT * 2.0))
			_solid_heroes += 1
	_floor.set_solid_footprints(solids)
	_floor_dirty = false
	return _centers.size()


# Renewal interrupts even a committed boss move, without a damage roll.
# The stun outlasts wall rebounds and applies to enemies already getting up.
func repel_enemies(origin: Vector2, radius: float) -> void:
	if not _active or radius <= 0 or not origin.is_finite():
		return
	var profile := Damage.preset(&"ground_knockback")
	profile.knockback_velocity = 660.0
	profile.hitstop_duration = 0.025
	profile.hitstun = Book.RENEWAL_STUN - profile.hitstop_duration
	profile.interrupt_priority = 3
	for index in _enemies.size():
		var enemy := _enemies[index]
		var offset := enemy.rig.position - origin
		if enemy.health <= 0 or _reserved.has(index) or offset.length_squared() > radius * radius:
			continue
		if knight_antimagic(index) or (enemy.gate_lord and not _lord.action.is_empty()):
			continue
		var direction := offset.normalized() if not offset.is_zero_approx() else Vector2(-enemy.motion.facing(), 0)
		enemy.stun = Book.RENEWAL_STUN
		enemy.shocked = false
		enemy.block_time = 0.0
		enemy.motion.set_blocking(false)
		if enemy.kind == SUMMONER:
			enemy.magic.cancel_ritual()
		if enemy.special != null:
			enemy.special.cancel(enemy.rig)
		if enemy.motion.receive_hit(profile, direction):
			enemy.propel(MAX_TRANSFERS, false)
			enemy.repel = Vector2.ZERO
		else:
			enemy.repel = direction * profile.knockback_velocity
		enemy.pending_time = 0.0
		enemy.painted_bounds = Rect2()


func _advance_rift(delta: float) -> void:
	if _rift.advance(delta, _party):
		var edge := _rift.choose_edge(_occupied)
		var lip := Vector2(edge.x, edge.y)
		var landing := lip + Vector2(edge.z * Horde.STEP_OUT, 0)
		var index := _spawn(landing, FIEND)
		if index < 0:
			return
		_rift.release()
		_spawned += 1
		var enemy := _enemies[index]
		# A climber is visible but has no collision or target until it
		# reaches the paving. Its reserved slot still counts toward the wave.
		enemy.health = 0
		enemy.intent = &"climb"
		enemy.motion.reset(int(edge.z))
		enemy.climb = Climb.new()
		enemy.climb.start(enemy.rig, lip, landing, _rift.rows)
	elif _rift.released < _rift.count:
		prepare_slots(mini(_room_positions.size() + _rift.capacity(), _spawned + 2))


func tick(delta: float) -> void:
	if not _active or delta <= 0.0:
		return
	grapple.advance(delta)
	if not _rift.rows.is_empty():
		_advance_rift(delta)
	if _portal_room:
		_portal.advance(delta)
		_next_spawn -= delta
		if _next_spawn < 0.00001:
			_try_spawn()
		elif _second_portal:
			if _spawned < _total and _next_spawn > 0.15:
				# Warm the next group over several frames, reusing retired slots first.
				prepare_slots(mini(GATE_ARMY, living_count() + BURST_SIZE + 1))
		elif (_spawned < _total and _next_spawn > 0.15 and _next_spawn < 0.75 * spawn_interval
				and (_spares.is_empty() or not _spares.back().prepared)):
			# Prepare only one spare ahead, well away from the portal's burst.
			prepare_slots(mini(_enemies.size() + 1, max_demons))
	elif _spawned < _total and not _roster.is_empty():
		_next_spawn -= delta
		if _next_spawn <= 0:
			_refill_patrol()
	if not _cleared:
		for hero in _party:
			var last := _last_player_position if hero == _host else hero.previous
			hero.velocity = ((hero.rig.position - last) / delta).limit_length(240.0)
			hero.previous = hero.rig.position
		_last_player_position = _player.position
	for mage in _mages:
		var harvested := mage.magic.advance(delta)
		mage.mana = mini(mage.mana_max, mage.mana + harvested * SOUL_MANA)
	var count := _prepare_floor()
	_tick += 1
	var frame := Engine.get_process_frames() if Engine.is_in_physics_frame() else _tick
	for index in _enemies.size():
		var enemy := _enemies[index]
		enemy.painted_bounds = Rect2()
		if enemy.dispersed or _reserved.has(index):
			continue
		if enemy.climb != null:
			if enemy.climb.advance(delta):
				enemy.climb = null
				enemy.health = enemy.health_max
				enemy.intent = &"approach"
				_rift.landed += 1
				_floor_dirty = true
			continue
		if enemy.fracture != null and enemy.shield_hp == 0 and enemy.fracture.advance(delta):
			enemy.fracture.free()
			enemy.fracture = null
		if enemy.motion.descent.active:
			if enemy.motion.descent.advance(enemy.rig, delta):
				_disperse(enemy)
			continue
		enemy.arc_crit_delay = maxf(0.0, enemy.arc_crit_delay - delta)
		var action := enemy.motion.combat_state()
		var target := _nearest_hero(enemy.rig.position)
		var distance := enemy.rig.position.distance_to(target.rig.position)
		if enemy.kind == LICH:
			_advance_lich(enemy, delta, action)
		if enemy.kind == KNIGHT and enemy.health > 0:
			# Kiting past the cast range cannot shorten a ward already in effect.
			var engaged := target.health > 0 and (distance <= CAST_RANGE or enemy.antimagic_time > 0.0)
			_advance_knight_stance(enemy, delta, action, engaged)
			enemy.ward.present(enemy.rig, enemy.antimagic_time)
		if action == &"carried":
			continue
		if action == &"dead" and enemy.execution != null:
			if enemy.execution.advance(delta, true):
				_disperse(enemy)
			continue
		# Keep the movement and attack clocks independent of the paint budget.
		# Spread IK over ticks and avoid rebuilding an unseen intermediate
		# skeleton when the browser runs multiple ticks for one video frame.
		enemy.pending_time += delta
		var stride := 1 if count < 8 else (3 if count >= 14 and distance > 115.0 else 2)
		var paint := (_tick + index) % stride == stride - 1 and frame != enemy.last_paint_frame
		if enemy.kind not in [BRUTE, BOSS] and count >= 8 and (_tick + index) % 2 == 0 and enemy.pending_time < 1.0 / 30.0 \
				and distance > 90.0 and action in [&"walk", &"run"]:
			if paint:
				enemy.motion.flush_paint()
				enemy.last_paint_frame = frame
			continue
		var step := enemy.pending_time
		enemy.pending_time = 0.0
		if enemy.gate_lord:
			_lord.advance(step, target, action in [&"idle", &"walk", &"run"])
			if enemy.health <= 0:
				_lord.present()
				enemy.rig.modulate = _lord.tint()
				if _lord.elapsed >= Lord.DEATH_TIME:
					_disperse(enemy)
					_retire_lord()
				continue
			step *= _lord.speed()
		if _floor_dirty:
			_prepare_floor()
		var movement := _intent(enemy, step, action, target)
		var body := enemy.solid_index
		if body >= 0:
			_floor.update_footprint(body)
		# The Sovereign's spinning pass goes through heroes but not walls or props.
		if enemy.kind == BOSS and enemy.special.spin_charge():
			for slot in _solid_heroes:
				_floor.update_footprint(-1 - slot)
		var running := enemy.kind == KNIGHT or enemy.intent in [&"flank", &"flee", Brute.RUSH, Brute.SPIN] \
			or distance > (64 if enemy.kind in [BOSS, BRUTE] else 115)
		if enemy.rig.is_undead():
			running = enemy.kind == LICH and enemy.intent == &"flee"
		elif enemy.gate_lord and not _lord.action.is_empty():
			running = _lord.action == &"rush"
		var impulse := enemy.motion.plane_knockback_velocity() if enemy.propelled else Vector2.ZERO
		var origin := enemy.rig.position
		if enemy.health > 0 and not enemy.repel.is_zero_approx():
			var decay := exp(-6.4 * step)
			enemy.rig.position = _floor.move(origin, enemy.repel * (1.0 - decay) / 6.4)
			enemy.repel *= decay
			if enemy.repel.length() < 18.0:
				enemy.repel = Vector2.ZERO
		# Jumping bodies pass above a crowded bank, never through a prop.
		# A throw, knockback or stun still uses the ordinary combat floor.
		var crossing := cemetery and _crossing_floor != null and enemy.motion.is_jumping()
		var walking := cemetery and not _pits.is_empty() and action in [&"idle", &"walk", &"run"] \
			and enemy.health > 0 and enemy.repel.is_zero_approx() and not enemy.propelled
		enemy.motion.advance_2d(step, movement, running, _crossing_floor if crossing else _floor)
		if walking and not crossing and _inside_any(enemy.rig.position, _pits) and not _inside_any(origin, _pits):
			# Local crowd separation cannot push the next walker into the
			# gap while it waits to jump. Enemy impacts still can.
			enemy.rig.position = origin
			enemy.approach.route_until = 0
		if enemy.execution != null and _execution_banks != null:
			# A fatal impulse must not turn a finisher into an instant pit cleanup.
			enemy.rig.position = _execution_banks.move(origin, enemy.rig.position - origin)
		if enemy.gate_lord:
			_lord.present()
		elif enemy.special != null and not enemy.special.kind.is_empty():
			enemy.motion.flush_paint(enemy.special.pose)
			_special_contacts(enemy, origin)
		elif paint or enemy.execution != null or enemy.last_breath != null:
			enemy.motion.flush_paint()
			enemy.last_paint_frame = frame
		if body >= 0:
			var center := enemy.rig.position
			_centers[body] = center
			_floor.update_footprint(body, Rect2(center - SOLID_HALF_EXTENT, SOLID_HALF_EXTENT * 2.0))
		var state := enemy.motion.combat_state()
		if enemy.downed_time > 0.0:
			if enemy.motion.is_prone():
				enemy.downed_time = enemy.motion.time_until_get_up()
			elif state == &"get_up":
				enemy.health = enemy.health_max
				enemy.downed_time = 0.0
				enemy.intent = &"rising"
				_floor_dirty = true
		if not _pits.is_empty() and enemy.motion.visual_height() <= 0.0 and _enemy_fell(index):
			continue
		if enemy.propelled:
			_check_collision(index, impulse)
		if enemy.execution != null:
			enemy.execution.advance(step, false)
		elif enemy.health == 0 and state == &"dead":
			_disperse(enemy)
			continue
		enemy.flash = maxf(enemy.flash - step, 0.0)
		enemy.emerging = maxf(enemy.emerging - step, 0.0)
		var tint := Color.WHITE.lerp(Color(1.8, 0.65, 0.45, 0.55), enemy.emerging / 0.18)
		if enemy.kind == KNIGHT and enemy.antimagic_time > 0.0:
			tint *= Color(1.18, 1.06, 1.49)
		if enemy.gate_lord or (enemy.mirror and _lord != null and _lord.rage):
			tint *= _lord.tint()
		if enemy.stun > 0.0 and enemy.health > 0:
			var color := Color(0.56, 1.14, 1.85) if enemy.shocked else Color(0.56, 1.4, 0.84)
			tint = tint.lerp(color, minf(1.0, enemy.stun * 4.0))
		enemy.rig.modulate = tint.lerp(Color(3.0, 1.7, 1.3), enemy.flash / 0.095)
		if enemy.last_breath != null:
			var heart := grapple.heart_point(enemy)
			if enemy.last_breath.advance(step, heart):
				knight_exhale.emit(enemy.last_breath.voice, heart)
			enemy.rig.modulate.a = enemy.last_breath.opacity()
	# Wait for all movement and secondary impacts before claiming a spawn
	# point or reusing a slot from the current floor simulation.
	for mage in _mages:
		if not mage.magic.cast.is_empty():
			_advance_ritual(mage)
			if _mages.is_empty(): # A pillar can defeat the last hero.
				break
		mage.magic.present(mage.rig)
	_lich.release(self)
	hex_fire.advance(delta, self)
	_vitals.update_vitals(_enemies, _lord.boss if _lord != null else null)


func _clear_magic() -> void:
	if hex_fire != null:
		hex_fire.clear()
		_lich.reset()
	for mage in _mages:
		mage.magic.cancel()
	_mages.clear()
	for enemy in _enemies:
		if enemy.kind == KNIGHT:
			_end_knight_stance(enemy)
		if enemy.hex != null:
			enemy.hex.clear()
			enemy.rig.undead.cast_weight = 0.0


func _advance_lich(enemy: Demon, delta: float, action: StringName) -> void:
	if enemy.health <= 0 or enemy.stun > 0 or action not in [&"idle", &"walk", &"run"]:
		enemy.hex.interrupt(enemy.rig)
		_lich.interrupt()
	elif enemy.hex.elapsed == 0.0:
		enemy.rig.undead.cast_weight = move_toward(enemy.rig.undead.cast_weight, 0.0, delta / 0.3)
	enemy.hex.advance(delta, _party, props, hex_fire, self)


func _retire_mage(enemy: Demon) -> void:
	enemy.magic.cancel()
	_mages.erase(enemy)


func _harvest(enemy: Demon) -> void:
	# One soul, one recipient, even when several staffs are in range.
	var nearest: Demon
	var distance := INF
	for mage in _mages:
		var current := mage.rig.position.distance_squared_to(enemy.rig.position)
		if current < distance:
			distance = current
			nearest = mage
	if nearest != null:
		var chest := enemy.rig.get_part(&"torso")
		nearest.magic.harvest(chest.to_global(chest.get_rect().get_center()))


func _ward_blocks(enemy: Demon, source: EmberGuard) -> bool:
	if enemy.stun > 0.0 or source.position.distance_to(enemy.rig.position) < WARD_RANGE:
		return false
	if enemy.magic.ward_active():
		return true
	if enemy.mana < WARD_COST or enemy.motion.combat_state() not in [&"idle", &"walk", &"run", &"summon"]:
		return false
	if not enemy.magic.raise_ward():
		return false
	# Charge once per barrier, before the first pellet or lightning pulse rolls a critical.
	enemy.mana -= WARD_COST
	enemy.magic.present(enemy.rig)
	feedback.emit(&"lightning", enemy.rig.global_position + Vector2.UP * 95, Vector2.UP)
	return true


func _summoner_intent(enemy: Demon, delta: float, action: StringName, target: Hero) -> Vector2:
	var offset := enemy.rig.position - target.rig.position
	var distance := (offset / WalkableArea.GROUND_PROJECTION).length()
	if enemy.magic.retreat_side == 0 and distance < BLINK_RANGE and enemy.magic.blink_ready() and enemy.mana >= BLINK_COST:
		var landing := _blink_destination(enemy, offset, target)
		if landing.is_finite():
			enemy.magic.cancel_ritual()
			enemy.magic.blink(enemy.rig.position, landing)
			enemy.mana -= BLINK_COST
			enemy.cooldown = 0.28
			enemy.intent = &"blink"
			enemy.rig.position = landing
			enemy.motion.reset(1 if target.rig.position.x > landing.x else -1)
			enemy.rig.reset_physics_interpolation()
			feedback.emit(&"spawn", enemy.rig.global_position, Vector2.UP)
			return Vector2.ZERO
	if action == &"summon":
		return Vector2.ZERO
	enemy.cooldown = maxf(0.0, enemy.cooldown - delta)
	# Commit to one heading. Crossing the trigger distance, taking a hit or
	# regaining blink during a run must not turn it into a backward shuffle.
	if enemy.magic.retreat_side != 0 or (enemy.magic.casts_before_flee == 0 and distance < RETREAT_RANGE):
		var side := enemy.magic.retreat_side if enemy.magic.retreat_side != 0 else (1 if offset.x >= 0.0 else -1)
		var away := _escape_axis(enemy, offset, side) if distance < SAFE_RANGE else Vector2.ZERO
		if not away.is_zero_approx():
			if enemy.magic.retreat_side == 0:
				enemy.magic.retreat_side = side
				enemy.magic.casts_before_flee = randi_range(3, 4)
			enemy.intent = &"flee"
			enemy.motion.aim_at(enemy.rig.global_position + Vector2(side * 180, 0))
			return away
		enemy.magic.retreat_side = 0
	enemy.motion.aim_at(target.rig.global_position)
	# Range limits the spell, never awareness of the player.
	if absf(offset.x) > CAST_RANGE:
		enemy.intent = &"approach"
		return _pursue(enemy, target.rig.position)
	enemy.intent = &"recover"
	if enemy.cooldown <= 0.0:
		_begin_ritual(enemy, target)
	return Vector2.ZERO


func _blink_destination(enemy: Demon, offset: Vector2, target: Hero) -> Vector2:
	# Prefer retreating on the same side, then cross behind the hero if cornered.
	var side := 1 if offset.x >= 0.0 else -1
	var room := _bounds.grow_individual(-56, -16, -56, -16)
	var fallback := Vector2.INF
	for distance: int in [355, 455, -355, -455, 275, -275]:
		for lane: int in [0, 56, -56]:
			var spot := target.rig.position + Vector2(distance * side, lane)
			spot.y = clampf(spot.y, room.position.y, room.end.y - 1.0)
			if not room.has_point(spot) or not _summon_clear(spot):
				continue
			# Depth lanes can be physically clear while two silhouettes overlap.
			if not fallback.is_finite():
				fallback = spot
			var crowded := false
			for other in _enemies:
				if other.health > 0 and other != enemy and absf(other.rig.position.x - spot.x) < 96.0:
					crowded = true
					break
			if not crowded:
				return spot
	return fallback


func _escape_axis(enemy: Demon, offset: Vector2, away: int) -> Vector2:
	# Exclude the caster's own body for the sweep, just as for the actual step.
	# Testing only the destination would keep him running into thin obstacles.
	var center := enemy.rig.position
	_floor.update_footprint(enemy.solid_index)
	var lane := 1 if offset.y >= 0.0 else -1
	for axis: Vector2 in [Vector2(away, 0), Vector2(away, lane), Vector2(away, -lane),
			Vector2(0, lane), Vector2(0, -lane)]:
		var probe := axis * WalkableArea.GROUND_PROJECTION * 40
		if (offset + probe).length_squared() > offset.length_squared() and not _inside_any(center + probe, _rims) \
				and _floor.move(center, probe).is_equal_approx(center + probe):
			return axis.normalized()
	return Vector2.ZERO


func _begin_ritual(enemy: Demon, target: Hero) -> void:
	enemy.cooldown = 0.35
	if enemy.mana < PILLAR_COST:
		return
	var center := enemy.rig.position
	var facing := -1 if target.rig.position.x < center.x else 1
	var point := Vector2.INF
	if not enemy.magic.pillar_next and enemy.mana >= SUMMON_COST:
		if _can_summon():
			point = _ritual_site(center, facing)
	if not enemy.motion.request_summon(facing):
		return
	enemy.magic.released = false
	# Both spells use the staff animation. The warning never tracks the hero.
	enemy.magic.cast = &"summon" if point.is_finite() else &"pillar"
	enemy.intent = enemy.magic.cast
	if enemy.magic.cast == &"pillar":
		enemy.mana -= PILLAR_COST
		enemy.magic.pillar_next = false
		enemy.magic.mark_pillar(target.rig.position)
		return
	enemy.mana -= SUMMON_COST
	enemy.magic.circle.position = point


func _erupt(enemy: Demon) -> void:
	feedback.emit(&"fire", enemy.magic.to_global(enemy.magic.pillar_base), Vector2.UP)
	var damage := maxi(1, roundi(PILLAR_DAMAGE * damage_multiplier))
	var source := enemy.rig.position
	for hero in _party:
		if hero.health <= 0 or ((hero.rig.position - enemy.magic.pillar_base) / Magic.PILLAR_RADIUS).length_squared() > 1.0:
			continue
		var direction := (hero.rig.position - source).normalized()
		var hit := Combat.apply_damage(hero.motion, hero.health, &"stagger", direction, damage, 0.0, false, Combat.Guard.BYPASS)
		if not hit.is_empty():
			_damage_hero(hero, &"stagger", direction, hit, hero.rig.global_position)


func _can_summon() -> bool:
	var reserved := 0
	for other in _enemies:
		if other.summoned and other.health > 0:
			reserved += 1
	for mage in _mages:
		if mage.magic.cast == &"summon" and not mage.magic.released:
			reserved += 1
	return reserved < SUMMON_LIMIT


func _seal_near(point: Vector2) -> bool:
	for mage in _mages:
		if mage.magic.cast == &"summon" and not mage.magic.released:
			if ((mage.magic.circle.position - point) / Vector2(144, 60)).length_squared() < 1:
				return true
	return false


func _ritual_site(center: Vector2, facing: int) -> Vector2:
	var floor_space := _bounds.grow_individual(-92, -38, -92, -38)
	var lane := clampf(center.y, floor_space.position.y + 2, floor_space.end.y - 2)
	var fallback := Vector2.INF
	for offset: int in [180, 116, 248, 340, -142, -255]:
		for depth: int in [0, 45, -45]:
			var point := Vector2(center.x + offset * facing, lane + depth)
			if not floor_space.has_point(point) or _seal_near(point) or not _summon_clear(point):
				continue
			# A tall urn can hide the star even when its footprint is clear.
			var obscured := false
			for box in _obstacles:
				if box.grow_individual(78, 150, 78, 26).has_point(point):
					obscured = true
					break
			if not obscured:
				return point
			if not fallback.is_finite():
				fallback = point
	return fallback


func _summon_clear(point: Vector2) -> bool:
	return _floor.contains(point) and not _inside_any(point, _rims) and not _occupied(point)


func _release_ritual(enemy: Demon, recovery: float) -> void:
	# Only completed staff spells count. A stagger, blink or occupied
	# pentagram can consume mana without finishing a spell.
	enemy.magic.released = true
	enemy.cooldown = recovery
	enemy.magic.casts_before_flee = maxi(0, enemy.magic.casts_before_flee - 1)


func _advance_ritual(enemy: Demon) -> void:
	var state := enemy.motion.combat_state()
	if state not in [&"summon", &"idle"]:
		enemy.magic.cancel_ritual()
		return
	# One clock drives the staff, floor seal and release. A long tick can
	# pass both the release and the transition back to idle.
	var time := enemy.motion.summon_time() if state == &"summon" else Motion.SUMMON_DURATION
	if enemy.magic.cast == &"pillar":
		enemy.magic.update_pillar(time)
		if not enemy.magic.released and time >= Motion.SUMMON_RELEASE - Motion.EPSILON:
			_release_ritual(enemy, PILLAR_RECOVERY)
			_erupt(enemy)
		if state == &"idle":
			enemy.magic.cancel_ritual()
		return
	if time < Motion.SUMMON_RELEASE - Motion.EPSILON:
		var charge := time / Motion.SUMMON_RELEASE
		enemy.magic.circle.show_ritual(charge)
		enemy.magic.fire.charge(enemy.rig, charge)
		if _spares.is_empty() or not _spares.back().prepared:
			prepare_slots(mini(_enemies.size() + 1, _room_positions.size() + SUMMON_LIMIT))
		return
	if not enemy.magic.released:
		enemy.magic.fire.hide()
		# Never slide a warning under the player or spawn inside a newcomer.
		if not _summon_clear(enemy.magic.circle.position) or _spawn(enemy.magic.circle.position, FIEND, true) < 0:
			enemy.magic.cancel_ritual()
			return
		_spawned += 1
		_total += 1
		_release_ritual(enemy, SUMMON_RECOVERY)
		enemy.magic.pillar_next = true
		feedback.emit(&"spawn", enemy.magic.circle.global_position, Vector2.UP)
	enemy.magic.circle.show_arrival(inverse_lerp(Motion.SUMMON_RELEASE, Motion.SUMMON_DURATION, time))
	if state == &"idle":
		enemy.magic.cancel_ritual()


func _disperse(enemy: Demon) -> void:
	enemy.downed_time = 0.0
	if enemy.hex != null:
		enemy.hex.clear()
	if enemy.climb != null:
		enemy.climb.finish()
		enemy.climb = null
	if enemy.fracture != null:
		enemy.fracture.free()
		enemy.fracture = null
	if enemy.kind == KNIGHT:
		_end_knight_stance(enemy)
	enemy.motion.descent.restore(enemy.rig)
	if enemy.special != null:
		enemy.special.cancel(enemy.rig)
	enemy.dispersed = true
	enemy.painted_bounds = Rect2()
	enemy.rig.hide()
	if enemy.last_breath != null:
		enemy.last_breath.hide()
		enemy.last_breath.voice.stop()
		enemy.last_breath.queue_free()
		enemy.last_breath = null
		enemy.motion.execution_cut = &""
	if enemy.execution != null:
		enemy.execution.retire()
		enemy.execution = null
		enemy.motion.execution_cut = &""


func _standing_knight(index: int) -> bool:
	return _active and index >= 0 and index < _enemies.size() and _enemies[index].kind == KNIGHT \
		and _enemies[index].health > 0 and not _reserved.has(index) and not _enemies[index].dispersed


func knight_blocking(index: int) -> bool:
	return _standing_knight(index) and _enemies[index].motion.is_blocking()


func block_bullet(index: int, damage: int) -> bool:
	if not knight_blocking(index):
		return false
	# Resolve this contact before tracing its return. Even a breaking shot
	# bounces, but the very next pellet can reach the knight.
	_wear_shield(_enemies[index], damage)
	return true


func _wear_shield(enemy: Demon, damage: int) -> void:
	if damage <= 0 or enemy.shield_hp <= 0:
		return
	var sprite := enemy.rig.get_part(&"near_item")
	if enemy.fracture == null:
		enemy.fracture = Necroshield.new()
		sprite.add_child(enemy.fracture)
		enemy.fracture.position = sprite.get_rect().position
	enemy.shield_hp = maxi(0, enemy.shield_hp - damage)
	enemy.fracture.mark(enemy.shield_hp)
	if enemy.shield_hp == 0:
		var origin := sprite.to_global(sprite.get_rect().get_center())
		enemy.fracture.shatter(enemy.rig)
		enemy.block_time = 0.0
		enemy.motion.set_blocking(false)
		enemy.rig.equip_hand(&"near", &"")
		shield_broken.emit(origin)


func knight_antimagic(index: int) -> bool:
	return _standing_knight(index) and _enemies[index].antimagic_time > 0.0


func _end_knight_stance(enemy: Demon) -> void:
	if enemy.kind != KNIGHT:
		return
	enemy.motion.set_blocking(false)
	enemy.block_time = 0.0
	enemy.block_cooldown = 0.0
	enemy.antimagic_time = 0.0
	if enemy.ward != null:
		enemy.ward.hide()
	# Two knights entering together should leave different openings.
	enemy.antimagic_cooldown = 0.8 if enemy.formation == 1 else 3.3
	if _lich_post >= 0:
		enemy.antimagic_cooldown = 0.0 if enemy.formation == 0 else KNIGHT_WARD_DURATION


func _advance_knight_stance(enemy: Demon, delta: float, action: StringName, engaged: bool) -> void:
	if not engaged:
		_end_knight_stance(enemy)
		return
	# Both clocks use real combat time, even when AI and paint frames are skipped.
	enemy.block_cooldown = maxf(0.0, enemy.block_cooldown - delta)
	if enemy.block_time > 0.0:
		enemy.block_time -= delta
		if enemy.block_time <= Motion.EPSILON or enemy.stun > 0.0 or not enemy.motion.is_blocking():
			enemy.block_time = 0.0
			enemy.motion.set_blocking(false)
	if enemy.antimagic_time > 0.0:
		enemy.antimagic_time -= delta
		if enemy.antimagic_time <= Motion.EPSILON:
			enemy.antimagic_time = 0.0
			enemy.antimagic_cooldown = KNIGHT_WARD_RECOVERY
	else:
		enemy.antimagic_cooldown = maxf(0.0, enemy.antimagic_cooldown - delta)
		if enemy.antimagic_cooldown <= Motion.EPSILON and action != &"carried" and not enemy.motion.is_prone():
			enemy.antimagic_time = KNIGHT_WARD_DURATION


func _second_threat(lich: Demon, first: Hero) -> Hero:
	var result := first
	var nearest := INF
	for hero in _party:
		if hero == first or hero.health <= 0 or hero.motion.descent.active:
			continue
		var distance := ((hero.rig.position - lich.rig.position) / WalkableArea.GROUND_PROJECTION).length_squared()
		if distance < nearest:
			nearest = distance
			result = hero
	return result


# A finite result replaces ordinary pursuit. The lead knight closes for a
# counterattack while the second one screens the staff, or a second player.
func _escort_lich(enemy: Demon) -> Vector2:
	if enemy.shield_hp == 0 or _lich_post >= _enemies.size():
		return Vector2.INF
	var lich := _enemies[_lich_post]
	if lich.kind != LICH or not lich.alive():
		return Vector2.INF
	var threat := _nearest_hero(lich.rig.position)
	var rear := enemy.formation == 1 and _standing_knight(0) and _enemies[0].shield_hp > 0
	if rear and _party.size() > 1:
		threat = _second_threat(lich, threat)
	var origin := lich.rig.position
	var axis := threat.rig.position - origin
	var distance := axis.length()
	var center := enemy.rig.position
	var offset := threat.rig.position - center
	# Once the player reaches the mage, fight them off with ordinary blocks
	# and counterattacks until the mage has made space for the line again.
	if distance < LICH_GUARD_GAP + 36.0 or (absf(offset.x) <= 74 and absf(offset.y) <= Combat.LANE_REACH):
		return Vector2.INF
	var reach := LICH_GUARD_GAP + 22.0 if rear else distance - Approach.SHOULDER
	reach = clampf(reach, LICH_GUARD_GAP, distance - 36.0)
	var direction := axis / distance
	var goal := origin + direction * reach
	# A rift is good cover for the lich. Pick the first safe spot on the
	# player's bank and let the existing route planner handle the jump.
	while reach < distance and _blocked(goal):
		reach = minf(distance, reach + 36.0)
		goal = origin + direction * reach
	var aligned := center.distance_to(Geometry2D.get_closest_point_to_segment(center, origin, threat.rig.position)) <= 24.0
	var ranged := threat.rig.has_firearm() or not threat.rig.staff_hand().is_empty() or not threat.motion.cast_hand().is_empty()
	var in_line := aligned and center.distance_to(origin) >= LICH_GUARD_GAP - 12.0 and offset.length() <= CAST_RANGE
	enemy.motion.aim_at(threat.rig.global_position)
	if enemy.block_time > 0.0:
		if in_line:
			enemy.intent = &"block"
			return Vector2.ZERO
		enemy.block_time = 0.0
		enemy.motion.set_blocking(false)
		enemy.block_cooldown = 0.0
	var arrived := center.distance_to(goal) < 15.0
	if in_line and enemy.block_cooldown <= Motion.EPSILON and (arrived or (ranged and not rear)):
		var hold := 1.3 if rear else 0.65
		if _plant_shield(enemy, threat, hold, hold + (0.16 if rear else 0.85)):
			enemy.intent = &"block"
			return Vector2.ZERO
	enemy.intent = &"escort"
	return Vector2.ZERO if arrived else _pursue(enemy, goal)


func _guard_knight(enemy: Demon) -> bool:
	if enemy.shield_hp == 0:
		return false
	if enemy.block_time > 0.0:
		return true
	if enemy.block_cooldown > Motion.EPSILON:
		return false
	# A ranged ally can cover the player the knight is currently chasing.
	# Face the threat and plant both feet until this short guard ends.
	var threat: Hero
	var nearest := INF
	for hero in _party:
		if hero.health <= 0 or hero.motion.descent.active:
			continue
		var offset := hero.rig.position - enemy.rig.position
		var distance := offset.length_squared()
		if distance >= nearest:
			continue
		var gun := hero.rig.has_firearm() and absf(offset.x) <= 510 and absf(offset.y) <= 90
		var swing := absf(offset.x) <= 135 and absf(offset.y) <= 36 and not hero.motion.attack_name().is_empty()
		if gun or swing:
			threat = hero
			nearest = distance
	if threat == null:
		return false
	return _plant_shield(enemy, threat, 0.82 if threat.rig.has_firearm() else 0.48, 2.8)


func _plant_shield(enemy: Demon, threat: Hero, duration: float, recovery: float) -> bool:
	enemy.motion.aim_at(threat.rig.global_position)
	enemy.motion.set_blocking(true)
	if not enemy.motion.is_blocking():
		enemy.motion.set_blocking(false)
		return false
	enemy.block_time = duration
	enemy.block_cooldown = recovery
	return true


func _guard_sword(enemy: Demon, offset: Vector2, delta: float, target: Hero) -> void:
	# Cover the approach to a gun or answer an incoming swing. A short
	# commitment and a cooldown leave time to counter and to be punished.
	enemy.block_time = maxf(0.0, enemy.block_time - delta)
	enemy.block_cooldown = maxf(0.0, enemy.block_cooldown - delta)
	if enemy.block_cooldown <= 0 and absf(offset.y) < 36:
		var threatened := (absf(offset.x) <= 170 and not target.motion.attack_name().is_empty()) \
			or (absf(offset.x) <= 320 and target.rig.has_firearm())
		if threatened:
			enemy.block_time = 0.58
			enemy.block_cooldown = 2.1
	if (enemy.block_time > 0.0) != enemy.motion.is_blocking():
		enemy.motion.set_blocking(enemy.block_time > 0.0)


func _intent(enemy: Demon, delta: float, action: StringName, target: Hero) -> Vector2:
	if enemy.stun > 0.0 and enemy.health > 0:
		# Rage speeds up the lord's actions, not effects applied by the player.
		enemy.stun = maxf(0.0, enemy.stun - (delta / _lord.speed() if enemy.gate_lord else delta))
		if enemy.stun < Motion.EPSILON:
			enemy.stun = 0.0
		enemy.intent = &"stunned"
		return Vector2.ZERO
	if enemy.downed_time > 0.0:
		enemy.intent = &"downed"
		return Vector2.ZERO
	if enemy.health <= 0 or target.health <= 0:
		enemy.intent = &"death" if enemy.health <= 0 else &"idle"
		return Vector2.ZERO
	if cemetery and enemy.motion.is_jumping():
		enemy.intent = &"jump"
		return Vector2.ZERO
	var target_height := target.motion.visual_height()
	var boss := enemy.kind == BOSS
	var giant := boss or enemy.kind == BRUTE
	if enemy.kind == SUMMONER and action in [&"idle", &"walk", &"run", &"summon"]:
		return _summoner_intent(enemy, delta, action, target)
	# Let both attacks see the same recovery clock. Otherwise an axe swing
	# can claim the very tick on which breath becomes available, forever.
	var mobile := action in [&"idle", &"walk", &"run"]
	if mobile:
		enemy.cooldown = maxf(0.0, enemy.cooldown - delta)
		if enemy.kind == LICH:
			return _lich.intent(self, enemy, target, delta)
	if enemy.gate_lord and not _lord.action.is_empty():
		enemy.intent = _lord.action
		return _lord.movement
	if giant and not enemy.gate_lord and not enemy.mirror:
		var special := enemy.special
		var was_spinning := special.spinning()
		special.advance(enemy.rig, enemy.motion, delta, target.rig.position - enemy.rig.position,
			mobile and enemy.cooldown <= 0 and target_height < 50,
			_boss_phase(enemy) if boss else 0)
		if not special.kind.is_empty():
			if not was_spinning and special.spinning():
				swing.emit(enemy.rig, &"near", enemy.rig.two_hand_socket(&"far"))
			enemy.intent = special.kind
			enemy.motion.aim_at(enemy.rig.global_position + Vector2(180 * special.facing(), 0))
			if special.spin_charge():
				enemy.motion.movement_multiplier = Brute.Spin.SPEED
				return special.axis
			if special.rushing():
				enemy.motion.movement_multiplier = 2.7 if boss else Brute.CHARGE_SPEED
				return special.axis
			return Vector2.ZERO
	if not mobile:
		enemy.intent = &"attack" if action == &"attack" else &"damage_reaction"
		return Vector2.ZERO
	var center := enemy.rig.position
	var offset := target.rig.position - center
	var facing := signf(offset.x)
	var knight := enemy.kind == KNIGHT
	if knight and _lich_post >= 0:
		var escort := _escort_lich(enemy)
		if escort.is_finite():
			return escort
	if knight and _guard_knight(enemy):
		enemy.intent = &"block"
		return Vector2.ZERO
	# At point blank the player's feet are inside the rig's aim dead zone.
	# Keep giants facing the incoming side until the wind-up starts.
	enemy.motion.aim_at(enemy.rig.global_position + Vector2(facing * 180, 0) if giant else target.rig.global_position)
	if not knight and enemy.rig.has_shield():
		_guard_sword(enemy, offset, delta, target)
	var in_reach := absf(offset.x) <= 74 and absf(offset.x) > 24
	if giant:
		# Close the gap before committing if a retreating player would
		# already be beyond the sweep by the end of the wind-up.
		var retreat := maxf(0, target.velocity.x * facing)
		enemy.motion.movement_multiplier = pursuit_multiplier * lerpf(PACE[enemy.kind], 1.11, smoothstep(95, 200, retreat))
		in_reach = absf(offset.x) + 0.31 * retreat <= 155
	# Strike on arrival even if the assigned flank is across the player.
	if in_reach and absf(offset.y) <= (19.0 if giant else Combat.LANE_REACH):
		if enemy.motion.is_blocking():
			enemy.intent = &"block"
			return Vector2.ZERO
		if enemy.cooldown <= 0 and target_height < 29.0:
			var heavy: bool = enemy.kind == BUTCHER or (enemy.motion.attack_id() + enemy.formation) % 4 == 2
			var attack := &"overhead" if heavy and absf(offset.x) < 66 else &"horizontal"
			if enemy.gate_lord or enemy.mirror:
				# The far arm reaches farther away from the torso on rising and
				# overhead cuts. Use the horizontal sweep at touching distance.
				attack = &"horizontal"
				if absf(offset.x) >= 130.0 and enemy.motion.attack_id() % 3 == 2:
					attack = &"overhead"
				elif absf(offset.x) >= 80.0 and enemy.motion.attack_id() % 2 == 1:
					attack = &"reverse"
			elif giant:
				attack = BOSS_ATTACKS[enemy.motion.attack_id() % BOSS_ATTACKS.size()]
				if attack == &"heavy" and (absf(offset.x + 0.54 * target.velocity.x) > 185 or absf(target.velocity.y) > 50):
					attack = &"horizontal"
			if enemy.motion.request_attack(attack, enemy.rig.primary_weapon_hand(), facing):
				enemy.intent = &"attack"
				enemy.cooldown = attack_recovery / PACE[enemy.kind]
				if enemy.gate_lord or enemy.mirror:
					# Leave a punishable recovery between the long offhand sweeps.
					enemy.cooldown += 1.10
				return Vector2.ZERO
		enemy.intent = &"recover"
		# Close a little between swings so the first rank does not form
		# a stationary wall at the outer edge of sword reach.
		if not giant and enemy.cooldown > 0.0 and absf(offset.x) > 40:
			return Vector2(facing, 0)
		return Vector2.ZERO
	enemy.intent = &"approach"
	var goal := target.rig.position
	if giant:
		# Move into the lane even at touching distance. Never back off
		# through the player just to bring the outside blade into range.
		goal.x -= facing * minf(58.0, absf(offset.x))
	else:
		var room := _bounds.grow(-16)
		# Knights close directly and cut off a retreat instead of circling behind.
		var order := 2 if knight else enemy.formation
		goal = enemy.approach.destination(order, center, goal, target.velocity, room, _prop_bounds)
		goal = goal.clamp(room.position, room.end)
		if enemy.approach.flanking:
			enemy.intent = &"flank"
	# A player may be standing on the lip of a pit or right beside a wall.
	# If the chosen approach has no footing, attack from the open side.
	if _blocked(goal):
		goal = target.rig.position
		if not giant:
			enemy.intent = &"flank"
			var shoulder := Vector2(Approach.SHOULDER, 0)
			if goal.x < center.x:
				shoulder.x *= -1.0
			if not _blocked(goal - shoulder):
				goal -= shoulder
			elif not _blocked(goal + shoulder):
				goal += shoulder
	return _pursue(enemy, goal)


func _blocked(point: Vector2) -> bool:
	return point != point.clamp(_bounds.position + HALF_EXTENT, _bounds.end - HALF_EXTENT) \
		or _inside_any(point, _prop_bounds) or _inside_any(point, _rims)


func _pursue(enemy: Demon, goal: Vector2) -> Vector2:
	var center := enemy.rig.position
	var waypoint := goal
	if not _avoid.is_empty():
		# One visibility graph for the whole room. Reuse only the short
		# detour to a corner, never a stale final attack position.
		var path := enemy.approach
		if _tick < path.route_until and path.routed_toward.distance_to(goal) < 36.0 and center.distance_to(path.waypoint) > 10.0:
			waypoint = path.waypoint
		else:
			if cemetery and not _pits.is_empty():
				waypoint = _route.next_waypoint(center, goal, _bounds, _avoid, _pits, enemy.motion)
			else:
				waypoint = _route.next_waypoint(center, goal, _bounds, _avoid)
			path.waypoint = waypoint
			path.routed_toward = goal
			path.route_until = _tick + 8 if waypoint != goal else _tick
	var desired := (waypoint - center) / WalkableArea.GROUND_PROJECTION
	if cemetery and (enemy.motion.is_jumping() or _inside_any(center, _rims)):
		return desired.normalized()
	# Local steering can spread a group, but must never cancel pursuit
	# just because more enemies have entered the room. The floor enforces
	# hard body and wall collisions independently of this soft spacing.
	var push := Vector2.ZERO
	for other in _centers:
		var away := (center - other) / CROWD_SPACING
		if away != Vector2.ZERO and away.length_squared() < 1.0:
			push += away.normalized() * (1.0 - away.length())
	return (desired.normalized() + (push * 1.35).limit_length(0.8)).limit_length()


func _inside_any(center: Vector2, areas: Array[Rect2]) -> bool:
	for area in areas:
		if area.has_point(center):
			return true
	return false


func footprints(exclude: Demon = null) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for enemy in _enemies:
		if cemetery and enemy.motion.is_jumping():
			continue
		if enemy.health > 0 and enemy.kind == BOSS and enemy.special.spin_charge():
			continue
		if enemy != exclude and enemy.health > 0 and enemy.motion.combat_state() != &"carried":
			result.append(Rect2(enemy.rig.position - SOLID_HALF_EXTENT, SOLID_HALF_EXTENT * 2.0))
	return result


func live_positions() -> Dictionary[int, Vector2]:
	var positions: Dictionary[int, Vector2] = {}
	for i in _enemies.size():
		if _enemies[i].health > 0:
			positions[i] = _enemies[i].rig.position
	return positions


# Only show breakable anchors to a bot that can actually release them.
func combat_targets(slot: int) -> Dictionary[int, Vector2]:
	var anchors: Dictionary[int, Vector2] = {}
	if _lord != null:
		for id in _lord.targets.nodes:
			if _lord.targets.available(id, slot):
				anchors[id] = _lord.targets.nodes[id].pos
	return live_positions() if anchors.is_empty() else anchors


func _enemy_fell(index: int) -> bool:
	var enemy := _enemies[index]
	for gap in _pits:
		if not gap.has_point(enemy.rig.position):
			continue
		if enemy.alive():
			_finishing_hit(index, &"knockdown", Vector2.DOWN, maxi(1, enemy.health), 0.0, enemy.rig.global_position)
			# An invulnerable move can still finish crossing the gap.
			if enemy.alive():
				return false
		enemy.intent = &"falling"
		enemy.motion.descent.enter(enemy.rig, gap, _pits)
		chasm_drop.emit(enemy.rig.global_position)
		_floor_dirty = true
		return true
	return false


# This runs after both local and remote movement. Only the fallen hero
# pauses and returns to their own last safe spot, even on simultaneous falls.
func advance_chasms(delta: float, damage: int) -> bool:
	if not _active or _pits.is_empty():
		return false
	for hero in _party:
		var rig := hero.rig
		var motion := hero.motion
		var fall := motion.descent
		if fall.active:
			if fall.advance(rig, delta):
				var rescue := fall.safe if fall.safe.is_finite() else rig.position
				var banks := WalkableArea.new(_bounds, _obstacles + _pits, HALF_EXTENT)
				fall.restore(rig)
				rig.position = banks.move(rescue, Vector2.ZERO)
				if hero.health > 0:
					motion.land_on_bank()
				else:
					motion.reset(motion.facing(), true)
				rig.reset_physics_interpolation()
			continue
		if hero.health <= 0 or motion.visual_height() > 0.0:
			continue
		var stable := true
		for gap in _pits:
			if gap.grow(fall.RIM).has_point(rig.position):
				stable = false
			if not gap.has_point(rig.position):
				continue
			var hit := Combat.apply_damage(motion, hero.health, &"stagger", Vector2.DOWN,
				damage, 0.0, false, Combat.Guard.BYPASS)
			if not hit.is_empty():
				grapple.detach(hero)
				_damage_hero(hero, &"chasm", Vector2.DOWN, hit, rig.global_position)
				fall.enter(rig, gap, _pits)
				chasm_drop.emit(rig.global_position)
			break
		if stable:
			fall.safe = rig.position
	return _player_motion.descent.active


# Spikes share ordinary damage, hit flash and kill accounting. A leap or
# an execution keeps a character clear of a spike's active window.
func trap_hit(index: int, amount: int, direction := Vector2.UP) -> bool:
	if not _active or amount <= 0 or not direction.is_finite():
		return false
	if index == -1:
		if _player_motion.visual_height() > 18.0:
			return false
		var hit := Combat.apply_damage(_player_motion, _player_health, &"stagger", direction, amount, 0.0, false, Combat.Guard.BYPASS)
		if hit.is_empty():
			return false
		_damage_hero(_host, &"stagger", direction, hit, _player.global_position)
		return true
	if index < 0 or index >= _enemies.size() or _reserved.has(index):
		return false
	var enemy := _enemies[index]
	if enemy.health <= 0 or enemy.motion.visual_height() > 18.0:
		return false
	return _hit(index, &"stagger", direction, amount, 0.03, enemy.rig.global_position)


func living_count() -> int:
	var count := 0
	for enemy in _enemies:
		if enemy.alive():
			count += 1
	return count


func cleared() -> bool:
	return _cleared


func wave_approach(point: Vector2) -> Vector2:
	if not _rift.rows.is_empty():
		return _rift.approach(point)
	return portal_position + Vector2(-324, 42)


func fighting_boss() -> bool:
	if _active and not _cleared:
		for i in _enemies.size():
			var enemy := _enemies[i]
			if enemy.health > 0 and not enemy.mirror and is_boss(i):
				return true
	return false


func _boss_phase(enemy: Demon) -> int:
	if enemy == null or enemy.health <= 0:
		return 0
	if enemy.gate_lord:
		if _lord.in_final_phase():
			return 3
	elif enemy.health * 3 <= enemy.health_max:
		return 3
	return 2 if enemy.health * 3 <= enemy.health_max * 2 else 1


# The opponent has committed to a swing but the blade has not reached
# its first active frame yet. A recovery pose is not a new warning.
func winding_up(index: int) -> bool:
	if index >= _enemies.size():
		return false
	var foe := _enemies[index]
	return foe.motion.combat_state() == &"attack" and foe.last_swing != foe.motion.attack_id() \
		and (_player.position.x - foe.rig.position.x) * foe.motion.facing() > 0.0


func special_attack(index: int) -> Brute:
	if index >= _enemies.size():
		return null
	var move := _enemies[index].special
	return move if move != null and not move.kind.is_empty() else null


func is_boss(index: int) -> bool:
	return index >= 0 and index < _enemies.size() and _enemies[index].kind == BOSS


func _visible_boss() -> int:
	if _portal_room and (not _second_portal or _boss_index >= 0):
		return _boss_index
	var selected := -1
	var distance := INF
	for i in _enemies.size():
		var enemy := _enemies[i]
		if enemy.health <= 0 or enemy.kind != BOSS or enemy.mirror:
			continue
		var current := enemy.rig.position.distance_squared_to(_nearest_hero(enemy.rig.position).rig.position)
		if current < distance:
			distance = current
			selected = i
	return selected


func progress() -> Dictionary:
	var index := _visible_boss()
	var phase := &"cleared" if _cleared else (&"boss" if index >= 0 else &"wave")
	var boss := _enemies[index] if index >= 0 else null
	var lord := boss != null and boss.gate_lord
	return {&"phase": phase, &"total": _total, &"spawned": _spawned, &"killed": _killed,
		&"wave_number": mini(ESCORTS.size(), ceili(float(_spawned) / BURST_SIZE)) if _second_portal else 0,
		&"next_wave": ceili(_next_spawn) if _second_portal and is_finite(_next_spawn) else 0,
		&"gate_lord": lord, &"boss_name": String(boss.skin).capitalize() if lord else "Ash Sovereign",
		&"boss_index": index, &"boss_health": boss.health if boss != null else 0,
		&"boss_health_max": boss.health_max if boss != null else roundi(boss_health * health_multiplier),
		&"boss_phase": _boss_phase(boss), &"ability": _lord.action if lord else (boss.special.kind if boss != null else &""),
		&"hint": _lord.hint() if lord else "",
		&"return_pass": boss != null and boss.special.return_pass,
		&"portal_room": _portal_room, &"portal_broken": _portal_room and _cleared,
		&"portal_destroyed": _portal_room and _cleared and _portal.destroyed()}


func snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	# Repeated summons can reuse the same slot many times.
	var slots := _enemies.size() if _portal_room else _room_slots
	for index in slots:
		var enemy := _enemies[index]
		var state := enemy.motion.snapshot()
		state.merge({&"health": enemy.health, &"health_max": enemy.health_max,
			&"downed_time": enemy.downed_time,
			&"mana": enemy.mana, &"mana_max": enemy.mana_max,
			&"intent": enemy.intent, &"position": enemy.rig.position,
			&"outfit": enemy.skin if cemetery or enemy.gate_lord or enemy.mirror else TYPES[enemy.kind],
			&"mirror": enemy.mirror,
			&"boss": enemy.kind == BOSS,
			&"dispersed": enemy.dispersed, &"visible": enemy.rig.visible}, true)
		result.append(state)
	return result


func target_position(index: int) -> Vector2:
	if _lord != null and _lord.targets.nodes.has(index):
		return _lord.targets.nodes[index].pos
	if index < 0 or index >= _enemies.size():
		return Vector2.INF
	return _enemies[index].rig.global_position


# Aim at the painted chest, including the guardian's scale and a falling pose.
func aim_point(index: int) -> Vector2:
	if _lord != null and _lord.targets.nodes.has(index):
		return _lord.targets.nodes[index].center
	if index < 0 or index >= _enemies.size() or _enemies[index].health <= 0:
		return Vector2.INF
	var torso := _enemies[index].rig.get_part(&"torso")
	return torso.to_global(torso.get_rect().get_center())


# Only actual player contacts roll. Scripted damage, traps and collisions
# stay deterministic. Bosses use the same rule at every health level.
func _critical(enemy: Demon, damage: int, hero: Hero) -> bool:
	if hero.health <= 0 or enemy.health <= 0 or damage <= 0 or critical_chance <= 0.0:
		return false
	var chance := hero.rig.critical_rate(critical_chance)
	return chance >= 1.0 or randf() < chance


func _player_hit(hero: Hero, index: int, reaction: StringName, direction: Vector2, damage: int,
		pause: float, point: Vector2, critical: bool, melee_hand: StringName = &"", blockable := true,
		can_execute := true) -> bool:
	var enemy := _enemies[index]
	var blocked := blockable and enemy.motion.blocks(direction)
	if critical:
		# Double the ordinary integer hit, including the weapon's rounding.
		damage *= 2
	if blocked and damage > 0:
		if enemy.kind == KNIGHT and not melee_hand.is_empty():
			var contact := enemy.rig.get_grip_point(&"near").global_position
			_wear_shield(enemy, damage)
			enemy_hit.emit(_enemy_id(index), &"block", direction, 0, false)
			feedback.emit(&"armour", contact, direction)
			return true
		damage = Combat.mitigated(enemy.motion, damage, true)
	if critical and can_execute and damage >= enemy.health and enemy.kind != KNIGHT and not enemy.gate_lord and not enemy.mirror:
		if not melee_hand.is_empty():
			return _critical_melee(hero, index, melee_hand, direction)
		return _execute(index, direction, hero.stats.get(&"slot", 1))
	var light_target := enemy.kind not in [BOSS, BRUTE]
	var melee := not melee_hand.is_empty()
	var blade := melee and not blocked and hero.motion.attack_name() != &"kick"
	var mode := ImpactMode.NORMAL
	if melee and light_target and not hero.motion.kick_direction().is_zero_approx():
		mode = ImpactMode.KICK
	elif blade and hero.rig.titan_active:
		mode = ImpactMode.TITAN
	var landed := _hit(index, reaction, direction, damage, pause, point, critical, blocked, mode)
	if landed and blade and light_target and enemy.health > 0:
		var speed: float = (TITAN_PUSH if mode == ImpactMode.TITAN else 260.0) * RESISTANCE[enemy.kind] * knockback_multiplier
		if enemy.motion.relaunch(direction, speed, pause):
			enemy.propel(MAX_TRANSFERS, true)
	if landed and enemy.gate_lord and not melee_hand.is_empty():
		_lord.melee_contact()
	if landed and critical and enemy.health == 0 and enemy.gate_lord:
		critical_kill.emit(hero.stats.get(&"slot", 1))
	return landed


func _critical_melee(hero: Hero, index: int, side: StringName, direction: Vector2) -> bool:
	var enemy := _enemies[index]
	var facing := 1 if enemy.rig.position.x >= hero.rig.position.x else -1
	# Grounded swings flow into the authored finisher. Preserve flight,
	# casting and additional contacts in a cleave by resolving those now.
	if not hero.motion.request_finisher(facing, execution_duration, side):
		return _execute(index, direction, hero.stats.get(&"slot", 1))
	_reserved[index] = hero
	hero.motion.finisher_impact.connect(_finish_critical.bind(index))
	if enemy.kind == SUMMONER:
		_retire_mage(enemy)
	if enemy.special != null:
		enemy.special.cancel(enemy.rig)
	enemy.rig.modulate = Color.WHITE
	return true


func _clear_finishers() -> void:
	for index: int in _reserved:
		_reserved[index].motion.finisher_impact.disconnect(_finish_critical.bind(index))
	_reserved.clear()


func _finish_critical(index: int, departed := false) -> void:
	var hero := _reserved[index]
	hero.motion.finisher_impact.disconnect(_finish_critical.bind(index))
	_reserved.erase(index)
	var victim := _enemies[index].rig
	var direction := (victim.position - hero.rig.position).normalized() if is_instance_valid(hero.rig) else Vector2.RIGHT
	var slot: int = 0 if departed else hero.stats.get(&"slot", 1)
	if _execute(index, direction, slot) and not departed:
		hero.motion.hitstop(execution_pause)


func _execute(index: int, direction: Vector2, slot := 1) -> bool:
	var enemy := _enemies[index]
	var pause := execution_pause
	var joint := enemy.rig.get_part(&"head" if _next_cut == &"head" else &"near_forearm")
	enemy.motion.execution_cut = _next_cut
	if not _finishing_hit(index, &"knockdown", direction, enemy.health, pause, joint.global_position, true):
		enemy.motion.execution_cut = &""
		return false
	enemy.execution = Execution.new()
	get_parent().add_child(enemy.execution)
	var ground := WalkableArea.new(_bounds, _obstacles + _pits, HALF_EXTENT)
	enemy.execution.launch(enemy.rig, _next_cut, direction, pause, ground)
	if slot > 0:
		critical_kill.emit(slot)
	_next_cut = &"arm" if _next_cut == &"head" else &"head"
	return true


# Broad phase for repeated weapon samples between poses. All three damage
# ellipses lie inside the actual transformed sprite rectangles, even in a fall.
func _paint_bounds(enemy: Demon) -> Rect2:
	if not enemy.painted_bounds.has_area():
		var bounds := Rect2(enemy.rig.global_position, Vector2.ZERO)
		for id: StringName in Sweep.GUARD_REGIONS:
			var paint := enemy.rig.get_part(id)
			bounds = bounds.merge(paint.global_transform * paint.get_rect())
		enemy.painted_bounds = bounds
	return enemy.painted_bounds


func player_sweep(side: StringName, serial: int, previous: PackedVector2Array,
		current: PackedVector2Array, pause := 0.0) -> Vector2:
	return _hero_sweep(_host, side, serial, previous, current, pause)


func ally_sweep(ally: Dictionary, side: StringName, serial: int, previous: PackedVector2Array,
		current: PackedVector2Array) -> Vector2:
	var hero := _guest(ally)
	if not _active or hero == null or hero.health <= 0:
		return Vector2.INF
	return _hero_sweep(hero, side, serial, previous, current, 0.0)


func _hero_sweep(hero: Hero, side: StringName, serial: int, previous: PackedVector2Array,
		current: PackedVector2Array, pause: float) -> Vector2:
	if previous.size() != 2 or current.size() != 2:
		return Vector2.INF
	var swing_bounds := Rect2(previous[0], Vector2.ZERO).expand(previous[1]).expand(current[0]).expand(current[1])
	var project := Transform2D.IDENTITY
	if hero.rig.titan_scale > 1.0:
		project = Combat.titan_projection(hero.rig)
		swing_bounds = swing_bounds.merge(project * swing_bounds)
		if hero.rig.two_handed_item() == &"greatsword":
			swing_bounds = swing_bounds.expand(Vector2(hero.rig.global_position.x, swing_bounds.position.y))
	swing_bounds = swing_bounds.grow_individual(0, Combat.PLAYER_LANE_REACH, 0, Combat.PLAYER_LANE_REACH)
	var first := Vector2.INF
	var attack: StringName = hero.motion.attack_name()
	var effect := Combat.attack_effect(hero.rig, side, attack, Combat.ATTACK_REACTIONS.get(attack, &"hit_reaction"))
	var damage := Combat.melee_damage(effect.kind, effect.scale)
	if _lord != null:
		first = _lord.targets.sweep(hero, serial, previous, current, damage)
		if hero.rig.titan_scale > 1.0 and not first.is_finite():
			first = _lord.targets.sweep(hero, serial, project * previous, project * current, damage)
	var stop: float = pause if pause > 0 else effect.pause
	for index in _enemies.size():
		var enemy := _enemies[index]
		if enemy.health == 0 or enemy.last_received.get(hero.id, -1) == serial or _reserved.has(index):
			continue
		var point := Vector2.INF
		if enemy.gate_lord and _lord.holding(hero):
			# During a lift the hero's root is above the street. Their active
			# blade can still strike the hand gripping them, once per swing.
			point = enemy.rig.get_grip_point(&"near").global_position
		elif swing_bounds.intersects(_paint_bounds(enemy), true):
			point = Combat.player_contact(hero.rig, enemy.rig, previous, current)
		if not point.is_finite():
			continue
		var direction := hero.motion.kick_direction()
		if direction.is_zero_approx():
			direction = _away(hero.rig, enemy.rig, current)
		if not _player_hit(hero, index, effect.kind, direction, damage, stop, point,
				_critical(enemy, damage, hero), side):
			continue
		enemy.last_received[hero.id] = serial
		if not first.is_finite():
			first = point
	return first


# A quarter of returns aim back at the shooter. Half favor another body on
# the exposed side of the shield. Cover can still intercept any of them.
func ricochet_direction(shield: int, start: Vector2, incoming: Vector2, shooter: EmberGuard, reach: float) -> Vector2:
	var roll := randf()
	var targets := PackedVector2Array()
	if roll < 0.75:
		for hero in _party:
			if hero.health <= 0 or hero.motion.descent.active or (hero.rig == shooter) != (roll < 0.25):
				continue
			var chest := hero.rig.get_part(&"torso")
			var offset := chest.to_global(chest.get_rect().get_center()) - start
			if offset.dot(incoming) < 0.0 and offset.length_squared() <= reach * reach:
				targets.append(offset)
		if roll >= 0.25:
			for index in _enemies.size():
				if index == shield or _reserved.has(index) or _enemies[index].health <= 0:
					continue
				var offset := aim_point(index) - start
				if offset.dot(incoming) < 0.0 and offset.length_squared() <= reach * reach:
					targets.append(offset)
	if not targets.is_empty():
		return targets[randi_range(0, targets.size() - 1)].normalized()
	return -incoming.normalized().rotated(randf_range(-1.36, 1.36))


# The shield turns a player round into a hostile shot. Trace the whole party,
# including the shooter in solo, only as far as the nearest object or enemy.
func intercept_ricochet(start: Vector2, end: Vector2, direction: Vector2, spec: Dictionary) -> Vector2:
	var first := INF
	var victim: Hero
	for hero in _party:
		if hero.health <= 0 or hero.motion.descent.active:
			continue
		var fraction := Sweep.spell_fraction(hero.rig, start, end, spec.radius, 0.0, Combat.LANE_REACH, true)
		if fraction < first:
			first = fraction
			victim = hero
	if victim == null:
		return Vector2.INF
	var point := start.lerp(end, first)
	var damage := maxi(1, roundi(spec.damage * RICOCHET_PLAYER_SCALE))
	var hit := Combat.apply_damage(victim.motion, victim.health, &"hit_reaction", direction, damage, 0.0, true)
	if not hit.is_empty():
		_damage_hero(victim, &"hit_reaction", direction, hit, point)
	return point


func rail_contacts(height: float, start: Vector2, end: Vector2, radius: float, stop: Dictionary, hits: Dictionary,
		shooter := 1) -> Dictionary:
	# An active necroshield terminates the piercing segment. Find the nearest
	# one first so enemy roster order can never expose targets behind it.
	for index in _enemies.size():
		if not knight_blocking(index):
			continue
		var rig := _enemies[index].rig
		var touch := minf(Sweep.shield_fraction(rig, start, end, radius),
			Sweep.spell_fraction(rig, start, end, radius, height, Combat.LANE_REACH, true))
		if touch < stop.fraction:
			stop = {fraction = touch, target = index}
	if _lord != null:
		_lord.targets.trace(start, end, radius, shooter, stop.fraction, hits)
	for index in _enemies.size():
		var enemy := _enemies[index]
		if enemy.health <= 0 or _reserved.has(index) or hits.has(index):
			continue
		var fraction := Sweep.spell_fraction(enemy.rig, start, end, radius, height, Combat.LANE_REACH, true)
		if fraction < stop.fraction:
			hits[index] = start.lerp(end, fraction)
	return stop


func spell_contact(height: float, start: Vector2, end: Vector2, radius: float, firearm := false,
		shooter := 1, ignore_index := -1, kind: StringName = &"") -> Dictionary:
	# The narrow phase expands each rotated local axis by the projectile
	# radius. Two radii conservatively cover both projections together.
	var sweep_bounds := Rect2(start, end - start).abs().grow(radius * 2.0 + 0.001)
	var min_lane := minf(start.y, end.y) + height - Combat.LANE_REACH - 0.001
	var max_lane := maxf(start.y, end.y) + height + Combat.LANE_REACH + 0.001
	var first := INF
	var victim := -1
	for index in _enemies.size():
		var enemy := _enemies[index]
		if index == ignore_index or _reserved.has(index):
			continue
		if enemy.health <= 0 and not (kind == Guns.CROSSBOW and enemy.downed_time > 0.0 and enemy.skin in DemonSkin.UNDEAD):
			continue
		var lane := enemy.rig.global_position.y
		if not firearm and (lane < min_lane or lane > max_lane):
			continue
		var bounds := _paint_bounds(enemy)
		# The boots can extend beyond the upper body's bounds in a stride.
		if firearm:
			bounds = bounds.grow(80.0 * enemy.rig.global_transform.y.length())
		if not sweep_bounds.intersects(bounds, true):
			continue
		var fraction := Sweep.spell_fraction(enemy.rig, start, end, radius, height, Combat.LANE_REACH, firearm)
		if firearm and knight_blocking(index):
			fraction = minf(fraction, Sweep.shield_fraction(enemy.rig, start, end, radius))
		if fraction < first:
			first = fraction
			victim = index
	if _lord != null:
		var object_hit := _lord.targets.trace(start, end, radius, shooter, first)
		if object_hit.fraction < first:
			return object_hit
	return {&"fraction": first, &"target": victim}


# Select the topmost actual body under the reticle, following world Y-sort.
# A small allowance covers seams where the chest meets the head or legs.
func lightning_target(cursor: Vector2, shooter := 1) -> Dictionary:
	if not _active or not cursor.is_finite():
		return {}
	if _lord != null:
		for id in _lord.targets.nodes:
			var node: Dictionary = _lord.targets.nodes[id]
			if node.slot != shooter and cursor.distance_to(node.center) < node.radius:
				return {target = id, point = node.center, feet = node.pos}
	var best := {}
	var front := -INF
	for index in _enemies.size():
		var enemy := _enemies[index]
		if enemy.health <= 0 or _reserved.has(index) or enemy.rig.global_position.y < front:
			continue
		if not _paint_bounds(enemy).grow(50).has_point(cursor):
			continue
		var point := Sweep.lightning_contact(enemy.rig, cursor)
		if point.is_finite():
			best = {&"target": index, &"point": point, &"feet": enemy.rig.global_position}
			front = enemy.rig.global_position.y
	return best


# Range is measured on the floor, independently of body size and pose.
# A leaping enemy's chest is still the visual endpoint of the bolt.
func next_lightning_target(from: Vector2, struck: Array[int], shooter := 1, prefer_enemies := false) -> int:
	if not _active:
		return -1
	var target := -1
	var closest := INF
	if _lord != null:
		for id in _lord.targets.nodes:
			if id in struck or not _lord.targets.available(id, shooter):
				continue
			var d := ((target_position(id) - from) / WalkableArea.GROUND_PROJECTION).length_squared()
			if d < closest:
				target = id
				closest = d
	# The Tesla Gun locks on to an enemy before destructible spell anchors.
	# Crystals remain targetable while the boss is an invulnerable statue.
	if prefer_enemies:
		closest = INF
	for index in _enemies.size():
		if _reserved.has(index) or index in struck or _enemies[index].health <= 0:
			continue
		if _lord != null and index == _boss_index and _lord.action == &"statue":
			continue
		var offset := (target_position(index) - from) / WalkableArea.GROUND_PROJECTION
		var distance := offset.length_squared()
		if distance < closest:
			closest = distance
			target = index
	return target


# Prefer an untouched neighbour, then loop back through the local group.
# Count visits per discharge so two emitters can independently hold a crowd.
func _tesla_neighbor(previous: int, origin: Vector2, visits: Dictionary) -> int:
	var best := -1
	var count := Book.TESLA_BOUNCES + 1
	var nearest := INF
	for i in _enemies.size():
		if i == previous or _enemies[i].health <= 0 or _reserved.has(i):
			continue
		if _enemies[i].gate_lord and _lord.action == &"statue":
			continue
		var distance := ((target_position(i) - origin) / WalkableArea.GROUND_PROJECTION).length_squared()
		if distance > Book.TESLA_JUMP * Book.TESLA_JUMP:
			continue
		var hits: int = visits.get(i, 0)
		if hits < count or (hits == count and distance < nearest):
			best = i
			count = hits
			nearest = distance
	return best


func _shock(enemy: Demon, direction: Vector2) -> void:
	if enemy.health <= 0 or _committed(enemy) or (enemy.gate_lord and not _lord.action.is_empty()):
		return
	if enemy.stun <= Book.TESLA_STUN:
		enemy.stun = Book.TESLA_STUN
		enemy.shocked = true
	enemy.block_time = 0.0
	enemy.motion.set_blocking(false)
	if enemy.kind == SUMMONER:
		enemy.magic.cancel_ritual()
	if enemy.special != null and not enemy.special.kind.is_empty():
		enemy.special.cancel(enemy.rig)
	# A light hit by itself cannot stop a brute in mid-swing.
	if not enemy.motion.attack_name().is_empty():
		var flinch := Damage.preset(&"hit_reaction")
		flinch.hitstop_duration = 0.0
		enemy.motion.receive_hit(flinch, direction)
	enemy.motion.hold_hit_reaction(Book.TESLA_STUN)
	enemy.pending_time = 0.0


func tesla_discharge(index: int, direction: Vector2, guest: Dictionary) -> PackedVector2Array:
	var links := PackedVector2Array()
	var hero := _host if guest.is_empty() else _guest(guest)
	if not _active or hero == null or hero.health <= 0:
		return links
	var visits := {}
	var hit := {damage = Book.ARC_DAMAGE, reaction = &"hit_reaction", pause = 0.0}
	for hop in Book.TESLA_BOUNCES + 1:
		var origin := target_position(index)
		var count: int = visits.get(index, 0)
		hit.damage = Book.ARC_DAMAGE if count == 0 else Book.TESLA_RETURN_DAMAGE
		if not _hero_spell_hit(hero, index, hit, direction, &"lightning", {}):
			break
		_shock(_enemies[index], direction)
		if hop == Book.TESLA_BOUNCES:
			break
		visits[index] = count + 1
		index = _tesla_neighbor(index, origin, visits)
		if index < 0:
			break
		direction = origin.direction_to(target_position(index))
		links.append(aim_point(index))
	return links


func flame_contacts(source: Vector2, axis: Vector2, reach: float) -> PackedInt32Array:
	var contacts := PackedInt32Array()
	if _lord != null:
		_lord.targets.scorch(contacts, source, axis, reach)
	var bounds := Rect2(source, axis * reach).abs().grow(46.0)
	for i in _enemies.size():
		var enemy := _enemies[i]
		if enemy.health > 0 and not _reserved.has(i) and bounds.intersects(_paint_bounds(enemy).grow(72.0)) \
				and Flame.touches(enemy.rig, source, axis, reach):
			contacts.append(i)
	return contacts


# Bottles land on the floor. Resolve by feet even for a prone or towering
# foe. Holy water can end the resurrection timer of a fallen knight.
func ground_splash(feet: Vector2, radius: float, item: StringName, power: int) -> void:
	if not _active:
		return
	for i in _enemies.size():
		var enemy := _enemies[i]
		if not enemy.alive() or enemy.climb != null or _reserved.has(i):
			continue
		var offset := enemy.rig.position - feet
		if (offset / Vector2(1.0, 0.58)).length_squared() > radius * radius:
			continue
		var direction := Vector2(1 if offset.x >= 0 else -1, 0.2 * signf(offset.y)).normalized()
		var point := enemy.rig.get_part(&"torso").global_position
		if item == &"holy_water":
			if enemy.kind == KNIGHT or enemy.rig.is_undead():
				_finishing_hit(i, &"knockdown", direction, power, 0.0, point)
		elif enemy.health > 0:
			_hit(i, &"knockdown" if item == &"barrel" else &"hit_reaction", direction, power, 0.0, point)


func detonate(origin: Vector2, direct_target: int, shooter := 1, radius := Grenade.Book.BLAST_RADIUS, power: int = Grenade.Book.GRENADE.damage) -> void:
	if not _active:
		return
	var hero: Hero
	for member in _party:
		if member.stats.get(&"slot", 1) == shooter:
			hero = member
			break
	if hero == null:
		return
	if _lord != null:
		_lord.targets.detonate(hero, origin, direct_target, radius, power)
	for i in _enemies.size():
		var enemy := _enemies[i]
		if not enemy.alive() or _reserved.has(i):
			continue
		var point := enemy.rig.get_part(&"torso").global_position if enemy.downed_time > 0 else aim_point(i)
		var offset := point - origin
		var amount := Grenade.damage(offset.length(), direct_target == i, radius, power)
		if amount <= 0 or (enemy.kind == SUMMONER and _ward_blocks(enemy, hero.rig)):
			continue
		var critical := _critical(enemy, amount, hero)
		var direction := Vector2(offset.x, offset.y * 0.35).normalized()
		if direction.is_zero_approx():
			direction = Vector2(hero.motion.facing(), 0)
		# A knight's plate keeps the body intact even at the blast centre.
		# The downed knight still needs a stake or a fall into a chasm.
		var reaction := &"stagger" if enemy.kind == BOSS else &"knockdown"
		if enemy.kind == KNIGHT:
			_hit(i, reaction, direction, amount * (2 if critical else 1), 0.028, point, critical)
			continue
		if _finishing_hit(i, reaction, direction, amount * (2 if critical else 1), 0.028, point, critical) and not enemy.alive():
			if not enemy.gate_lord:
				shattered.emit(enemy.rig, origin)
				_disperse(enemy)
			if critical and not enemy.mirror:
				critical_kill.emit(shooter)


func spell_hit(index: int, spell: Dictionary, direction: Vector2, kind: StringName = &"",
		shell_rolls: Dictionary = {}) -> bool:
	return _hero_spell_hit(_host, index, spell, direction, kind, shell_rolls)


func ally_spell_hit(ally: Dictionary, index: int, damage: int, direction: Vector2,
		kind: StringName = &"", chained := false, shell_rolls := {}) -> bool:
	var hero := _guest(ally)
	if hero == null or hero.health <= 0 or damage <= 0 or not direction.is_finite():
		return false
	var spell := {&"reaction": &"hit_reaction", &"damage": damage}
	if chained:
		spell.reaction = &"knockdown"
	elif Guns.AMMUNITION.has(kind) and kind != Guns.TESLA:
		spell.reaction = Book.projectile(kind).reaction
	return _hero_spell_hit(hero, index, spell, direction, kind, shell_rolls)


func _hero_spell_hit(hero: Hero, index: int, spell: Dictionary, direction: Vector2, kind: StringName,
		shell_rolls: Dictionary) -> bool:
	if _active and _lord != null and index >= Lord.Targets.FIRST:
		return _lord.targets.hit(index, hero, spell.damage)
	if not _active or index < 0 or index >= _enemies.size() or _reserved.has(index):
		return false
	var enemy := _enemies[index]
	# Only the five shamblers can be staked by a bolt. Climbers at zero
	# health and bodies already credited to the party are never targets.
	if kind == Guns.CROSSBOW and enemy.skin in DemonSkin.UNDEAD and enemy.alive() and spell.damage > 0:
		return _finishing_hit(index, spell.reaction, direction, maxi(1, enemy.health),
			spell.get(&"pause", 0.02), enemy.rig.get_part(&"torso").global_position)
	if enemy.health <= 0:
		return false
	var point := target_position(index) - Vector2(0, 95)
	var reaction: StringName = spell.reaction
	if enemy.kind == KNIGHT:
		if Book.is_bullet(kind) and block_bullet(index, spell.damage):
			return false
		if knight_antimagic(index) and (kind.is_empty() or kind in [&"lightning", &"fire_breath", Guns.TESLA]):
			return false
	if kind == Guns.RAILGUN:
		var amount: int = spell.damage
		if is_boss(index):
			amount *= Book.RAIL_BOSS_MULTIPLIER
			reaction = &"stagger"
		return _player_hit(hero, index, reaction, direction, amount, Book.RAIL.pause, point,
			_critical(enemy, amount, hero), &"", false)
	# Keep the guardian's armour response. In particular, a shotgun blast
	# must not launch him or keep restarting his get-up between abilities.
	if _enemies[index].kind == BOSS and Guns.AMMUNITION.has(kind):
		reaction = &"stagger" if kind in [Guns.RIFLE, Guns.MUSKET] or Book.is_shotgun(kind) else &"hit_reaction"
	if enemy.kind == SUMMONER and not kind.is_empty() and spell.damage > 0 and _ward_blocks(enemy, hero.rig):
		return false
	var critical := false
	if Book.is_shotgun(kind):
		# Every pellet hitting this target inherits the shell's first roll.
		if not shell_rolls.has(index):
			shell_rolls[index] = _critical(enemy, spell.damage, hero)
		critical = shell_rolls[index]
	elif not kind.is_empty() and (kind != &"lightning" or enemy.arc_crit_delay <= Motion.EPSILON):
		# Both Tesla guns and channelled lightning share this opportunity.
		if kind == &"lightning":
			enemy.arc_crit_delay = ARC_CRIT_INTERVAL
		critical = _critical(enemy, spell.damage, hero)
	# A critical bolt still doubles ordinary damage to the lich, but
	# cannot dismember him and bypass his five-second stake window.
	var can_execute := not (kind == Guns.CROSSBOW and enemy.kind == LICH)
	return _player_hit(hero, index, reaction, direction, spell.damage, spell.get(&"pause", 0.02), point,
		critical, &"", Guns.AMMUNITION.has(kind), can_execute)


# Melee stakes, bolts, dismemberment and chasms all share the same
# kill, loot and door accounting.
func hammer_finish(index: int, heart: Vector2, size_factor: float) -> bool:
	var enemy := _enemies[index]
	enemy.motion.execution_cut = &"stake"
	if not _finishing_hit(index, &"hit_reaction", Vector2.DOWN, 1, 0.0, heart):
		enemy.motion.execution_cut = &""
		return false
	enemy.last_breath = LastBreath.new()
	enemy.last_breath.attach(enemy.rig, size_factor)
	return true


func _finishing_hit(index: int, reaction: StringName, direction: Vector2, damage: int,
		pause: float, point: Vector2, critical := false) -> bool:
	return _hit(index, reaction, direction, damage, pause, point, critical, false, ImpactMode.FINISH)


func _hit(index: int, reaction: StringName, direction: Vector2, damage: int,
		pause: float, point: Vector2, critical := false, blocked := false, mode := ImpactMode.NORMAL) -> bool:
	var enemy := _enemies[index]
	var finishing := mode == ImpactMode.FINISH
	if enemy.gate_lord and enemy.health > 0:
		damage = _lord.incoming(damage)
	if mode == ImpactMode.KICK:
		reaction = &"airborne_knockback"
	elif mode == ImpactMode.TITAN:
		# Heavies slide under a light cut and keep their committed moves.
		# Smaller foes take the full launch, even at zero HP.
		if enemy.kind not in [BRUTE, BOSS]:
			reaction = &"airborne_knockback"
		elif reaction in [&"hit_reaction", &"stagger"]:
			reaction = &"ground_knockback"
	var profile := Damage.preset(reaction)
	if enemy.health <= 0 and not (finishing and enemy.downed_time > 0.0):
		return false
	if damage <= 0 or profile == null or not direction.is_finite():
		return false
	match reaction:
		&"stagger": profile.knockback_velocity = 124.0
		&"ground_knockback": profile.knockback_velocity = 286.0
		&"stumbling_back": profile.knockback_velocity = 430.0
		&"airborne_knockback", &"knockdown": profile.knockback_velocity = 420.0
	if mode == ImpactMode.KICK:
		profile.vertical_impulse = 230.0
		profile.launch_delay = 0.0
	elif mode == ImpactMode.TITAN:
		profile.knockback_velocity = TITAN_PUSH
		if enemy.kind not in [BRUTE, BOSS]:
			profile.vertical_impulse = 295.0
			profile.launch_delay = 0.0
	profile.knockback_velocity *= RESISTANCE[enemy.kind] * knockback_multiplier
	profile.hitstop_duration = pause
	return _apply_impact(index, profile, direction, damage, point, critical, blocked, MAX_TRANSFERS, finishing)


# Secondary hits use the remaining momentum instead of a fresh weapon
# preset. All lethal contacts share one path for waves, souls and exits.
func _apply_impact(index: int, profile: Damage, direction: Vector2, damage: int, point: Vector2,
		critical: bool, blocked: bool, transfers: int, finishing := false) -> bool:
	var enemy := _enemies[index]
	# A living knight slides under heavy blows. Apply this at the shared
	# impact boundary so a collision transfers momentum under the same rule.
	if enemy.kind == KNIGHT and damage < enemy.health and profile.causes_knockdown:
		var slide := Damage.preset(&"ground_knockback")
		slide.knockback_velocity = profile.knockback_velocity
		slide.hitstop_duration = profile.hitstop_duration
		profile = slide
	var reaction := profile.reaction
	if enemy.kind in [BOSS, BRUTE]:
		# Committed axe swings absorb the reaction but still take damage.
		profile.interrupts_attack = false
	var amount := mini(enemy.health, damage)
	var depleted := amount == enemy.health
	var collapse := depleted and not finishing and (enemy.kind == KNIGHT or enemy.rig.is_undead())
	var fatal := depleted and not collapse
	# Allow follow-up damage during a stronger reaction, without restarting
	# hitstun on every bullet or disrupting the landing/get-up animation.
	var casting := _committed(enemy) or (enemy.kind == BRUTE and reaction == &"hit_reaction"
		and not enemy.special.kind.is_empty())
	if enemy.gate_lord:
		# Keep the ability clock running under automatic fire. Only the
		# authored grip break interrupts a cast. All weapons share the death.
		if fatal:
			_lord.die()
	elif (not casting and not blocked or depleted) and enemy.motion.receive_hit(
			profile, direction, depleted, UNDEAD_RECOVERY if collapse else 0.0):
		if enemy.kind == SUMMONER:
			enemy.magic.cancel_ritual()
		elif enemy.kind == LICH:
			enemy.hex.interrupt(enemy.rig)
			_lich.interrupt()
		if enemy.special != null:
			enemy.special.cancel(enemy.rig)
		enemy.painted_bounds = Rect2()
		enemy.pending_time = 0.0
		enemy.propelled = false
		if profile.knockback_velocity > 0:
			enemy.propel(transfers, damage > 0 and not depleted)
		enemy.intent = &"damage_reaction"
	elif depleted:
		return false
	if amount == 0 and not fatal:
		return true
	enemy.health -= amount
	if depleted:
		enemy.downed_time = UNDEAD_RECOVERY if collapse else 0.0
		if enemy.kind == KNIGHT:
			_end_knight_stance(enemy)
	if collapse:
		enemy.stun = 0.0
		enemy.block_time = 0.0
		enemy.repel = Vector2.ZERO
	if not depleted and enemy.motion.is_prone():
		enemy.motion.hold_down(0.85)
	if enemy.gate_lord and not fatal:
		_lord.check_rage()
	if fatal and not enemy.mirror:
		if enemy.kind == SUMMONER:
			_retire_mage(enemy)
		if not _mages.is_empty() and _party_alive():
			_harvest(enemy)
		# Only the first portal keeps its guardian outside the counted wave.
		var first_guardian := _portal_room and not _second_portal and enemy.kind == BOSS
		if not first_guardian:
			_killed += 1
		if _second_portal and index == _boss_index:
			_boss_index = -1
		if _killed == _total:
			if _portal_room and not _second_portal and not first_guardian:
				_next_spawn = FINAL_ARRIVAL
			else:
				_cleared = true
				if _portal_room:
					_portal.shatter()
					feedback.emit(&"wall", portal_position - Vector2(0, 120), Vector2.DOWN)
	if blocked and not fatal:
		reaction = &"block"
		point = enemy.rig.get_grip_point(&"near").global_position
	else:
		enemy.flash = 0.095
	if amount > 0:
		damage_number.emit(enemy.rig, amount, critical)
	enemy_hit.emit(_enemy_id(index), reaction, direction, amount, fatal)
	var effect := &"armour" if blocked or enemy.kind in [BUTCHER, BOSS, KNIGHT] else &"demon"
	feedback.emit(&"execution" if critical and fatal else effect, point, direction)
	return true


# A committed boss move resists stagger, including during the half-second
# windup. The spent stance after the last spin can be punished normally.
func _committed(enemy: Demon) -> bool:
	if enemy.kind != BOSS or enemy.special.kind.is_empty():
		return false
	return not enemy.special.spin_recovering()


func _impact_damage(source: Demon, target: Demon, speed: float) -> int:
	if not source.damaging_push or source.health <= 0 or speed < HARD_IMPACT_SPEED or target.kind == BOSS:
		return 0
	return clampi(roundi((speed - 110.0) * 0.065), 4, 24)


func _check_collision(source: int, velocity: Vector2) -> void:
	var enemy := _enemies[source]
	var speed := velocity.length()
	if speed < 55.0 or _reserved.has(source):
		enemy.propelled = false
		return
	# Probe just beyond the resolved footprint in the direction of momentum.
	# This distinguishes a real collision from deceleration on an open floor.
	var direction := velocity / speed
	var center := enemy.rig.position + direction * 0.5
	var body := Rect2(center - HALF_EXTENT, 2.0 * HALF_EXTENT)
	for index in _enemies.size():
		var other := _enemies[index]
		if other == enemy or other.health <= 0 or (other.rig.position - center).dot(direction) <= 0:
			continue
		if not body.intersects(Rect2(other.rig.position - SOLID_HALF_EXTENT, 2.0 * SOLID_HALF_EXTENT)):
			continue
		enemy.propelled = false
		if _reserved.has(index) or enemy.transfers_left <= 0:
			return
		var impulse: float = speed * 0.73 * RESISTANCE[other.kind]
		var hit := Damage.preset(&"knockdown" if impulse >= 172.0 else &"stagger")
		hit.knockback_velocity = impulse
		hit.hitstop_duration = 0.035
		var point := other.rig.global_position - Vector2(0, 83)
		var damage := _impact_damage(enemy, other, speed)
		_apply_impact(index, hit, direction, damage, point, false, false, enemy.transfers_left - 1)
		enemy.motion.hitstop(0.035)
		feedback.emit(&"collision", point, direction)
		return
	var struck := not _bounds.encloses(body)
	for box in _obstacles:
		if body.intersects(box):
			obstacle_hit.emit(box.get_center(), direction)
			struck = true
			break
	if struck:
		enemy.flash = 0.095
		var point := enemy.rig.global_position - Vector2(0, 92)
		var rebound := Damage.preset(&"stagger")
		rebound.interrupt_priority = 5
		rebound.knockback_velocity = minf(speed * 0.24, 95)
		rebound.hitstop_duration = 0.055
		if enemy.health > 0 and not _committed(enemy):
			var damage := _impact_damage(enemy, enemy, speed)
			_apply_impact(source, rebound, -direction, damage, point, false, false, 0)
			# An airborne target keeps the arc instead of a standing stagger.
			enemy.motion.redirect_flight(-direction * rebound.knockback_velocity)
		enemy.propelled = false
		enemy.motion.hitstop(0.055)
		feedback.emit(&"wall", point, direction)


func _enemy_strike(side: StringName, serial: int, previous: PackedVector2Array,
		current: PackedVector2Array, index: int) -> void:
	if not _active or not _party_alive():
		return
	var enemy := _enemies[index]
	if enemy.health == 0:
		return
	if serial != enemy.last_swing:
		enemy.shaft.clear()
		enemy.last_swing = serial
		if enemy.gate_lord:
			_lord.sword_strike()
		swing.emit(enemy.rig, side, current[0])
	var shaft := PackedVector2Array()
	if enemy.gate_lord or enemy.mirror:
		# Inside the blade's arc a close sweep can still hit with the
		# armored sword arm. Use its actual elbow and the hilt for contact.
		var elbow := enemy.rig.get_part(&"far_forearm").global_position
		shaft = PackedVector2Array([elbow, current[0]])
	elif enemy.kind in [BOSS, BRUTE]:
		# Sweep the haft once per sample, with the same history for every hero.
		var axe := enemy.rig.get_part(&"near_item")
		shaft = PackedVector2Array([axe.to_global(axe.offset + Vector2(39, 270)),
			axe.to_global(axe.offset + Vector2(1240, 270))])
	var attack: StringName = enemy.motion.attack_name()
	var kind: StringName = Combat.ATTACK_REACTIONS.get(attack, &"hit_reaction")
	if attack == &"heavy":
		kind = &"knockdown"
	for hero in _party:
		if hero.health <= 0 or enemy.last_dealt.get(hero.id, -1) == serial:
			continue
		var point := Combat.guard_contact(enemy.rig, hero.rig, previous, current)
		if not point.is_finite() and not shaft.is_empty() and (hero.rig.position.x - enemy.rig.position.x) * enemy.motion.facing() >= 0:
			point = Combat.guard_contact(enemy.rig, hero.rig, shaft if enemy.shaft.is_empty() else enemy.shaft, shaft)
		if not point.is_finite():
			continue
		var direction := _away(enemy.rig, hero.rig, current)
		var impact: float = enemy.rig.held_impact_scale(side) * DAMAGE_SCALE[enemy.kind] * damage_multiplier
		if enemy.mirror:
			impact *= 0.5
		elif enemy.necro_sword:
			impact *= NECRO_IMPACT
		var hit := Combat.apply_hit(hero.motion, hero.health, kind, direction, impact, enemy.rig.held_strike_pause(side))
		if hit.is_empty():
			continue
		enemy.last_dealt[hero.id] = serial
		enemy.motion.hitstop(hit.pause)
		_damage_hero(hero, kind, direction, hit, point)
	enemy.shaft = shaft


func stop_breath_audio() -> void:
	if _lord != null:
		_lord.effects.stop_audio()
	for enemy in _enemies:
		if enemy.special != null:
			enemy.special.breath_voice.stop()


func _cancel_brutes() -> void:
	if _lord != null:
		_lord.effects.stop_audio()
	for enemy in _enemies:
		if enemy.special != null:
			enemy.special.cancel(enemy.rig)


# Brute.contact owns the pass clock and the rendering of the jet/axe.
# Its dealt flag resets at the start of each pass. Preserve the aggregate
# result for rush recovery but let each hero take one hit from an area attack.
func _special_contacts(enemy: Demon, origin: Vector2) -> void:
	var special := enemy.special
	if not special.dealt_damage:
		enemy.special_hits.clear()
	for hero in _party:
		if hero.health <= 0 or special.kind.is_empty():
			continue
		special.dealt_damage = enemy.special_hits.has(hero.id)
		if special.contact(enemy.rig, origin, hero.rig.position, hero.motion.visual_height()):
			_brute_hit(enemy, hero)
			if special.dealt_damage:
				enemy.special_hits[hero.id] = true
	special.dealt_damage = not enemy.special_hits.is_empty()


func _brute_hit(enemy: Demon, hero: Hero) -> void:
	var rush := enemy.special.kind == Brute.RUSH
	var spin := enemy.special.kind == Brute.SPIN
	var reaction := &"ground_knockback" if rush else &"stagger"
	var direction := Vector2(enemy.special.direction, 0)
	var base := 20 if rush else 18
	if spin:
		reaction = &"knockdown"
		base = 16
		if hero.rig.position.x != enemy.rig.position.x:
			direction.x = signf(hero.rig.position.x - enemy.rig.position.x)
	elif enemy.kind == BOSS:
		base = 27 if rush else 24
	var damage := maxi(1, roundi(base * damage_multiplier))
	var guard := Combat.Guard.BLOCKABLE if rush else Combat.Guard.BYPASS
	if spin:
		guard = Combat.Guard.BREAK
	var hit := Combat.apply_damage(hero.motion, hero.health, reaction, direction, damage, 0.0, spin, guard)
	if not hit.is_empty():
		enemy.special.dealt_damage = true
		var point := hero.rig.global_position + Vector2.UP * 85
		feedback.emit(&"heavy" if rush or spin else &"fire", point, direction)
		_damage_hero(hero, reaction, direction, hit, point)


func _damage_hero(hero: Hero, kind: StringName, direction: Vector2, hit: Dictionary, point: Vector2) -> void:
	hero.health -= hit.amount
	if hit.fatal:
		_floor_dirty = true
		if not _party_alive():
			_clear_magic()
			_cancel_brutes()
	var reaction := &"block" if hit.get(&"blocked", false) else kind
	if hero == _host:
		player_hit.emit(reaction, direction, hit.amount, hit.fatal)
	else:
		ally_hit.emit(hero.rig, reaction, direction, hit.amount, hit.fatal)
	if kind != &"chasm":
		impact.emit(point, &"")


func _enemy_landed(position: Vector2, fatal: bool, index: int) -> void:
	if _active:
		ground_impact.emit(position, fatal, _enemy_id(index))


func _away(source: EmberGuard, target: EmberGuard, segment: PackedVector2Array) -> Vector2:
	var away := (target.global_position - source.global_position).normalized()
	if away.is_zero_approx():
		return Vector2.RIGHT if segment[1].x >= segment[0].x else Vector2.LEFT
	return away


func _enemy_id(index: int) -> StringName:
	return StringName("demon_%d" % (index + 1))
