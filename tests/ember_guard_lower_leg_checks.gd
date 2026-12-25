extends RefCounted

const LowerLeg := preload("res://actors/ember_guard/guard_lower_leg.gd")
const SIDES: Array[StringName] = [&"near", &"far"]
const TOLERANCE := 0.025


static func part_id(side: StringName) -> StringName:
	return StringName("%s_lower_leg" % side)


static func source_issues(rig: Node2D) -> Array[String]:
	var issues: Array[String] = []
	var textures: Array[Texture2D] = []
	for side: StringName in SIDES:
		var mesh := rig.call(&"get_lower_leg", side) as LowerLeg
		var primary_paint := rig.call(&"get_painted_part", part_id(side)) as LowerLeg
		var spec: Dictionary = rig.call(&"module_spec", part_id(side))
		if mesh == null or mesh != primary_paint or not mesh.is_visible_in_tree() \
				or mesh.texture == null or mesh.texture != spec.get("texture") or textures.has(mesh.texture):
			issues.append("%s has no independent registered lower leg paint" % side)
			continue
		textures.append(mesh.texture)
		for suffix: String in ["shin", "foot"]:
			var old_style := rig.call(&"get_painted_part", StringName("%s_%s" % [side, suffix])) as CanvasItem
			if old_style != null and old_style.is_visible_in_tree():
				issues.append("%s still paints a separate %s" % [side, suffix])
		if not _solid_knee_to_sole(mesh.texture, spec):
			issues.append("%s texture has a gap across the calf, ankle or instep" % side)
		if not _thigh_covers_knee(rig, side):
			issues.append("%s thigh paint stops short of the knee pivot" % side)
	return issues


static func _thigh_covers_knee(rig: Node2D, side: StringName) -> bool:
	var id := StringName("%s_thigh" % side)
	var thigh := rig.call(&"get_painted_part", id) as Sprite2D
	if thigh == null or thigh.texture == null:
		return false
	var spec: Dictionary = rig.call(&"module_spec", id)
	var knee := Vector2i((spec.end_px as Vector2).round())
	var image := _readable_image(thigh.texture)
	return image != null and Rect2i(Vector2i.ZERO, image.get_size()).has_point(knee) \
		and image.get_pixelv(knee).a >= 0.7


static func _readable_image(texture: Texture2D) -> Image:
	var image := texture.get_image()
	if image == null or (image.is_compressed() and image.decompress() != OK):
		return null
	return image


static func _solid_knee_to_sole(texture: Texture2D, spec: Dictionary) -> bool:
	var image := _readable_image(texture)
	if image == null:
		return false
	var knee: Vector2 = spec.get("pivot_px", Vector2.INF)
	var ankle: Vector2 = spec.get("end_px", Vector2.INF)
	var sole: Vector2 = spec.get("sole_px", Vector2.INF)
	if not knee.is_finite() or not ankle.is_finite() or not sole.is_finite():
		return false
	var bounds := Rect2i(Vector2i.ZERO, image.get_size())
	for index in 40:
		var pixel := Vector2i(knee.lerp(ankle, float(index) / 39.0).round())
		if not bounds.has_point(pixel) or image.get_pixelv(pixel).a < 0.7:
			return false
	for index in 20:
		var pixel := Vector2i(ankle.lerp(sole, float(index) / 21.0).round())
		if not bounds.has_point(pixel) or image.get_pixelv(pixel).a < 0.7:
			return false
	return true


static func pose_issues(rig: Node2D, view: Dictionary) -> Array[String]:
	var issues: Array[String] = []
	var seen: Array[StringName] = []
	for contact: Dictionary in view.contacts:
		var side: StringName = contact.side
		if side not in SIDES or seen.has(side):
			issues.append("invalid ground contact side")
			continue
		seen.append(side)
		var mesh := rig.call(&"get_lower_leg", side) as LowerLeg
		if mesh == null or not mesh.is_visible_in_tree() or not _mesh_stays_continuous(mesh):
			issues.append("%s mesh has a missing or folded triangle" % side)
			continue
		var spec: Dictionary = rig.call(&"module_spec", part_id(side))
		var knee_joint: Vector2 = view.joints[StringName("%s_shin" % side)]
		var ankle_joint: Vector2 = view.joints[StringName("%s_foot" % side)]
		if not _matches(_project_pixel(rig, mesh, spec.pivot_px), knee_joint) \
				or not _matches(_project_pixel(rig, mesh, spec.end_px), ankle_joint):
			issues.append("%s painted knee or ankle detached from its joint" % side)
		if not _contact_matches_mesh(rig, mesh, spec, contact):
			issues.append("%s heel, toe or sole differs from its painted mesh" % side)
		if not _instep_moves_with_boot(rig, mesh, spec, contact.pitch):
			issues.append("%s instep stretches between the ankle and the sole" % side)
	if seen.size() != SIDES.size():
		issues.append("both integrated legs must report a contact")
	return issues


