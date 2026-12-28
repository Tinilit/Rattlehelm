extends Node2D
## A finisher freezes only the loose paint at impact. The original rig keeps
## animating the fall and goes back to the pool when both landings have rested.

const Spill := preload("res://game/blood_spill.gd")
const REST_TIME := 1.0
const ARM := [&"near_forearm", &"near_bracer", &"near_hand", &"near_thumb", &"near_fingers"]
var cut: StringName
var settled := false
var _hidden: Array[Sprite2D] = []
var _time := 0.0
var _rest := 0.0
var _part := Toss.new()
var _weapon: Toss
var _spill := Spill.new()
var _victim: EmberGuard
var _body_landed := false


# The parent stays at floor depth for Y sorting. Only the paint rises and spins.
class Toss extends Node2D:
	const GRAVITY := 1040.0
	var paint: Node2D
	var landed := false
	var _start: Vector2
	var _end: Vector2
	var _height: float
	var _radius: float
	var _turn: float
	var _air: float
	var _bounce: float
	var _shadow: float

	func launch(center: Vector2, landing: Vector2, speed: float,
			radius: float, turn: float, shadow: float) -> void:
		_start = Vector2(center.x, 0.0)
		_end = landing
		_height = -center.y
		_radius = radius
		_turn = turn
		_shadow = shadow
		_air = (speed + sqrt(speed * speed + 2.0 * GRAVITY * maxf(0.0, _height - radius))) / GRAVITY
		_bounce = clampf(_air * 0.31, 0.09, 0.22)
		if paint == null:
			paint = Node2D.new()
		paint.material = EmberGuard.INK
		paint.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(paint)
		sample(0.0)

	func sample(time: float) -> bool:
		if landed:
			return true
		var flight := minf(time / _air, 1.0)
		var rebound := clampf((time - _air) / _bounce, 0.0, 1.0)
		var roll := 1.0 - (1.0 - rebound) * (1.0 - rebound)
		var lift := 0.5 * GRAVITY * (minf(time, _air) * _air * (1.0 - flight)
			+ _bounce * _bounce * rebound * (1.0 - rebound))
		# Get clear of the falling silhouette early, then lose speed on impact.
		var travel := flight * (1.56 - 0.66 * flight)
		position = _start.lerp(_end, travel + roll * 0.10)
		paint.position.y = -lerpf(_height, _radius, flight) - lift
		paint.rotation = _turn * (flight * 0.93 + roll * 0.07)
		landed = rebound >= 1.0
		return landed

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0, Vector2(_shadow, 3.0))
		draw_circle(Vector2.ZERO, 1.0, Color(0.06, 0.03, 0.05, 0.35))


# A narrow inked edge distinguishes the elbow from the dark glove in flight.
class CutEdge extends Node2D:
	func _draw() -> void:
		draw_set_transform(Vector2(-1.8, 0.0), 0.0, Vector2(0.52, 1.0))
		draw_circle(Vector2.ZERO, 6.2, Color("32151d"))
		draw_circle(Vector2.ZERO, 5.0, Color("97192c"))
		draw_line(Vector2(-2, -3), Vector2(-3, 1), Color("ee5940"), 1.6, true)


