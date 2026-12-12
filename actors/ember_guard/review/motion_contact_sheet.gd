extends "res://actors/ember_guard/review/review_boards.gd"

const OVERLAY := preload("res://actors/ember_guard/review/pose_overlay.gd")
const STAGE := Color("293340")
const PANEL := Color("f2e8db")
const ACTIVE := Color("b85938")
const BASE_PATH := Color("417477")
const TIP_PATH := Color("61649c")
const COLUMNS := ["Anticipation", "Strike", "Follow-through", "Recovery"]
const ART_CENTER := Vector2(360, 208)
const LAB_SIZE := Vector2(768, 432)


func save_attack(name: String, samples: Array[Dictionary], live_blades: Array[Dictionary], directory: String) -> Error:
	var active := _active_samples(samples)
	if active.is_empty():
		return ERR_INVALID_DATA
	var title := name.replace("-", " ").capitalize()
	var board := _page(Vector2i(1480, 1115), "%s · attack review" % title,
		"Native art and joints at measured times · near-hand sword · 60 Hz capture steps")
	var paper: Control = board.get_node(^"Paper")
	var follow := mini(active.back() + 4, samples.size() - 1)
	var key_indices := [maxi(active.front() - 1, 0), active[active.size() / 2], follow,
		mini(follow + maxi(1, (samples.size() - follow) * 3 / 4), samples.size() - 1)]
	var row_titles := ["Artwork", "Skeleton and floor support", "Equipped grip · isolated layers at 3.6×"]
	var row_y := [126, 375, 622]
	for row: int in range(row_titles.size()):
		line_label(paper, row_titles[row], Vector2(20, row_y[row]), 16, HEADER)
	for column: int in range(key_indices.size()):
		var sample := samples[key_indices[column]]
		var x := 20 + 362 * column
		line_label(paper, "%s · %d ms" % [COLUMNS[column], roundi(sample.time * 1000.0)], Vector2(x, 96), 18)
		_frame(paper, Rect2(x, 153, 348, 209), sample, ART_CENTER, 0.63, false)
		_frame(paper, Rect2(x, 401, 348, 208), sample, ART_CENTER, 0.63, true)
		var pose: Dictionary = sample.pose
		var hands: Dictionary = pose.get("hands", {})
		var hand: Dictionary = hands.get(sample.side, {})
		var grip: Vector2 = hand.get("grip", Vector2.ZERO)
		var wrist: Vector2 = hand.get("wrist", grip)
		var transform: Transform2D = sample.transform
		_grip_frame(paper, Rect2(x, 648, 348, 141), sample.grip_paint, transform * wrist.lerp(grip, 0.58))
	line_label(paper, "Weapon trajectory", Vector2(20, 806), 18, HEADER)
	line_label(paper, "Active hitbox window", Vector2(810, 806), 18, HEADER)
	_plot(paper, Rect2(20, 834, 769, 259), samples, live_blades)
	_timeline(paper, Rect2(810, 834, 650, 259), samples, live_blades)
	return await _save(board, directory.path_join(name + "-contact.png"))


func _frame(paper: Control, area: Rect2, sample: Dictionary, center: Vector2, zoom: float, skeleton: bool) -> void:
	var panel := _stage(paper, area)
	var image := TextureRect.new()
	image.texture = sample.texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size = LAB_SIZE * zoom
	image.position = area.size * 0.5 - center * zoom
	panel.add_child(image)
	if skeleton:
		var overlay := OVERLAY.new()
		panel.add_child(overlay)
		var projection := Transform2D(0.0, Vector2.ONE * zoom, 0.0, image.position)
		overlay.update_view(sample.pose, projection * sample.transform, area.size, &"skeleton")


func _grip_frame(paper: Control, area: Rect2, paint: Array[Dictionary], center: Vector2) -> void:
	var panel := _stage(paper, area)
	var zoom := 2.25
	var projection := Transform2D(0.0, Vector2.ONE * zoom, 0.0, area.size * 0.5 - center * zoom)
	for layer: Dictionary in paint:
		var sprite := Sprite2D.new()
		sprite.texture = layer.texture
		sprite.offset = layer.offset
		sprite.centered = layer.centered
		sprite.flip_h = layer.flip_h
		sprite.flip_v = layer.flip_v
		sprite.self_modulate = layer.modulate
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.transform = projection * layer.transform
		panel.add_child(sprite)


func _stage(paper: Control, area: Rect2) -> ColorRect:
	var panel := ColorRect.new()
	panel.position = area.position
	panel.size = area.size
	panel.color = STAGE
	panel.clip_contents = true
	paper.add_child(panel)
	return panel


