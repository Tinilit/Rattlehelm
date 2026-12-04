class_name GameInterface
extends Control

signal chosen(choice: StringName)
signal fitting_changed(selection: PackedInt32Array)
signal fitting_weapon_changed(weapon: WeaponDef)

const DISPLAY_FONT := preload("res://ui/fonts/DisplaySerif.ttf")
const UI_FONT := preload("res://ui/fonts/InterfaceSans.ttf")
const CREST := preload("res://ui/crest.svg")
const FLASK := preload("res://ui/flask.svg")
const FORTRESS := preload("res://content/rooms/watch_gate/fortress.svg")
const VEIL := preload("res://ui/title_veil.svg")
const PORTRAIT := preload("res://actors/ironpass/IronpassRig.tscn")
const PARTS := preload("res://actors/ironpass/wardrobe/parts.gd")

const BRASS := Color("#ca9364")
const CREAM := Color("#ffeed1")
const MIST := Color("#b9b2b7")
const SHIELD := Color("#1b2835")

const FITTING_ROWS := [&"FIT_ARMOR", &"FIT_BOOTS", &"FIT_HEAD", &"FIT_HAIR", &"FIT_BEARD", &"FIT_MUSTACHE", &"FIT_HELMET"]
const FITTING_OPTIONS := [
	[&"FIT_DEFAULT_ARMOR", &"FIT_ARMOR_ONE", &"FIT_ARMOR_TWO", &"FIT_LOINCLOTH"],
	[&"FIT_LEATHER", &"FIT_IRON", &"FIT_BARE_FEET"],
	[&"FIT_FACE_ONE", &"FIT_FACE_TWO", &"FIT_FACE_THREE"],
	[&"FIT_NONE", &"FIT_HAIR_ONE", &"FIT_HAIR_TWO", &"FIT_HAIR_THREE"],
	[&"FIT_NONE", &"FIT_BEARD_ONE", &"FIT_BEARD_TWO", &"FIT_BEARD_THREE"],
	[&"FIT_NONE", &"FIT_MUSTACHE_ONE", &"FIT_MUSTACHE_TWO", &"FIT_MUSTACHE_THREE"],
	[&"FIT_NONE", &"FIT_OPEN_HELMET", &"FIT_CLOSED_HELMET"],
]

var preferences: PlayPreferences
var source: PlayerCommandSource
var _layout: Control
var _menu: Control
var _portrait: FighterRig
var _fitting_preview: FighterRig
var _fitting_rows: Array[Button] = []
var _fitting_selection: PackedInt32Array
var _fitting_weapons: Array[WeaponDef] = []
var _fitting_weapon_index := 0
var _fitting_coverage: Label
var _health_fill: ColorRect
var _health_text: Label
var _loadout: Label
var _offhand: Label
var _weapon_icon: TextureRect
var _flask_count: Label
var _status: Label
var _hint: Label
var _controls: Label
var _diagnostics: Label
var _room_definition: RoomDef
var _practice := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _physics_process(delta: float) -> void:
	if is_instance_valid(_portrait):
		_portrait.sample(&"idle", 0, -1, 0.0, delta)
	if is_instance_valid(_fitting_preview):
		_fitting_preview.sample(&"idle", 0, -1, 0.0, delta)


func title(weapon: WeaponDef) -> void:
	_prepare_layout()
	_texture(_layout, FORTRESS, Rect2(0, 0, 1280, 720))
	_texture(_layout, VEIL, Rect2(0, 0, 1280, 720))
	# Scale the display parent so the rig can keep its own height transform.
	var display := Node2D.new()
	display.position = Vector2(985, 655)
	display.scale = Vector2(3.05, 3.05)
	_layout.add_child(display)
	_portrait = PORTRAIT.instantiate() as FighterRig
	display.add_child(_portrait)
	_portrait.equip(weapon)
	_portrait.sample(&"idle", 0, -1, 0.0, 0.0)

	_texture(_layout, CREST, Rect2(90, 87, 64, 64))
	_label(_layout, tr(&"TITLE_TAG"), Rect2(169, 105, 370, 36), 16, BRASS)
	_label(_layout, tr(&"TITLE"), Rect2(85, 149, 790, 122), 83, CREAM, true)
	_line(_layout, Rect2(93, 275, 476, 1), BRASS)
	_line(_layout, Rect2(93, 274, 76, 3), BRASS)
	_label(_layout, tr(&"TITLE_STORY"), Rect2(94, 299, 456, 78), 22, MIST)
	var play := _button(_layout, &"PLAY", &"play", Rect2(94, 398, 224, 60), true)
	_button(_layout, &"TRAINING", &"training", Rect2(332, 398, 224, 60))
	_button(_layout, &"SETTINGS", &"settings", Rect2(94, 471, 142, 44))
	_button(_layout, &"CREDITS", &"credits", Rect2(248, 471, 150, 44))
	if not OS.has_feature("web"):
		_button(_layout, &"QUIT", &"quit", Rect2(410, 471, 146, 44))
	_label(_layout, tr(&"BUILD_LABEL") % BuildVersion.SHA, Rect2(94, 644, 340, 24), 14, MIST)
	play.grab_focus()


