extends "res://actors/ember_guard/review/review_boards.gd"

const OVERLAY := preload("res://actors/ember_guard/review/pose_overlay.gd")
const PALETTE := preload("res://actors/ember_guard/review/layer_palette.gd")
const SAMPLE_SCALE := 4.0
const ORIGIN := Vector2(436, 852)
const CAPTURE_SIZE := Vector2i(1024, 924)
const DARK_STAGE := Color("293340")
const LIGHT_STAGE := Color("efe9df")
const SHEET_CELL := 346
const SHEET_STEP := 359
const SILHOUETTE_SHADER := """
shader_type canvas_item;
render_mode unshaded;

void fragment() {
	float coverage = min(texture(TEXTURE, UV).a / 0.94, 1.0);
	COLOR = vec4(vec3(0.107, 0.083, 0.071), coverage);
}
"""
const REVIEW_TITLE := ["Before · Balanced guard", "A · Conservative", "B · Compact", "C · Rampage-oriented"]
const DETAILS := [
	["Collar and skull base", &"neck", &"head", Vector2(0, -2)],
	["Shoulder and elbow", &"near_upper_arm", &"near_forearm", Vector2(0, 0)],
	["Wrist and sword grip", &"near_hand", &"near_forearm", Vector2(14, -4)],
	["Belt and hip attachments", &"pelvis", &"near_thigh", Vector2(8, -1)],
	["Knee seams", &"near_shin", &"far_shin", Vector2(0, 0)],
	["Ankles and boot collars", &"near_foot", &"far_foot", Vector2(0, 3)],
]

var _palette := PALETTE.new()
var _silhouette_material: ShaderMaterial


func save_polish(guard: PackedScene, directory: String, baseline_directory: String, selected: int) -> Error:
	var before := _baseline(baseline_directory)
	if before.is_empty():
		push_error("An archived native Balanced Guard capture is required for comparison.")
		return ERR_FILE_NOT_FOUND
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error != OK:
		return error
	var after := await _sample_family(guard, &"polish", 3, selected, true)
	var versions: Array[Dictionary] = [before]
	versions.append_array(after)
	error = await _save(_comparison(versions), directory.path_join("ember-guard-polish-comparison.png"))
	if error != OK:
		return error
	error = await _save(_details(versions), directory.path_join("ember-guard-polish-joints.png"))
	if error != OK:
		return error
	error = await _save(_rig_details(versions), directory.path_join("ember-guard-polish-rig.png"))
	if error != OK:
		return error
	var diagnostics := await _sample_family(guard, &"diagnostic", 10, selected)
	error = await _save(_diagnostic_range(diagnostics, selected), directory.path_join("ember-guard-diagnostic-poses.png"))
	if error != OK:
		return error
	var studies := await _sample_family(guard, &"knee", 3, selected)
	return await _save(_knees(studies), directory.path_join("ember-guard-knee-study.png"))


func _baseline(directory: String) -> Dictionary:
	var image := Image.load_from_file(directory.path_join("before.png"))
	var archive: Variant = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join("before.json")))
	if image == null or image.is_empty() or image.get_size() != CAPTURE_SIZE or not archive is Dictionary:
		return {}
	if float(archive.get("scale", 0.0)) != SAMPLE_SCALE or _point(archive.get("origin")) != ORIGIN:
		return {}
	var debug: Dictionary = archive["diagnostic"]
	for id: String in debug["joints"]:
		debug["joints"][id] = _point(debug["joints"][id])
	for id: String in debug["sockets"]:
		debug["sockets"][id] = _point(debug["sockets"][id])
	for contact: Dictionary in debug["contacts"]:
		contact["point"] = _point(contact["point"])
	debug["weight_center"] = _point(debug["weight_center"])
	var baseline := {"texture": ImageTexture.create_from_image(image), "snapshot": debug}
	var layers_path := directory.path_join("before-layers.png")
	if FileAccess.file_exists(layers_path):
		var layers := Image.load_from_file(layers_path)
		if layers != null and not layers.is_empty() and layers.get_size() == CAPTURE_SIZE:
			baseline["colored"] = ImageTexture.create_from_image(layers)
	return baseline


