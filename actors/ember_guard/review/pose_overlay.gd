extends Node2D

const PAPER := Color("efe9df")
const INK := Color("2e2825")
const BASELINE := Color("b2a497")
const NEAR := Color("933f2c")
const FAR := Color("2e697d")
const CORE := Color("534483")
const SUPPORT := Color("40724a")
const GHOST := Color("6f6a66")
const NEAR_CONTACT := Color("f1a487")
const FAR_CONTACT := Color("93d5e4")
const ANATOMICAL_LABELS := {
	"upper_arm": "Shoulder", "forearm": "Elbow", "hand": "Wrist",
	"thigh": "Hip", "shin": "Knee", "foot": "Ankle",
	"pelvis": "Pelvis", "head": "Skull base",
}

var details: Dictionary = {}
var actor_transform := Transform2D.IDENTITY
var mode: StringName
var extent := Vector2.ZERO
var emphasized: StringName


func update_view(snapshot: Dictionary, transform_on_canvas: Transform2D, size: Vector2,
		view_mode: StringName, highlighted: StringName = &"") -> void:
	details = snapshot
	actor_transform = transform_on_canvas
	extent = size
	mode = view_mode
	emphasized = highlighted
	queue_redraw()


func _draw() -> void:
	var floor := actor_transform * Vector2(0.0, float(details.get("floor_y", 0.0)))
	draw_line(Vector2(9.0, floor.y), Vector2(extent.x - 9.0, floor.y), BASELINE, 1.0)
	var joints: Dictionary = details.get("joints", {})
	match mode:
		&"skeleton":
			_draw_skeleton(joints)
			_draw_contacts(floor.y)
		&"leg_support":
			_draw_skeleton(joints)
			_draw_leg_support()
		&"pivots":
			_draw_pivots(joints)
			_draw_contacts(floor.y)
		&"layers":
			_draw_highlight()


func _draw_skeleton(joints: Dictionary) -> void:
	for link: Array in details.get("bones", []):
		if link.size() < 2 or not joints.has(link[0]) or not joints.has(link[1]):
			continue
		var start := actor_transform * (joints[link[0]] as Vector2)
		var end := actor_transform * (joints[link[1]] as Vector2)
		draw_line(start, end, PAPER, 4.5, true)
		draw_line(start, end, _bone_ink(link[1]), 2.4, true)
	for id: StringName in joints:
		var center := actor_transform * (joints[id] as Vector2)
		draw_circle(center, 3.7, PAPER, true, -1.0, true)
		draw_circle(center, 2.4, _bone_ink(id), true, -1.0, true)


func _draw_pivots(joints: Dictionary) -> void:
	var near_marks: Array[Dictionary] = []
	var far_marks: Array[Dictionary] = []
	for id: StringName in joints:
		var center := actor_transform * (joints[id] as Vector2)
		var color := _bone_ink(id)
		draw_circle(center, 5.0, PAPER, true, -1.0, true)
		draw_circle(center, 3.8, color, false, 1.2, true)
		draw_line(center - Vector2(2.3, 0.0), center + Vector2(2.3, 0.0), color, 1.2, true)
		draw_line(center - Vector2(0.0, 2.3), center + Vector2(0.0, 2.3), color, 1.2, true)
		var key := String(id).trim_prefix("near_").trim_prefix("far_")
		if ANATOMICAL_LABELS.has(key):
			var lane := far_marks if color == FAR else near_marks
			lane.append({"point": center, "text": ANATOMICAL_LABELS[key], "color": color})
	_draw_sockets(near_marks, far_marks)
	_draw_pivot_lane(near_marks, true)
	_draw_pivot_lane(far_marks, false)


func _draw_pivot_lane(marks: Array[Dictionary], on_left: bool) -> void:
	marks.sort_custom(func(first: Dictionary, second: Dictionary) -> bool: return first.point.y < second.point.y)
	var font := ThemeDB.fallback_font
	var next_y := 15.0
	var lane_edge := 65.0 if on_left else extent.x - 97.0
	for mark: Dictionary in marks:
		var point: Vector2 = mark["point"]
		var text: String = mark["text"]
		var color: Color = mark["color"]
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var y := clampf(point.y + 4.0, next_y, maxf(next_y, extent.y - 10.0))
		var at := Vector2(lane_edge - width if on_left else lane_edge, y)
		var edge := Vector2(lane_edge + (4.0 if on_left else -4.0), y - 4.0)
		draw_line(point, edge, Color(color, 0.63), 1.0, true)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, PAPER)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)
		next_y = y + 14.0


func _draw_contacts(floor_y: float) -> void:
	var planted: Array[float] = []
	for contact: Dictionary in details.get("contacts", []):
		var point := actor_transform * (contact.get("point", Vector2.ZERO) as Vector2)
		var grounded: bool = contact.get("planted", false)
		var color := SUPPORT if grounded else GHOST
		draw_line(point, Vector2(point.x, floor_y), color, 1.0, true)
		draw_line(point - Vector2(7.0, 0.0), point + Vector2(7.0, 0.0), color, 2.3, true)
		draw_circle(point, 3.4, PAPER, true, -1.0, true)
		draw_circle(point, 2.3, color, true, -1.0, true)
		for edge: String in ["heel", "toe"]:
			if contact.get(edge) is Vector2:
				var landmark := actor_transform * (contact[edge] as Vector2)
				draw_circle(landmark, 2.0, color, false, 1.1, true)
		if grounded:
			planted.append(point.x)
	if planted.size() >= 2:
		draw_line(Vector2(planted.min(), floor_y + 5.0), Vector2(planted.max(), floor_y + 5.0), SUPPORT, 1.6, true)
	if details.get("weight_center") is Vector2:
		var weight := actor_transform * (details["weight_center"] as Vector2)
		draw_dashed_line(weight, Vector2(weight.x, floor_y + 5.0), CORE, 1.0, 5.0)
		draw_circle(weight, 5.0, CORE, false, 1.4, true)
		draw_circle(weight, 1.8, CORE, true, -1.0, true)


