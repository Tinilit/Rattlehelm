extends Node2D
## Reusable yard prop and equipment kiosk. The guard owns all item registrations.

signal opened
signal closed
signal equipment_changed(slot: StringName, item: StringName)

const SOLID_FOOTPRINT := Rect2(-51.0, -20.0, 102.0, 20.0)
const REACH := Vector2(108.0, 60.0)
const ICON_SIZE := 22
const Grid := preload("res://game/bag_grid.gd")
const Preview := preload("res://game/workshop_preview.gd")
const BodyPicker := preload("res://game/body_picker.gd")
const Backpack := preload("res://game/guard_backpack.gd")
const HelmetEquipment := preload("res://actors/ember_guard/guard_helmet_equipment.gd")

@onready var _interaction: Button = $Interaction
@onready var _panel: PanelContainer = %EquipmentPanel
@onready var _close_button: Button = %Close
@onready var _main_hand: OptionButton = %MainHand
@onready var _off_hand: OptionButton = %OffHand
@onready var _legs: OptionButton = %LegEquipment
@onready var _head: OptionButton = %Head
@onready var _hairstyle: OptionButton = %Hairstyle
@onready var _beard: OptionButton = %Beard
@onready var _moustache: OptionButton = %Moustache
@onready var _hair_color: OptionButton = %HairColor
@onready var _helmet: OptionButton = %Helmet
@onready var _armor: OptionButton = %Armor
@onready var _preview_mode: OptionButton = %PreviewMode
@onready var _preview: Preview = %PreviewFigure
@onready var _bodies: BodyPicker = %BodyPicker
@onready var _pickers: Dictionary[StringName, OptionButton] = {
	&"near": _main_hand,
	&"far": _off_hand,
	&"armor": _armor,
	&"helmet": _helmet,
	&"legs": _legs,
	&"head": _head,
	&"hairstyle": _hairstyle,
	&"beard": _beard,
	&"moustache": _moustache,
	&"hair_color": _hair_color,
}

var _guard: EmberGuard
var _pack: Backpack
var _available := false
var _show_hint := false
var _gamepad := false
var _icons: Dictionary[Texture2D, Texture2D] = {}


func _ready() -> void:
	_interaction.pressed.connect(try_open)
	_close_button.pressed.connect(close)
	_bodies.changed.connect(_on_body_changed)
	%SmithCaption.text = BodyPicker.SMITH_CAPTION
	for slot: StringName in _pickers:
		_pickers[slot].item_selected.connect(_on_item_selected.bind(slot))
	_preview_mode.item_selected.connect(func(index: int) -> void:
		set_preview_mode(_preview_mode.get_item_metadata(index)))
	var focus_order: Array[Control] = []
	focus_order.assign(_pickers.values())
	focus_order.append(_preview_mode)
	focus_order.append_array(_bodies.buttons.values())
	focus_order.append(_close_button)
	for index in focus_order.size():
		var control := focus_order[index]
		var previous := control.get_path_to(focus_order[posmod(index - 1, focus_order.size())])
		var next := control.get_path_to(focus_order[(index + 1) % focus_order.size()])
		control.focus_neighbor_top = previous
		control.focus_neighbor_bottom = next
		control.focus_previous = previous
		control.focus_next = next
	_refresh_hint()


func bind(guard: EmberGuard, pack: Backpack = null) -> void:
	_guard = guard
	_pack = pack


func _available_weapon(item: StringName) -> bool:
	return _pack == null or _pack.weapon_available(item)


# The rig catalog also contains outfits kept for artwork and NPCs. The
# workshop grants real items, so use the same unlocks as the armor stand.
func _outfit_choices(slot: StringName) -> Array[StringName]:
	var options: Array[StringName] = [Backpack.BASE_OUTFIT.get(slot, &"")]
	for family: StringName in Backpack.Loot.armor_families(_pack == null or _pack.advanced_gear):
		var id := HelmetEquipment.for_armor(family) if slot == &"helmet" else family
		if _guard.can_wear(id):
			options.append(id)
	return options


func footprint() -> Rect2:
	return Rect2(global_position + SOLID_FOOTPRINT.position, SOLID_FOOTPRINT.size)