func battle(definition: RoomDef, practice: bool) -> void:
	_prepare_layout()
	_room_definition = definition
	_practice = practice

	_panel(_layout, Rect2(26, 23, 367, 102))
	_texture(_layout, CREST, Rect2(38, 39, 58, 58))
	_label(_layout, tr(&"HEALTH").to_upper(), Rect2(108, 33, 110, 24), 12, MIST)
	_health_text = _label(_layout, "", Rect2(260, 32, 110, 25), 15, CREAM)
	_health_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_line(_layout, Rect2(108, 61, 262, 8), Color("#311e2c"))
	_health_fill = _line(_layout, Rect2(108, 61, 262, 8), Color("#be605c"))
	_weapon_icon = _texture(_layout, null, Rect2(107, 80, 42, 24))
	_loadout = _label(_layout, "", Rect2(153, 78, 178, 26), 15, CREAM)
	_offhand = _label(_layout, "", Rect2(153, 100, 216, 20), 13, MIST)
	_texture(_layout, FLASK, Rect2(333, 79, 19, 24))
	_flask_count = _label(_layout, "", Rect2(355, 78, 26, 25), 15, CREAM)

	_panel(_layout, Rect2(994, 23, 260, 82))
	var room_name := _label(_layout, tr(definition.label_key), Rect2(1012, 34, 224, 34), 24, CREAM, true)
	room_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status = _label(_layout, "", Rect2(1011, 67, 224, 25), 15, BRASS)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_panel(_layout, Rect2(26, 665, 1228, 40))
	_controls = _label(_layout, "", Rect2(42, 671, 600, 27), 14, CREAM)
	_hint = _label(_layout, "", Rect2(625, 671, 611, 27), 15, CREAM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_diagnostics = _label(_layout, "", Rect2(30, 135, 744, 30), 15, Color.AQUAMARINE)


func update_battle(room: RoomController) -> void:
	if not is_instance_valid(_health_fill):
		return
	var hero := room.hero
	_health_fill.size.x = 262.0 * float(hero.health) / hero.max_health
	_health_text.visible = preferences.health_numbers
	_health_text.text = "%d / %d" % [hero.health, hero.max_health]
	_weapon_icon.texture = hero.weapon.icon
	_loadout.text = tr(hero.weapon.label_key)
	_offhand.text = tr(&"OFFHAND_STATUS") % tr(OffhandPickup.label_key(hero.offhand_equipment))
	_flask_count.text = str(hero.flasks)
	var enemy := room.living_enemy()
	if _room_definition.encounter == null:
		_status.text = tr(&"YARD_TARGETS")
	elif enemy != null:
		_status.text = tr(room.enemy_label_key(enemy))
		if preferences.health_numbers:
			_status.text += "  %d / %d" % [enemy.health, enemy.max_health]
	else:
		_status.text = tr(&"GATE_OPEN" if room.marks.gate_open else &"GATE_LOCKED")
	var controls := PackedStringArray([
		"%s %s" % [source.movement_label(), tr(&"MOVE")],
	])
	var walk_key := source.action_label(&"walk_modifier")
	if not walk_key.is_empty():
		controls.append("%s %s" % [walk_key, tr(&"WALK")])
	controls.append_array([
		"%s %s" % [source.action_label(&"attack"), tr(&"ATTACK")],
		"%s %s" % [source.action_label(&"charge"), tr(&"CHARGE")],
		"%s %s" % [source.action_label(&"jump"), tr(&"JUMP")],
		"%s %s" % [source.action_label(&"flask"), tr(&"FLASK_NAME")],
		"%s %s" % [source.action_label(&"throw_knife"), tr(&"KNIFE_NAME")],
	])
	_controls.text = "   /   ".join(controls)
	var pickup := room.nearby_offhand_pickup()
	if room.can_exit():
		_hint.text = tr(&"EXIT_TRAINING" if _practice else &"EXIT_HINT") % source.action_label(&"interact")
	elif room.nearby_outfitter():
		_hint.text = tr(&"FIT_HINT") % source.action_label(&"interact")
	elif pickup != null:
		var prompt := &"OFFHAND_PICKUP" if hero.offhand_equipment.is_empty() else &"OFFHAND_SWAP"
		_hint.text = tr(prompt) % [source.action_label(&"interact"), tr(OffhandPickup.label_key(pickup.equipment))]
	else:
		_hint.text = tr(&"YARD_HINT" if _room_definition.encounter == null else &"GATE_HINT")
	_diagnostics.visible = preferences.diagnostics
	if preferences.diagnostics:
		var phase := ActionState.Kind.keys()[hero.action.kind] as String
		_diagnostics.text = "t%04d  %s:%02d  %s  (%.1f, %.1f)  h %.1f  freeze %d" % [
			room.clock, phase, maxi(0, hero.action.tick - 1), hero.last_action,
			hero.position.x, hero.position.y, hero.height, room.hitstop
		]


func pause_menu() -> void:
	_overlay(Rect2(403, 164, 474, 388))
	_label(_menu, tr(&"PAUSE"), Rect2(431, 186, 418, 73), 53, CREAM, true)
	var resume := _button(_menu, &"RESUME", &"resume", Rect2(433, 278, 414, 53), true)
	_button(_menu, &"SETTINGS", &"settings", Rect2(433, 343, 414, 53))
	_button(_menu, &"RETURN_TITLE", &"title", Rect2(433, 408, 414, 53))
	_label(_menu, tr(&"BUILD_LABEL") % BuildVersion.SHA, Rect2(434, 498, 390, 28), 14, MIST)
	resume.grab_focus()


func fitting_room(hero: Combatant, weapons: Array[WeaponDef]) -> void:
	_overlay(Rect2(178, 65, 924, 590))
	_label(_menu, tr(&"FIT_TITLE"), Rect2(213, 82, 437, 62), 47, CREAM, true)
	_label(_menu, tr(&"FIT_CONTROLS"), Rect2(216, 146, 433, 29), 16, MIST)
	_fitting_selection = hero.appearance.duplicate()
	_fitting_weapons = weapons
	_fitting_weapon_index = maxi(0, weapons.find(hero.weapon))
	var rows := FITTING_ROWS.duplicate()
	if weapons.size() > 1:
		rows.append(&"FIT_WEAPON")
	for row: int in rows.size():
		var y := 189.0 + row * 47.0
		_label(_menu, tr(rows[row]), Rect2(217, y, 143, 44), 19, CREAM)
		var previous := _make_button(_menu, "‹", Rect2(362, y, 45, 44))
		previous.focus_mode = Control.FOCUS_NONE
		previous.pressed.connect(_step_fitting.bind(row, -1))
		var option := _make_button(_menu, _fitting_label(row), Rect2(413, y, 180, 44))
		option.pressed.connect(_step_fitting.bind(row, 1))
		_fitting_rows.append(option)
		var following := _make_button(_menu, "›", Rect2(599, y, 45, 44))
		following.focus_mode = Control.FOCUS_NONE
		following.pressed.connect(_step_fitting.bind(row, 1))
	_button(_menu, &"FIT_DONE", &"resume", Rect2(362, 574, 282, 49), true)
	_fitting_rows[0].grab_focus()

	_panel(_menu, Rect2(673, 112, 391, 511), Color("#202a37"))
	_line(_menu, Rect2(706, 560, 325, 1), Color("#57494f"))
	_fitting_coverage = _label(_menu, "", Rect2(704, 578, 328, 26), 15, MIST)
	var display := Node2D.new()
	display.position = Vector2(890, 560)
	display.scale = Vector2.ONE * 2.25
	_menu.add_child(display)
	_fitting_preview = PORTRAIT.instantiate() as FighterRig
	display.add_child(_fitting_preview)
	_fitting_preview.equip(hero.weapon)
	_fitting_preview.equip_offhand(hero.offhand_equipment)
	_apply_fitting_preview()
	_fitting_preview.sample(&"idle", 0, -1, 0.0, 0.0)


func cycle_fitting_choice(direction: int) -> void:
	var row := _fitting_rows.find(get_viewport().gui_get_focus_owner())
	if row >= 0:
		_step_fitting(row, direction)


func _step_fitting(row: int, direction: int) -> void:
	if row == FITTING_ROWS.size():
		_fitting_weapon_index = posmod(_fitting_weapon_index + direction, _fitting_weapons.size())
		var weapon := _fitting_weapons[_fitting_weapon_index]
		_fitting_preview.equip(weapon)
		fitting_weapon_changed.emit(weapon)
	else:
		var count: int = PARTS.CHOICES[row].size()
		_fitting_selection[row] = posmod(_fitting_selection[row] + direction, count)
		_apply_fitting_preview()
		fitting_changed.emit(_fitting_selection)
	_fitting_rows[row].text = _fitting_label(row)
	_fitting_rows[row].grab_focus()


func _apply_fitting_preview() -> void:
	_fitting_preview.equip_appearance(_fitting_selection)
	var helmet := _fitting_selection[PARTS.Slot.HELMET]
	match helmet:
		0:
			_fitting_coverage.text = ""
		PARTS.CLOSED_HELMET:
			_fitting_coverage.text = tr(&"FIT_COVER_FACE")
		_:
			_fitting_coverage.text = tr(&"FIT_COVER_HAIR")


func _fitting_label(row: int) -> String:
	if row == FITTING_ROWS.size():
		return tr(_fitting_weapons[_fitting_weapon_index].label_key)
	return tr(FITTING_OPTIONS[row][_fitting_selection[row]])


func options() -> void:
	_overlay(Rect2(333, 80, 614, 584))
	_label(_menu, tr(&"SETTINGS"), Rect2(362, 98, 552, 70), 49, CREAM, true)
	_slider(&"MASTER_VOLUME", 184.0, 0.0, 1.0, preferences.volume[&"Master"],
		func(value: float) -> void: _volume(&"Master", value))
	_slider(&"MUSIC_VOLUME", 231.0, 0.0, 1.0, preferences.volume[&"Music"],
		func(value: float) -> void: _volume(&"Music", value))
	_slider(&"SFX_VOLUME", 278.0, 0.0, 1.0, preferences.volume[&"SFX"],
		func(value: float) -> void: _volume(&"SFX", value))
	_slider(&"STICK_DEADZONE", 325.0, 0.1, 0.45, preferences.stick_deadzone,
		func(value: float) -> void: preferences.stick_deadzone = value)
	_toggle(&"SHAKE", 373.0, preferences.shake,
		func(value: bool) -> void: preferences.shake = value)
	_toggle(&"PARTICLES", 421.0, preferences.particles,
		func(value: bool) -> void: preferences.particles = value)
	_toggle(&"REDUCE_FLASHES", 469.0, preferences.reduce_flashes,
		func(value: bool) -> void: preferences.reduce_flashes = value)
	_toggle(&"HEALTH_NUMBERS", 517.0, preferences.health_numbers,
		func(value: bool) -> void: preferences.health_numbers = value)
	var back := _button(_menu, &"BACK", &"back", Rect2(362, 580, 216, 53), true)
	back.grab_focus()


func credits() -> void:
	_overlay(Rect2(349, 183, 582, 356))
	_label(_menu, tr(&"CREDITS"), Rect2(380, 206, 510, 76), 47, CREAM, true)
	_label(_menu, tr(&"CREDITS_DETAIL"), Rect2(382, 300, 491, 94), 22, MIST)
	var back := _button(_menu, &"BACK", &"back", Rect2(382, 440, 220, 54), true)
	back.grab_focus()


func summary(won: bool) -> void:
	_overlay(Rect2(335, 188, 610, 352))
	_label(_menu, tr(&"CLEARED" if won else &"STOPPED"), Rect2(363, 213, 554, 79), 45, CREAM, true)
	_label(_menu, tr(&"VICTORY_DETAIL" if won else &"DEFEAT_DETAIL"),
		Rect2(366, 305, 530, 58), 21, MIST)
	var replay := _button(_menu, &"RESTART", &"play", Rect2(365, 417, 249, 56), true)
	_button(_menu, &"RETURN_TITLE", &"title", Rect2(628, 417, 286, 56))
	replay.grab_focus()


func close_menu() -> void:
	if is_instance_valid(_menu):
		remove_child(_menu)
		_menu.queue_free()
	_menu = null
	_fitting_preview = null
	_fitting_rows.clear()
	_set_background_focus(true)


func _set_background_focus(active: bool) -> void:
	if is_instance_valid(_layout):
		for control: Node in _layout.get_children():
			if control is Button:
				control.focus_mode = Control.FOCUS_ALL if active else Control.FOCUS_NONE


func _prepare_layout() -> void:
	close_menu()
	if is_instance_valid(_layout):
		remove_child(_layout)
		_layout.queue_free()
	_layout = Control.new()
	_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layout)
	_portrait = null
	_health_fill = null


