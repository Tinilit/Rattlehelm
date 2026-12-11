extends Node2D
## Active blade sweeps are supplied by the same motion controller used for reviews.

signal strike_contact(side: StringName, attack_id: int, position: Vector2)
signal sound_event(id: StringName, position: Vector2)

const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Target := preload("res://game/practice_target.gd")
const SWORD_SOUND := preload("res://content/audio/sword_swing.wav")
const HEAVY_SOUND := preload("res://content/audio/club_swing.wav")
const IMPACT_SOUND := preload("res://content/audio/straw_contact.wav")
const BOUNDS := Vector2(108.0, 1172.0)
const IMPACT_PAUSE := 0.045
const IMPACT_LENGTH := 0.14
const TRAIL_LENGTH := 0.06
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

@export var effects_enabled := true
@export var show_controls := true

@onready var guard: EmberGuard = $EmberGuard
@onready var practice_target: Target = $PracticeTarget
@onready var _camera: Camera2D = $TrainingYard/Camera
@onready var _effects: Node2D = $Effects
@onready var _equipment: Label = %Equipment
@onready var _sounds: AudioStreamPlayer2D = $SwingSound
@onready var _impact_sound: AudioStreamPlayer2D = $ImpactSound

var motion: Motion
var _loadout: StringName = &"near"
var _last_swing := -1
var _impact_age := IMPACT_LENGTH
var _impact_position := Vector2.ZERO
var _trail: Array[Dictionary] = []


func _ready() -> void:
	if "--training-review" in OS.get_cmdline_user_args():
		effects_enabled = false
		show_controls = false
	$Controls.visible = show_controls
	_effects.draw.connect(_draw_effects)
	motion = Motion.new(guard)
	motion.strike_sampled.connect(_on_strike_sampled)
	_refresh_controls()


func _physics_process(delta: float) -> void:
	tick(delta, Input.get_axis(&"yard_left", &"yard_right"), Input.is_action_pressed(&"yard_run"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"yard_attack"):
		request_attack()
	elif event.is_action_pressed(&"yard_far_attack"):
		request_attack(&"", &"far")
	elif event.is_action_pressed(&"yard_thrust"):
		request_attack(&"thrust")
	else:
		for action: StringName in LOADOUT_KEYS:
			if event.is_action_pressed(action):
				set_loadout(LOADOUT_KEYS[action])
				get_viewport().set_input_as_handled()
				return
		return
	get_viewport().set_input_as_handled()


func tick(delta: float, move_axis: float, running: bool) -> void:
	motion.advance(delta, move_axis, running, BOUNDS)
	_update_effects(delta, motion.snapshot())


func request_attack(attack: StringName = &"", side: StringName = &"") -> bool:
	return motion.request_attack(attack, side)


func set_loadout(id: StringName) -> bool:
	if not LOADOUTS.has(id) or motion.snapshot().state == &"attack":
		return false
	var items: Array = LOADOUTS[id]
	var previous_near := guard.held_item(&"near")
	if not guard.equip_hand(&"near", items[0]):
		return false
	if not guard.equip_hand(&"far", items[1]):
		guard.equip_hand(&"near", previous_near)
		return false
	_loadout = id
	_trail.clear()
	_refresh_controls()
	return true


func snapshot() -> Dictionary:
	var result := motion.snapshot()
	result.merge({
		&"loadout": _loadout,
		&"position": guard.global_position,
		&"impact_count": practice_target.hits,
		&"last_impact_attack": practice_target.last_attack_id,
		&"target_center": practice_target.contact_center(),
		&"target_radius": Target.TARGET_RADIUS,
	})
	return result


func _on_strike_sampled(side: StringName, attack_id: int, previous: PackedVector2Array, current: PackedVector2Array) -> void:
	if current.size() != 2:
		return
	if attack_id != _last_swing:
		_last_swing = attack_id
		sound_event.emit(&"attack_swing", current[0])
		if effects_enabled:
			_sounds.global_position = current[0]
			_sounds.stream = HEAVY_SOUND if guard.held_profile(side) == &"heavy" else SWORD_SOUND
			_sounds.play()
	if not practice_target.accept_sweep(attack_id, previous, current):
		return
	_impact_position = practice_target.impact_point(current)
	_impact_age = 0.0
	motion.hitstop(IMPACT_PAUSE)
	strike_contact.emit(side, attack_id, _impact_position)
	sound_event.emit(&"attack_impact", _impact_position)
	if effects_enabled:
		_impact_sound.global_position = _impact_position
		_impact_sound.play()
	_refresh_controls()


func _refresh_controls() -> void:
	var near := str(guard.held_item(&"near")).capitalize()
	var far := str(guard.held_item(&"far")).capitalize()
	_equipment.text = "Near  %s     Far  %s     Hits  %d" % [
		near if not near.is_empty() else "Empty", far if not far.is_empty() else "Empty", practice_target.hits,
	]


func _update_effects(delta: float, state: Dictionary) -> void:
	if not effects_enabled:
		_effects.visible = false
		_camera.offset = Vector2.ZERO
		_trail.clear()
		return
	_effects.visible = true
	_impact_age += delta
	var shake := maxf(1.0 - _impact_age / IMPACT_LENGTH, 0.0)
	_camera.offset = Vector2(sin(_impact_age * 110.0), cos(_impact_age * 93.0) * 0.5) * 2.4 * shake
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
	if _impact_age >= IMPACT_LENGTH:
		return
	var progress := _impact_age / IMPACT_LENGTH
	var center := _effects.to_local(_impact_position)
	for index in range(5):
		var direction := Vector2.from_angle(float(index) * TAU / 5.0 + 0.3)
		var start := center + direction * (3.0 + progress * 12.0)
		_effects.draw_line(start, start + direction * (6.5 * (1.0 - progress)),
			Color(1.0, 0.74, 0.38, 0.93 * (1.0 - progress)), 1.5, true)
