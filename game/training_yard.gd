extends Node2D
## Active blade sweeps are supplied by the same motion controller used for reviews.

signal strike_contact(side: StringName, attack_id: int, position: Vector2)
signal sound_event(id: StringName, position: Vector2)
signal damage_event(target: StringName, kind: StringName, direction: Vector2, amount: int, fatal: bool)
signal ground_contact(target: StringName, position: Vector2, fatal: bool)

const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Target := preload("res://game/practice_target.gd")
const Diagnostics := preload("res://game/training_diagnostics.gd")
const WalkableArea := preload("res://actors/ember_guard/guard_walkable_area.gd")
const Combat := preload("res://game/combat_contact.gd")
const Sweep := preload("res://game/blade_sweep.gd")
const SpellBook := preload("res://game/spell_book.gd")
const SpellEffects := preload("res://game/spell_effects.gd")
const Flight := preload("res://game/ranged_trajectory.gd")
const LootChest := preload("res://game/loot_chest.gd")
const Guns := preload("res://actors/ember_guard/guard_firearms.gd")
const PISTOL_SHOT := preload("res://content/audio/pistol_shot.wav")
const PISTOL_IMPACT := preload("res://content/audio/pistol_impact.wav")
const RETICLE := preload("res://ui/ranged-reticle.png")
const CryptEncounter := preload("res://game/crypt_encounter.gd")
const STRAW_SOUND := preload("res://content/audio/straw_contact.wav")
const GUARD_SOUND := preload("res://content/audio/flesh_contact.wav")
const SPELL_AUDIO := {
	&"fire": [preload("res://content/audio/spell_fire_charge.wav"), preload("res://content/audio/spell_fire_release.wav"),
		preload("res://content/audio/spell_fire_impact.wav")],
	&"lightning": [preload("res://content/audio/spell_lightning_charge.wav"), preload("res://content/audio/spell_lightning_release.wav"),
		preload("res://content/audio/spell_lightning_impact.wav")],
	&"ice": [preload("res://content/audio/spell_ice_charge.wav"), preload("res://content/audio/spell_ice_release.wav"),
		preload("res://content/audio/spell_ice_impact.wav")],
}
const FOOTPRINT_HALF_EXTENT := Vector2(14.0, 7.0)
const IMPACT_LENGTH := 0.14
const TRAIL_LENGTH := 0.06
const HIT_FLASH_LENGTH := 0.085
const GROUND_EFFECT_LENGTH := 0.19
const MAX_HEALTH := 100
const DIRECTION_CHORD_MS := 110
const YARD_DOOR := Vector2(1109, 548)
const CRYPT_DOOR := Vector2(150, 548)
const PASSAGE_REACH := Vector2(85, 79)
const COMBATANTS := [&"player", &"opponent"]
const LOADOUTS := {
	&"near": [&"falchion", &""],
	&"far": [&"", &"falchion"],
	&"dual": [&"falchion", &"falchion"],
	&"dagger": [&"dagger", &""],
	&"dual_daggers": [&"dagger", &"dagger"],
	&"mixed": [&"falchion", &"dagger"],
	&"greatsword": [&"greatsword", &""],
	&"battle_axe": [&"battle_axe", &""],
	&"halberd": [&"halberd", &""],
	&"pistol": [&"pistol", &""],
	&"far_pistol": [&"", &"pistol"],
	&"dual_pistols": [&"pistol", &"pistol"],
	&"falchion_pistol": [&"falchion", &"pistol"],
	&"pistol_falchion": [&"pistol", &"falchion"],
	&"rifle": [Guns.RIFLE, &""], &"smg": [Guns.SMG, &""],
	&"dual_smgs": [Guns.SMG, Guns.SMG], &"falchion_smg": [&"falchion", Guns.SMG],
	Guns.TESLA: [Guns.TESLA, &""],
}
const LOADOUT_KEYS := {
	&"yard_near": &"near", &"yard_far": &"far", &"yard_dual": &"dual",
	&"yard_dagger": &"dagger", &"yard_dual_daggers": &"dual_daggers", &"yard_mixed": &"mixed",
}
const LOADOUT_LABELS := {
	&"near": "Main falchion", &"far": "Far falchion", &"dual": "Dual falchions",
	&"dagger": "Main dagger", &"dual_daggers": "Dual daggers", &"mixed": "Falchion and dagger",
	&"greatsword": "Greatsword", &"battle_axe": "Battle Axe", &"halberd": "Halberd", &"pistol": "Ember Pistol",
	&"far_pistol": "Off-hand pistol", &"dual_pistols": "Dual pistols",
	&"falchion_pistol": "Falchion and pistol", &"pistol_falchion": "Pistol and falchion",
	&"rifle": "Ember Rifle", &"smg": "Ember SMG", &"dual_smgs": "Dual SMGs", &"falchion_smg": "Falchion and SMG",
	Guns.TESLA: Guns.ITEMS[Guns.TESLA].label,
}
const ATTACK_LABELS := {
	&"": "Combo",
	&"horizontal": "Horizontal Slash",
	&"reverse": "Reverse Slash",
	&"overhead": "Overhead Slash",
	&"thrust": "Thrust",
	&"heavy": "Heavy (two-handed)",
}
const TRAINING_SPEEDS := [1.0, 0.5, 0.25]
const REACTIONS := {
	&"hit_reaction": "Light hit",
	&"stagger": "Stagger",
	&"ground_knockback": "Ground knockback",
	&"airborne_knockback": "Airborne knockback",
	&"knockdown": "Knockdown",
	&"death": "Fatal hit",
	&"stumbling_back": "Stumble back",
}
const REACTION_KEYS := {
	&"yard_react_light": &"hit_reaction", &"yard_react_stagger": &"stagger",
	&"yard_react_ground": &"ground_knockback", &"yard_react_air": &"airborne_knockback",
	&"yard_react_knockdown": &"knockdown", &"yard_react_death": &"death",
}

@export var effects_enabled := true
@export var show_controls := true

