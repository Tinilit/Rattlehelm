extends Polygon2D
## A continuous lower leg with a stable knee cap and a rigid boot.

const GRID_COLUMNS := 12
const GRID_ROWS := 15
const MIN_CLOTH_BEND := 0.67
const MAX_CLOTH_BEND := 0.94
const BEND_RANGE_RADIANS := Vector2(0.30, 1.17)
const CUFF_WIDTH_RESTORE := 0.34
const CUFF_CENTER_PUSH := Vector2(0.070, 0.047)
const CUFF_EDGE_PUSH := Vector2(-0.156, -0.175)

var _knee_px := Vector2.ZERO
var _ankle_px := Vector2.ZERO
var _rest_axis := Vector2.DOWN
var _rest_length := 0.0
var _units_per_px := 0.0
var _columns := PackedFloat32Array()
var _rows := PackedFloat32Array()
var _ankle_offsets := PackedVector2Array()
var _anchor_depths := PackedFloat32Array()
var _art: Dictionary = {}
var _texture_spans: Dictionary[Texture2D, PackedVector2Array] = {}


func register_art(spec: Dictionary, image: Texture2D) -> void:
	var changed_texture := texture != image
	if texture != image:
		texture = image
	if _art == spec:
		if changed_texture:
			_build_faces()
		return
	_art = spec
	_knee_px = spec.pivot_px
	_ankle_px = spec.end_px
	var rest := _ankle_px - _knee_px
	_rest_length = rest.length()
	_rest_axis = rest / _rest_length
	_units_per_px = spec.units_per_px
	_build_grid(spec)


func fit(knee: Vector2, ankle: Vector2, pitch: float) -> void:
	var shin := ankle - knee
	var turn := shin.angle() - _rest_axis.angle()
	var shin_scale := shin.length() / _rest_length
	var shin_bind := Transform2D(turn, Vector2.ONE * shin_scale, 0.0, ankle)
	var boot_bind := Transform2D(pitch, Vector2.ONE * _units_per_px, 0.0, ankle)
	var arc := angle_difference(turn, pitch)
	# Wide bends need more cloth above the cuff, while the rigid boot edge stays put.
	var bend := smoothstep(BEND_RANGE_RADIANS.x, BEND_RANGE_RADIANS.y, absf(arc))
	var flex_start := -_rest_length * lerpf(MIN_CLOTH_BEND, MAX_CLOTH_BEND, bend)
	var cuff_travel := sin(arc) * _rest_length * _units_per_px
	var cuff_center := CUFF_CENTER_PUSH.rotated(turn) * cuff_travel
	var cuff_edge := CUFF_EDGE_PUSH.rotated(turn) * cuff_travel
	var lateral_per_span := _rest_axis.rotated(-PI * 0.5) / _rest_length
	var edge_x := cuff_edge * lateral_per_span.x
	var edge_y := cuff_edge * lateral_per_span.y
	var vertices := PackedVector2Array()
	vertices.resize(_ankle_offsets.size())
	var strip := shin_bind
	var previous_depth := -INF
	for index in _ankle_offsets.size():
		var depth := _anchor_depths[index]
		if depth != previous_depth:
			previous_depth = depth
			if depth <= flex_start:
				strip = shin_bind
			elif depth >= 0.0:
				strip = boot_bind
			else:
				var t := inverse_lerp(flex_start, 0.0, depth)
				var weight := _flex_weight(t)
				var across := shin_bind.x.lerp(boot_bind.x, weight)
				var along := shin_bind.y.lerp(boot_bind.y, weight)
				# Restore part of the width lost when the two rotated binds cancel each other.
				var expected_scale := lerpf(shin_scale, _units_per_px, weight)
				var lost_width := expected_scale / maxf(across.length(), expected_scale * 0.5)
				var retained_scale := lerpf(1.0, lost_width, CUFF_WIDTH_RESTORE)
				# Move the cuff toward the outside bend with zero offset at both rigid binds.
				var edge_fade := sin(t * PI)
				edge_fade *= edge_fade
				strip = Transform2D(across * retained_scale + edge_x * edge_fade,
					along * retained_scale + edge_y * edge_fade, ankle + cuff_center * edge_fade)
		vertices[index] = strip * _ankle_offsets[index]
	polygon = vertices

func painted_point(pixel: Vector2) -> Vector2:
	# Read the same triangular interpolation as the renderer, including the flex zone.
	var column := clampi(_columns.bsearch(pixel.x, false) - 1, 0, _columns.size() - 2)
	var row := clampi(_rows.bsearch(pixel.y, false) - 1, 0, _rows.size() - 2)
	var weight_x := inverse_lerp(_columns[column], _columns[column + 1], pixel.x)
	var weight_y := inverse_lerp(_rows[row], _rows[row + 1], pixel.y)
	var upper_left := row * _columns.size() + column
	var lower_left := upper_left + _columns.size()
	var vertices := polygon
	var origin := vertices[upper_left]
	var diagonal := vertices[lower_left + 1] - origin
	var point: Vector2
	if weight_x >= weight_y:
		point = origin + (vertices[upper_left + 1] - origin) * (weight_x - weight_y) + diagonal * weight_y
	else:
		point = origin + (vertices[lower_left] - origin) * (weight_y - weight_x) + diagonal * weight_x
	return transform * point