func update_context(player_position: Vector2, can_equip: bool, show_hint: bool = true, gamepad: bool = false) -> void:
	var in_range := ((player_position - global_position) / REACH).length_squared() <= 1.0
	_available = is_instance_valid(_guard) and in_range and can_equip
	_show_hint = show_hint and in_range
	_gamepad = gamepad
	if is_open() and not _available:
		close()
	_refresh_hint()


func is_open() -> bool:
	return _panel.visible


func try_open() -> bool:
	if not _available or is_open():
		return false
	_populate_options()
	_bodies.bind(_guard)
	%SmithCaption.visible = _guard.body_type() == &"smith"
	_panel.visible = true
	_preview.open(_guard)
	_update_preview_modes()
	_refresh_hint()
	opened.emit()
	_main_hand.grab_focus()
	return true


func _on_body_changed() -> void:
	%SmithCaption.visible = _guard.body_type() == &"smith"
	_populate_options()
	_preview.sync_appearance(_guard)


func close() -> void:
	if not is_open():
		return
	for picker: OptionButton in _pickers.values():
		picker.get_popup().hide()
	_preview_mode.get_popup().hide()
	_preview.close()
	_panel.visible = false
	_refresh_hint()
	closed.emit()


func select_item(slot: StringName, item: StringName) -> bool:
	if not _available or not is_open() or not _pickers.has(slot):
		return false
	if slot in EmberGuard.SIDES and not _available_weapon(item):
		return false
	if slot in Backpack.OUTFIT and item not in _outfit_choices(slot):
		return false
	var previous := _equipped(slot)
	var equipped: bool
	match slot:
		&"legs": equipped = _guard.equip_leg_set(item)
		&"head": equipped = _guard.equip_head(item)
		&"hairstyle": equipped = _guard.equip_hairstyle(item)
		&"beard": equipped = _guard.equip_beard(item)
		&"moustache": equipped = _guard.equip_moustache(item)
		&"hair_color": equipped = _guard.equip_hair_color(item)
		&"helmet": equipped = _guard.equip_helmet(item)
		&"armor": equipped = _equip_armor_kit(item)
		_: equipped = _guard.equip_hand(slot, item)
	_update_selection(slot)
	if equipped and slot in [&"near", &"far"]:
		_update_off_hand()
	if equipped and slot == &"armor":
		_update_selection(&"helmet")
	if equipped and (item != previous or slot == &"armor"):
		_preview.sync_appearance(_guard)
		_update_preview_modes()
		equipment_changed.emit(slot, item)
	return equipped


func _equip_armor_kit(item: StringName) -> bool:
	var previous_armor := _guard.armor_id()
	var previous_helmet := _guard.helmet_id()
	if not _guard.equip_armor(item):
		return false
	var helmet := &"" if item == Backpack.BASE_OUTFIT.armor else HelmetEquipment.for_armor(item)
	if _guard.equip_helmet(helmet):
		return true
	_guard.equip_armor(previous_armor)
	_guard.equip_helmet(previous_helmet)
	return false


func set_preview_mode(mode: StringName) -> bool:
	if not is_open() or not _preview.set_mode(mode):
		return false
	_update_preview_modes()
	return true


func _update_preview_modes() -> void:
	var current := _preview.current_mode()
	_preview_mode.clear()
	for mode: StringName in Preview.OPTIONS:
		if _preview.mode_available(mode):
			_add_option(_preview_mode, mode, {&"label": _preview.mode_label(mode)})
			if mode == current:
				_preview_mode.select(_preview_mode.item_count - 1)


func preview_mode() -> StringName:
	return _preview.current_mode()


func _input(event: InputEvent) -> void:
	if not is_open() or not event.is_action_pressed(&"ui_cancel"):
		return
	for picker: OptionButton in _pickers.values():
		if picker.get_popup().visible:
			return
	if _preview_mode.get_popup().visible:
		return
	close()
	get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_set_transform(Vector2(1.0, -3.0), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 54.0, Color(0.087, 0.071, 0.091, 0.26), true, -1.0, true)
	draw_circle(Vector2(0.0, -3.0), 45.5, Color(0.083, 0.068, 0.084, 0.21), true, -1.0, true)