@onready var guard: EmberGuard = $EmberGuard
@onready var opponent: EmberGuard = $TrainingOpponent
@onready var chest: LootChest = $TrainingYard/LootChest
@onready var practice_target: Target = $PracticeTarget
@onready var equipment_stand = $EquipmentStand
@onready var _crypt: Node2D = $WatchCrypt
@onready var _encounter: CryptEncounter = $CryptEncounter
@onready var _camera: Camera2D = $TrainingYard/Camera
@onready var _effects: Node2D = $Effects
@onready var _diagnostics: Diagnostics = $TrainingDiagnostics
@onready var _equipment: Label = %Equipment
@onready var _actions: Label = %Actions
@onready var _sounds: AudioStreamPlayer2D = $SwingSound
@onready var _impact_sound: AudioStreamPlayer2D = $ImpactSound
@onready var _craft_sound: AudioStreamPlayer2D = $CraftSound
@onready var _ground_sound: AudioStreamPlayer2D = $GroundSound
@onready var _training_state: Label = %TrainingState
@onready var _debug_panel: PanelContainer = %DebugPanel
@onready var _debug_toggle: Button = %DebugToggle
@onready var _attack_picker: OptionButton = %AttackPicker
@onready var _spell_picker: OptionButton = %SpellPicker
@onready var _loadout_picker: OptionButton = %LoadoutPicker
@onready var _target_button: Button = %TargetButton
@onready var _reaction_picker: OptionButton = %ReactionPicker
@onready var _impulse_button: Button = %ImpulseButton
@onready var _get_up_button: Button = %GetUp
@onready var _effects_toggle: CheckBox = %EffectsToggle
@onready var _hitboxes_toggle: CheckBox = %HitboxesToggle
@onready var _skeleton_toggle: CheckBox = %SkeletonToggle
@onready var _speed_picker: OptionButton = %SpeedPicker
@onready var _shortcuts: Label = %Shortcuts
@onready var _room_status: Label = %RoomStatus
@onready var _passage: Button = %Passage

var motion: Motion
var opponent_motion: Motion
var _floor: WalkableArea
var _yard_floor: WalkableArea
var _crypt_floor: WalkableArea
var _in_crypt := false
var _loadout: StringName = &"near"
var _last_swing := -1
var _last_opponent_attack := -1
var _opponent_hits := 0
var _training_target: StringName = &"straw"
var _reaction_preset: StringName = &"hit_reaction"
var _attack_selection: StringName = &""
var _selected_spell: StringName = SpellBook.DEFAULT
var _magic := SpellEffects.new()
var _reticle_active := false
var _training_speed := 1.0
var _menu_navigation := false
var _run_locked := false
var _last_input_was_gamepad := false
var _recent_turn_ms := -1
var _previous_facing := 1
var _menu_controls: Array[Control] = []
var _debug_direction := Vector2.RIGHT
var _health: Dictionary[StringName, int] = {&"player": MAX_HEALTH, &"opponent": MAX_HEALTH}
var _spawn: Dictionary[StringName, Vector2] = {}
var _flash_time: Dictionary[StringName, float] = {&"player": 0.0, &"opponent": 0.0}
var _impact_age := IMPACT_LENGTH
var _impact_position := Vector2.ZERO
var _ground_age := GROUND_EFFECT_LENGTH
var _ground_position := Vector2.ZERO
var _trail: Array[Dictionary] = []


func _ready() -> void:
	if "--training-review" in OS.get_cmdline_user_args():
		effects_enabled = false
		show_controls = false
	$Overlay.visible = show_controls
	_effects.draw.connect(_draw_effects)
	_effects.add_child(_magic)
	_magic.contact_query = _spell_contact
	_magic.struck.connect(_on_spell_struck)
	_magic.impacted.connect(func(kind: StringName, at: Vector2) -> void: _play_spell(kind, 2, at))
	motion = Motion.new(guard, &"relaxed")
	motion.auto_relax_after = 3.0
	get_window().focus_exited.connect(_clear_direction_chord)
	opponent.set_facing(-1)
	opponent_motion = Motion.new(opponent)
	_yard_floor = WalkableArea.new(_room_floor(^"TrainingYard"), [], FOOTPRINT_HALF_EXTENT)
	_crypt_floor = WalkableArea.new(_room_floor(^"WatchCrypt"), [], FOOTPRINT_HALF_EXTENT)
	_floor = _yard_floor
	_encounter.impact.connect(_show_impact.bind(GUARD_SOUND))
	_encounter.swing.connect(_play_swing)
	_encounter.ground_impact.connect(_on_ground_impact)
	_encounter.player_hit.connect(_on_crypt_player_hit)
	_encounter.enemy_hit.connect(damage_event.emit)
	_passage.pressed.connect(request_passage)
	_diagnostics.setup(guard, opponent, practice_target)
	_spawn = {&"player": guard.position, &"opponent": opponent.position}
	motion.strike_sampled.connect(_on_strike_sampled)
	motion.spell_released.connect(_on_spell_released)
	motion.reaction_started.connect(func(_kind: StringName, _direction: Vector2, _fatal: bool) -> void:
		_craft_sound.stop())
	motion.loot_opened.connect(chest.open)
	motion.loot_taken.connect(_take_chest_weapon)
	motion.ground_impact.connect(_on_ground_impact.bind(&"player"))
	opponent_motion.ground_impact.connect(_on_ground_impact.bind(&"opponent"))
	equipment_stand.bind(guard)
	equipment_stand.opened.connect(func() -> void: set_debug_panel_visible(false))
	equipment_stand.equipment_changed.connect(_on_equipment_changed)
	_setup_training_controls()
	_refresh_controls()
	_refresh_stand()
	_refresh_passage()


func _physics_process(delta: float) -> void:
	var axis := Vector2.ZERO
	if not _menu_navigation and not equipment_stand.is_open():
		axis = Input.get_vector(&"yard_left", &"yard_right", &"yard_up", &"yard_down")
	_update_pointer()
	tick(delta, axis, _run_requested())


func _run_requested() -> bool:
	return _run_locked or Input.is_action_pressed(&"yard_run")


func _pointer_over_menu() -> bool:
	return equipment_stand.is_open() or get_viewport().gui_get_hovered_control() != null \
		or (_debug_panel.visible and _debug_panel.get_global_rect().has_point(get_viewport().get_mouse_position()))


func _update_pointer() -> void:
	var active := show_controls and not _last_input_was_gamepad and not _pointer_over_menu()
	if active:
		motion.aim_at(get_global_mouse_position())
	if active != _reticle_active:
		_reticle_active = active
		Input.set_custom_mouse_cursor(RETICLE if active else null, Input.CURSOR_ARROW, Vector2(12, 12))


func _exit_tree() -> void:
	if _reticle_active:
		Input.set_custom_mouse_cursor(null)


