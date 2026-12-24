extends SubViewportContainer
## A second view of the current outfit driven by the normal guard controller.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const REPEAT_PAUSE := 0.42
const ATTACK_SIDES := {&"main_attack": &"near", &"off_attack": &"far"}
const OPTIONS := {
	&"relaxed_idle": "Relaxed Idle",
	&"combat_idle": "Combat Idle",
	&"walk": "Walk",
	&"run": "Run",
	&"main_attack": "Main-hand Attack",
	&"off_attack": "Off-hand Attack",
	&"jump": "Jump",
	&"thrust": "Thrust",
	&"air_attack": "Air Attack",
	&"kick": "Front Kick",
	&"backstep": "Backstep",
}

@onready var _viewport: SubViewport = $Viewport

var _figure: EmberGuard
var _motion: Motion
var _mode: StringName = &"relaxed_idle"
var _repeat := 0.0


func _ready() -> void:
	set_physics_process(false)


func open(source: EmberGuard) -> void:
	if _figure == null:
		_figure = GUARD.instantiate() as EmberGuard
		_figure.show_ground_shadow = true
		_viewport.add_child(_figure)
		_motion = Motion.new(_figure, &"relaxed")
		_viewport.size_changed.connect(_place_figure)
	_place_figure()
	sync_appearance(source)
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	set_physics_process(true)
	set_mode(_mode)


func close() -> void:
	set_physics_process(false)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func sync_appearance(source: EmberGuard) -> void:
	var weapons_changed := _figure.held_item(&"near") != source.held_item(&"near") \
		or _figure.held_item(&"far") != source.held_item(&"far")
	_figure.equip_hand(&"near", source.held_item(&"near"))
	_figure.equip_hand(&"far", source.held_item(&"far"))
	_figure.equip_leg_set(source.equipped_leg_set())
	_figure.equip_head(source.equipped_head())
	_figure.equip_hairstyle(source.equipped_hairstyle())
	_figure.equip_beard(source.equipped_beard())
	_figure.equip_moustache(source.equipped_moustache())
	_figure.equip_hair_color(source.equipped_hair_color())
	_figure.equip_helmet(source.helmet_id())
	_figure.equip_armor(source.armor_id())
	if weapons_changed or not mode_available(_mode):
		set_mode(_mode if mode_available(_mode) else &"relaxed_idle")
	_place_figure()


func mode_available(mode: StringName) -> bool:
	var shared := not _figure.two_handed_item().is_empty()
	match mode:
		&"main_attack", &"off_attack":
			if shared and mode == &"off_attack":
				return _motion.attack_available(&"heavy", &"near")
			var side: StringName = ATTACK_SIDES[mode]
			return _figure.held_item(side) == &"pistol" or _motion.attack_available(&"horizontal", side)
		&"thrust":
			return _motion.attack_available(&"thrust")
		&"air_attack":
			return _motion.attack_available(&"air_cut", &"near") if shared else _motion.attack_available(&"horizontal")
	return OPTIONS.has(mode)


func mode_label(mode: StringName) -> String:
	if ATTACK_SIDES.has(mode) and _figure.held_item(ATTACK_SIDES[mode]) == &"pistol":
		return "Main-hand Shot" if mode == &"main_attack" else "Off-hand Shot"
	return "Heavy Attack" if mode == &"off_attack" and not _figure.two_handed_item().is_empty() else OPTIONS[mode]


func set_mode(mode: StringName) -> bool:
	if not mode_available(mode):
		return false
	_mode = mode
	_repeat = 0.0
	_motion.reset()
	_motion.set_stance(&"relaxed" if mode in [&"relaxed_idle", &"walk", &"run", &"jump"] else &"combat")
	_place_figure()
	return true


func current_mode() -> StringName:
	return _mode


func _place_figure() -> void:
	var shared := not _figure.two_handed_item().is_empty()
	_figure.scale = Vector2.ONE * (0.56 if shared or _mode in [&"jump", &"air_attack"] else 0.70)
	_figure.position = Vector2(_viewport.size.x * 0.5 - 10.0, _viewport.size.y - 13.0)


func _physics_process(delta: float) -> void:
	match _mode:
		&"walk", &"run":
			_motion.advance_in_place(delta, _mode == &"run")
		&"main_attack", &"off_attack", &"jump", &"thrust", &"air_attack", &"kick", &"backstep":
			_motion.advance(delta, 0.0, false)
			var state := _motion.snapshot()
			if _mode == &"air_attack" and state.state == &"jump_rise" and not state.attacking:
				_motion.request_attack()
			if state.state != &"idle":
				return
			_repeat -= delta
			if _repeat <= 0.0:
				match _mode:
					&"jump", &"air_attack": _motion.request_jump()
					&"backstep":
						_place_figure()
						_motion.request_backstep()
					&"kick":
						_place_figure()
						_motion.request_attack(_mode)
					&"thrust": _motion.request_attack(_mode)
					&"main_attack", &"off_attack":
						var side: StringName = ATTACK_SIDES[_mode]
						if _figure.held_item(side) == &"pistol":
							_motion.request_shot(side)
						else:
							_motion.request_attack(&"", side)
				_repeat = REPEAT_PAUSE
		_:
			_motion.advance(delta, 0.0, false)