func _overlay(panel: Rect2) -> void:
	close_menu()
	_set_background_focus(false)
	_menu = Control.new()
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_line(_menu, Rect2(0, 0, 1280, 720), Color(0.035, 0.057, 0.089, 0.73))
	_panel(_menu, panel, Color("#14202d"))
	_line(_menu, Rect2(panel.position + Vector2(1, 1), Vector2(panel.size.x-2, 2)), BRASS)


func _volume(bus: StringName, value: float) -> void:
	preferences.volume[bus] = value
	preferences.apply_audio()


func _slider(key: StringName, y: float, low: float, high: float, value: float, callback: Callable) -> void:
	_label(_menu, tr(key), Rect2(364, y, 284, 29), 18, CREAM)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.01
	slider.value = value
	_menu.add_child(slider)
	slider.position = Vector2(653, y+6)
	slider.size = Vector2(251, 24)
	slider.add_theme_stylebox_override("slider", _style(Color("#25374a"), Color("#705a51"), 1))
	slider.add_theme_stylebox_override("grabber_area", _style(Color("#7a554b"), BRASS, 1))
	slider.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, CREAM, 1))
	slider.value_changed.connect(callback)


func _toggle(key: StringName, y: float, pressed: bool, callback: Callable) -> void:
	var toggle := CheckButton.new()
	toggle.text = tr(key)
	toggle.button_pressed = pressed
	_menu.add_child(toggle)
	toggle.position = Vector2(364, y)
	toggle.size = Vector2(541, 40)
	_button_theme(toggle, false, 18)
	toggle.toggled.connect(callback)