func _input(event: InputEvent) -> void:
	# Releases must reach the trigger even over UI that consumes mouse events.
	if event.is_action_released(&"yard_attack"):
		motion.set_trigger(&"far" if guard.held_item(&"near").is_empty() else &"near", false)
	elif event.is_action_released(&"yard_main_attack"):
		motion.set_trigger(&"near", false)
	elif event.is_action_released(&"yard_far_attack"):
		motion.set_trigger(&"far", false)
	if event is InputEventJoypadButton and event.pressed:
		_set_controls_hint(true)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		_set_controls_hint(true)
	elif (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
		_set_controls_hint(false)
	if not show_controls or event.is_echo():
		return
	if event.is_action_pressed(&"yard_toggle_run") and not equipment_stand.is_open() and not _debug_panel.visible:
		_run_locked = not _run_locked
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"yard_passage") and (request_chest() or request_passage()):
		get_viewport().set_input_as_handled()
	elif not _in_crypt and event.is_action_pressed(&"yard_equipment"):
		if equipment_stand.is_open():
			equipment_stand.close()
		else:
			_refresh_stand()
			equipment_stand.try_open()
		get_viewport().set_input_as_handled()
	elif not _in_crypt and not equipment_stand.is_open() and event.is_action_pressed(&"yard_debug"):
		set_debug_panel_visible(not _debug_panel.visible, true)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or equipment_stand.is_open():
		return
	if _training_input(event):
		get_viewport().set_input_as_handled()
		return
	if _menu_navigation and (event is InputEventJoypadButton or event is InputEventJoypadMotion
			or event is InputEventMouseButton):
		return
	if event is InputEventMouseButton and _debug_panel.visible \
			and _debug_panel.get_global_rect().has_point(event.position):
		return
	var direction := Vector2.ZERO if _menu_navigation else Input.get_vector(&"yard_left", &"yard_right", &"yard_up", &"yard_down")
	var axis := direction.x
	if event is InputEventMouseButton and event.pressed and guard.has_firearm():
		motion.aim_at(get_canvas_transform().affine_inverse() * event.position)
	if event.is_action_pressed(&"yard_craft"):
		request_craft()
	elif event.is_action_pressed(&"yard_cast"):
		if is_physics_processing() and not _pointer_over_menu():
			motion.aim_at(get_global_mouse_position())
		request_spell()
	elif event.is_action_pressed(&"yard_jump") and not _menu_navigation:
		_request_jump_input(direction)
	elif event.is_action_pressed(&"yard_attack"):
		request_selected_attack(&"", axis, true)
	elif event.is_action_pressed(&"yard_main_attack"):
		request_selected_attack(&"near", axis, true)
	elif event.is_action_pressed(&"yard_far_attack"):
		if guard.two_handed_item() == Guns.RIFLE:
			return
		if guard.two_handed_item().is_empty():
			request_selected_attack(&"far", axis, true)
		else:
			request_attack(&"heavy", &"near", axis)
	elif event.is_action_pressed(&"yard_thrust"):
		request_attack(&"thrust", &"", axis)
	elif not _in_crypt:
		for action: StringName in LOADOUT_KEYS:
			if event.is_action_pressed(action):
				set_loadout(LOADOUT_KEYS[action])
				get_viewport().set_input_as_handled()
				return
		return
	else:
		return
	get_viewport().set_input_as_handled()


func tick(delta: float, move_axis: Variant, running: bool) -> void:
	var axis: Vector2 = move_axis if move_axis is Vector2 else Vector2(float(move_axis), 0.0)
	delta *= _training_speed
	if _in_crypt:
		_encounter.tick(delta)
		_floor.set_solid_footprints(_encounter.footprints())
	elif _training_target == &"opponent":
		opponent_motion.advance_2d(delta, Vector2.ZERO, false, _floor)
	_magic.advance(delta)
	var facing_before := motion.facing()
	motion.advance_2d(delta, axis, running, _floor)
	var state := motion.snapshot()
	if not _in_crypt:
		chest.advance(delta)
		chest.update_context(guard.global_position, show_controls and state.can_switch_stance
			and not equipment_stand.is_open() and not _menu_navigation, _last_input_was_gamepad)
	_magic.show_charge(state.spell, guard.spell_origin(), motion.ranged_direction(state.spell), state.state_time)
	if not motion.has_aim() and state.facing != facing_before and state.state in [&"walk", &"run"]:
		_recent_turn_ms = Time.get_ticks_msec()
		_previous_facing = facing_before
	_update_effects(delta, state)
	_refresh_diagnostics(state)
	_refresh_stand()
	_refresh_passage()
	if show_controls:
		_refresh_training_state(state)


func request_attack(attack: StringName = &"", side: StringName = &"", move_axis: float = 0.0) -> bool:
	return not equipment_stand.is_open() and motion.request_attack(attack, side, move_axis)


func request_craft() -> bool:
	if _menu_navigation or equipment_stand.is_open() or not motion.request_craft():
		return false
	sound_event.emit(&"craft", guard.global_position)
	if effects_enabled:
		_craft_sound.global_position = guard.global_position
		_craft_sound.play()
	return true


func request_spell() -> bool:
	if equipment_stand.is_open() or not motion.request_cast(_selected_spell):
		return false
	_play_spell(_selected_spell, 0, guard.spell_origin())
	return true


func request_pistol(side: StringName = &"near") -> bool:
	return not equipment_stand.is_open() and motion.request_shot(side)


func set_spell(kind: StringName) -> bool:
	if not SpellBook.SPELLS.has(kind):
		return false
	_selected_spell = kind
	_spell_picker.select(SpellBook.SPELLS.keys().find(kind))
	_refresh_action_hint()
	return true


func _on_spell_released(kind: StringName, source: Vector2, _facing: int, frame_remaining: float) -> void:
	var direction := motion.ranged_direction(kind)
	# Keep the emitter and its firing axis, then use the lightning spell's
	# beam, collision, impact and sound without touching the E selection.
	if kind == Guns.TESLA:
		kind = &"lightning"
	var obstacles: Array[Rect2] = []
	if not _in_crypt:
		var rack := equipment_stand.get_node(^"Rack") as Sprite2D
		var base: Rect2 = equipment_stand.footprint()
		var picture := rack.global_transform * rack.get_rect()
		var height := guard.global_position.y - source.y
		if height <= base.get_center().y - picture.position.y:
			obstacles.append(base.grow(float(SpellBook.projectile(kind).radius)))
	_play_spell(kind, 1, source)
	_magic.release(kind, source, direction, guard.global_position, global_transform * _floor.world_rect(),
		obstacles, frame_remaining)


func _spell_contact(height: float, start: Vector2, end: Vector2, radius: float) -> Dictionary:
	if _in_crypt:
		return _encounter.spell_contact(height, start, end, radius)
	var fraction := INF
	if _training_target == &"opponent":
		if _health[&"opponent"] > 0:
			fraction = Sweep.spell_fraction(opponent, start, end, radius, height, Combat.LANE_REACH)
	else:
		var span := Flight.depth_span(start, end, height, practice_target.global_position.y, Combat.LANE_REACH)
		if span.x <= span.y:
			var touch := Sweep.circle_fraction(practice_target.contact_center(), Target.TARGET_RADIUS + radius,
				start.lerp(end, span.x), start.lerp(end, span.y))
			if is_finite(touch):
				fraction = lerpf(span.x, span.y, touch)
	return {&"fraction": fraction, &"target": 0}


