extends "res://actors/ember_guard/review/review_boards.gd"

const OVERLAY := preload("res://actors/ember_guard/review/pose_overlay.gd")
const POLISH := preload("res://actors/ember_guard/review/polish_boards.gd")
const STAGE := Color("293340")
const LIGHT_STAGE := Color("ede5d8")
const CAPTURE_COLUMNS := {
	"walk-contacts": ["walk-near", "walk-pass-far", "walk-far", "walk-pass-near"],
	"run-contacts": ["run-near", "run-flight-first", "run-far", "run-flight-second"],
	"thrust-contacts": ["thrust-anticipation", "thrust-strike", "thrust-follow"],
	"idle-and-back": ["idle-high", "idle-low", "on-back"],
}
const CAPTURE_TITLES := {
	"walk-contacts": "Walk · contact and passing",
	"run-contacts": "Run · contact and flight",
	"thrust-contacts": "Thrust · planted support",
	"idle-and-back": "Idle range and back-down pose",
}

var _size: Vector2i
var _origin: Vector2
var _sample_scale: float
var _silhouette: ShaderMaterial


func save_review_set(before_dir: String, after_dir: String, output: String) -> Error:
	var before := _read(before_dir)
	var after := _read(after_dir)
	if before.is_empty() or after.is_empty() or before.size != after.size or before.origin != after.origin or before.scale != after.scale:
		push_error("Before and after captures must have the same native camera and sampling scale.")
		return ERR_INVALID_DATA
	_size = before.size
	_origin = before.origin
	_sample_scale = before.scale
	var error := DirAccess.make_dir_recursive_absolute(output)
	if error != OK:
		return error
	var sources: Array[Dictionary] = [before, after]
	error = await _save(_stance(sources), output.path_join("stance-comparison.png"))
	if error != OK:
		return error
	error = await _save(_details(sources), output.path_join("lower-leg-details.png"))
	if error != OK:
		return error
	for name: String in CAPTURE_COLUMNS:
		var cases: Array = CAPTURE_COLUMNS[name]
		error = await _save(_motion(CAPTURE_TITLES[name], sources, cases), output.path_join(name + ".png"))
		if error != OK:
			return error
	return DirAccess.copy_absolute(after_dir.path_join("training-yard.png"), output.path_join("training-yard.png"))


func _read(directory: String) -> Dictionary:
	var source := FileAccess.open(directory.path_join("cases.dat"), FileAccess.READ)
	if source == null:
		return {}
	var stored: Variant = source.get_var()
	if not stored is Dictionary:
		return {}
	var data: Dictionary = stored
	for id: String in data.frames:
		var image := _read_texture(directory, id, data.size)
		if image == null:
			return {}
		data.frames[id]["texture"] = image
		if id in ["guard", "run-flight-first"]:
			for side: String in ["near", "far"]:
				var leg := _read_texture(directory, "%s-%s" % [id, side], data.size)
				if leg == null:
					return {}
				data.frames[id][side] = leg
	return data


func _read_texture(directory: String, id: String, expected: Vector2i) -> Texture2D:
	var image := Image.load_from_file(directory.path_join(id + ".png"))
	return ImageTexture.create_from_image(image) if image != null and image.get_size() == expected else null


func _stance(sources: Array[Dictionary]) -> SubViewport:
	var board := _page(Vector2i(1128, 911), "Ember Guard · Combat stance",
		"Same native camera and floor · separated shin and boot at ee7a2d0 compared with integrated lower leg")
	var paper: Control = board.get_node(^"Paper")
	line_label(paper, "Artwork · 2×", Vector2(20, 122), 15, HEADER)
	line_label(paper, "Flat silhouettes · 2×", Vector2(20, 516), 15, HEADER)
	for column: int in range(sources.size()):
		var x := 20 + column * 551
		line_label(paper, "Before · ee7a2d0" if column == 0 else "After · integrated lower legs", Vector2(x, 94), 18)
		var case: Dictionary = sources[column].frames.guard
		_tile(paper, case, Rect2(x, 148, 537, 352), 2.0, &"artwork")
		_tile(paper, case, Rect2(x, 543, 537, 352), 2.0, &"silhouette")
	return board


