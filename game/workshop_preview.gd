extends SubViewportContainer
## A second view of the current outfit driven by the normal guard controller.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const REPEAT_PAUSE := 0.42
const OPTIONS := {
	&"relaxed_idle": "Relaxed Idle",
	&"combat_idle": "Combat Idle",
	&"walk": "Walk",
	&"run": "Run",
	&"main_attack": "Main-hand Attack",
	&"off_attack": "Off-hand Attack",
	&"jump": "Jump",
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


func set_mode(mode: StringName) -> bool:
	if not OPTIONS.has(mode):
		return false
	_mode = mode
	_repeat = 0.0
	_motion.reset()
	_motion.set_stance(&"combat" if mode in [&"combat_idle", &"main_attack", &"off_attack"] else &"relaxed")
	_place_figure()
	return true


func current_mode() -> StringName:
	return _mode


func _place_figure() -> void:
	_figure.scale = Vector2.ONE * (0.60 if _mode == &"jump" else 0.70)
	_figure.position = Vector2(_viewport.size.x * 0.5 - 10.0, _viewport.size.y - 13.0)


func _physics_process(delta: float) -> void:
	match _mode:
		&"walk", &"run":
			_motion.advance_in_place(delta, _mode == &"run")
		&"main_attack", &"off_attack", &"jump":
			_motion.advance(delta, 0.0, false)
			if _motion.snapshot().state != &"idle":
				return
			_repeat -= delta
			if _repeat <= 0.0:
				if _mode == &"jump":
					_motion.request_jump()
				else:
					_motion.request_attack(&"overhead", &"near" if _mode == &"main_attack" else &"far")
				_repeat = REPEAT_PAUSE
		_:
			_motion.advance(delta, 0.0, false)