func _on_spell_struck(target: int, kind: StringName, _point: Vector2, direction: Vector2) -> void:
	var spec := SpellBook.projectile(kind)
	if _in_crypt:
		_encounter.spell_hit(target, spec, direction)
	elif _training_target == &"opponent":
		var hit := Combat.apply_damage(opponent_motion, _health[&"opponent"], spec.reaction, direction, spec.damage, 0.015)
		if _record_training_hit(&"opponent", spec.reaction, direction, hit) >= 0.0:
			_opponent_hits += 1
	else:
		practice_target.hits += 1
	_refresh_controls()


func _play_spell(kind: StringName, phase: int, point: Vector2) -> void:
	var pistol := Guns.ITEMS.has(kind)
	var ids := [&"", &"pistol_shot", &"pistol_impact"] if pistol else [&"spell_charge", &"spell_release", &"spell_impact"]
	sound_event.emit(ids[phase], point)
	if effects_enabled:
		var speaker := _impact_sound if phase == 2 else _sounds
		speaker.global_position = point
		speaker.stream = (PISTOL_IMPACT if phase == 2 else PISTOL_SHOT) if pistol else SPELL_AUDIO[kind][phase]
		speaker.play()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_direction_chord()
		if motion != null:
			motion.cancel_triggers()


func _clear_direction_chord() -> void:
	_recent_turn_ms = -1
	_previous_facing = 0


func _request_jump_input(direction: Vector2) -> void:
	var facing := motion.facing()
	var backstep_facing := 0
	if absf(direction.x) > 0.26:
		if direction.x * facing < 0.0:
			backstep_facing = facing
		elif not motion.has_aim() and _recent_turn_ms >= 0 and Time.get_ticks_msec() - _recent_turn_ms <= DIRECTION_CHORD_MS \
				and direction.x * _previous_facing < 0.0:
			backstep_facing = _previous_facing
	_clear_direction_chord()
	if backstep_facing != 0:
		motion.request_backstep(backstep_facing)
	else:
		request_jump(direction, _run_requested())


func request_jump(axis := Vector2.ZERO, running := false) -> bool:
	return not equipment_stand.is_open() and not _menu_navigation and motion.request_jump(axis, running)


func request_chest() -> bool:
	if _in_crypt or _menu_navigation or equipment_stand.is_open() or not chest.in_reach(guard.global_position):
		return false
	if not chest.has_loot():
		return false
	var facing := 1 if guard.global_position.x < chest.global_position.x else -1
	var spot := to_local(chest.global_position) + LootChest.LOOT.CHEST_OFFSET * Vector2(-facing, -1)
	return motion.request_loot(spot, facing)


func _take_chest_weapon() -> void:
	if not chest.in_reach(guard.global_position) or not chest.take_loot():
		return
	guard.equip_hand(&"near", LootChest.REWARD)
	_on_equipment_changed(&"near", LootChest.REWARD)


func request_passage() -> bool:
	if _menu_navigation or equipment_stand.is_open() or not _can_equip() or not _near_passage():
		return false
	_set_room(not _in_crypt)
	return true


func restart_encounter() -> bool:
	if not _in_crypt:
		return false
	_encounter.reset()
	_health[&"player"] = MAX_HEALTH
	_encounter.update_player_health(MAX_HEALTH)
	_place_player(CRYPT_DOOR, 1)
	_refresh_passage()
	return true


func _set_room(crypt: bool) -> void:
	chest.close()
	set_debug_panel_visible(false)
	_in_crypt = crypt
	_floor = _crypt_floor if crypt else _yard_floor
	var yard: Node2D = $TrainingYard
	yard.visible = not crypt
	_crypt.visible = crypt
	var next_camera: Camera2D = _crypt.get_node(^"Camera") if crypt else yard.get_node(^"Camera")
	_camera.offset = Vector2.ZERO
	next_camera.enabled = true
	_camera.enabled = false
	_camera = next_camera
	_camera.make_current()
	_camera.reset_smoothing()
	equipment_stand.visible = not crypt
	_debug_toggle.visible = not crypt
	_diagnostics.visible = not crypt and (_diagnostics.show_hitboxes or _diagnostics.show_skeleton)
	if crypt:
		_encounter.setup(guard, motion, _room_floor(^"WatchCrypt"))
		opponent.hide()
		practice_target.hide()
	_encounter.set_active(crypt, _health[&"player"])
	if not crypt:
		set_training_target(_training_target)
	_place_player(CRYPT_DOOR if crypt else YARD_DOOR, 1 if crypt else -1)
	_refresh_controls()
	_refresh_training_state(motion.snapshot())
	_refresh_stand()
	_refresh_passage()


func _place_player(point: Vector2, facing: int) -> void:
	_clear_direction_chord()
	_magic.clear()
	guard.position = point
	motion.reset(facing)
	_craft_sound.stop()
	guard.reset_physics_interpolation()
	guard.modulate = Color.WHITE
	_flash_time[&"player"] = 0.0
	_last_swing = -1
	_last_opponent_attack = -1
	practice_target.last_attack_id = -1
	_trail.clear()
	_impact_age = IMPACT_LENGTH
	_ground_age = GROUND_EFFECT_LENGTH


func _near_passage() -> bool:
	var door := CRYPT_DOOR if _in_crypt else YARD_DOOR
	return ((guard.position - door) / PASSAGE_REACH).length_squared() <= 1.0


func _refresh_passage() -> void:
	_passage.visible = show_controls and not equipment_stand.is_open() and not _menu_navigation \
		and _can_equip() and _near_passage()
	var key := "RT" if _last_input_was_gamepad else "Enter"
	var restart := "Menu" if _last_input_was_gamepad else "R"
	_passage.text = "%s   %s" % [key, "Return to Training Yard" if _in_crypt else "Enter Watch Crypt"]
	if not _in_crypt:
		_room_status.text = "Training Yard · east passage"
	elif _encounter.cleared():
		_room_status.text = "Watch Crypt cleared\nWest passage   ·   %s Replay" % restart
	elif _health[&"player"] == 0:
		_room_status.text = "Defeated\n%s Restart encounter" % restart
	else:
		_room_status.text = "Watch Crypt   ·   %d skeletons\nWest passage   ·   %s Restart" % [_encounter.living_count(), restart]


func _on_crypt_player_hit(kind: StringName, direction: Vector2, amount: int, fatal: bool) -> void:
	_health[&"player"] -= amount
	_flash_time[&"player"] = HIT_FLASH_LENGTH
	damage_event.emit(&"player", kind, direction, amount, fatal)


