extends Node2D
## Reusable yard prop and equipment kiosk. The guard owns all item registrations.

signal opened
signal closed
signal equipment_changed(slot: StringName, item: StringName)

const SOLID_FOOTPRINT := Rect2(-51.0, -20.0, 102.0, 20.0)
const REACH := Vector2(108.0, 60.0)
const ICON_SIZE := 25

@onready var _interaction: Button = $Interaction
@onready var _panel: PanelContainer = %EquipmentPanel
@onready var _close_button: Button = %Close
@onready var _main_hand: OptionButton = %MainHand
@onready var _off_hand: OptionButton = %OffHand
@onready var _legs: OptionButton = %LegEquipment
@onready var _pickers: Dictionary[StringName, OptionButton] = {
	&"near": _main_hand,
	&"far": _off_hand,
	&"legs": _legs,
}

var _guard: EmberGuard
var _available := false
var _show_hint := false
var _gamepad := false
var _icons: Dictionary[Texture2D, Texture2D] = {}


func _ready() -> void:
	_interaction.pressed.connect(try_open)
	_close_button.pressed.connect(close)
	for slot: StringName in _pickers:
		_pickers[slot].item_selected.connect(_on_item_selected.bind(slot))
	_refresh_hint()


func bind(guard: EmberGuard) -> void:
	_guard = guard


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
	_panel.visible = true
	_refresh_hint()
	opened.emit()
	_main_hand.grab_focus()
	return true


func close() -> void:
	if not is_open():
		return
	for picker: OptionButton in _pickers.values():
		picker.get_popup().hide()
	_panel.visible = false
	_refresh_hint()
	closed.emit()


func select_item(slot: StringName, item: StringName) -> bool:
	if not _available or not is_open() or not _pickers.has(slot):
		return false
	var previous := _equipped(slot)
	var equipped := _guard.equip_leg_set(item) if slot == &"legs" else _guard.equip_hand(slot, item)
	_update_selection(slot)
	if equipped and item != previous:
		equipment_changed.emit(slot, item)
	return equipped


func _input(event: InputEvent) -> void:
	if not is_open() or not event.is_action_pressed(&"ui_cancel"):
		return
	for picker: OptionButton in _pickers.values():
		if picker.get_popup().visible:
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
	_interaction.text = ("LB  Equipment" if _gamepad else "I  Equipment") if _available else "Equipment unavailable"
	_close_button.text = "Close   LB" if _gamepad else "Close   I"


func _populate_options() -> void:
	var items := _guard.held_item_ids()
	for picker: OptionButton in [_main_hand, _off_hand]:
		picker.clear()
		_add_option(picker, &"", {&"label": "Empty"})
		for item: StringName in items:
			_add_option(picker, item, _guard.held_item_info(item))
	_legs.clear()
	for item: StringName in _guard.leg_set_ids():
		_add_option(_legs, item, _guard.leg_set_info(item))
	for slot: StringName in _pickers:
		_update_selection(slot)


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
	return _guard.equipped_leg_set() if slot == &"legs" else _guard.held_item(slot)


func _update_selection(slot: StringName) -> void:
	var picker := _pickers[slot]
	var equipped := _equipped(slot)
	for index in picker.item_count:
		if picker.get_item_metadata(index) == equipped:
			picker.select(index)
			return


func _on_item_selected(index: int, slot: StringName) -> void:
	var item: StringName = _pickers[slot].get_item_metadata(index)
	select_item(slot, item)
