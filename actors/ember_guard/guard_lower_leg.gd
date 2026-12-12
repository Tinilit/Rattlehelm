extends Polygon2D
## A single lower leg painting follows the knee and eases into the grounded boot.

const GRID_COLUMNS := 12
const GRID_ROWS := 15

var _knee_px := Vector2.ZERO
var _ankle_px := Vector2.ZERO
var _rest_axis := Vector2.DOWN
var _rest_length := 0.0
var _units_per_px := 0.0
var _flex_start := 0.0
var _flex_end := 0.0
var _columns := PackedFloat32Array()
var _rows := PackedFloat32Array()
var _weights := PackedFloat32Array()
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
	_flex_start = -_rest_length * 0.89
	_flex_end = _rest_length * 0.20
	for point: Vector2 in spec.sole_outline_px:
		_flex_end = minf(_flex_end, (point - _ankle_px).dot(_rest_axis))
	_build_grid(spec)


func fit(knee: Vector2, ankle: Vector2, pitch: float) -> void:
	var shin := ankle - knee
	var turn := shin.angle() - _rest_axis.angle()
	var shin_scale := shin.length() / _rest_length
	var knee_bind := Transform2D(turn, Vector2.ONE * shin_scale, 0.0, knee)
	var ankle_bind := Transform2D(pitch, Vector2.ONE * _units_per_px, 0.0, ankle)
	var source := uv
	var vertices := PackedVector2Array()
	vertices.resize(source.size())
	for index in source.size():
		var pixel := source[index]
		var cloth := knee_bind * (pixel - _knee_px)
		var boot := ankle_bind * (pixel - _ankle_px)
		vertices[index] = cloth.lerp(boot, _weights[index])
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
	for offset: float in [_flex_start, _flex_end]:
		rows.append(clampf(_ankle_px.y + offset * _rest_axis.y, 0.0, size.y))
	_columns = _grid_axis(size.x, GRID_COLUMNS, columns)
	_rows = _grid_axis(size.y, GRID_ROWS, rows)
	var points := PackedVector2Array()
	_weights.clear()
	for y: float in _rows:
		for x: float in _columns:
			var pixel := Vector2(x, y)
			points.append(pixel)
			_weights.append(_flex_weight((pixel - _ankle_px).dot(_rest_axis)))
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


func _flex_weight(depth: float) -> float:
	var t := clampf(inverse_lerp(_flex_start, _flex_end, depth), 0.0, 1.0)
	# Rounded ends keep the middle of the transition from bending too sharply.
	const RAMP := 0.14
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