func launch(rig: EmberGuard, variant: StringName, direction: Vector2, pause: float,
		floor_area: GuardWalkableArea) -> void:
	cut = variant
	_time = -pause
	position = rig.position
	y_sort_enabled = true
	add_child(_part)
	var size := rig.transform.x.length()
	var arm := cut == &"arm"
	var joint := rig.get_part(&"near_forearm" if arm else &"head")
	var center := to_local(joint.to_global(joint.get_rect().get_center()))
	var axis := (rig.transform * joint.transform).y.angle() - PI * 0.5
	if arm:
		var grip := to_local(rig.get_grip_point(&"near").global_position)
		var elbow := to_local(joint.global_position)
		center = elbow.lerp(grip, 0.53)
		axis = (grip - elbow).angle()
	var side := -1.0 if direction.x < 0.0 else 1.0
	_victim = rig
	add_child(_spill)
	var floor_rect := floor_area.world_rect()
	floor_rect.position -= position
	_spill.start(to_local(joint.global_position), floor_rect, size, side)
	var reach := 249.0 if arm else 260.0
	var travel := Vector2(side * reach, direction.y * 45.0 + 21.0)
	var end := floor_area.move(position, travel) - position
	# When cornered, deflect back into the room instead of burying the
	# loose part under the fallen actor or passing through a wall.
	if absf(end.x) < 115.0:
		var reflected := floor_area.move(position, Vector2(-side * 144.0, 42.0)) - position
		if reflected.length() > end.length():
			end = reflected
			side *= -1.0
	var turn := side * TAU + wrapf(-axis, -PI * 0.5, PI * 0.5)
	if arm:
		turn += side * PI
	else:
		turn += side * 1.17
	_part.launch(center, end, 422.0 if arm else 292.0, size * (8.0 if arm else 22.0),
		turn, size * (17.0 if arm else 23.0))
	for id: StringName in (ARM if arm else [&"head"]):
		_detach(rig.get_part(id), _part)
	if arm:
		var edge := CutEdge.new()
		_part.paint.add_child(edge)
		edge.position = _part.paint.to_local(joint.global_position)
		edge.rotation = axis
		edge.scale = Vector2.ONE * size
	var item := rig.get_part(&"near_item")
	if not item.visible:
		item = rig.get_part(&"far_item")
	if item.visible and item.texture != null:
		_weapon = Toss.new()
		add_child(_weapon)
		var middle := to_local(item.to_global(item.get_rect().get_center()))
		var drop := floor_area.move(position, Vector2(middle.x * 0.25, 24.0)) - position
		var weapon_frame := rig.transform * item.transform
		# The staff is painted upright. Ground its shaft along the floor,
		# using the width of the crystal head for the resting height.
		var upright := item.get_rect().size.y > item.get_rect().size.x
		var thickness := item.get_rect().size.x * weapon_frame.x.length() if upright \
			else item.get_rect().size.y * weapon_frame.y.length()
		var angle := weapon_frame.y.angle() if upright else weapon_frame.x.angle()
		_weapon.launch(middle, drop, 40.0, thickness * 0.32,
			wrapf(-angle, -PI * 0.5, PI * 0.5), thickness * 0.8)
		_detach(item, _weapon)
	reset_physics_interpolation()


func _detach(source: Sprite2D, toss: Toss) -> void:
	if not source.visible or source.texture == null:
		return
	# Keep the exact handedness, shared textures, skin shader and boss crown.
	var piece := source.duplicate(Node.DUPLICATE_SCRIPTS) as Sprite2D
	toss.paint.add_child(piece)
	piece.global_transform = source.global_transform
	_hidden.append(source)
	source.hide()


func advance(delta: float, dead: bool) -> bool:
	_spill.advance(delta)
	if dead and not _body_landed:
		_body_landed = true
		var torso := _victim.get_part(&"torso")
		var chest := to_local(torso.to_global(torso.get_rect().get_center()))
		_spill.pool(Vector2(chest.x, _victim.position.y - position.y), 115.0)
	# Switching to free hands can register new glove paint during the fall.
	if not dead:
		for sprite in _hidden:
			sprite.hide()
	if not settled:
		_time += delta
		if _time < 0.0:
			return false
		var dropped := _weapon == null or _weapon.sample(_time)
		settled = _part.sample(_time) and dropped
		if settled:
			_spill.pool(_part.position, 52.0 if cut == &"arm" else 71.0)
	elif dead:
		_rest += delta
	return _rest >= REST_TIME - 0.00001


func retire() -> void:
	for sprite in _hidden:
		sprite.visible = sprite.texture != null
	hide()
	queue_free()
