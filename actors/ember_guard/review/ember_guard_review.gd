extends Control

const GUARD_PATH := "res://actors/ember_guard/EmberGuard.tscn"
const CARD := preload("res://actors/ember_guard/review/pose_card.gd")
const GRID := preload("res://actors/ember_guard/review/module_grid.gd")
const BOARDS := preload("res://actors/ember_guard/review/review_boards.gd")
const TITLE := preload("res://ui/fonts/DisplaySerif.ttf")
const TEXT := preload("res://ui/fonts/InterfaceSans.ttf")
const DARK := Color("24211e")
const LIGHT := Color("f5eadc")
const PANEL := Color("39302a")
const SOFT := Color("ccb9a4")
const OUTPUT := "user://ember-guard-review"
const MODES := [
	[&"artwork", "Artwork"], [&"silhouette", "Silhouette"], [&"skeleton", "Skeleton"],
	[&"pivots", "Pivots and sockets"], [&"layers", "Render order"], [&"modules", "Modules"],
]

var _guard: PackedScene
var _normal := CARD.new()
var _detail := CARD.new()
var _stances := OptionButton.new()
var _modes := TabBar.new()
var _drawings := HBoxContainer.new()
var _modules := ScrollContainer.new()
var _grid := GRID.new()
var _layers := ItemList.new()
var _status := Label.new()
var _measure := Label.new()
var _save := Button.new()
var _stance := 0
var _mode_index := 0
var _active_layer: StringName
var _capturing := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var capture_requested := args.size() == 2 and args[0] == "--capture"
	if ResourceLoader.exists(GUARD_PATH):
		_guard = load(GUARD_PATH) as PackedScene
	_create_interface()
	if _guard == null or _normal.actor == null:
		_status.text = "The Ember Guard scene could not be loaded."
		_save.disabled = true
		if capture_requested:
			push_error(_status.text)
			get_tree().quit(1)
		return
	for index: int in range(_count()):
		_normal.show_pose(index, &"artwork")
		_stances.add_item("%02d  %s" % [index + 1, _normal.snapshot.get("name", "Stance")])
	_stances.select(0)
	_update_view()
	if capture_requested:
		_capture_and_quit.call_deferred(args[1])


func _create_interface() -> void:
	var design := Theme.new()
	design.default_font = TEXT
	design.default_font_size = 15
	theme = design
	var background := ColorRect.new()
	background.color = DARK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["top", "right", "bottom", "left"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 13)
	margin.add_child(layout)
	var headline := HBoxContainer.new()
	layout.add_child(headline)
	var title := _label(headline, "Ember Guard · Stance review", 29)
	title.add_theme_font_override("font", TITLE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stances.custom_minimum_size.x = 234.0
	_stances.tooltip_text = "Choose the static combat stance"
	_stances.item_selected.connect(_select_stance)
	headline.add_child(_stances)
	for mode: Array in MODES:
		_modes.add_tab(mode[1])
	_modes.tab_changed.connect(_choose_mode)
	layout.add_child(_modes)

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 17)
	layout.add_child(row)
	_drawings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawings.add_theme_constant_override("separation", 14)
	row.add_child(_drawings)
	_add_stage(_drawings, _normal, "Game scale · 1×", 1.0, 240.0)
	_add_stage(_drawings, _detail, "Enlarged · 2×", 2.0, 385.0)
	_modules.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modules.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_modules.hide()
	row.add_child(_modules)
	_grid.columns = 4
	_modules.add_child(_grid)

	var sidebar := PanelContainer.new()
	sidebar.custom_minimum_size.x = 259.0
	var panel := StyleBoxFlat.new()
	panel.bg_color = PANEL
	panel.content_margin_left = 13.0
	panel.content_margin_right = 13.0
	panel.content_margin_top = 12.0
	panel.content_margin_bottom = 12.0
	sidebar.add_theme_stylebox_override("panel", panel)
	row.add_child(sidebar)
	var inspection := VBoxContainer.new()
	inspection.add_theme_constant_override("separation", 10)
	sidebar.add_child(inspection)
	_label(inspection, "Pose measurements", 17)
	_measure.add_theme_color_override("font_color", SOFT)
	_measure.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspection.add_child(_measure)
	_label(inspection, "Layers · back to front", 17)
	_layers.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layers.custom_minimum_size.y = 170.0
	_layers.item_selected.connect(_highlight_layer)
	inspection.add_child(_layers)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	layout.add_child(actions)
	_save.text = "Save review PNGs"
	_save.pressed.connect(_save_review)
	actions.add_child(_save)
	_status.add_theme_color_override("font_color", SOFT)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	actions.add_child(_status)


