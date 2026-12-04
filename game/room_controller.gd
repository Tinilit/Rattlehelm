class_name RoomController
extends Node2D

signal room_cleared
signal exit_requested
signal fitting_requested
signal hero_defeated
signal frame_ready

const DEFEAT_HOLD_TICKS := 8
const OUTFITTER_RANGE := 53.0
const KNIFE_THROW := preload("res://actors/combat/knife_throw.gd")

@export var training_yard := false
@export var player_scene: PackedScene

@onready var actor_layer: Node2D = $Actors
@onready var marks: FloorMarks = $FloorMarks
@onready var fx: ArenaFX = $FX
@onready var sound: SoundStage = $Sound
@onready var _gate: Portcullis = $Portcullis
@onready var entry: Marker2D = $Anchors/Entry
@onready var exit: Marker2D = $Anchors/Exit
@onready var enemy_spawns := get_node_or_null(^"Anchors/EnemySpawns") as Node2D
@onready var _reinforcement_spawns := get_node_or_null(^"Anchors/ReinforcementSpawns") as Node2D
@onready var _outfitter := get_node_or_null(^"Actors/Outfitter") as Node2D

var actor_list: Array[Combatant] = []
var hero: Combatant
var cleared := false
var clock := 0
var hitstop := 0
var players_hits := 0
var enemy_hits := 0
var enemy_misses := 0
var goblins_spawned := 0
var last_enemy_miss_depth := 0.0
var last_enemy_miss_facing := 0
var last_material := -1
var last_attack_facing := 0
var last_attack_start_tick := -1
var last_impact_tick := -1
var last_enemy_miss_tick := -1
var _brains: Dictionary[int, GatekeeperBrain] = {}
var _falling_enemies: Array[Combatant] = []
var _offhand_pickups: Array[OffhandPickup] = []
var _next_spawn_id := 1
var _required_enemies_remaining := 0
var _reinforcement: EnemyDef
var _reinforcement_interval_ticks := 0
var _first_reinforcement_pending := false
var _ending := false
var _defeat_ticks := 0
var _commands: PlayerCommandSource
@onready var _knives := KNIFE_THROW.new()


func _ready() -> void:
	fx.camera = $Camera
	_knives.name = &"ThrownKnives"
	add_child(_knives)
	marks.exit_point = exit.position
	set_physics_process(false)


func begin(
	encounter: EncounterDef, loadout: WeaponDef, health: int, flasks: int,
	commands: PlayerCommandSource, offhand_equipment: StringName = &"", next_strike_offhand := false
) -> void:
	_commands = commands
	hero = spawn_actor(player_scene, loadout, entry.position, 0, 100)
	hero.health = health
	hero.flasks = flasks
	hero.equip_offhand(offhand_equipment, next_strike_offhand)
	hero.action_started.connect(_on_hero_action)
	for child: Node in actor_layer.get_children():
		var target := child as PracticeTarget
		if target != null:
			target.spawn_id = _next_spawn_id
			_next_spawn_id += 1
			target.team = 1
			actor_list.append(target)
		elif child is OffhandPickup:
			_offhand_pickups.append(child)
	if encounter != null:
		_reinforcement = encounter.reinforcement
		_reinforcement_interval_ticks = encounter.reinforcement_interval_ticks
		_first_reinforcement_pending = encounter.first_reinforcement_required
		_required_enemies_remaining = int(_first_reinforcement_pending)
		for index: int in encounter.roster.size():
			var definition := encounter.roster[index]
			var point := enemy_spawns.get_child(index) as Marker2D
			var actor := _spawn_enemy(definition, point.position, -1)
			actor.defeated.connect(_on_required_enemy_defeated)
			_required_enemies_remaining += 1
	cleared = _required_enemies_remaining == 0
	if cleared:
		_gate.open_immediately()
	marks.fighters = actor_list
	marks.gate_open = cleared
	set_physics_process(true)


func spawn_actor(
	scene: PackedScene, weapon: WeaponDef, floor_point: Vector2, team: int, hp: int, facing: int = 1
) -> Combatant:
	var actor := scene.instantiate() as Combatant
	actor.spawn_id = _next_spawn_id
	_next_spawn_id += 1
	actor.weapon = weapon
	actor.team = team
	actor.health = hp
	actor.max_health = hp
	actor.position = floor_point
	actor.facing = facing
	actor_layer.add_child(actor)
	actor.reset_physics_interpolation()
	actor.sound_requested.connect(sound.play)
	actor.air_landed.connect(_on_landing)
	if team != 0 and not actor.is_practice_target():
		actor.defeated.connect(_on_enemy_falling)
	actor_list.append(actor)
	return actor