func _plot(paper: Control, area: Rect2, samples: Array[Dictionary], live_blades: Array[Dictionary]) -> void:
	var frame := ColorRect.new()
	frame.position = area.position
	frame.size = area.size
	frame.color = PANEL
	paper.add_child(frame)
	var drawing := BladeTrace.new()
	drawing.position = Vector2(13, 13)
	drawing.plot_size = Vector2(490, area.size.y - 26)
	drawing.samples = samples
	drawing.live_blades = live_blades
	frame.add_child(drawing)
	var keys := ["Blade base path", "Blade tip path", "Active sampled segment"]
	var colors := [BASE_PATH, TIP_PATH, ACTIVE]
	for index: int in range(keys.size()):
		var key := ColorRect.new()
		key.position = Vector2(526, 65 + index * 31)
		key.size = Vector2(22, 3)
		key.color = colors[index]
		frame.add_child(key)
		line_label(frame, keys[index], key.position + Vector2(29, -10), 15)


func _timeline(paper: Control, area: Rect2, samples: Array[Dictionary], live_blades: Array[Dictionary]) -> void:
	var frame := ColorRect.new()
	frame.position = area.position
	frame.size = area.size
	frame.color = PANEL
	paper.add_child(frame)
	var first: Dictionary = samples.front()
	var last: Dictionary = samples.back()
	var profile: Dictionary = first.profile
	var observed := Vector2(live_blades.front().time, live_blades.back().time)
	var window: Vector2 = profile.get("active", observed)
	var duration: float = maxf(float(profile.get("duration", last.time + 1.0 / 60.0)), window.y)
	line_label(frame, "Authored active interval  %d–%d ms" % [roundi(window.x * 1000), roundi(window.y * 1000)],
		Vector2(21, 15), 17)
	line_label(frame, "Live blade events  %d–%d ms · %d samples" % [roundi(observed.x * 1000), roundi(observed.y * 1000), live_blades.size()],
		Vector2(21, 43), 15, SUBDUED)
	var width := area.size.x - 44.0
	var strip := ColorRect.new()
	strip.position = Vector2(22, 104)
	strip.size = Vector2(width, 29)
	strip.color = Color("d6c9b8")
	frame.add_child(strip)
	var danger := ColorRect.new()
	danger.position.x = window.x / duration * width
	danger.size = Vector2((window.y - window.x) / duration * width, strip.size.y)
	danger.color = ACTIVE
	strip.add_child(danger)
	for blade: Dictionary in live_blades:
		var mark := ColorRect.new()
		mark.position = Vector2(22.0 + blade.time / duration * width, 137)
		mark.size = Vector2(2, 17)
		mark.color = ACTIVE
		frame.add_child(mark)
	line_label(frame, "0 ms", Vector2(22, 163), 14, SUBDUED)
	line_label(frame, "%d ms" % roundi(duration * 1000), Vector2(width - 30, 163), 14, SUBDUED)
	line_label(frame, "The strokes below the interval mark live blade samples.", Vector2(22, 213), 15)


func _active_samples(samples: Array[Dictionary]) -> Array[int]:
	var indices: Array[int] = []
	for index: int in range(samples.size()):
		if samples[index].active:
			indices.append(index)
	return indices


class BladeTrace extends Node2D:
	var samples: Array[Dictionary] = []
	var live_blades: Array[Dictionary] = []
	var plot_size := Vector2.ZERO

	func _draw() -> void:
		var points := PackedVector2Array()
		for sample: Dictionary in samples:
			points.append_array(sample.segment)
		for blade: Dictionary in live_blades:
			points.append_array(blade.segment)
		if points.is_empty():
			return
		var bounds := Rect2(points[0], Vector2.ZERO)
		for point: Vector2 in points:
			bounds = bounds.expand(point)
		var margin := Vector2(13, 13)
		var fit := minf((plot_size.x - margin.x * 2) / maxf(bounds.size.x, 1),
			(plot_size.y - margin.y * 2) / maxf(bounds.size.y, 1))
		var offset := (plot_size - bounds.size * fit) * 0.5 - bounds.position * fit
		var base_path := PackedVector2Array()
		var tip_path := PackedVector2Array()
		for sample: Dictionary in samples:
			var segment: PackedVector2Array = sample.segment
			if segment.size() < 2:
				continue
			var base := offset + segment[0] * fit
			var tip := offset + segment[1] * fit
			base_path.append(base)
			tip_path.append(tip)
		for blade: Dictionary in live_blades:
			var segment: PackedVector2Array = blade.segment
			draw_line(offset + segment[0] * fit, offset + segment[1] * fit, Color(ACTIVE, 0.55), 2.2, true)
		if base_path.size() > 1:
			draw_polyline(base_path, BASE_PATH, 2.5, true)
			draw_polyline(tip_path, TIP_PATH, 2.5, true)
