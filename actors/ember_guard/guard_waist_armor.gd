extends RefCounted
## Visible belt front and lower armor for each upper armor kit and view.

const ART := {
	&"ember_guard": [
		preload("res://actors/ember_guard/art/armor/ember_guard/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/ember_guard/belt-module-profile.png"),
	],
	&"leather": [
		preload("res://actors/ember_guard/art/armor/leather/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/leather/belt-module-profile.png"),
	],
	&"chainmail": [
		preload("res://actors/ember_guard/art/armor/chainmail/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/chainmail/belt-module-profile.png"),
	],
	&"plate": [
		preload("res://actors/ember_guard/art/armor/plate/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/plate/belt-module-profile.png"),
	],
	&"forge": [
		preload("res://actors/ember_guard/art/armor/forge/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/forge/belt-module-profile.png"),
	],
	&"grove": [
		preload("res://actors/ember_guard/art/armor/grove/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/grove/belt-module-profile.png"),
	],
	&"frostfang": [
		preload("res://actors/ember_guard/art/armor/frostfang/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/frostfang/belt-module-profile.png"),
	],
	&"bone": [
		preload("res://actors/ember_guard/art/armor/bone/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/bone/belt-module-profile.png"),
	],
	&"hauberk": [
		preload("res://actors/ember_guard/art/armor/hauberk/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/hauberk/belt-module-profile.png"),
	],
	&"scale": [
		preload("res://actors/ember_guard/art/armor/scale/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/scale/belt-module-profile.png"),
	],
	&"blacksteel": [
		preload("res://actors/ember_guard/art/armor/blacksteel/belt-module.png"),
		preload("res://actors/ember_guard/art/armor/blacksteel/belt-module-profile.png"),
	],
}

# Pixel coordinates along the upper edge of the facing strap. The back loop
# above this contour belongs behind the torso, even in material-free draws.
const FRONT := {
	&"forge": [73,35, 86,36, 106,42, 149,46, 155,35, 165,31, 204,34, 214,40,
		216,46, 312,48, 319,30, 334,18, 348,15, 471,13, 485,18, 495,32, 498,47,
		516,42, 526,36, 539,36],
	&"grove": [76,34, 94,35, 119,39, 164,41, 209,41, 215,32, 225,26, 262,26,
		272,31, 276,38, 354,35, 360,19, 375,10, 462,9, 475,16, 484,33, 505,30, 526,27],
	&"frostfang": [85,29, 101,29, 127,36, 180,41, 190,29, 198,25, 239,27, 249,39,
		298,42, 329,46, 336,36, 353,25, 368,24, 382,16, 404,17, 410,22, 419,15, 432,17,
		446,24, 456,41, 477,36, 502,29, 524,26],
	&"bone": [83,24, 104,23, 125,30, 171,38, 182,32, 225,35, 238,46, 287,48,
		300,31, 316,24, 331,25, 348,34, 366,48, 378,29, 393,21, 415,20, 437,32,
		446,43, 485,36, 516,25, 534,23],
}
const PROFILE := {
	&"forge": [126,39, 144,40, 158,46, 205,50, 283,51, 292,39, 303,35, 348,37,
		360,42, 366,50, 430,48, 433,32, 443,21, 505,10, 523,12, 539,29],
	&"grove": [125,38, 156,40, 205,43, 321,42, 330,32, 340,29, 383,29, 396,39,
		455,37, 463,18, 475,11, 529,8, 543,12, 549,27],
	&"frostfang": [130,29, 166,32, 228,36, 303,37, 310,25, 319,21, 371,22,
		380,34, 433,36, 449,23, 474,9, 500,7, 526,17, 542,34],
	&"bone": [134,30, 160,33, 206,39, 279,43, 288,34, 344,34, 359,44,
		421,46, 434,26, 451,20, 467,21, 485,34, 495,18, 513,12, 534,19, 548,35],
}
# Belt seam, first retained row and width at that seam. Keep the continuous
# diagonal plates on Blacksteel, and omit rows of links or scales on the others.
const SKIRT := {
	&"hauberk": {seam = 91.0, first_row = 148.0, width = 343.0 / 366.0},
	&"scale": {seam = 86.0, first_row = 175.0, width = 345.0 / 398.0},
	&"blacksteel": {seam = 110.0, first_row = 110.0, width = 1.0},
}
static var _fronts := {}


static func texture_for(kit: StringName, profile: bool, smith := false) -> Texture2D:
	var paint: Texture2D = ART[kit][int(profile)]
	var edges := PROFILE if profile else FRONT
	var short_skirt := smith and SKIRT.has(kit)
	if not short_skirt and not edges.has(kit):
		return paint
	var key := [paint, smith]
	if not _fronts.has(key):
		_fronts[key] = _skirt_mesh(paint, SKIRT[kit]) if short_skirt else _strap_mesh(paint, edges[kit], smith)
	return _fronts[key]


static func _skirt_mesh(paint: Texture2D, fit: Dictionary) -> MeshTexture:
	var size := paint.get_size()
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var seam: float = fit.seam
	var hem := seam + (size.y - seam) * 2.0 / 3.0
	# Two quads meet at the original buckle. Only the skirt changes length.
	for row: Vector3 in [Vector3(0, 0, 1), Vector3(seam, seam, 1),
			Vector3(seam, fit.first_row, fit.width), Vector3(hem, size.y, 1)]:
		for x: float in [0.0, size.x]:
			vertices.append(Vector2(lerpf(size.x * 0.5, x, row.z), row.x))
			uv.append(Vector2(x, row.y) / size)
	var indices := PackedInt32Array([0, 1, 3, 0, 3, 2, 4, 5, 7, 4, 7, 6])
	return _panel(paint, vertices, uv, indices)


static func _strap_mesh(paint: Texture2D, edge: Array, smith: bool) -> MeshTexture:
	var size := paint.get_size()
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	# Trace the ink outline, then widen back to the full canvas at the tassets.
	var contour := [0, edge[1]] + edge + [size.x, edge[-1]]
	for i in range(0, contour.size(), 2):
		var x: float = contour[i]
		var top: float = contour[i + 1]
		var rows := [top, top + 2, top + 4, top + 6, 86.0, 128.0, 170.0, size.y]
		for j in rows.size():
			var point := Vector2(x, rows[j])
			uv.append(point / size)
			# Smith's strap sits closer at the sides, level with the buckle.
			if smith:
				var side := clampf((x - 310.0) / 236.0, -1.0, 1.0)
				point += Vector2(6.0 - 16.0 * side, 19.0 * side * side) * (1.0 - smoothstep(86, 170, point.y))
			var n := vertices.size()
			vertices.append(point)
			var ink := Color(0.32, 0.32, 0.32, 0.0 if j == 0 else 1.0)
			colors.append(ink if j < 3 else Color.WHITE)
			if i > 0 and j > 0:
				var prev := n - rows.size()
				indices.append_array([prev - 1, n - 1, n, prev - 1, n, prev])
	return _panel(paint, vertices, uv, indices, colors)


static func _panel(paint: Texture2D, vertices: PackedVector2Array, uv: PackedVector2Array,
		indices: PackedInt32Array, colors := PackedColorArray()) -> MeshTexture:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var front := MeshTexture.new()
	front.image_size = paint.get_size()
	front.base_texture = paint
	front.mesh = mesh
	return front