func living_enemy(enemy_id: StringName = &"") -> Combatant:
	for actor: Combatant in actor_list:
		if actor.team == 0 or actor.is_practice_target() or actor.is_dead():
			continue
		var brain: GatekeeperBrain = _brains.get(actor.spawn_id)
		if enemy_id.is_empty() or (brain != null and brain.definition.id == enemy_id):
			return actor
	return null


func living_goblin() -> Combatant:
	return living_enemy(&"goblin")


func enemy_label_key(actor: Combatant) -> StringName:
	var brain: GatekeeperBrain = _brains.get(actor.spawn_id)
	return brain.definition.label_key if brain != null else &""


func _spawn_enemy(definition: EnemyDef, point: Vector2, facing: int) -> Combatant:
	var actor := spawn_actor(definition.actor_scene, definition.weapon, point, 1, definition.health, facing)
	actor.speed = definition.move_speed
	_brains[actor.spawn_id] = GatekeeperBrain.new(definition, clock)
	return actor


func _spawn_reinforcement_if_due() -> void:
	if (
		_reinforcement == null or _reinforcement_interval_ticks <= 0 or _reinforcement_spawns == null
		or clock % _reinforcement_interval_ticks != 0 or hero.is_dead()
	):
		return
	var spawn: Marker2D
	var farthest := -1.0
	for child: Node in _reinforcement_spawns.get_children():
		var marker := child as Marker2D
		if marker == null:
			continue
		var distance := marker.position.distance_squared_to(hero.position)
		if distance > farthest:
			spawn = marker
			farthest = distance
	if spawn != null:
		var facing := -1 if hero.position.x < spawn.position.x else 1
		var actor := _spawn_enemy(_reinforcement, spawn.position, facing)
		if _first_reinforcement_pending:
			actor.defeated.connect(_on_required_enemy_defeated)
			_first_reinforcement_pending = false
		if _reinforcement.id == &"goblin":
			goblins_spawned += 1


func has_kick_target(source: Combatant) -> bool:
	for target: Combatant in actor_list:
		var separation := target.position - source.position
		if (
			target.team != source.team and not target.is_dead() and target.height < 10.0
			and separation.x * source.facing > 0.0 and absf(separation.x) <= 25.0
			and absf(separation.y) <= 12.0
			and ContactResolver.clear_line(get_world_2d().direct_space_state, source.position, target.position)
		):
			return true
	return false


func can_exit() -> bool:
	return (
		cleared and not hero.is_dead() and _gate.is_open()
		and exit.position.distance_to(hero.position) < 63.0
	)


func nearby_offhand_pickup() -> OffhandPickup:
	if hero == null or hero.is_dead() or hero.height > 0.0:
		return null
	var nearest: OffhandPickup
	var distance_limit := OffhandPickup.INTERACT_RANGE ** 2
	for pickup: OffhandPickup in _offhand_pickups:
		if not pickup.visible or pickup.equipment == hero.offhand_equipment:
			continue
		var distance := pickup.global_position.distance_squared_to(hero.global_position)
		if distance < distance_limit and ContactResolver.clear_line(
			get_world_2d().direct_space_state, hero.global_position, pickup.global_position
		):
			nearest = pickup
			distance_limit = distance
	return nearest


func nearby_outfitter() -> bool:
	return (
		_outfitter != null and hero != null and not hero.is_dead() and hero.height <= 0.0
		and _outfitter.global_position.distance_squared_to(hero.global_position) < OUTFITTER_RANGE ** 2
	)


func flush_commands() -> void:
	_commands.clear()
	if hero != null:
		hero.clear_commands()