static func _mesh_stays_continuous(mesh: LowerLeg) -> bool:
	var pixels := mesh.uv
	var posed := mesh.polygon
	if pixels.size() != posed.size() or mesh.polygons.is_empty():
		return false
	for triangle: PackedInt32Array in mesh.polygons:
		if triangle.size() != 3:
			return false
		for index: int in triangle:
			if index < 0 or index >= posed.size() or not posed[index].is_finite():
				return false
		var a := triangle[0]
		var b := triangle[1]
		var c := triangle[2]
		var rest_winding := (pixels[b] - pixels[a]).cross(pixels[c] - pixels[a])
		var posed_winding := (posed[b] - posed[a]).cross(posed[c] - posed[a])
		if is_zero_approx(rest_winding) or absf(posed_winding) < 0.00001 or signf(rest_winding) != signf(posed_winding):
			return false
	return true


static func _contact_matches_mesh(rig: Node2D, mesh: LowerLeg, spec: Dictionary, contact: Dictionary) -> bool:
	var heel := _project_pixel(rig, mesh, spec.heel_px)
	var toe := _project_pixel(rig, mesh, spec.toe_px)
	if not _matches(heel, contact.heel) or not _matches(toe, contact.toe):
		return false
	var heel_px: Vector2 = spec.heel_px
	var toe_px: Vector2 = spec.toe_px
	var width := heel_px.distance_to(toe_px) * float(spec.units_per_px)
	if heel_px.x >= toe_px.x or absf(heel.distance_to(toe) - width) > TOLERANCE:
		return false
	var lowest := _project_pixel(rig, mesh, spec.sole_px).y
	var is_outline_point := _matches(_project_pixel(rig, mesh, spec.sole_px), contact.support_point)
	for texel: Vector2 in spec.sole_outline_px:
		var point := _project_pixel(rig, mesh, texel)
		lowest = maxf(lowest, point.y)
		is_outline_point = is_outline_point or _matches(point, contact.support_point)
	var support: Vector2 = contact.support_point
	var point: Vector2 = contact.point
	var floor_y: float = contact.floor_y
	return is_outline_point and is_finite(lowest) and point.is_finite() and is_finite(floor_y) \
		and absf(lowest - support.y) <= TOLERANCE \
		and (not contact.planted or (absf(lowest - floor_y) <= TOLERANCE and absf(point.y - floor_y) <= TOLERANCE))


static func _instep_moves_with_boot(rig: Node2D, mesh: LowerLeg, spec: Dictionary, pitch: float) -> bool:
	var ankle_px: Vector2 = spec.end_px
	var instep_offset := ((spec.sole_px as Vector2) - ankle_px) * 0.2
	var ankle := _project_pixel(rig, mesh, ankle_px)
	var expected := ankle + instep_offset.rotated(pitch) * float(spec.units_per_px)
	return _matches(_project_pixel(rig, mesh, ankle_px + instep_offset), expected)


static func _project_pixel(rig: Node2D, mesh: LowerLeg, texel: Vector2) -> Vector2:
	# Check the actual mesh triangles independently of the contact solver.
	var pixels := mesh.uv
	var posed := mesh.polygon
	for triangle: PackedInt32Array in mesh.polygons:
		var a := triangle[0]
		var b := triangle[1]
		var c := triangle[2]
		var edge_ab := pixels[b] - pixels[a]
		var edge_ac := pixels[c] - pixels[a]
		var delta := texel - pixels[a]
		var determinant := edge_ab.cross(edge_ac)
		if is_zero_approx(determinant):
			continue
		var u := delta.cross(edge_ac) / determinant
		var v := edge_ab.cross(delta) / determinant
		if minf(u, v) >= -0.00001 and u + v <= 1.00001:
			var point := posed[a] * (1.0 - u - v) + posed[b] * u + posed[c] * v
			return rig.to_local(mesh.to_global(point))
	return Vector2.INF


static func _matches(a: Vector2, b: Vector2) -> bool:
	return a.is_finite() and b.is_finite() and a.distance_to(b) <= TOLERANCE