func request_selected_attack(side: StringName = &"", move_axis: float = 0.0, held := false) -> bool:
	var selected_side := side
	if side.is_empty():
		selected_side = &"far" if guard.held_item(&"near").is_empty() else &"near"
	if guard.is_firearm(selected_side):
		if held and guard.is_automatic(selected_side):
			return motion.set_trigger(selected_side, true)
		return request_pistol(selected_side)
	if side.is_empty() and _attack_selection.is_empty():
		selected_side = &""
	return request_attack(_attack_selection, selected_side, move_axis)


func set_training_stance(mode: StringName) -> bool:
	return not equipment_stand.is_open() and motion.set_stance(mode)


func set_attack_selection(id: StringName) -> bool:
	if not ATTACK_LABELS.has(id):
		return false
	_attack_selection = id
	_attack_picker.select(ATTACK_LABELS.keys().find(id))
	return true


func set_loadout(id: StringName) -> bool:
	if _in_crypt or not LOADOUTS.has(id) or not _can_equip():
		return false
	var items: Array = LOADOUTS[id]
	var previous_near := guard.held_item(&"near")
	if not guard.equip_hand(&"near", items[0]):
		return false
	if not guard.equip_hand(&"far", items[1]):
		guard.equip_hand(&"near", previous_near)
		return false
	_on_equipment_changed(&"near", items[0])
	return true


func set_training_target(target: StringName) -> bool:
	if _in_crypt or target not in [&"straw", &"opponent"]:
		return false
	_training_target = target
	opponent.visible = target == &"opponent"
	practice_target.visible = not opponent.visible
	_refresh_solids()
	_target_button.set_pressed_no_signal(opponent.visible)
	_target_button.text = "Sparring guard" if opponent.visible else "Straw target"
	var state := motion.snapshot()
	_refresh_training_state(state)
	_refresh_diagnostics(state)
	return true


func set_reaction_preset(kind: StringName) -> bool:
	if not REACTIONS.has(kind):
		return false
	_reaction_preset = kind
	_reaction_picker.select(REACTIONS.keys().find(kind))
	return true


func set_training_health(target: StringName, hit_points: int) -> bool:
	if target not in COMBATANTS or _health[target] == 0 or hit_points < 1 or hit_points > MAX_HEALTH:
		return false
	_health[target] = hit_points
	if _in_crypt and target == &"player":
		_encounter.update_player_health(hit_points)
	_refresh_training_state(motion.snapshot())
	return true


func heal_training(target: StringName = &"both") -> bool:
	if target != &"both":
		return set_training_health(target, MAX_HEALTH)
	var healed_player := set_training_health(&"player", MAX_HEALTH)
	var healed_opponent := set_training_health(&"opponent", MAX_HEALTH)
	return healed_player or healed_opponent


func set_debug_panel_visible(enabled: bool, navigate: bool = false) -> void:
	_debug_panel.visible = show_controls and enabled and not equipment_stand.is_open()
	_debug_toggle.set_pressed_no_signal(_debug_panel.visible)
	_menu_navigation = _debug_panel.visible and navigate
	if enabled:
		motion.cancel_triggers()
	for control: Control in _menu_controls:
		control.focus_mode = Control.FOCUS_ALL if _menu_navigation else Control.FOCUS_NONE
	if _menu_navigation:
		_attack_picker.grab_focus()


func set_hitboxes_visible(enabled: bool) -> void:
	_diagnostics.show_hitboxes = enabled
	_hitboxes_toggle.set_pressed_no_signal(enabled)
	_refresh_diagnostics(motion.snapshot())


func set_skeleton_visible(enabled: bool) -> void:
	_diagnostics.show_skeleton = enabled
	_skeleton_toggle.set_pressed_no_signal(enabled)
	_refresh_diagnostics(motion.snapshot())


func set_combat_effects(enabled: bool) -> void:
	effects_enabled = enabled
	_effects_toggle.set_pressed_no_signal(enabled)
	_effects.visible = enabled
	if enabled:
		return
	_trail.clear()
	_impact_age = IMPACT_LENGTH
	_ground_age = GROUND_EFFECT_LENGTH
	_camera.offset = Vector2.ZERO
	_sounds.stop()
	_impact_sound.stop()
	_ground_sound.stop()
	_craft_sound.stop()
	for target: StringName in COMBATANTS:
		_flash_time[target] = 0.0
		_combatant(target).modulate = Color.WHITE


func set_training_speed(speed: float) -> bool:
	var index := TRAINING_SPEEDS.find(speed)
	if index < 0:
		return false
	_training_speed = speed
	_craft_sound.pitch_scale = speed
	_speed_picker.select(index)
	return true


func apply_training_hit(target: StringName, kind: StringName = &"", impulse_direction := Vector2.ZERO) -> bool:
	if target not in COMBATANTS:
		return false
	if kind.is_empty():
		kind = _reaction_preset
	var direction := _debug_direction if impulse_direction == Vector2.ZERO else impulse_direction
	if _receive_training_damage(target, kind, direction) < 0.0:
		return false
	if target == &"opponent":
		set_training_target(&"opponent")
	var hit_actor := _combatant(target)
	var torso := hit_actor.get_part(&"torso")
	_show_impact(torso.to_global(torso.get_rect().get_center()), GUARD_SOUND)
	return true


func request_training_get_up(target: StringName = &"opponent") -> bool:
	return target in COMBATANTS and _combatant_motion(target).request_get_up()


func reset_training(target: StringName = &"both") -> bool:
	if _in_crypt:
		return target != &"opponent" and restart_encounter()
	if target != &"both" and target not in COMBATANTS:
		return false
	if target != &"opponent":
		_clear_direction_chord()
		equipment_stand.close()
		chest.close()
		_magic.clear()
		_craft_sound.stop()
	for id: StringName in COMBATANTS:
		if target != &"both" and target != id:
			continue
		var actor := _combatant(id)
		actor.position = _spawn[id]
		actor.modulate = Color.WHITE
		_health[id] = MAX_HEALTH
		_flash_time[id] = 0.0
		_combatant_motion(id).reset(1 if id == &"player" else -1)
		actor.reset_physics_interpolation()
	if target != &"opponent":
		_last_swing = -1
		_last_opponent_attack = -1
		practice_target.last_attack_id = -1
		_trail.clear()
	if target == &"both":
		practice_target.hits = 0
		_opponent_hits = 0
	_impact_age = IMPACT_LENGTH
	_ground_age = GROUND_EFFECT_LENGTH
	_refresh_controls()
	var state := motion.snapshot()
	_refresh_training_state(state)
	_refresh_diagnostics(state)
	_refresh_stand()
	return true