func _add_stage(parent: Control, card: SubViewport, title: String, zoom: float, minimum: float) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = zoom
	column.custom_minimum_size.x = minimum
	parent.add_child(column)
	_label(column, title, 15)
	var viewport := SubViewportContainer.new()
	viewport.stretch = true
	viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(viewport)
	viewport.add_child(card)
	card.call(&"mount", _guard, Vector2i(roundi(minimum), 420), zoom)


func _select_stance(index: int) -> void:
	_stance = index
	_active_layer = &""
	_update_view()


func _choose_mode(index: int) -> void:
	_mode_index = index
	_update_view()


func _highlight_layer(index: int) -> void:
	_active_layer = _layers.get_item_metadata(index)
	if _mode_index != 4:
		_modes.current_tab = 4
	else:
		_update_view()


func _update_view() -> void:
	var mode: StringName = MODES[_mode_index][0]
	_drawings.visible = mode != &"modules"
	_modules.visible = mode == &"modules"
	_normal.show_pose(_stance, mode, _active_layer)
	_detail.show_pose(_stance, mode, _active_layer)
	var layers: Array = _normal.snapshot.get("layers", [])
	_layers.clear()
	for layer: Dictionary in layers:
		var id: StringName = layer.get("id", &"")
		var index := _layers.add_item("%+d  %s" % [int(layer.get("z", 0)), String(id).capitalize()])
		_layers.set_item_metadata(index, id)
		if id == _active_layer:
			_layers.select(index)
	if mode == &"modules":
		_grid.display(_normal.actor, layers, Vector2(173, 144))
	_update_measurements(_normal.snapshot)


func _update_measurements(snapshot: Dictionary) -> void:
	var bounds: Rect2 = snapshot.get("art_bounds", Rect2())
	var lines := PackedStringArray(["Art height  %.1f px" % bounds.size.y])
	var planted := 0
	var contacts: Array = snapshot.get("contacts", [])
	for contact: Dictionary in contacts:
		if contact.get("planted", false):
			planted += 1
	lines.append("Planted feet  %d/%d" % [planted, contacts.size()])
	var sockets: Dictionary = snapshot.get("sockets", {})
	if sockets.has(&"grip") and sockets.has(&"weapon"):
		var grip: Vector2 = sockets[&"grip"]
		lines.append("Grip offset  %.2f px" % grip.distance_to(sockets[&"weapon"]))
	_measure.text = "\n".join(lines)


func _capture_and_quit(directory: String) -> void:
	var error := await _capture(directory)
	get_tree().quit(0 if error == OK else 1)


func _save_review() -> void:
	await _capture(ProjectSettings.globalize_path(OUTPUT))


func _capture(directory: String) -> Error:
	if _capturing or _guard == null:
		return ERR_BUSY
	_capturing = true
	_save.disabled = true
	_status.text = "Rendering review PNGs…"
	var board := BOARDS.new()
	add_child(board)
	var error := await board.save_review(_guard, _count(), directory)
	board.queue_free()
	_save.disabled = false
	_capturing = false
	_status.text = "Saved review in %s" % directory if error == OK else error_string(error)
	return error


func _count() -> int:
	return int(_normal.actor.call(&"stance_count"))


func _label(parent: Node, title: String, size: int) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_color_override("font_color", LIGHT)
	label.add_theme_font_size_override("font_size", size)
	parent.add_child(label)
	return label
