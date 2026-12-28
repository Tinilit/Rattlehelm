extends Node2D
## Fixed-size spray and floor paint. Both live with the severed pieces and
## use their clock, so a pause, room change or cleanup cannot orphan a stain.
const ART := preload("res://content/effects/blood.svg")
const DROP := Rect2(0, 160, 100, 48)
const MARK := Rect2(110, 160, 84, 48)
const GRAVITY := 1420.0
const SPREAD := 0.40
var _ground := Node2D.new()
var _floor: Rect2
var _origin: Vector2
var _clock := 0.0
var _jets := PackedVector3Array()
var _marks := PackedVector2Array()
var _pools: Array[Vector4] = []
var _size: float


func start(origin: Vector2, floor_area: Rect2, scale_factor: float, side: float, burst := false) -> void:
	_origin = origin
	_floor = floor_area
	_size = scale_factor
	# The background and street are already drawn at -1. Stains go above
	# them but below every character and their floor-sorted equipment.
	_ground.z_index = -1
	add_child(_ground)
	_ground.draw.connect(_draw_ground)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var phase := global_position.x * 0.87 + global_position.y * 0.15
	for i in (18 if burst else 12):
		# Stable fan independent of the random numbers used for combat.
		var spread := sin(phase + i * 2.40)
		var vx := spread * 300.0 if burst else 143.0 + 182.0 * spread
		var vy := -124.0 - 202.0 * cos(phase * 0.76 + i * 1.5)
		var ground := clampf(29.0 * sin(phase + i * 4.1), _floor.position.y, _floor.end.y)
		_jets.append(Vector3(vx * side * scale_factor, vy, ground))


func pool(at: Vector2, width: float) -> void:
	var p := at.clamp(_floor.position, _floor.end)
	_pools.append(Vector4(p.x, p.y, width * _size, _clock))
	_ground.queue_redraw()


func advance(delta: float) -> void:
	_clock += delta
	if not _jets.is_empty():
		for i in range(_jets.size() - 1, -1, -1):
			var jet := _jets[i]
			var y := _origin.y + (jet.y + 0.5 * GRAVITY * _clock) * _clock
			if y >= jet.z and jet.y + GRAVITY * _clock > 0:
				var x := clampf(_origin.x + jet.x * _clock, _floor.position.x, _floor.end.x)
				_marks.append(Vector2(x, jet.z))
				_jets.remove_at(i)
				_ground.queue_redraw()
		queue_redraw()
	# Keep the final draw commands until their owner fades or retires.
	if not _pools.is_empty() and _clock - delta <= _pools[-1].w + SPREAD:
		_ground.queue_redraw()


func _draw() -> void:
	for jet in _jets:
		var point := _origin + Vector2(jet.x, jet.y + 0.5 * GRAVITY * _clock) * _clock
		if point.x < _floor.position.x or point.x > _floor.end.x:
			continue
		var velocity := Vector2(jet.x, jet.y + GRAVITY * _clock)
		var size := Vector2(8 + velocity.length() * .027, 6.0 + jet.y * .005) * _size
		draw_set_transform(point, velocity.angle())
		draw_texture_rect_region(ART, Rect2(-size * .5, size), DROP)


func _draw_ground() -> void:
	for i in _marks.size():
		var size := Vector2(6 + i % 3 * 3, 4 + i % 3) * _size
		_ground.draw_texture_rect_region(ART, Rect2(_marks[i] - size * .5, size), MARK)
	for i in _pools.size():
		var stain := _pools[i]
		var size := Vector2(1, .32) * stain.z * lerpf(.20, 1, smoothstep(0, SPREAD, _clock - stain.w))
		var p := Vector2(stain.x, stain.y)
		_ground.draw_texture_rect_region(ART, Rect2(p - size * .5, size), Rect2(0, 80 * (i % 2), 256, 80))