func snapshot() -> Dictionary:
	var result := motion.snapshot()
	var opponent_state := opponent_motion.snapshot()
	result.merge({
		&"room": &"watch_crypt" if _in_crypt else &"training_yard",
		&"encounter": _encounter.snapshot() if _in_crypt else [],
		&"cleared": _in_crypt and _encounter.cleared(),
		&"passage_ready": _near_passage() and _can_equip(),
		&"loadout": _loadout,
		&"selected_spell": _selected_spell,
		&"leg_set": guard.equipped_leg_set(),
		&"equipment_open": equipment_stand.is_open(),
		&"position": guard.global_position,
		&"impact_count": practice_target.hits + _opponent_hits,
		&"last_impact_attack": _last_opponent_attack if _training_target == &"opponent" else practice_target.last_attack_id,
		&"target_center": practice_target.contact_center(),
		&"target_radius": Target.TARGET_RADIUS,
		&"target_mode": _training_target,
		&"reaction_preset": _reaction_preset,
		&"attack_selection": _attack_selection,
		&"training_speed": _training_speed,
		&"debug_panel_open": _debug_panel.visible,
		&"hitboxes_visible": _diagnostics.show_hitboxes,
		&"skeleton_visible": _diagnostics.show_skeleton,
		&"combat_effects": effects_enabled,
		&"opponent_state": opponent_state.state,
		&"opponent_health": _health[&"opponent"],
		&"player_health": _health[&"player"],
		&"opponent_position": opponent.global_position,
	})
	return result


func _combatant(target: StringName) -> EmberGuard:
	return guard if target == &"player" else opponent


func _combatant_motion(target: StringName) -> Motion:
	return motion if target == &"player" else opponent_motion


func _room_floor(room: NodePath) -> Rect2:
	var walls := str(room) + "/Walls/"
	var left := _wall_box(NodePath(walls + "WestWall")).end.x
	var right := _wall_box(NodePath(walls + "EastWall")).position.x
	var back := _wall_box(NodePath(walls + "BackWall")).end.y
	var front := _wall_box(NodePath(walls + "FrontEdge")).position.y
	return Rect2(left, back, right - left, front - back)


func _wall_box(path: NodePath) -> Rect2:
	var wall := get_node(path) as CollisionShape2D
	var size := (wall.shape as RectangleShape2D).size
	return (global_transform.affine_inverse() * wall.global_transform) * Rect2(-size * 0.5, size)


func _refresh_solids() -> void:
	if _in_crypt:
		return
	var world_to_floor := global_transform.affine_inverse()
	var solids: Array[Rect2] = [world_to_floor * equipment_stand.footprint(), world_to_floor * chest.footprint()]
	if practice_target.visible:
		solids.append(world_to_floor * practice_target.footprint())
	_floor.set_solid_footprints(solids)


func _can_equip() -> bool:
	var state := motion.snapshot()
	return state.can_switch_stance


func _refresh_stand() -> void:
	equipment_stand.update_context(guard.global_position, not _in_crypt and _can_equip(),
		show_controls and not _in_crypt and not chest.in_reach(guard.global_position), _last_input_was_gamepad)


func _on_equipment_changed(_slot: StringName, _item: StringName) -> void:
	motion.cancel_triggers()
	var current_items := [guard.held_item(&"near"), guard.held_item(&"far")]
	_loadout = &"custom"
	for id: StringName in LOADOUTS:
		if LOADOUTS[id] == current_items:
			_loadout = id
			break
	_refresh_loadout_picker()
	_trail.clear()
	_refresh_controls()


func _refresh_loadout_picker() -> void:
	var index := LOADOUTS.keys().find(_loadout)
	_loadout_picker.select(LOADOUTS.size() if index < 0 else index)


func _receive_training_damage(target: StringName, kind: StringName, direction: Vector2,
		impact_scale: float = 1.0, weapon_pause: float = 0.0) -> float:
	var hit := Combat.apply_hit(_combatant_motion(target), _health[target], kind, direction, impact_scale, weapon_pause)
	return _record_training_hit(target, kind, direction, hit)


func _record_training_hit(target: StringName, kind: StringName, direction: Vector2, hit: Dictionary) -> float:
	if hit.is_empty():
		return -1.0
	_health[target] -= hit.amount
	_flash_time[target] = HIT_FLASH_LENGTH
	damage_event.emit(target, kind, direction, hit.amount, hit.fatal)
	return hit.pause


func _on_strike_sampled(side: StringName, attack_id: int, previous: PackedVector2Array, current: PackedVector2Array) -> void:
	if current.size() != 2:
		return
	_diagnostics.record_sweep(previous, current)
	if attack_id != _last_swing:
		_last_swing = attack_id
		_play_swing(guard, side, current[0], motion.snapshot().attack)
	if _in_crypt:
		var crypt_hit := _encounter.player_sweep(side, attack_id, previous, current)
		if crypt_hit.is_finite():
			strike_contact.emit(side, attack_id, crypt_hit)
		return
	var target: Node2D = opponent if _training_target == &"opponent" else practice_target
	if not Combat.lane_ok(guard, target):
		return
	var point: Vector2
	var effect := Combat.attack_effect(guard, side, motion.snapshot().attack, _reaction_preset)
	var pause: float = effect.pause
	var sound := STRAW_SOUND
	if _training_target == &"opponent":
		if attack_id == _last_opponent_attack or _health[&"opponent"] == 0:
			return
		point = Combat.guard_contact(guard, opponent, previous, current)
		if not point.is_finite():
			return
		var away := (opponent.global_position - guard.global_position).normalized()
		if away.is_zero_approx():
			away = Vector2.RIGHT if current[1].x >= current[0].x else Vector2.LEFT
		pause = _receive_training_damage(&"opponent", effect.kind, away, effect.scale, pause)
		if pause < 0.0:
			return
		_last_opponent_attack = attack_id
		_opponent_hits += 1
		sound = GUARD_SOUND
	else:
		if not practice_target.accept_sweep(attack_id, previous, current):
			return
		point = practice_target.impact_point(current)
	motion.hitstop(pause)
	strike_contact.emit(side, attack_id, point)
	_show_impact(point, sound)
	_refresh_controls()


func _play_swing(actor: EmberGuard, side: StringName, point: Vector2, attack: StringName = &"") -> void:
	sound_event.emit(&"attack_swing", point)
	if effects_enabled:
		_sounds.global_position = point
		_sounds.stream = actor.held_swing_sound(side, attack)
		_sounds.play()


func _show_impact(point: Vector2, sound: AudioStream) -> void:
	_impact_position = point
	_impact_age = 0.0
	sound_event.emit(&"attack_impact", point)
	if effects_enabled:
		_impact_sound.global_position = point
		_impact_sound.stream = sound
		_impact_sound.play()