func _draw_leg_support() -> void:
	for contact: Dictionary in details.get("contacts", []):
		var point: Vector2 = contact.get("support_point", contact.get("point", Vector2.ZERO))
		var closest := actor_transform * point
		var floor_y: float = contact.get("floor_y", details.get("floor_y", 0.0))
		var projection := actor_transform * Vector2(point.x, floor_y)
		var heel := actor_transform * (contact.get("heel", point) as Vector2)
		var toe := actor_transform * (contact.get("toe", point) as Vector2)
		var color := NEAR_CONTACT if contact.get("side") == &"near" else FAR_CONTACT
		var loaded: bool = contact.get("planted", false)
		draw_line(heel, toe, Color(color, 0.72), 1.2, true)
		draw_circle(heel, 3.4, color, false, 1.4, true)
		draw_colored_polygon(PackedVector2Array([toe + Vector2(0, -4), toe + Vector2(4, 3), toe + Vector2(-4, 3)]), color)
		if not closest.is_equal_approx(projection):
			draw_dashed_line(closest, projection, color, 1.0, 4.0, true, true)
		var shape := PackedVector2Array([closest + Vector2(0, -4), closest + Vector2(4, 0),
			closest + Vector2(0, 4), closest + Vector2(-4, 0)])
		if loaded:
			draw_colored_polygon(shape, color)
		else:
			shape.append(shape[0])
			draw_polyline(shape, color, 1.3, true)
		draw_line(projection - Vector2(4, 0), projection + Vector2(4, 0), color, 1.3, true)


func _draw_sockets(near_marks: Array[Dictionary], far_marks: Array[Dictionary]) -> void:
	var sockets: Dictionary = details.get("sockets", {})
	for mount: Array in [[&"helmet", "Helmet mount"], [&"back", "Back gear"], [&"front", "Front gear"]]:
		if not sockets.has(mount[0]):
			continue
		var center := actor_transform * (sockets[mount[0]] as Vector2)
		_draw_socket_marker(center)
		var lane := near_marks if mount[0] == &"back" else far_marks
		lane.append({"point": center, "text": mount[1], "color": SUPPORT})
	var hands: Dictionary = details.get("hands", {})
	if not hands.is_empty():
		for side: StringName in [&"near", &"far"]:
			var hand: Dictionary = hands.get(side, {})
			if hand.get("item", &"") == &"" or not hand.get("grip") is Vector2:
				continue
			var point := actor_transform * (hand["grip"] as Vector2)
			var lane := near_marks if side == &"near" else far_marks
			_draw_socket_marker(point)
			lane.append({"point": point, "text": "Grip and socket", "color": INK})
		return
	if not sockets.has(&"grip") or not sockets.has(&"weapon"):
		return
	var grip := actor_transform * (sockets[&"grip"] as Vector2)
	var weapon := actor_transform * (sockets[&"weapon"] as Vector2)
	draw_circle(grip, 6.0, INK, false, 2.0, true)
	draw_circle(grip, 6.0, PAPER, false, 1.0, true)
	_draw_socket_marker(weapon)
	if grip.distance_to(weapon) <= 0.5:
		far_marks.append({"point": weapon, "text": "Grip and socket", "color": INK})
	else:
		draw_line(grip, weapon, NEAR, 1.0, true)
		near_marks.append({"point": grip, "text": "Grip", "color": INK})
		far_marks.append({"point": weapon, "text": "Weapon", "color": SUPPORT})


func _draw_socket_marker(at: Vector2) -> void:
	var diamond := PackedVector2Array([
		at + Vector2(0, -4), at + Vector2(4, 0), at + Vector2(0, 4), at + Vector2(-4, 0),
	])
	draw_colored_polygon(diamond, SUPPORT)


func _draw_highlight() -> void:
	for layer: Dictionary in details.get("layers", []):
		if layer.get("id", &"") != emphasized or not layer.get("position") is Vector2:
			continue
		var center := actor_transform * (layer["position"] as Vector2)
		draw_circle(center, 7.0, PAPER, true, -1.0, true)
		draw_circle(center, 5.0, NEAR, false, 1.5, true)
		_tag(center, String(emphasized).capitalize(), INK, Vector2(11.0, -8.0))


func _tag(at: Vector2, text: String, color: Color, offset: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var length := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var baseline := at + offset
	if offset.x < 0.0:
		baseline.x -= length
	baseline.x = clampf(baseline.x, 3.0, maxf(3.0, extent.x - length - 3.0))
	draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, PAPER)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)


func _bone_ink(id: StringName) -> Color:
	if String(id).begins_with("near_"):
		return NEAR
	if String(id).begins_with("far_"):
		return FAR
	return CORE