func _sample_family(guard: PackedScene, family: StringName, count: int, variant: int,
		layer_colors := false) -> Array[Dictionary]:
	var view := SubViewport.new()
	view.size = CAPTURE_SIZE
	view.transparent_bg = true
	view.disable_3d = true
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var actor := guard.instantiate() as Node2D
	view.add_child(actor)
	actor.scale = Vector2.ONE * SAMPLE_SCALE
	actor.position = ORIGIN
	var samples: Array[Dictionary] = []
	for index: int in range(count):
		CARD.apply_pose(actor, family, index, variant)
		actor.reset_physics_interpolation()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var debug: Dictionary = actor.call(&"diagnostics")
		var image := view.get_texture().get_image()
		var used := image.get_used_rect()
		if not used.has_area() or not Rect2i(Vector2i.ONE, CAPTURE_SIZE - Vector2i(2, 2)).encloses(used):
			push_warning("Review frame %s %d touches the capture boundary: %s" % [family, index, used])
		var pose := {"texture": ImageTexture.create_from_image(image), "snapshot": debug}
		if layer_colors:
			var originals := {}
			for layer: Dictionary in debug["layers"]:
				var paint := actor.call(&"get_painted_part", layer.id) as CanvasItem
				if paint != null:
					originals[paint] = paint.material
					paint.material = _layer_material(layer.id, debug)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			pose["colored"] = ImageTexture.create_from_image(view.get_texture().get_image())
			for paint: CanvasItem in originals:
				paint.material = originals[paint]
		samples.append(pose)
	view.queue_free()
	return samples


func _layer_material(id: StringName, _debug: Dictionary) -> Material:
	return _palette.material_for(id)


func _comparison(versions: Array[Dictionary]) -> SubViewport:
	var board := _page(Vector2i(1463, 1392), "Ember Guard · Polish comparison",
		"Original Balanced Guard at bd272af and three refinements · fixed floor, camera, scale, and lighting")
	var page: Control = board.get_node(^"Paper")
	_titles(page)
	var captions := ["Light background · 2×", "Dark background · 2×", "Silhouettes · 2×"]
	for row: int in range(captions.size()):
		var y := 124 + row * 423
		line_label(page, captions[row], Vector2(20, y), 15, HEADER)
		for column: int in range(versions.size()):
			var mode: StringName = &"silhouette" if row == 2 else &"artwork"
			var color := DARK_STAGE if row == 1 else LIGHT_STAGE
			_tile(page, versions[column], Rect2(20 + column * SHEET_STEP, y + 24, SHEET_CELL, 389),
				2.0, color, mode)
	return board


func _details(versions: Array[Dictionary]) -> SubViewport:
	var board := _page(Vector2i(1463, 1280), "Joint close-ups",
		"Matching anatomical landmarks centered at 3.5× on every variant")
	var page: Control = board.get_node(^"Paper")
	_titles(page)
	for row: int in range(DETAILS.size()):
		var detail: Array = DETAILS[row]
		var y := 122 + row * 190
		line_label(page, detail[0], Vector2(20, y), 15, HEADER)
		for column: int in range(versions.size()):
			var capture := versions[column]
			var joints: Dictionary = capture["snapshot"]["joints"]
			var first: Vector2 = joints.get(detail[1], Vector2.ZERO)
			var second: Vector2 = joints.get(detail[2], first)
			var center := first.lerp(second, 0.5) + (detail[3] as Vector2)
			_tile(page, capture, Rect2(20 + column * SHEET_STEP, y + 23, SHEET_CELL, 154),
				3.5, LIGHT_STAGE, &"close_up", center)
	return board


func _rig_details(versions: Array[Dictionary]) -> SubViewport:
	var board := _page(Vector2i(1463, 1352), "Anatomy and render layers",
		"Bone joints, support marks, sockets, and the actual paint groups in depth order")
	var page: Control = board.get_node(^"Paper")
	_titles(page)
	var modes: Array[StringName] = [&"skeleton", &"pivots", &"layers"]
	var labels := ["Skeleton and support", "Pivots and grip", "Color-coded layers"]
	for row: int in range(modes.size()):
		var y := 125 + row * 384
		line_label(page, labels[row], Vector2(20, y), 15, HEADER)
		for column: int in range(versions.size()):
			if row == 2 and not versions[column].has("colored"):
				var area := Rect2(20 + column * SHEET_STEP, y + 25, SHEET_CELL, 349)
				_tile(page, versions[column], area, 1.85, LIGHT_STAGE, &"artwork")
				line_label(page, "Archived art", area.position + Vector2(12, 10), 12, SUBDUED)
				continue
			_tile(page, versions[column], Rect2(20 + column * SHEET_STEP, y + 25, SHEET_CELL, 349),
				1.85, LIGHT_STAGE, modes[row])
	var x := 20.0
	for group: StringName in PALETTE.COLORS:
		var swatch := ColorRect.new()
		swatch.position = Vector2(x, 1310)
		swatch.size = Vector2(13, 13)
		swatch.color = PALETTE.COLORS[group]
		page.add_child(swatch)
		line_label(page, PALETTE.LABELS[group], Vector2(x + 19, 1306), 13)
		x += 194.0
	return board