func painted_bounds() -> Rect2:
	var vertices := polygon
	var bounds := Rect2(transform * vertices[0], Vector2.ZERO)
	for point in vertices:
		bounds = bounds.expand(transform * point)
	return bounds


func _build_grid(spec: Dictionary) -> void:
	var size := texture.get_size()
	var markers := [spec.pivot_px, spec.end_px, spec.heel_px, spec.toe_px, spec.sole_px]
	var columns: Array[float] = []
	var rows: Array[float] = []
	for point: Vector2 in markers:
		columns.append(point.x)
		rows.append(point.y)
	for span: float in [MIN_CLOTH_BEND, MAX_CLOTH_BEND]:
		rows.append(clampf(_ankle_px.y - span * _rest_length * _rest_axis.y, 0.0, size.y))
	_columns = _grid_axis(size.x, GRID_COLUMNS, columns)
	_rows = _grid_axis(size.y, GRID_ROWS, rows)
	var points := PackedVector2Array()
	_ankle_offsets.clear()
	_anchor_depths.clear()
	for y: float in _rows:
		for x: float in _columns:
			var pixel := Vector2(x, y)
			points.append(pixel)
			var offset := pixel - _ankle_px
			_ankle_offsets.append(offset)
			_anchor_depths.append(offset.dot(_rest_axis))
	uv = points
	polygon = points
	_build_faces()


func _build_faces() -> void:
	if not _texture_spans.has(texture):
		_texture_spans[texture] = _opaque_row_spans(texture.get_image())
	var spans := _texture_spans[texture]
	var faces: Array[PackedInt32Array] = []
	var stride := _columns.size()
	for row in _rows.size() - 1:
		for column in stride - 1:
			var corner := row * stride + column
			var upper := Vector2(_columns[column], _rows[row])
			var lower := Vector2(_columns[column + 1], _rows[row + 1])
			if _covers_paint(spans, upper, lower, true):
				faces.append(PackedInt32Array([corner, corner + 1, corner + stride + 1]))
			if _covers_paint(spans, upper, lower, false):
				faces.append(PackedInt32Array([corner, corner + stride + 1, corner + stride]))
	polygons = faces


func _opaque_row_spans(image: Image) -> PackedVector2Array:
	var spans := PackedVector2Array()
	if image == null or (image.is_compressed() and image.decompress() != OK):
		return spans
	image.convert(Image.FORMAT_RGBA8)
	var pixels := image.get_data()
	var width := image.get_width()
	spans.resize(image.get_height())
	for row in spans.size():
		var offset := row * width * 4 + 3
		var left := 0
		var right := width - 1
		while left <= right and pixels[offset + left * 4] == 0:
			left += 1
		while left < right and pixels[offset + right * 4] == 0:
			right -= 1
		spans[row] = Vector2(left, right)
	return spans


func _covers_paint(spans: PackedVector2Array, upper: Vector2, lower: Vector2, right_half: bool) -> bool:
	if spans.is_empty():
		return true
	# Retain one transparent texel around the paint for linear texture filtering.
	for row in range(maxi(floori(upper.y) - 1, 0), mini(ceili(lower.y) + 2, spans.size())):
		var span := spans[row]
		if span.x > span.y:
			continue
		var weight := clampf(inverse_lerp(upper.y, lower.y, float(row)), 0.0, 1.0)
		var diagonal := lerpf(upper.x, lower.x, weight)
		var left := diagonal if right_half else upper.x
		var right := lower.x if right_half else diagonal
		if span.x <= right + 1.0 and span.y >= left - 1.0:
			return true
	return false


func _flex_weight(t: float) -> float:
	# Rounded ends keep the middle of the transition from bending too sharply.
	const RAMP := 0.07
	if t < RAMP:
		return t * t / (2.0 * RAMP * (1.0 - RAMP))
	if t > 1.0 - RAMP:
		var tail := 1.0 - t
		return 1.0 - tail * tail / (2.0 * RAMP * (1.0 - RAMP))
	return (t - RAMP * 0.5) / (1.0 - RAMP)


func _grid_axis(length: float, divisions: int, anchors: Array[float]) -> PackedFloat32Array:
	for step in divisions + 1:
		anchors.append(length * float(step) / float(divisions))
	anchors.sort()
	var unique := PackedFloat32Array()
	for point: float in anchors:
		if unique.is_empty() or not is_equal_approx(unique[-1], point):
			unique.append(point)
	return unique
