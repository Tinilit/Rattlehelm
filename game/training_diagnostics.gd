extends Node2D
## Optional visualization of the same live bones and collision geometry used in play.

const Sweep := preload("res://game/blade_sweep.gd")
const Target := preload("res://game/practice_target.gd")
const BODY_COLOR := Color(0.37, 0.92, 0.93, 0.9)
const NEAR_COLOR := Color(1.0, 0.72, 0.34, 0.95)
const FAR_COLOR := Color(0.75, 0.65, 1.0, 0.85)
const TARGET_COLOR := Color(0.52, 1.0, 0.58, 0.9)
const INACTIVE_COLOR := Color(1.0, 0.93, 0.75, 0.5)
const ACTIVE_COLOR := Color(1.0, 0.39, 0.22, 0.95)

var show_hitboxes := false
var show_skeleton := false
var _player: EmberGuard
var _opponent: EmberGuard
var _target: Target
var _target_live := true
var _active_side: StringName
var _previous: PackedVector2Array
var _current: PackedVector2Array


func setup(player: EmberGuard, opponent: EmberGuard, target: Target) -> void:
	_player = player
	_opponent = opponent
	_target = target
	visible = false


func refresh(active_side: StringName, target_live: bool) -> void:
	visible = show_hitboxes or show_skeleton
	_active_side = active_side
	_target_live = target_live
	if _active_side.is_empty():
		_previous = PackedVector2Array()
		_current = PackedVector2Array()
	if visible:
		queue_redraw()


func record_sweep(previous: PackedVector2Array, current: PackedVector2Array) -> void:
	if show_hitboxes:
		_previous = previous
		_current = current


func _draw() -> void:
	if show_skeleton:
		_draw_skeleton(_player)
		if _opponent.visible:
			_draw_skeleton(_opponent)
	if not show_hitboxes:
		return
	if _opponent.visible and _target_live:
		for outline: PackedVector2Array in Sweep.guard_outlines(_opponent):
			draw_polyline(_local_points(outline), TARGET_COLOR, 1.4, true)
	elif _target.visible:
		draw_arc(to_local(_target.contact_center()), Target.TARGET_RADIUS, 0.0, TAU, 32, TARGET_COLOR, 1.4, true)
	if _previous.size() == 2 and _current.size() == 2:
		var sweep := PackedVector2Array([_previous[0], _previous[1], _current[1], _current[0], _previous[0]])
		draw_polyline(_local_points(sweep), Color(ACTIVE_COLOR, 0.5), 1.0, true)
	for side: StringName in [&"near", &"far"]:
		var active := side == _active_side
		var segment := _current if active and _current.size() == 2 else _player.weapon_segment(side)
		if segment.size() == 2:
			draw_line(to_local(segment[0]), to_local(segment[1]), ACTIVE_COLOR if active else INACTIVE_COLOR,
				2.3 if active else 1.3, true)


func _draw_skeleton(guard: EmberGuard) -> void:
	var skeleton := guard.get_node(^"Skeleton") as Skeleton2D
	for index in range(skeleton.get_bone_count()):
		var bone := skeleton.get_bone(index)
		var color := BODY_COLOR
		if str(bone.name).begins_with("Near"):
			color = NEAR_COLOR
		elif str(bone.name).begins_with("Far"):
			color = FAR_COLOR
		var position_in_overlay := to_local(bone.global_position)
		var parent := bone.get_parent() as Bone2D
		if parent != null:
			draw_line(to_local(parent.global_position), position_in_overlay, color, 1.25, true)
		draw_circle(position_in_overlay, 2.0, color, true, -1.0, true)
	for side: StringName in [&"near", &"far"]:
		draw_circle(to_local(guard.get_grip_point(side).global_position), 3.3,
			NEAR_COLOR if side == &"near" else FAR_COLOR, false, 1.2, true)


func _local_points(world_points: PackedVector2Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point: Vector2 in world_points:
		points.append(to_local(point))
	return points
