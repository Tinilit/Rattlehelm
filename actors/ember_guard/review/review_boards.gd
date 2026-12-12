extends Node

const CARD := preload("res://actors/ember_guard/review/pose_card.gd")
const GRID := preload("res://actors/ember_guard/review/module_grid.gd")
const TITLE := preload("res://ui/fonts/DisplaySerif.ttf")
const TEXT := preload("res://ui/fonts/InterfaceSans.ttf")
const PAPER := Color("f7f0e6")
const INK := Color("392c24")
const SUBDUED := Color("655449")
const BORDER := Color("ded0be")
const HEADER := Color("a14e31")
const STANCE_WIDTH := 360
const STANCE_GAP := 14


func save_review(guard: PackedScene, count: int, directory: String) -> Error:
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error != OK:
		return error
	error = await _save(_stance_board(guard, count), directory.path_join("ember-guard-stances.png"))
	if error != OK:
		return error
	error = await _save(_diagnostic_board(guard, count), directory.path_join("ember-guard-diagnostics.png"))
	if error != OK:
		return error
	return await _save(_part_board(guard), directory.path_join("ember-guard-modules.png"))


func _stance_board(guard: PackedScene, count: int) -> SubViewport:
	var width := 40 + count * STANCE_WIDTH + maxi(count - 1, 0) * STANCE_GAP
	var board := _page(Vector2i(width, 818), "Ember Guard", "Five static combat stances")
	var page: Control = board.get_node(^"Paper")
	line_label(page, "Close view · 2×", Vector2(20, 96), 16, HEADER)
	line_label(page, "Game scale · 1×", Vector2(20, 570), 16, HEADER)
	for index: int in range(count):
		var left := 20 + index * (STANCE_WIDTH + STANCE_GAP)
		var large := _drawing(page, guard, Rect2i(left, 153, STANCE_WIDTH, 405), 2.0, index, &"artwork")
		line_label(page, _stance_name(large.snapshot, index), Vector2(left, 124), 18)
		_drawing(page, guard, Rect2i(left, 599, STANCE_WIDTH, 208), 1.0, index, &"artwork")
	return board


func _diagnostic_board(guard: PackedScene, count: int) -> SubViewport:
	var board := _page(Vector2i(1510, 143 + count * 376), "Stance diagnostics",
		"Far limbs in blue · near limbs in red · weight in purple · contacts and weapon socket in green")
	var page: Control = board.get_node(^"Paper")
	var columns := [20, 316, 706, 1120]
	for index: int in range(4):
		var labels := ["Silhouette", "Skeleton", "Pivots and sockets", "Draw order · back to front"]
		line_label(page, labels[index], Vector2(columns[index], 93), 17, HEADER)
	for index: int in range(count):
		var y := 124 + index * 376
		var shadow := _drawing(page, guard, Rect2i(columns[0], y + 28, 284, 332), 1.65, index, &"silhouette")
		line_label(page, _stance_name(shadow.snapshot, index), Vector2(columns[0], y), 16)
		_drawing(page, guard, Rect2i(columns[1], y + 28, 378, 332), 1.65, index, &"skeleton")
		_drawing(page, guard, Rect2i(columns[2], y + 28, 401, 332), 1.65, index, &"pivots")
		_layer_column(page, shadow.snapshot, Rect2(columns[3], y + 28, 370, 332))
	return board


func _part_board(guard: PackedScene) -> SubViewport:
	var board := _page(Vector2i(1250, 905), "Ember Guard modules", "Textures mounted on the shared skeleton")
	var page: Control = board.get_node(^"Paper")
	var source := CARD.new()
	page.add_child(source)
	source.mount(guard, Vector2i(2, 2), 1.0)
	var grid := GRID.new()
	grid.position = Vector2(20, 115)
	grid.columns = 6
	page.add_child(grid)
	grid.display(source.actor, source.snapshot.get("layers", []), Vector2(190, 181))
	var rows := ceili(float(grid.get_child_count()) / float(grid.columns))
	board.size.y = 135 + rows * 181 + maxi(rows - 1, 0) * 12
	page.size = Vector2(board.size)
	return board


func _drawing(page: Control, guard: PackedScene, area: Rect2i, zoom: float,
		stance: int, mode: StringName) -> SubViewport:
	var card := CARD.new()
	page.add_child(card)
	card.stance = stance
	card.view_mode = mode
	card.mount(guard, area.size, zoom)
	var display := TextureRect.new()
	display.position = Vector2(area.position)
	display.texture = card.get_texture()
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(display)
	return card


func _layer_column(page: Control, snapshot: Dictionary, area: Rect2) -> void:
	var entries: Array = snapshot.get("layers", [])
	var panel := ColorRect.new()
	panel.color = BORDER
	panel.position = area.position
	panel.size = area.size
	page.add_child(panel)
	# Parallel lists preserve the measured order without shrinking names to fit.
	var split := ceili(float(entries.size()) / 2.0)
	for index: int in range(entries.size()):
		var layer: Dictionary = entries[index]
		var column := 0 if index < split else 1
		var row := index if index < split else index - split
		var line := "%+d  %s" % [int(layer.get("z", 0)), String(layer.get("id", "")).capitalize()]
		var at := Vector2(12.0 + float(column) * (area.size.x * 0.5), 10.0 + float(row) * 21.0)
		line_label(panel, line, at, 13)
	var sockets: Dictionary = snapshot.get("sockets", {})
	if sockets.has(&"weapon") and sockets.has(&"grip"):
		var grip: Vector2 = sockets[&"grip"]
		line_label(panel, "Grip offset  %.2f px" % grip.distance_to(sockets[&"weapon"]),
			Vector2(12, area.size.y - 50.0), 13, SUBDUED)
	var support := String(snapshot.get("support", ""))
	if not support.is_empty():
		line_label(panel, "Support  " + support.capitalize(), Vector2(12, area.size.y - 27.0), 13, SUBDUED)


func _page(dimensions: Vector2i, heading: String, subheading: String) -> SubViewport:
	var view := SubViewport.new()
	view.size = dimensions
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var page := ColorRect.new()
	page.name = &"Paper"
	page.color = PAPER
	page.size = Vector2(dimensions)
	view.add_child(page)
	var title := line_label(page, heading, Vector2(20, 11), 36)
	title.add_theme_font_override("font", TITLE)
	line_label(page, subheading, Vector2(22, 62), 15, SUBDUED)
	return view


func _stance_name(snapshot: Dictionary, index: int) -> String:
	return "%02d  %s" % [index + 1, snapshot.get("name", "Stance %d" % (index + 1))]


func _save(board: SubViewport, output: String) -> Error:
	for frame: int in range(4):
		await RenderingServer.frame_post_draw
	var error := board.get_texture().get_image().save_png(output)
	if error != OK:
		push_error("Could not save %s" % output)
	else:
		print("Saved ", output)
	board.queue_free()
	return error


static func line_label(parent: Node, title: String, at: Vector2, size: int, color: Color = INK) -> Label:
	var line := Label.new()
	line.text = title
	line.position = at
	line.add_theme_font_override("font", TEXT)
	line.add_theme_font_size_override("font_size", size)
	line.add_theme_color_override("font_color", color)
	parent.add_child(line)
	return line