func _refresh_hint() -> void:
	_interaction.visible = _show_hint and not is_open()
	_interaction.disabled = not _available
	_interaction.text = ("LB  Workshop" if _gamepad else "I  Workshop") if _available else "Workshop unavailable"
	_close_button.text = "Close   LB" if _gamepad else "Close   I"


func _populate_options() -> void:
	var items := _guard.held_item_ids()
	for side: StringName in EmberGuard.SIDES:
		var picker := _pickers[side]
		picker.clear()
		_add_option(picker, &"", {&"label": "Empty"})
		for item: StringName in items:
			if _available_weapon(item) and _guard.item_fits_hand(side, item):
				_add_option(picker, item, _guard.held_item_info(item))
	_fill(_legs, _outfit_choices(&"legs"), _guard.leg_set_info)
	_fill(_head, _guard.head_ids(), _guard.head_info)
	_fill(_hairstyle, _guard.hairstyle_ids(), _guard.hairstyle_info)
	var beards: Array[StringName] = [&""]
	beards.append_array(_guard.beard_ids())
	_fill(_beard, beards, _guard.beard_info)
	var moustaches: Array[StringName] = [&""]
	moustaches.append_array(_guard.moustache_ids())
	_fill(_moustache, moustaches, _guard.moustache_info)
	_fill(_hair_color, _guard.hair_color_ids(), _guard.hair_color_info)
	_fill(_helmet, _outfit_choices(&"helmet"), _guard.helmet_info)
	_fill(_armor, _outfit_choices(&"armor"), _guard.armor_info)
	for slot: StringName in _pickers:
		_update_selection(slot)
	_update_off_hand()


func _update_off_hand() -> void:
	var reserved: bool = not _guard.two_handed_item().is_empty()
	_off_hand.set_item_text(0, "Two-handed grip" if reserved else "Empty")
	_off_hand.disabled = reserved
	_update_selection(&"far")


func _fill(picker: OptionButton, ids: Array[StringName], describe: Callable) -> void:
	picker.clear()
	for item: StringName in ids:
		_add_option(picker, item, describe.call(item))


func _add_option(picker: OptionButton, id: StringName, info: Dictionary) -> void:
	var label := str(info.get(&"label", str(id).replace("_", " ").capitalize()))
	var icon := _item_icon(info.get(&"icon") as Texture2D)
	if icon == null:
		picker.add_item(label)
	else:
		picker.add_icon_item(icon, label)
	picker.set_item_metadata(picker.item_count - 1, id)


func _item_icon(source: Texture2D) -> Texture2D:
	if source == null:
		return null
	if _icons.has(source):
		return _icons[source]
	var size := source.get_size()
	var scale_to_fit := float(ICON_SIZE) / maxf(size.x, size.y)
	if scale_to_fit >= 1.0:
		return source
	var image := source.get_image()
	if image == null or (image.is_compressed() and image.decompress() != OK):
		return null
	image.resize(maxi(1, roundi(size.x * scale_to_fit)), maxi(1, roundi(size.y * scale_to_fit)), Image.INTERPOLATE_LANCZOS)
	var icon := ImageTexture.create_from_image(image)
	_icons[source] = icon
	return icon


func _equipped(slot: StringName) -> StringName:
	match slot:
		&"legs": return _guard.equipped_leg_set()
		&"head": return _guard.equipped_head()
		&"hairstyle": return _guard.equipped_hairstyle()
		&"beard": return _guard.equipped_beard()
		&"moustache": return _guard.equipped_moustache()
		&"hair_color": return _guard.equipped_hair_color()
		&"helmet": return _guard.helmet_id()
		&"armor": return _guard.armor_id()
		_: return _guard.held_item(slot)


func _update_selection(slot: StringName) -> void:
	var picker := _pickers[slot]
	var equipped := _equipped(slot)
	if slot == &"far":
		Grid.highlight_staff(picker, equipped in EmberGuard.STAFFS)
	for index in picker.item_count:
		if picker.get_item_metadata(index) == equipped:
			picker.select(index)
			return


func _on_item_selected(index: int, slot: StringName) -> void:
	var item: StringName = _pickers[slot].get_item_metadata(index)
	select_item(slot, item)
