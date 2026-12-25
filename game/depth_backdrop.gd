extends Node2D
## The walls retain their full resolution. All untextured floor geometry
## shares one static surface, including flagstones outside the current view.
const FloorMesh := preload("res://game/floor_mesh.gd")
const Plan := preload("res://game/depth_room.gd")
const WALLS := [preload("res://content/rooms/depths/citadel.png"), preload("res://content/rooms/depths/foundry.png")]
const GRADES := [Color("c8c2cf"), Color("b2afb9"), Color("a0d3bd"), Color("b99990")]
const FLOORS := [Color("55515c"), Color("624e4b"), Color("3b5455"), Color("614044")]
const INK := Color("191721")
var _plan: Plan
var _floor: ArrayMesh
var _offset: int
var _pending: Bake
var _last_frame := -1


class Bake:
	var plan: Plan
	var batch := FloorMesh.new()
	var rng := RandomNumberGenerator.new()
	var offset: int
	var row := 0
	var y := 453
	var mesh: ArrayMesh

	func _init(room: Plan) -> void:
		plan = room
		rng.seed = room.room_seed
		offset = rng.randi_range(0, 1) * 2


# Build one strip or pit per displayed frame. The previous room remains
# intact until setup swaps in the complete surface at the doorway.
func prepare(plan: Plan) -> void:
	if _plan == plan:
		return
	var frame := Engine.get_process_frames()
	if frame == _last_frame:
		return
	_last_frame = frame
	if _pending == null or _pending.plan != plan:
		_pending = Bake.new(plan)
	if _pending.mesh == null:
		_bake_step(_pending)


func setup(plan: Plan) -> void:
	if _plan == plan:
		return
	if _pending == null or _pending.plan != plan:
		_pending = Bake.new(plan)
	while _pending.mesh == null:
		_bake_step(_pending)
	_plan = plan
	_offset = _pending.offset
	_floor = _pending.mesh
	_pending = null
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()


func _draw() -> void:
	if _plan == null:
		return
	var tex: Texture2D = WALLS[_plan.theme % 2]
	var edge := _plan.width
	var span := Plan.BAY * 4.0
	# Each strip begins and ends on a full pier. Vary the start bay without
	# breaking the masonry or stretching the last bay to fit the room.
	var grade: Color = GRADES[_plan.theme]
	draw_rect(Rect2(-15, -12, edge+30, 745), INK)
	for start in range(-_offset, _plan.bays, 4):
		draw_texture_rect(tex, Rect2(start*Plan.BAY, -20, span+1, 475), false, grade)
	draw_rect(Rect2(-10, 0, edge+20, 455), Color("16152328"))
	draw_mesh(_floor, null)


func _bake_step(job: Bake) -> void:
	var batch := job.batch
	var rng := job.rng
	var edge := job.plan.width
	var tile: Color = FLOORS[job.plan.theme]
	var row := job.row
	job.row += 1
	if row < 6:
		var depth := 32 + 4 * row
		var x := rng.randi_range(-140, -25)
		var tone := tile.darkened(0.038 * row)
		while x < edge + 12:
			var width := rng.randi_range(115, 192) + 11 * row
			_stone(batch, rng, x, job.y, width, depth, tone)
			x += width
		job.y += depth
	elif row == 6:
		batch.rect(Rect2(0, 453, edge, 9), Color("13111b77"))
		for x in range(Plan.BAY, edge, Plan.BAY * 2):
			batch.glow(Vector2(x, 470), Vector2(160, 70), Color("ffc06d28"))
	elif row < 7 + job.plan.pits.size():
		_chasm(batch, rng, job.plan.pits[row - 7], tile)
	elif row == 7 + job.plan.pits.size():
		batch.rect(Rect2(-10, 677, edge + 20, 48), Color("12111d"))
		for x in range(-25, edge + 16, 162):
			_stone(batch, rng, x, 673, 162, 13, tile.lightened(0.06))
			_stone(batch, rng, x - 4, 688, 162, 51, tile.darkened(0.49))
	else:
		job.mesh = batch.finish()