func _button(parent: Control, key: StringName, choice: StringName, area: Rect2, primary := false) -> Button:
	var button := _make_button(parent, tr(key), area, primary)
	button.pressed.connect(chosen.emit.bind(choice))
	return button


func _make_button(parent: Control, text: String, area: Rect2, primary := false) -> Button:
	var button := Button.new()
	button.text = text
	parent.add_child(button)
	button.position = area.position
	button.size = area.size
	_button_theme(button, primary, 21 if area.size.y > 48 else 17)
	return button


func _button_theme(button: Button, primary: bool, font_size: int) -> void:
	button.add_theme_font_override("font", UI_FONT)
	button.add_theme_font_size_override("font_size", font_size)
	var normal := Color("#603d3a") if primary else SHIELD
	button.add_theme_stylebox_override("normal", _style(normal, Color("#9d6d55"), 1))
	button.add_theme_stylebox_override("hover", _style(normal.lightened(0.14), BRASS, 1))
	button.add_theme_stylebox_override("pressed", _style(normal.lightened(0.21), CREAM, 1))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, Color("#f7cc8e"), 2))
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, CREAM)


func _panel(parent: Control, area: Rect2, fill := Color(0.06, 0.095, 0.144, 0.91)) -> Panel:
	var result := Panel.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	result.position = area.position
	result.size = area.size
	result.add_theme_stylebox_override("panel", _style(fill, Color("#916a57"), 1))
	return result


func _style(fill: Color, line_color: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = line_color
	style.set_border_width_all(width)
	return style


func _label(
	parent: Control, value: String, area: Rect2, points: int, color: Color, display_font := false
) -> Label:
	var result := Label.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(result)
	result.add_theme_font_override("font", DISPLAY_FONT if display_font else UI_FONT)
	result.add_theme_font_size_override("font_size", points)
	result.add_theme_color_override("font_color", color)
	result.position = area.position
	result.size = area.size
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.text = value
	return result


func _line(parent: Control, area: Rect2, color: Color) -> ColorRect:
	var result := ColorRect.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.color = color
	parent.add_child(result)
	result.position = area.position
	result.size = area.size
	return result


func _texture(parent: Control, image: Texture2D, area: Rect2) -> TextureRect:
	var result := TextureRect.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.texture = image
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(result)
	result.position = area.position
	result.size = area.size
	return result