func _physics_process(delta: float) -> void:
	if _ending:
		return
	if hitstop > 0:
		hitstop -= 1
		frame_ready.emit()
		return
	clock += 1
	_spawn_reinforcement_if_due()
	for actor: Combatant in actor_list:
		var intent: CombatIntent
		if actor == hero:
			intent = _commands.take_intent()
		elif _brains.has(actor.spawn_id):
			intent = _brains[actor.spawn_id].decide(actor, hero, clock)
		else:
			intent = CombatIntent.new()
		actor.tick(intent, self, clock)

	for actor: Combatant in actor_list:
		actor.sample_pose(delta)

	var space := get_world_2d().direct_space_state
	var contacts := ContactResolver.gather(actor_list, space)
	contacts.append_array(_knives.advance(actor_list, space))
	if (
		hero.rig != null and hero.action.kind == ActionState.Kind.KNIFE
		and hero.action.tick == KNIFE_THROW.TIMING.RELEASE_TICK
	):
		_knives.launch(hero, hero.rig.knife_release_point(), space)
	_note_whiffs()
	for contact: CombatContact in contacts:
		contact.target.take_contact(contact)
		hitstop = maxi(hitstop, contact.attack.hitstop)
		if contact.source == hero:
			players_hits += 1
			last_material = contact.target.contact_material()
			last_impact_tick = clock
		elif contact.target == hero:
			enemy_hits += 1

	for actor: Combatant in actor_list:
		actor.present(delta)
		fx.observe_weapon(actor)
		actor.action.tick += 1
	_present_contacts(contacts)
	_despawn_fallen_enemies()

	if hero.is_dead():
		if _death_pose_finished(hero):
			if _defeat_ticks == 0:
				_hide_in_smoke(hero)
			_defeat_ticks += 1
		if _defeat_ticks >= DEFEAT_HOLD_TICKS:
			_ending = true
			hero_defeated.emit()
	elif not cleared and _required_enemies_remaining == 0:
		cleared = true
		_gate.lift()
		sound.play(preload("res://content/audio/gate.wav"))
		room_cleared.emit()

	marks.gate_open = cleared and _gate.is_open()
	var exit_selected := hero.interact_requested and can_exit()
	if hero.interact_requested and not exit_selected:
		if nearby_outfitter():
			fitting_requested.emit()
		else:
			_take_offhand_pickup()
	frame_ready.emit()
	if exit_selected:
		_ending = true
		exit_requested.emit()


func _take_offhand_pickup() -> void:
	var pickup := nearby_offhand_pickup()
	if pickup == null:
		return
	var previous := hero.offhand_equipment
	hero.equip_offhand(pickup.equipment)
	pickup.equipment = previous
	sound.play(preload("res://content/audio/draw.wav"), hero.position)


func _present_contacts(contacts: Array[CombatContact]) -> void:
	var attacks_played: Dictionary[int, Dictionary] = {}
	for contact: CombatContact in contacts:
		var source := contact.source
		if (
			source.rig != null and source.action.attack == contact.attack
			and contact.attack.contact_on_weapon and not contact.attack.uses_blade_span
		):
			contact.point = source.rig.point_on_weapon(contact.point)
		var material := contact.target.contact_material()
		var sounds_played: Dictionary = attacks_played.get(source.spawn_id, {})
		if not sounds_played.has(material):
			sound.impact(material)
		fx.strike(contact, sounds_played.is_empty())
		sounds_played[material] = true
		attacks_played[source.spawn_id] = sounds_played


func _note_whiffs() -> void:
	for actor: Combatant in actor_list:
		var action := actor.action
		if actor.team == 0 or not action.active() or not action.struck.is_empty():
			continue
		if action.tick == action.attack.startup + action.attack.active - 1:
			enemy_misses += 1
			last_enemy_miss_tick = clock
			last_enemy_miss_depth = absf(hero.position.y - actor.position.y)
			last_enemy_miss_facing = actor.facing


func _on_landing(floor_point: Vector2) -> void:
	sound.play(preload("res://content/audio/boot.wav"), floor_point)
	fx.dust(floor_point)


func _on_enemy_falling(actor: Combatant) -> void:
	_falling_enemies.append(actor)


func _despawn_fallen_enemies() -> void:
	for index in range(_falling_enemies.size() - 1, -1, -1):
		var actor := _falling_enemies[index]
		if not _death_pose_finished(actor):
			continue
		_hide_in_smoke(actor)
		_falling_enemies.remove_at(index)
		actor_list.erase(actor)
		_brains.erase(actor.spawn_id)
		actor.queue_free()


func _death_pose_finished(actor: Combatant) -> bool:
	return actor.height <= 0.0 and (actor.rig == null or actor.rig.playback_position() >= FighterRig.DEATH_DURATION)


func _hide_in_smoke(actor: Combatant) -> void:
	var center := fx.to_local(actor.global_position) + Vector2(24.0 * actor.facing, -17.0)
	fx.corpse_smoke(center, hero.reduce_flashes)
	actor.hide()


func _on_required_enemy_defeated(_actor: Combatant) -> void:
	_required_enemies_remaining -= 1


func _on_hero_action(_clip: StringName) -> void:
	if hero.action.kind in [ActionState.Kind.ATTACK, ActionState.Kind.KNIFE]:
		last_attack_facing = hero.facing
		last_attack_start_tick = clock
