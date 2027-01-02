extends SubViewportContainer
## A second view of the current outfit driven by the normal guard controller.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const SpellEffects := preload("res://game/spell_effects.gd")
const FlameStream := preload("res://game/flame_stream.gd")
const REPEAT_PAUSE := 0.42
const BURST_DURATION := 0.39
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
	&"craft": "Craft",
	&"double_jump": "Double jump",
}

@onready var _viewport: SubViewport = $Viewport

var inventory_view := false
var _figure: EmberGuard
var _motion: Motion
var _effects: SpellEffects
var _flame: FlameStream
var _mode: StringName = &"relaxed_idle"
var _repeat := 0.0


func _ready() -> void:
	set_physics_process(false)


func open(source: EmberGuard) -> void:
	if _figure == null:
		_figure = GUARD.instantiate() as EmberGuard
		_figure.show_ground_shadow = true
		_figure.show_scarf = source.show_scarf
		_viewport.add_child(_figure)
		_motion = Motion.new(_figure, &"relaxed")
		_effects = SpellEffects.new()
		_viewport.add_child(_effects)
		_flame = FlameStream.new()
		_viewport.add_child(_flame)
		_motion.spell_released.connect(_show_shot)
		_viewport.size_changed.connect(_place_figure)
	_place_figure()
	sync_appearance(source)
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	set_physics_process(true)
	set_mode(_mode)


func close() -> void:
	set_physics_process(false)
	_motion.reset()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func sync_appearance(source: EmberGuard) -> void:
	if _figure.body_type() != source.body_type():
		_figure.set_body_type(source.body_type())
	_figure.plain_clothes = source.plain_clothes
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
			return _figure.is_firearm(side) or _motion.attack_available(&"horizontal", side)
		&"thrust":
			return _motion.attack_available(&"thrust")
		&"air_attack":
			return _motion.attack_available(&"heavy", &"near") if shared else _motion.attack_available(&"horizontal")
	return OPTIONS.has(mode)


func mode_label(mode: StringName) -> String:
	if ATTACK_SIDES.has(mode) and _figure.is_firearm(ATTACK_SIDES[mode]):
		if _figure.held_item(&"near") == Motion.GUNS.SHOTGUN:
			return "Shotgun Blast"
		if _figure.held_item(&"near") == Motion.GUNS.LAUNCHER:
			return "Launch Grenade"
		if _figure.held_item(&"near") == Motion.GUNS.FLAMETHROWER:
			return "Flame Jet"
		if _figure.held_item(&"near") == Motion.GUNS.RAILGUN:
			return "Charge Railgun"
		if _figure.held_item(&"near") == Motion.GUNS.MUSKET:
			return "Musket Shot"
		if _figure.held_item(&"near") == Motion.GUNS.CROSSBOW:
			return "Fire Bolt"
		if not _figure.two_handed_item().is_empty():
			return "Rifle Burst"
		var hand := "Main-hand" if mode == &"main_attack" else "Off-hand"
		if _figure.held_item(ATTACK_SIDES[mode]) == Motion.GUNS.HAND_LAUNCHER:
			return hand + " Grenade"
		if _figure.held_item(ATTACK_SIDES[mode]) == Motion.GUNS.SAWED_OFF:
			return hand + " Blast"
		if _figure.held_item(ATTACK_SIDES[mode]) == Motion.GUNS.TESLA:
			return hand + " Lightning"
		return hand + (" Burst" if _figure.is_automatic(ATTACK_SIDES[mode]) else " Shot")
	return "Heavy Attack" if mode == &"off_attack" and not _figure.two_handed_item().is_empty() else OPTIONS[mode]


func set_mode(mode: StringName) -> bool:
	if not mode_available(mode):
		return false
	_mode = mode
	_repeat = 0.0
	_effects.clear()
	_flame.hide()
	_motion.reset()
	_motion.set_stance(&"relaxed" if mode in [&"relaxed_idle", &"walk", &"run", &"jump"] else &"combat")
	_place_figure()
	return true


