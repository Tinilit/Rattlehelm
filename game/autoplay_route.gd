extends RefCounted
## Visibility graph over the room's static floor. Use the same ground
## projection as movement so path costs reflect travel time, including depth.

const PROJECTION := GuardWalkableArea.GROUND_PROJECTION
const CLEARANCE := 4.0
const ARRIVAL := 3.0

var _boots: Vector2
var _bounds: Rect2
var _solids: Array[Rect2] = []
var _blocks: Array[Rect2] = []
var _boxes: Array[AABB] = []
var _nodes := PackedVector2Array()
var _graph := AStar2D.new()
var _jumps: Dictionary[int, int] = {}


func _init(boots: Vector2) -> void:
	_boots = boots


func escape_axis(origin: Vector2, reach: float, bounds: Rect2, obstacles: Array[Rect2],
		foes: Dictionary[int, Vector2], previous: Vector2) -> Vector2:
	_configure(bounds, obstacles)
	var best := Vector2.ZERO
	var score := -INF
	# Dashes can pass through foes. Test the entire floor sweep against
	# scenery and rank the landing by its distance from the nearest enemy.
	for i in 16:
		var axis := Vector2.from_angle(i * TAU / 16.0)
		var end := origin + axis * reach * PROJECTION
		if not _open(end) or not _clear(origin, end):
			continue
		var gap := INF
		for id in foes:
			gap = minf(gap, ((foes[id] - end) / PROJECTION).length())
		if gap < 42.0:
			continue
		# A clear landing against a side wall leaves no room for the
		# follow-up dash when the whole mob turns toward us.
		var margin := minf(end.x - _bounds.position.x, _bounds.end.x - end.x)
		var safety := gap + 36.0 * axis.dot(previous) - maxf(0.0, reach - margin)
		if safety > score:
			best = axis
			score = safety
	return best


func next_waypoint(origin: Vector2, goal: Vector2, bounds: Rect2, obstacles: Array[Rect2],
		pits: Array[Rect2] = [], motion = null) -> Vector2:
	_configure(bounds, obstacles)
	var waypoint := _outside(origin)
	if waypoint.is_equal_approx(origin):
		waypoint = _outside(goal)
		if not _clear(origin, waypoint):
			waypoint = _detour(origin, waypoint, pits, motion)
	return waypoint


func _configure(bounds: Rect2, obstacles: Array[Rect2]) -> void:
	var area := Rect2(bounds.position + _boots, bounds.size - _boots * 2.0)
	if area == _bounds and obstacles == _solids:
		return
	_bounds = area
	_solids = obstacles.duplicate()
	_blocks.clear()
	_boxes.clear()
	_nodes.clear()
	_graph.clear()
	_jumps.clear()
	for rect in obstacles:
		if rect.has_area():
			var box := Rect2(rect.position - _boots, rect.size + _boots * 2.0)
			_blocks.append(box)
			# Rect2 lacks a segment query. Intersect a slab at z = 0 with Godot's native test.
			_boxes.append(AABB(Vector3(box.position.x, box.position.y, -1), Vector3(box.size.x, box.size.y, 2)))


func _open(point: Vector2) -> bool:
	if point != point.clamp(_bounds.position, _bounds.end):
		return false
	for box in _blocks:
		if point == point.clamp(box.position, box.end):
			return false
	return true


func _outside(point: Vector2) -> Vector2:
	point = point.clamp(_bounds.position, _bounds.end)
	if _open(point):
		return point
	# A knocked-back player can start on a trap. An enemy can also stand
	# on one, in which case approach its nearest safe edge.
	var closest := point
	var distance := INF
	for block in _blocks:
		if point != point.clamp(block.position, block.end):
			continue
		var box := block.grow(CLEARANCE)
		for edge: Vector2 in [Vector2(box.position.x, point.y), Vector2(box.end.x, point.y),
				Vector2(point.x, box.position.y), Vector2(point.x, box.end.y)]:
			var length := ((edge - point) / PROJECTION).length_squared()
			if length < distance and _open(edge):
				closest = edge
				distance = length
	return closest


func _clear(a: Vector2, b: Vector2) -> bool:
	var start := Vector3(a.x, a.y, 0.0)
	var end := Vector3(b.x, b.y, 0.0)
	for box in _boxes:
		if box.intersects_segment(start, end) != null:
			return false
	return true


func _detour(origin: Vector2, goal: Vector2, pits: Array[Rect2], motion) -> Vector2:
	# Connect room corners once, then splice in just the two changing endpoints.
	if _nodes.is_empty():
		for block in _blocks:
			var box := block.grow(CLEARANCE)
			for corner: Vector2 in [box.position, box.end, Vector2(box.end.x, box.position.y),
					Vector2(box.position.x, box.end.y)]:
				if _open(corner):
					_connect_point(_nodes.size(), corner)
					_nodes.append(corner)
		# These are the only links permitted to cross a hole. An actual
		# jump is required before walking can resume on the opposite bank.
		for gap in pits:
			var west := Vector2(gap.position.x - 23, gap.get_center().y)
			var east := Vector2(gap.end.x + 23, west.y)
			if east.x - west.x > 160 or not _open(west) or not _open(east):
				continue
			var i := _nodes.size()
			for bank: Vector2 in [west, east]:
				_connect_point(_nodes.size(), bank)
				_nodes.append(bank)
			_graph.connect_points(i, i + 1)
			_jumps[i] = i + 1
			_jumps[i + 1] = i
	var start := _nodes.size()
	_connect_point(start, origin, true)
	_connect_point(start + 1, goal)
	var path := _graph.get_id_path(start, start + 1)
	_graph.remove_point(start)
	_graph.remove_point(start + 1)
	if path.size() > 3 and _jumps.get(path[1], -1) == path[2] and origin.distance_to(_nodes[path[1]]) < 10:
		if motion != null:
			motion.request_gap_jump(_nodes[path[2]])
		return origin
	return _nodes[path[1]] if path.size() > 2 else origin


func _connect_point(id: int, point: Vector2, start := false) -> void:
	_graph.add_point(id, point / PROJECTION)
	for i in _nodes.size():
		if start and not _jumps.has(i) and ((point - _nodes[i]) / PROJECTION).length() <= ARRIVAL:
			continue
		if _clear(point, _nodes[i]):
			_graph.connect_points(id, i)
