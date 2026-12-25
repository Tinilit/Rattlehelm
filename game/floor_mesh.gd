extends RefCounted
## Bake the opaque floor, cracks and translucent light in painter's order.
## Packed 2D triangles stay on the GPU until the room layout changes.

var origin := Vector2.ZERO
var _points := PackedVector2Array()
var _colors := PackedColorArray()


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, top: Color, bottom: Color) -> void:
	_points.append_array(PackedVector2Array([a, b, c, a, c, d]))
	_colors.append_array(PackedColorArray([top, top, bottom, top, bottom, bottom]))


func rect(box: Rect2, color: Color) -> void:
	var tl := origin + box.position
	var br := origin + box.end
	_quad(tl, Vector2(br.x, tl.y), br, Vector2(tl.x, br.y), color, color)


func fill(shape: PackedVector2Array, color: Color) -> void:
	if shape.size() == 3:
		for p in shape:
			_points.append(origin + p)
			_colors.append(color)
		return
	for index in Geometry2D.triangulate_polygon(shape):
		_points.append(origin + shape[index])
		_colors.append(color)


func line(start: Vector2, end: Vector2, color: Color, width: float, smooth := false) -> void:
	var normal := (end - start).orthogonal().normalized()
	var inset := normal * (width * 0.5 - (0.5 if smooth else 0.0))
	var a := origin + start
	var b := origin + end
	_quad(a + inset, b + inset, b - inset, a - inset, color, color)
	if smooth:
		var clear := Color(color, 0.0)
		for sign_y in [-1.0, 1.0]:
			var inner: Vector2 = inset * sign_y
			var outer: Vector2 = inner + normal * sign_y
			_quad(a + inner, b + inner, b + outer, a + outer, color, clear)


func path(points: PackedVector2Array, color: Color, width: float) -> void:
	for i in range(1, points.size()):
		line(points[i - 1], points[i], color, width, true)


func glow(center: Vector2, radius: Vector2, color: Color) -> void:
	var previous := center + Vector2(radius.x, 0)
	for i in range(1, 33):
		var current := center + Vector2.from_angle(TAU * i / 32.0) * radius
		_points.append_array(PackedVector2Array([center, previous, current]))
		_colors.append_array(PackedColorArray([color, Color(color, 0), Color(color, 0)]))
		previous = current


func finish() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