func _on_ground_impact(position: Vector2, fatal: bool, target: StringName) -> void:
	if target == &"opponent" and _training_target != &"opponent":
		return
	_ground_position = position
	_ground_age = 0.0
	ground_contact.emit(target, position, fatal)
	sound_event.emit(&"ground_impact", position)
	if effects_enabled:
		_ground_sound.global_position = position
		_ground_sound.pitch_scale = 0.76 if fatal else 0.87
		_ground_sound.play()


func _setup_training_controls() -> void:
	for node: Node in _debug_panel.find_children("*", "BaseButton", true, false):
		_menu_controls.append(node as Control)
	for label: String in ATTACK_LABELS.values():
		_attack_picker.add_item(label)
	for kind: StringName in SpellBook.SPELLS:
		_spell_picker.add_item(SpellBook.SPELLS[kind].label)
	for label: String in LOADOUT_LABELS.values():
		_loadout_picker.add_item(label)
	_loadout_picker.add_item("Custom kit")
	_loadout_picker.set_item_disabled(LOADOUTS.size(), true)
	for kind: StringName in REACTIONS:
		_reaction_picker.add_item(REACTIONS[kind])
	for speed: float in TRAINING_SPEEDS:
		_speed_picker.add_item("%d%%" % roundi(speed * 100.0))
	_debug_toggle.toggled.connect(func(enabled: bool) -> void: set_debug_panel_visible(enabled))
	_attack_picker.item_selected.connect(func(index: int) -> void:
		set_attack_selection(ATTACK_LABELS.keys()[index]))
	_spell_picker.item_selected.connect(func(index: int) -> void: set_spell(SpellBook.SPELLS.keys()[index]))
	_loadout_picker.item_selected.connect(func(index: int) -> void:
		if index >= LOADOUTS.size() or not set_loadout(LOADOUTS.keys()[index]):
			_refresh_loadout_picker())
	_reaction_picker.item_selected.connect(func(index: int) -> void:
		set_reaction_preset(REACTIONS.keys()[index]))
	_speed_picker.item_selected.connect(func(index: int) -> void: set_training_speed(TRAINING_SPEEDS[index]))
	_target_button.toggled.connect(func(enabled: bool) -> void:
		set_training_target(&"opponent" if enabled else &"straw"))
	(%MainAttack as Button).pressed.connect(func() -> void: request_selected_attack(&"near"))
	(%FarAttack as Button).pressed.connect(func() -> void: request_selected_attack(&"far"))
	(%OpponentHit as Button).pressed.connect(func() -> void: apply_training_hit(&"opponent"))
	(%PlayerHit as Button).pressed.connect(func() -> void: apply_training_hit(&"player"))
	(%Heal as Button).pressed.connect(func() -> void: heal_training())
	(%ResetTraining as Button).pressed.connect(func() -> void: reset_training())
	_get_up_button.pressed.connect(_recover_grounded)
	_impulse_button.pressed.connect(_flip_impulse)
	_effects_toggle.toggled.connect(set_combat_effects)
	_hitboxes_toggle.toggled.connect(set_hitboxes_visible)
	_skeleton_toggle.toggled.connect(set_skeleton_visible)
	set_debug_panel_visible(false)
	set_attack_selection(&"")
	set_spell(SpellBook.DEFAULT)
	_refresh_loadout_picker()
	set_training_target(&"straw")
	set_reaction_preset(&"hit_reaction")
	set_training_speed(1.0)
	set_combat_effects(effects_enabled)


func _training_input(event: InputEvent) -> bool:
	if _in_crypt:
		if event.is_action_pressed(&"yard_reset_training") \
				or (event is InputEventJoypadButton and event.is_action_pressed(&"yard_debug")):
			return restart_encounter()
		if event.is_action_pressed(&"yard_get_up"):
			return motion.request_get_up()
		if event.is_action_pressed(&"yard_stance"):
			return motion.toggle_stance()
		return false
	for action: StringName in REACTION_KEYS:
		if event.is_action_pressed(action):
			return set_reaction_preset(REACTION_KEYS[action])
	if event.is_action_pressed(&"yard_target"):
		set_training_target(&"straw" if _training_target == &"opponent" else &"opponent")
	elif event.is_action_pressed(&"yard_hit_opponent"):
		apply_training_hit(&"opponent")
	elif event.is_action_pressed(&"yard_hit_player"):
		apply_training_hit(&"player")
	elif event.is_action_pressed(&"yard_impulse"):
		_flip_impulse()
	elif event.is_action_pressed(&"yard_get_up"):
		_recover_grounded()
	elif event.is_action_pressed(&"yard_stance"):
		if not _menu_navigation:
			motion.toggle_stance()
	elif event.is_action_pressed(&"yard_reset_training"):
		reset_training()
	elif event.is_action_pressed(&"yard_heal"):
		heal_training()
	elif event.is_action_pressed(&"yard_debug_hitboxes"):
		set_hitboxes_visible(not _diagnostics.show_hitboxes)
	elif event.is_action_pressed(&"yard_debug_skeleton"):
		set_skeleton_visible(not _diagnostics.show_skeleton)
	elif event.is_action_pressed(&"yard_debug_effects"):
		set_combat_effects(not effects_enabled)
	elif event.is_action_pressed(&"yard_debug_speed"):
		var next := (TRAINING_SPEEDS.find(_training_speed) + 1) % TRAINING_SPEEDS.size()
		set_training_speed(TRAINING_SPEEDS[next])
	else:
		return false
	return true


func _recover_grounded() -> void:
	request_training_get_up(&"player" if motion.snapshot().state == &"grounded" else &"opponent")


func _flip_impulse() -> void:
	_debug_direction *= -1.0
	_impulse_button.text = "Right" if _debug_direction.x > 0.0 else "Left"


func _set_controls_hint(gamepad: bool) -> void:
	if _last_input_was_gamepad == gamepad:
		return
	_last_input_was_gamepad = gamepad
	if gamepad:
		motion.clear_aim()
		_clear_direction_chord()
	_refresh_action_hint()
	_debug_toggle.text = "Training tools · Menu" if gamepad else "Training tools · V"
	_shortcuts.text = ("D-pad Navigate    A Select    Menu Close"
		if gamepad else "1–6 Loadout    7–0, [, ] Damage    T Target    Q Impulse")


func _firearm_hint(side: StringName) -> String:
	if guard.held_item(side) == Guns.TESLA:
		return "Hold for arcs"
	if guard.is_automatic(side):
		return "Hold to fire"
	return "Shoot" if guard.is_firearm(side) else "Slash"


