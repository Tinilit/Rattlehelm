extends MeshInstance2D
## A continuous lower leg with a stable knee cap and a rigid boot.

const GRID_COLUMNS := 12
const GRID_ROWS := 15
const MIN_CLOTH_BEND := 0.67
const MAX_CLOTH_BEND := 0.94
const BEND_RANGE_RADIANS := Vector2(0.30, 1.17)
const CUFF_WIDTH_RESTORE := 0.34
const CUFF_CENTER_PUSH := Vector2(0.070, 0.047)
const CUFF_EDGE_PUSH := Vector2(-0.156, -0.175)

# All legwear kits share the union of their paint on each registered canvas.
# Each pair is a half-open range of triangles in a row, counted from the
# left (lower-left triangle first). Baked from the nontransparent scanline
# spans plus a one-texel filtering margin. Keep these in sync with the grid.
const PAINTED_ROWS := {
	Vector2(628, 853): [ # Near
		[0, 26], [0, 26], [0, 26], [0, 26], [0, 26], [1, 26], [0, 24],
		[0, 24], [0, 25], [0, 26], [0, 25], [0, 27], [0, 32],
	],
	Vector2(645, 845): [ # Far
		[0, 22], [0, 22], [0, 23], [0, 24], [0, 24], [0, 24], [0, 22],
		[0, 22], [0, 20], [0, 20], [0, 21], [0, 21], [0, 32],
	],
	Vector2(638, 853): [ # Near, profile
		[0, 26], [0, 26], [0, 26], [0, 26], [0, 26], [0, 26], [0, 24],
		[0, 24], [0, 25], [0, 26], [0, 24], [0, 24], [0, 32],
	],
}


class Grid:
	var columns := PackedFloat32Array()
	var rows := PackedFloat32Array()
	var points := PackedVector2Array()
	var strips: Array[PackedVector2Array] = []
	var depths := PackedFloat32Array()
	var faces: Array[PackedInt32Array] = []
	var indices := PackedInt32Array()
	var normalized_uv := PackedVector2Array()


# Cache only immutable registration data. Posed vertices belong to each leg.
static var _grids: Dictionary[Texture2D, Grid] = {}
static var _uncropped_grids: Dictionary[Texture2D, Grid] = {}

var polygon := PackedVector2Array()
var uv: PackedVector2Array:
	get: return _grid.points
var polygons: Array[PackedInt32Array]:
	get: return _grid.faces
var indices: PackedInt32Array:
	get: return _grid.indices
var normalized_uv: PackedVector2Array:
	get: return _grid.normalized_uv

var _surface := ArrayMesh.new()
var _grid: Grid
var _knee_px := Vector2.ZERO
var _ankle_px := Vector2.ZERO
var _rest_axis := Vector2.DOWN
var _level_cuff := true
var _rest_length := 0.0
var _units_per_px := 0.0
var _art: Dictionary = {}
var _last_knee := Vector2.INF
var _last_ankle := Vector2.INF
var _last_pitch := INF
var _boot_bind := Transform2D.IDENTITY
var _boot: Sprite2D


func register_art(spec: Dictionary, image: Texture2D, kit_silhouette := true) -> void:
	if texture != image:
		texture = image
	# Undead have a separate boot on the existing ankle joint. The upper
	# cuff follows the mesh, while this shoe stays rigid through a drag.
	if spec.has(&"boot"):
		if not _boot:
			_boot = Sprite2D.new()
			_boot.use_parent_material = true
			add_child(_boot)
		_boot.texture = spec.boot
		_boot.offset = Vector2(0.17, 0) * _boot.texture.get_size()
		_boot.show()
	elif _boot:
		_boot.hide()
	# A custom boot may paint outside the equipment kits' baked spans.
	# It still binds to exactly the same grid of knee, ankle and sole points.
	var grids := _grids if kit_silhouette else _uncropped_grids
	if _art == spec and _grid == grids.get(spec.texture):
		return
	var previous_pitch := _last_pitch if _art == spec else INF
	_art = spec
	_knee_px = spec.pivot_px
	_ankle_px = spec.end_px
	var rest := _ankle_px - _knee_px
	_rest_length = rest.length()
	_rest_axis = rest / _rest_length
	_level_cuff = _rest_axis == Vector2.DOWN or spec.get(&"level_cuff", false)
	_units_per_px = spec.units_per_px
	# The registration texture identifies the view, independently of gear.
	if not grids.has(spec.texture):
		grids[spec.texture] = _build_grid(spec, kit_silhouette)
	_grid = grids[spec.texture]
	_surface.clear_surfaces()
	_last_pitch = INF
	if previous_pitch != INF:
		fit(_last_knee, _last_ankle, previous_pitch)


func fit(knee: Vector2, ankle: Vector2, pitch: float) -> void:
	if pitch == _last_pitch and knee == _last_knee and ankle == _last_ankle:
		return
	_last_knee = knee
	_last_ankle = ankle
	_last_pitch = pitch
	var shin := ankle - knee
	var turn := shin.angle() - _rest_axis.angle()
	var shin_scale := shin.length() / _rest_length
	var shin_bind := Transform2D(turn, Vector2.ONE * shin_scale, 0.0, ankle)
	var boot_bind := Transform2D(pitch, Vector2.ONE * _units_per_px, 0.0, ankle)
	_boot_bind = boot_bind
	if _boot and _boot.visible:
		_boot.transform = Transform2D(pitch, _art.boot_size / _boot.texture.get_size(), 0.0, ankle)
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
	# Each row of the registered leg is one affine strip. Transform the
	# packed span in native code instead of visiting every vertex here.
	var strips := _grid.strips
	var depths := _grid.depths
	for index in strips.size():
		var depth := depths[index]
		var strip: Transform2D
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
		vertices.append_array(strip * strips[index])
	polygon = vertices
	if _surface.get_surface_count() == 0:
		# Only a change of grid needs new UVs and indices. Streaming the
		# vertex buffer alone also avoids WebGL rebinding an index buffer
		# as an array buffer during a Polygon2D redraw.
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_TEX_UV] = normalized_uv
		arrays[Mesh.ARRAY_INDEX] = indices
		_surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_FLAG_USE_2D_VERTICES | Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
		# Culling must cover the full stride and raised boots in actor space.
		_surface.custom_aabb = AABB(Vector3(-192, -192, -1), Vector3(384, 384, 2))
		mesh = _surface
	else:
		_surface.surface_update_vertex_region(0, 0, vertices.to_byte_array())