func _diagnostic_range(poses: Array[Dictionary], selected: int) -> SubViewport:
	var variant_label: String = REVIEW_TITLE[clampi(selected, 0, 2) + 1]
	var board := _page(Vector2i(1685, 882), "Diagnostic poses", variant_label + " · ten static checks of the rig's range")
	var page: Control = board.get_node(^"Paper")
	for index: int in range(poses.size()):
		var column := index % 5
		var row := index / 5
		var at := Vector2(20 + column * 333, 111 + row * 367)
		var pose := poses[index]
		line_label(page, _stance_name(pose["snapshot"], index), at, 15, HEADER)
		_tile(page, pose, Rect2(at.x, at.y + 26, 320, 331), 1.55, LIGHT_STAGE, &"artwork")
	return board


func _knees(studies: Array[Dictionary]) -> SubViewport:
	var board := _page(Vector2i(1096, 500), "Knee bend study", "Three static bend targets evaluated at the same scale")
	var page: Control = board.get_node(^"Paper")
	for index: int in range(studies.size()):
		var x := 20 + index * SHEET_STEP
		var pose := studies[index]
		line_label(page, String(pose["snapshot"].get("name", "Knee study")), Vector2(x, 105), 16, HEADER)
		_tile(page, pose, Rect2(x, 135, SHEET_CELL, 344), 1.85, LIGHT_STAGE, &"skeleton")
	return board


func _titles(page: Control) -> void:
	for index: int in range(REVIEW_TITLE.size()):
		line_label(page, REVIEW_TITLE[index], Vector2(20 + index * SHEET_STEP, 91), 17)


func _tile(page: Control, capture: Dictionary, area: Rect2, zoom: float, background: Color,
		mode: StringName, focus := Vector2.ZERO) -> Control:
	var frame := ColorRect.new()
	frame.color = background
	frame.position = area.position
	frame.size = area.size
	frame.clip_contents = true
	page.add_child(frame)
	var origin := Vector2(area.size.x * 0.43, area.size.y - 23.0)
	if mode == &"close_up":
		origin = area.size * 0.5 - focus * zoom
	var image := TextureRect.new()
	image.texture = capture.get("colored", capture["texture"]) if mode == &"layers" else capture["texture"]
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size = Vector2(CAPTURE_SIZE) * (zoom / SAMPLE_SCALE)
	image.position = origin - ORIGIN * (zoom / SAMPLE_SCALE)
	if mode == &"silhouette":
		if _silhouette_material == null:
			var shader := Shader.new()
			shader.code = SILHOUETTE_SHADER
			_silhouette_material = ShaderMaterial.new()
			_silhouette_material.shader = shader
		image.material = _silhouette_material
	frame.add_child(image)
	if mode in [&"skeleton", &"pivots"]:
		var overlay := OVERLAY.new()
		frame.add_child(overlay)
		var render_transform := Transform2D(0.0, Vector2.ONE * zoom, 0.0, origin)
		overlay.update_view(capture["snapshot"], render_transform, area.size, mode)
	elif mode != &"close_up":
		var baseline := ColorRect.new()
		baseline.color = Color("647284") if background == DARK_STAGE else Color("b2a497")
		baseline.position = Vector2(9, origin.y)
		baseline.size = Vector2(area.size.x - 18, 1)
		frame.add_child(baseline)
	return frame


func _point(value: Variant) -> Vector2:
	if value is Array and value.size() == 2:
		return Vector2(float(value[0]), float(value[1]))
	return Vector2.ZERO