func current_mode() -> StringName:
	return _mode


func _place_figure() -> void:
	var long_blade := not _figure.two_handed_item().is_empty() and not _figure.is_firearm(&"near")
	if inventory_view:
		_figure.scale = Vector2.ONE * (1.43 if long_blade else 1.53)
		_figure.position = Vector2(108 if long_blade else 122, 291)
		return
	_figure.scale = Vector2.ONE * (0.56 if long_blade or _mode in [&"jump", &"air_attack"] else 0.70)
	_flame.scale = _figure.scale
	_figure.position = Vector2(_viewport.size.x * 0.5 - 10.0, _viewport.size.y - 13.0)


func _show_shot(kind: StringName, point: Vector2, _facing: int, _time: float) -> void:
	var direction := _figure.pistol_direction(ATTACK_SIDES[_mode])
	if kind == Motion.GUNS.FLAMETHROWER:
		_flame.pulse(point, direction)
	elif kind == Motion.GUNS.TESLA:
		_effects.channel(point, point + direction * 82.0, 0.0, ATTACK_SIDES[_mode])
	elif kind == Motion.GUNS.RAILGUN:
		_effects.rail_fire(point, point + direction * _viewport.size.x, PackedVector2Array())
	else:
		_effects.muzzle_flash(kind, point, direction)


func _preview_shots(side: StringName, delta: float) -> void:
	_effects.advance(delta)
	var rail := _figure.held_item(side) == Motion.GUNS.RAILGUN
	if _repeat <= 0.0:
		_repeat = REPEAT_PAUSE
		if rail or _figure.is_automatic(side):
			if _motion.set_trigger(side, true):
				# Show the full ring briefly before releasing.
				_repeat += Motion.GUNS.RAIL_CHARGE + 0.14 if rail else BURST_DURATION
		else:
			_motion.request_shot(side)
	# Split the frame at trigger release so a slow preview cannot extend a burst.
	var held := _repeat - REPEAT_PAUSE
	_repeat -= delta
	if held > 0.0 and _repeat <= REPEAT_PAUSE:
		_motion.advance(held, 0.0, false)
		_motion.set_trigger(side, false)
		delta -= held
	_motion.advance(delta, 0.0, false)
	if rail:
		_effects.rail_charge(_figure, _motion)
	_flame.advance(delta, _figure)
	if _effects.channel_active(side):
		if _motion.trigger_held(side):
			var point := _figure.pistol_origin(side)
			_effects.channel(point, point + _figure.pistol_direction(side) * 82.0, delta, side)
		else:
			_effects.stop_channel(side)


func _physics_process(delta: float) -> void:
	if ATTACK_SIDES.has(_mode) and _figure.is_firearm(ATTACK_SIDES[_mode]):
		_preview_shots(ATTACK_SIDES[_mode], delta)
		return
	match _mode:
		&"walk", &"run":
			_motion.advance_in_place(delta, _mode == &"run")
		&"main_attack", &"off_attack", &"jump", &"thrust", &"air_attack", &"craft", &"double_jump":
			_motion.advance(delta, 0.0, false)
			var state := _motion.snapshot()
			if _mode == &"double_jump" and state.jump_phase == &"apex" and state.can_double_jump:
				_motion.request_jump()
			if _mode == &"air_attack" and state.state == &"jump_rise" and not state.attacking:
				_motion.request_attack()
			if state.state != &"idle":
				return
			_repeat -= delta
			if _repeat <= 0.0:
				match _mode:
					&"jump", &"double_jump", &"air_attack": _motion.request_jump()
					&"craft": _motion.request_craft()
					&"thrust": _motion.request_attack(_mode)
					&"main_attack", &"off_attack": _motion.request_attack(&"", ATTACK_SIDES[_mode])
				_repeat = REPEAT_PAUSE
		_:
			_motion.advance(delta, 0.0, false)