func _stone(batch: FloorMesh, rng: RandomNumberGenerator, x: int, y: int, w: int, h: int, tone: Color) -> void:
	var cut := rng.randf_range(3, 8)
	var edge := tone.darkened(rng.randf_range(0.0, 0.15))
	batch.origin = Vector2(x, y)
	batch.rect(Rect2(0, 0, w, h), tone.darkened(0.46))
	var face := PackedVector2Array([Vector2(1, 4), Vector2(cut, 1), Vector2(w-9, 1), Vector2(w-1, 5),
		Vector2(w-1, h-cut), Vector2(w-cut, h-1), Vector2(4, h-1), Vector2(1, h-4)])
	batch.fill(face, edge)
	batch.line(Vector2(cut, 2), Vector2(w-cut*2, 2), edge.lightened(0.11), 1.8)
	var mark := rng.randf_range(18, w-35)
	if h > 20 and rng.randf() < 0.45:
		batch.path(PackedVector2Array([Vector2(mark, 0), Vector2(mark-6, 7),
			Vector2(mark+5, 11), Vector2(mark-7, h*0.59)]), tone.darkened(0.48), 1.5)
		batch.line(Vector2(mark+7, 11), Vector2(mark-2, h*0.55), edge.lightened(0.1), 1.1)
	for i in rng.randi_range(1, 3):
		var p := Vector2(rng.randf_range(12, w-30), rng.randf_range(5, h-4))
		batch.fill(PackedVector2Array([p, p+Vector2(-3, 2), p+Vector2(rng.randf_range(4, 20), 1)]),
			edge.darkened(0.2) if i else edge.lightened(0.08))
	batch.origin = Vector2.ZERO


func _chasm(batch: FloorMesh, rng: RandomNumberGenerator, box: Rect2, tile: Color) -> void:
	# A broken opening with visible rear masonry and a dark projecting lip.
	var center := box.get_center()
	var half := box.size*0.5
	batch.origin = center
	var rim := PackedVector2Array()
	var low := PackedVector2Array()
	var lip := PackedVector2Array()
	for i in 24:
		var axis := Vector2.RIGHT.rotated(TAU*i/24)
		var d := axis / maxf(absf(axis.x), absf(axis.y))
		# Keep each chipped block between two rays. Independent X/Y
		# offsets could make the short side faces fold across themselves.
		var p := d * half * rng.randf_range(0.95, 1.05)
		rim.append(p)
		lip.append(p * rng.randf_range(1.10, 1.17))
		low.append(p.lerp(Vector2(0, half.y * 0.50), 0.43))
	batch.fill(lip, INK)
	batch.fill(rim, Color("090710"))
	# A trace of furnace light and falling embers below the broken blocks.
	batch.glow(center + Vector2(0, 15), half.x * Vector2(0.86, 0.21), Color("dd472353"))
	for i in 11:
		var mote := Vector2(rng.randf_range(-half.x * 0.65, half.x * 0.65), rng.randf_range(1, 26))
		batch.line(mote, mote + Vector2(-1, rng.randf_range(1, 4)), Color("ef713cac"), 1.4, true)
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i+1)%rim.size()]
		var dir := (b-a).normalized()
		var out := Vector2(dir.y, -dir.x)
		var mid := a.lerp(b, 0.51)
		var left := lip[i]
		var right := lip[(i + 1) % lip.size()]
		var v := left.lerp(right, 0.56)
		var rock: Color = tile.darkened(rng.randf_range(0.02, 0.37))
		batch.fill(PackedVector2Array([a, left, right, b]), rock)
		batch.line(left, right, INK, 1.5, true)
		batch.line(left, a, rock.darkened(0.54), 1.8, true)
		batch.line(left.lerp(a, 0.28), v, rock.lightened(0.21), 1.5, true)
		if i >= 12:
			var c := low[(i+1)%rim.size()]
			var d := low[i]
			batch.fill(PackedVector2Array([a, b, c, d]), Color("262433").darkened(rng.randf_range(0.0, 0.6)))
			batch.line(a, d, Color("0b0913"), 2)
			batch.line(a, b, Color("726876"), 2)
			batch.line(a.lerp(d, 0.64), b.lerp(c, 0.64), Color("10101e"), 2)
		else:
			batch.line(a, b, INK, 3.3, true)
			batch.line(a + out * 2, mid + out * 2, Color("bb9982"), 1.7, true)
		if i%4 == 1:
			batch.path(PackedVector2Array([mid, v, v+dir*6+out*3, v+out*17-dir*3]), Color("201e26"), 2)
		if i%3 == 0:
			batch.fill(PackedVector2Array([a+out*6, a+out*12+dir*3, a+out*6+dir*10]), Color("827575"))
	batch.origin = Vector2.ZERO
