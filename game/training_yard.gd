extends Node2D
## Active blade sweeps are supplied by the same motion controller used for reviews.

signal strike_contact(side: StringName, attack_id: int, position: Vector2)
signal sound_event(id: StringName, position: Vector2)
signal damage_event(target: StringName, kind: StringName, direction: Vector2, amount: int, fatal: bool)
signal ground_contact(target: StringName, position: Vector2, fatal: bool)

const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Damage := preload("res://actors/ember_guard/guard_damage_profile.gd")
const Target := preload("res://game/practice_target.gd")
const Sweep := preload("res://game/blade_sweep.gd")
const Diagnostics := preload("res://game/training_diagnostics.gd")
const SWORD_SOUND := preload("res://content/audio/sword_swing.wav")
const HEAVY_SOUND := preload("res://content/audio/club_swing.wav")
const STRAW_SOUND := preload("res://content/audio/straw_contact.wav")
const GUARD_SOUND := preload("res://content/audio/flesh_contact.wav")
const BOUNDS := Vector2(108.0, 1172.0)
const IMPACT_PAUSE := 0.045
const IMPACT_LENGTH := 0.14
const TRAIL_LENGTH := 0.06
const HIT_FLASH_LENGTH := 0.085
const GROUND_EFFECT_LENGTH := 0.19
const MAX_HEALTH := 100
const COMBATANTS := [&"player", &"opponent"]
const LOADOUTS := {
	&"near": [&"falchion", &""],
	&"far": [&"", &"falchion"],
	&"dual": [&"falchion", &"falchion"],
	&"dagger": [&"dagger", &""],
	&"axe": [&"axe", &""],
	&"torch": [&"falchion", &"torch"],
}
const LOADOUT_KEYS := {
	&"yard_near": &"near", &"yard_far": &"far", &"yard_dual": &"dual",
	&"yard_dagger": &"dagger", &"yard_axe": &"axe", &"yard_torch": &"torch",
}
const LOADOUT_LABELS := {
	&"near": "Main falchion", &"far": "Far falchion", &"dual": "Dual falchions",
	&"dagger": "Dagger", &"axe": "Axe", &"torch": "Falchion and torch",
}
const ATTACK_LABELS := {
	&"": "Combo",
	&"horizontal": "Horizontal Slash",
	&"reverse": "Reverse Slash",
	&"overhead": "Overhead Slash",
	&"thrust": "Thrust",
}
const TRAINING_SPEEDS := [1.0, 0.5, 0.25]
const REACTIONS := {
	&"hit_reaction": ["Light hit", 12],
	&"stagger": ["Stagger", 16],
	&"ground_knockback": ["Ground knockback", 21],
	&"airborne_knockback": ["Airborne knockback", 26],
	&"knockdown": ["Knockdown", 32],
	&"death": ["Fatal hit", MAX_HEALTH],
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
@onready var practice_target: Target = $PracticeTarget
@onready var _camera: Camera2D = $TrainingYard/Camera
@onready var _effects: Node2D = $Effects
@onready var _diagnostics: Diagnostics = $TrainingDiagnostics
@onready var _equipment: Label = %Equipment
@onready var _actions: Label = %Actions
@onready var _sounds: AudioStreamPlayer2D = $SwingSound
@onready var _impact_sound: AudioStreamPlayer2D = $ImpactSound
@onready var _ground_sound: AudioStreamPlayer2D = $GroundSound
@onready var _training_state: Label = %TrainingState
@onready var _debug_panel: PanelContainer = %DebugPanel
@onready var _debug_toggle: Button = %DebugToggle
@onready var _attack_picker: OptionButton = %AttackPicker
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

var motion: Motion
var opponent_motion: Motion
var _loadout: StringName = &"near"
var _last_swing := -1
var _last_opponent_attack := -1
var _opponent_hits := 0
var _training_target: StringName = &"straw"
var _reaction_preset: StringName = &"hit_reaction"
var _attack_selection: StringName = &""
var _training_speed := 1.0
var _menu_navigation := false
var _last_input_was_gamepad := false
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
	motion = Motion.new(guard)
	opponent.set_facing(-1)
	opponent_motion = Motion.new(opponent)
	_diagnostics.setup(guard, opponent, practice_target)
	_spawn = {&"player": guard.position, &"opponent": opponent.position}
	motion.strike_sampled.connect(_on_strike_sampled)
	motion.ground_impact.connect(_on_ground_impact.bind(&"player"))
	opponent_motion.ground_impact.connect(_on_ground_impact.bind(&"opponent"))
	_setup_training_controls()
	_refresh_controls()


func _physics_process(delta: float) -> void:
	var axis := 0.0 if _menu_navigation else Input.get_axis(&"yard_left", &"yard_right")
	tick(delta, axis, Input.is_action_pressed(&"yard_run"))


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_set_controls_hint(true)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		_set_controls_hint(true)
	elif event is InputEventKey and event.pressed:
		_set_controls_hint(false)
	if not show_controls or event.is_echo() or not event.is_action_pressed(&"yard_debug"):
		return
	set_debug_panel_visible(not _debug_panel.visible, true)
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if _training_input(event):
		get_viewport().set_input_as_handled()
		return
	if _menu_navigation and (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	var axis := 0.0 if _menu_navigation else Input.get_axis(&"yard_left", &"yard_right")
	if event.is_action_pressed(&"yard_attack"):
		request_selected_attack(&"", axis)
	elif event.is_action_pressed(&"yard_far_attack"):
		request_selected_attack(&"far", axis)
	elif event.is_action_pressed(&"yard_thrust"):
		request_attack(&"thrust", &"", axis)
	else:
		for action: StringName in LOADOUT_KEYS:
			if event.is_action_pressed(action):
				set_loadout(LOADOUT_KEYS[action])
				get_viewport().set_input_as_handled()
				return
		return
	get_viewport().set_input_as_handled()


func tick(delta: float, move_axis: float, running: bool) -> void:
	delta *= _training_speed
	if _training_target == &"opponent":
		opponent_motion.advance(delta, 0.0, false, BOUNDS)
	motion.advance(delta, move_axis, running, BOUNDS)
	var state := motion.snapshot()
	_update_effects(delta, state)
	_refresh_diagnostics(state)
	if show_controls:
		_refresh_training_state(state.state)


func request_attack(attack: StringName = &"", side: StringName = &"", move_axis: float = 0.0) -> bool:
	return motion.request_attack(attack, side, move_axis)


func request_selected_attack(side: StringName = &"", move_axis: float = 0.0) -> bool:
	return request_attack(_attack_selection, side, move_axis)


func set_attack_selection(id: StringName) -> bool:
	if not ATTACK_LABELS.has(id):
		return false
	_attack_selection = id
	_attack_picker.select(ATTACK_LABELS.keys().find(id))
	return true


func set_loadout(id: StringName) -> bool:
	if not LOADOUTS.has(id) or motion.snapshot().state not in [&"idle", &"walk", &"run"]:
		return false
	var items: Array = LOADOUTS[id]
	var previous_near := guard.held_item(&"near")
	if not guard.equip_hand(&"near", items[0]):
		return false
	if not guard.equip_hand(&"far", items[1]):
		guard.equip_hand(&"near", previous_near)
		return false
	_loadout = id
	_loadout_picker.select(LOADOUTS.keys().find(id))
	_trail.clear()
	_refresh_controls()
	return true


func set_training_target(target: StringName) -> bool:
	if target not in [&"straw", &"opponent"]:
		return false
	_training_target = target
	opponent.visible = target == &"opponent"
	practice_target.visible = not opponent.visible
	_target_button.set_pressed_no_signal(opponent.visible)
	_target_button.text = "Sparring guard" if opponent.visible else "Straw target"
	var state := motion.snapshot()
	_refresh_training_state(state.state)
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
	_refresh_training_state(motion.snapshot().state)
	return true


func heal_training(target: StringName = &"both") -> bool:
	if target != &"both":
		return set_training_health(target, MAX_HEALTH)
	var healed_player := set_training_health(&"player", MAX_HEALTH)
	var healed_opponent := set_training_health(&"opponent", MAX_HEALTH)
	return healed_player or healed_opponent


func set_debug_panel_visible(enabled: bool, navigate: bool = false) -> void:
	_debug_panel.visible = show_controls and enabled
	_debug_toggle.set_pressed_no_signal(_debug_panel.visible)
	_menu_navigation = _debug_panel.visible and navigate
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
	for target: StringName in COMBATANTS:
		_flash_time[target] = 0.0
		_combatant(target).modulate = Color.WHITE


func set_training_speed(speed: float) -> bool:
	var index := TRAINING_SPEEDS.find(speed)
	if index < 0:
		return false
	_training_speed = speed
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
	if target != &"both" and target not in COMBATANTS:
		return false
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
	_refresh_training_state(state.state)
	_refresh_diagnostics(state)
	return true


func snapshot() -> Dictionary:
	var result := motion.snapshot()
	var opponent_state := opponent_motion.snapshot()
	result.merge({
		&"loadout": _loadout,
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


func _receive_training_damage(target: StringName, kind: StringName, direction: Vector2) -> float:
	if not REACTIONS.has(kind) or _health[target] == 0 or not direction.is_finite():
		return -1.0
	var profile := Damage.preset(&"knockdown" if kind == &"death" else kind)
	var amount := mini(_health[target], REACTIONS[kind][1])
	var fatal := amount == _health[target]
	if not _combatant_motion(target).receive_hit(profile, direction, fatal):
		return -1.0
	_health[target] -= amount
	_flash_time[target] = HIT_FLASH_LENGTH
	damage_event.emit(target, kind, direction, amount, fatal)
	return profile.hitstop_duration


func _on_strike_sampled(side: StringName, attack_id: int, previous: PackedVector2Array, current: PackedVector2Array) -> void:
	if current.size() != 2:
		return
	_diagnostics.record_sweep(previous, current)
	if attack_id != _last_swing:
		_last_swing = attack_id
		sound_event.emit(&"attack_swing", current[0])
		if effects_enabled:
			_sounds.global_position = current[0]
			_sounds.stream = HEAVY_SOUND if guard.held_profile(side) == &"heavy" else SWORD_SOUND
			_sounds.play()
	var point: Vector2
	var pause := IMPACT_PAUSE
	var sound := STRAW_SOUND
	if _training_target == &"opponent":
		if attack_id == _last_opponent_attack or _health[&"opponent"] == 0:
			return
		point = Sweep.guard_contact(opponent, previous, current)
		if not point.is_finite():
			return
		var away := signf(opponent.global_position.x - guard.global_position.x)
		if is_zero_approx(away):
			away = 1.0 if current[1].x >= current[0].x else -1.0
		pause = _receive_training_damage(&"opponent", _reaction_preset, Vector2(away, 0.0))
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
	for label: String in LOADOUT_LABELS.values():
		_loadout_picker.add_item(label)
	for kind: StringName in REACTIONS:
		_reaction_picker.add_item(REACTIONS[kind][0])
	for speed: float in TRAINING_SPEEDS:
		_speed_picker.add_item("%d%%" % roundi(speed * 100.0))
	_debug_toggle.toggled.connect(func(enabled: bool) -> void: set_debug_panel_visible(enabled))
	_attack_picker.item_selected.connect(func(index: int) -> void:
		set_attack_selection(ATTACK_LABELS.keys()[index]))
	_loadout_picker.item_selected.connect(func(index: int) -> void:
		if not set_loadout(LOADOUTS.keys()[index]):
			_loadout_picker.select(LOADOUTS.keys().find(_loadout)))
	_reaction_picker.item_selected.connect(func(index: int) -> void:
		set_reaction_preset(REACTIONS.keys()[index]))
	_speed_picker.item_selected.connect(func(index: int) -> void: set_training_speed(TRAINING_SPEEDS[index]))
	_target_button.toggled.connect(func(enabled: bool) -> void:
		set_training_target(&"opponent" if enabled else &"straw"))
	(%MainAttack as Button).pressed.connect(func() -> void: request_selected_attack())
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
	_loadout_picker.select(LOADOUTS.keys().find(_loadout))
	set_training_target(&"straw")
	set_reaction_preset(&"hit_reaction")
	set_training_speed(1.0)
	set_combat_effects(effects_enabled)


func _training_input(event: InputEvent) -> bool:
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
	_actions.text = ("Left stick / D-pad Move    RB Run    A Main    X Far    Y Thrust"
		if gamepad else "A/D or Left/Right Move    Shift Run    J/Space Main    K Far    L Thrust")
	_debug_toggle.text = "Training tools · Menu" if gamepad else "Training tools · V"
	_shortcuts.text = ("D-pad Navigate    A Select    Menu Close"
		if gamepad else "1–6 Loadout    7–0, [, ] Damage    T Target    Q Impulse")


func _refresh_controls() -> void:
	var near := str(guard.held_item(&"near")).capitalize()
	var far := str(guard.held_item(&"far")).capitalize()
	_equipment.text = "Near  %s     Far  %s     Hits  %d" % [
		near if not near.is_empty() else "Empty", far if not far.is_empty() else "Empty", practice_target.hits + _opponent_hits,
	]


func _refresh_training_state(player_state: StringName) -> void:
	var status := "Player  %d HP · %s" % [_health[&"player"], str(player_state).replace("_", " ")]
	var guard_grounded := false
	if _training_target == &"opponent":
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
		var segment := guard.weapon_segment(state.attack_side)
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