func painted_point(pixel: Vector2) -> Vector2:
	# The entire boot uses one affine transform. No triangle search is
	# needed for the heel, toe and every sample of the support outline.
	if _last_pitch != INF and _level_cuff and pixel.y >= _ankle_px.y:
		return transform * (_boot_bind * (pixel - _ankle_px))
	var columns := _grid.columns
	var rows := _grid.rows
	var column := clampi(columns.bsearch(pixel.x, false) - 1, 0, columns.size() - 2)
	var row := clampi(rows.bsearch(pixel.y, false) - 1, 0, rows.size() - 2)
	var weight_x := inverse_lerp(columns[column], columns[column + 1], pixel.x)
	var weight_y := inverse_lerp(rows[row], rows[row + 1], pixel.y)
	var upper_left := row * columns.size() + column
	var lower_left := upper_left + columns.size()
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
	if _boot and _boot.visible:
		bounds = bounds.merge(transform * (_boot.transform * _boot.get_rect()))
	return bounds


func _build_grid(spec: Dictionary, kit_silhouette: bool) -> Grid:
	var grid := Grid.new()
	var size := texture.get_size()
	var columns: Array[float] = []
	var rows: Array[float] = []
	for point: Vector2 in [spec.pivot_px, spec.end_px, spec.heel_px, spec.toe_px, spec.sole_px]:
		columns.append(clampf(point.x, 0, size.x))
		rows.append(clampf(point.y, 0, size.y))
	for span: float in [MIN_CLOTH_BEND, MAX_CLOTH_BEND]:
		rows.append(clampf(_ankle_px.y - span * _rest_length * _rest_axis.y, 0.0, size.y))
	if spec.has(&"shaft_right_px"):
		columns.append(spec.shaft_right_px)
	grid.columns = _grid_axis(size.x, GRID_COLUMNS, columns)
	# A boot drawn flat below a tilted shin still bends in horizontal strips.
	# Keep the rigid foot intact and batch the entire row in one transform.
	var upper := _ankle_px.y - MAX_CLOTH_BEND * _rest_length * _rest_axis.y
	var shaft_width: float = spec.get(&"shaft_width", 1.0)
	if shaft_width != 1.0:
		# Short cuffs need their own row at the knee, above the flexing leather.
		upper = _knee_px.y
	for y: float in _grid_axis(size.y, GRID_ROWS, rows):
		# Preserve every flex row. Within the rigid cap and boot all
		# intermediate rows interpolate exactly from the two boundary rows.
		if _level_cuff and y > 0 and y < size.y and (y < upper or y > _ankle_px.y):
			continue
		grid.rows.append(y)
		# Fit the calf around its own shin axis, keeping the rigid foot at
		# the original scale. This is baked once into the registered strips.
		var axis_x := 0.0
		var extra_width := 0.0
		if shaft_width != 1.0 and y < _ankle_px.y:
			var height := _ankle_px.y - y
			axis_x = -height * _rest_axis.x / _rest_axis.y
			extra_width = (shaft_width - 1.0) * smoothstep(0.0, _rest_length * 0.42, height)
		for x: float in grid.columns:
			var point := Vector2(x, y)
			var offset := point - _ankle_px
			offset.x += (offset.x - axis_x) * extra_width
			grid.points.append(point)
			grid.normalized_uv.append(point / size)
			var depth := offset.y / _rest_axis.y if _level_cuff else offset.dot(_rest_axis)
			if grid.depths.is_empty() or grid.depths[-1] != depth:
				grid.depths.append(depth)
				grid.strips.append(PackedVector2Array())
			grid.strips[-1].append(offset)

	var bands: Array = PAINTED_ROWS.get(size, [])
	var stride := grid.columns.size()
	var cropped := kit_silhouette and stride == 17 and bands.size() == grid.rows.size() - 1
	# When the knee bends, empty triangles beyond the cuff can collapse
	# into thin strips and pick up distant paint from coarse mip levels.
	var shaft_end := 2 * grid.columns.bsearch(spec.get(&"shaft_right_px", size.x))
	for row in grid.rows.size() - 1:
		var start: int = bands[row][0] if cropped else 0
		var end: int = bands[row][1] if cropped else 2 * (stride - 1)
		if grid.rows[row + 1] <= _ankle_px.y:
			end = mini(end, shaft_end)
		for column in stride - 1:
			var corner := row * stride + column
			if column * 2 + 1 >= start and column * 2 + 1 < end:
				grid.faces.append(PackedInt32Array([corner, corner + 1, corner + stride + 1]))
			if column * 2 >= start and column * 2 < end:
				grid.faces.append(PackedInt32Array([corner, corner + stride + 1, corner + stride]))
	for face in grid.faces:
		grid.indices.append_array(face)
	return grid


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