func _refresh_action_hint() -> void:
	var actions := ("Stick/D-pad Move   RB Run   L3 Jump / Backstep   A Combo   R3 Main   X Off   Y Thrust   Back Stance"
		if _last_input_was_gamepad else "WASD Move   Shift Run   Space Jump / Backstep   LMB Combo   RMB Off / Heavy   MMB Thrust   J Craft   C Stance")
	if guard.has_firearm():
		var main := _firearm_hint(&"far" if guard.held_item(&"near").is_empty() else &"near")
		var off := _firearm_hint(&"far")
		var buttons := "A %s" % main if _last_input_was_gamepad else "LMB %s" % main
		if not guard.held_item(&"far").is_empty():
			buttons += ("   X " if _last_input_was_gamepad else "   RMB ") + off
		if motion.attack_available(&"thrust"):
			buttons += "   Y Thrust" if _last_input_was_gamepad else "   MMB Thrust"
		actions = actions.replace("LMB Combo   RMB Off / Heavy   MMB Thrust", buttons)
		actions = actions.replace("A Combo   R3 Main   X Off   Y Thrust", buttons)
	_actions.text = "%s   E — каст · %s" % [actions, SpellBook.SPELLS[_selected_spell].label]


func _refresh_controls() -> void:
	_refresh_action_hint()
	var near := _item_label(guard.held_item(&"near"))
	var far := _item_label(guard.held_item(&"far")) if guard.two_handed_item().is_empty() else "Two-handed grip"
	var legs: Dictionary = guard.leg_set_info(guard.equipped_leg_set())
	if _in_crypt:
		var armor: Dictionary = guard.armor_info(guard.armor_id())
		_equipment.text = "Main  %s     Off  %s     Armor  %s" % [near, far, armor.get(&"label", "Ember Guard")]
		return
	_equipment.text = "Main  %s     Off  %s     Legs  %s     Hits  %d" % [
		near, far, legs.get(&"label", "Ember Guard"), practice_target.hits + _opponent_hits,
	]


func _item_label(id: StringName) -> String:
	if id.is_empty():
		return "Empty"
	return str(guard.held_item_info(id).get(&"label", str(id).capitalize()))


func _refresh_training_state(state: Dictionary) -> void:
	var player_state: StringName = state.state
	var status := "Player  %d HP · %s · %s" % [
		_health[&"player"], str(player_state).replace("_", " "), str(motion.get_stance()).capitalize(),
	]
	if state.get(&"airborne_attack", false):
		status = "%s air attack · %s" % ["Main" if state.attack_side == &"near" else "Off", status]
	if _run_locked or not _last_input_was_gamepad:
		status += "    Caps Lock · Run %s" % ("ON" if _run_locked else "OFF")
	var guard_grounded := false
	if not _in_crypt and _training_target == &"opponent":
		var opponent_state: StringName = opponent_motion.snapshot().state
		guard_grounded = opponent_state == &"grounded"
		status += "    Guard  %d HP · %s" % [_health[&"opponent"], str(opponent_state).replace("_", " ")]
	_get_up_button.disabled = player_state != &"grounded" and not guard_grounded
	if _training_state.text != status:
		_training_state.text = status


func _refresh_diagnostics(state: Dictionary) -> void:
	var active_side: StringName = state.attack_side if state.active else &""
	_diagnostics.refresh(active_side, _health[&"opponent"] > 0)


func _update_effects(delta: float, state: Dictionary) -> void:
	for target: StringName in COMBATANTS:
		if _flash_time[target] <= 0.0:
			continue
		_flash_time[target] = maxf(0.0, _flash_time[target] - delta)
		var flash := _flash_time[target] / HIT_FLASH_LENGTH if effects_enabled else 0.0
		_combatant(target).modulate = Color(1.0 + flash * 0.36, 1.0 + flash * 0.21, 1.0 + flash * 0.12)
	if not effects_enabled:
		_effects.visible = false
		_camera.offset = Vector2.ZERO
		_trail.clear()
		return
	_effects.visible = true
	if not state.reaction.is_empty():
		_trail.clear()
	_impact_age += delta
	_ground_age += delta
	var shake := maxf(1.0 - _impact_age / IMPACT_LENGTH, 0.72 * (1.0 - _ground_age / GROUND_EFFECT_LENGTH))
	var age := minf(_impact_age, _ground_age)
	_camera.offset = Vector2(sin(age * 110.0), cos(age * 93.0) * 0.5) * 2.4 * maxf(0.0, shake)
	while not _trail.is_empty() and _trail[0].age >= TRAIL_LENGTH:
		_trail.pop_front()
	for sample: Dictionary in _trail:
		sample.age += delta
	if state.trail:
		var segment := guard.weapon_segment(state.attack_side, state.attack)
		if segment.size() == 2:
			if not _trail.is_empty() and _trail.back().attack_id != state.attack_id:
				_trail.clear()
			if _trail.is_empty() or (_trail.back().tip as Vector2).distance_squared_to(segment[1]) > 0.04:
				_trail.append({&"tip": segment[1], &"age": 0.0, &"attack_id": state.attack_id})
	_effects.queue_redraw()


func _draw_effects() -> void:
	for index in range(1, _trail.size()):
		var earlier: Dictionary = _trail[index - 1]
		var later: Dictionary = _trail[index]
		var fade := clampf(1.0 - float(earlier.age) / TRAIL_LENGTH, 0.0, 1.0)
		_effects.draw_line(_effects.to_local(earlier.tip), _effects.to_local(later.tip),
			Color(0.92, 0.81, 0.65, 0.30 * fade), 0.8 + 2.5 * fade, true)
	if _impact_age < IMPACT_LENGTH:
		var progress := _impact_age / IMPACT_LENGTH
		var center := _effects.to_local(_impact_position)
		for index in range(5):
			var direction := Vector2.from_angle(float(index) * TAU / 5.0 + 0.3)
			var start := center + direction * (3.0 + progress * 12.0)
			_effects.draw_line(start, start + direction * (6.5 * (1.0 - progress)),
				Color(1.0, 0.74, 0.38, 0.93 * (1.0 - progress)), 1.5, true)
	if _ground_age < GROUND_EFFECT_LENGTH:
		var progress := _ground_age / GROUND_EFFECT_LENGTH
		var center := _effects.to_local(_ground_position)
		for index in range(4):
			var spread := float(index) - 1.5
			var drift := Vector2(spread * (9.0 + progress * 19.0), -2.5 - 4.0 * sin(progress * PI))
			_effects.draw_circle(center + drift, 1.5 + 1.8 * progress,
				Color(0.75, 0.65, 0.57, 0.46 * (1.0 - progress)), true, -1.0, true)