func _details(sources: Array[Dictionary]) -> SubViewport:
	var board := _page(Vector2i(1463, 842), "Lower legs · 4× native close-ups",
		"Isolated paint from each real rig · both columns in each pair retain the baseline camera")
	var paper: Control = board.get_node(^"Paper")
	var ids := ["guard", "run-flight-first"]
	var titles := ["Near · before", "Near · after", "Far · before", "Far · after"]
	for column: int in range(titles.size()):
		line_label(paper, titles[column], Vector2(20 + column * 359, 96), 18)
	for row: int in range(ids.size()):
		var id: String = ids[row]
		var base: Dictionary = sources[0].frames[id]
		var y := 132 + row * 350
		line_label(paper, _case_label(base), Vector2(20, y), 16, HEADER)
		for column: int in range(titles.size()):
			var side := "near" if column < 2 else "far"
			var captured: Dictionary = sources[column % 2].frames[id]
			var image := {"texture": captured[side], "pose": captured.pose}
			var focus := _leg_focus(base.pose, side)
			_tile(paper, image, Rect2(20 + column * 359, y + 27, 346, 307), 4.0, &"detail", focus)
	return board


func _motion(title: String, sources: Array[Dictionary], ids: Array) -> SubViewport:
	var board := _page(Vector2i(1463, 1131), title,
		"Matched native cases · 1.55× artwork · before ee7a2d0 and after · actual heel, toe, sole and floor projection")
	var paper: Control = board.get_node(^"Paper")
	var spacing := 359.0 if ids.size() == 4 else 478.0
	var width := spacing - 13.0
	var row_y := [155, 476, 798]
	var labels := ["Before · separate art", "After · integrated art", "After · skeleton and support"]
	for row: int in range(labels.size()):
		line_label(paper, labels[row], Vector2(20, row_y[row] - 24), 16, HEADER)
	for column: int in range(ids.size()):
		var id: String = ids[column]
		var x := 20.0 + spacing * column
		var before: Dictionary = sources[0].frames[id]
		var after: Dictionary = sources[1].frames[id]
		line_label(paper, _case_label(before), Vector2(x, 96), 17)
		_tile(paper, before, Rect2(x, row_y[0], width, 286), 1.55, &"artwork")
		_tile(paper, after, Rect2(x, row_y[1], width, 286), 1.55, &"artwork")
		_tile(paper, after, Rect2(x, row_y[2], width, 286), 1.55, &"leg_support")
	line_label(paper, "Coral  near leg     Blue  far leg     Circle  heel     Triangle  toe     Diamond  outsole support     Tick  floor projection",
		Vector2(20, 1097), 14, SUBDUED)
	return board


func _tile(paper: Control, record: Dictionary, area: Rect2, zoom: float, mode: StringName,
		focus := Vector2.ZERO) -> void:
	var frame := ColorRect.new()
	frame.color = LIGHT_STAGE if mode in [&"silhouette", &"detail"] else STAGE
	frame.position = area.position
	frame.size = area.size
	frame.clip_contents = true
	paper.add_child(frame)
	var anchor := Vector2(area.size.x * 0.47, area.size.y - 19.0)
	if mode == &"detail":
		anchor = area.size * 0.5 - focus * zoom
	var image := TextureRect.new()
	image.texture = record.texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size = Vector2(_size) * zoom / _sample_scale
	image.position = anchor - _origin * zoom / _sample_scale
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if mode == &"silhouette":
		if _silhouette == null:
			var shader := Shader.new()
			shader.code = POLISH.SILHOUETTE_SHADER
			_silhouette = ShaderMaterial.new()
			_silhouette.shader = shader
		image.material = _silhouette
	frame.add_child(image)
	if mode == &"leg_support":
		var overlay := OVERLAY.new()
		frame.add_child(overlay)
		var projection := Transform2D(0.0, Vector2.ONE * zoom, 0.0, anchor)
		overlay.update_view(record.pose, projection, area.size, mode)
	elif mode != &"detail":
		var line := ColorRect.new()
		line.color = Color("928779") if mode == &"silhouette" else Color("687688")
		line.position = Vector2(8.0, anchor.y)
		line.size = Vector2(area.size.x - 16.0, 1.0)
		frame.add_child(line)


func _leg_focus(pose: Dictionary, side: String) -> Vector2:
	var knee: Vector2 = pose["joints"][StringName("%s_shin" % side)]
	for contact: Dictionary in pose["contacts"]:
		if contact.side == StringName(side):
			var sole: Vector2 = contact.get("support_point", contact.point)
			return knee.lerp(sole, 0.55)
	return knee + Vector2(0, 14)


func _case_label(record: Dictionary) -> String:
	var motion: Dictionary = record.motion
	if motion.get("state") in [&"walk", &"run"]:
		return "%s · %d%% cycle" % [record.label, roundi(float(motion.phase) * 100.0)]
	if motion.get("state") == &"attack":
		return "%s · %d ms" % [record.label, roundi(float(motion.time) * 1000.0)]
	return record.label
