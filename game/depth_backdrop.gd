extends Node2D
## The walls and chipped flagstones use a cached canvas draw list per plan.
const Plan := preload("res://game/depth_room.gd")
const WALLS := [preload("res://content/rooms/depths/citadel.png"), preload("res://content/rooms/depths/foundry.png")]
const GRADES := [Color("c8c2cf"), Color("b2afb9"), Color("a0d3bd"), Color("b99990")]
const FLOORS := [Color("55515c"), Color("624e4b"), Color("3b5455"), Color("614044")]
const INK := Color("191721")
var _plan: Plan


func setup(plan: Plan) -> void:
	_plan = plan
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()


func _draw() -> void:
	if _plan == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _plan.room_seed
	var tex: Texture2D = WALLS[_plan.theme % 2]
	var edge := _plan.width
	var span := Plan.BAY * 4.0
	# Each strip begins and ends on a full pier. Vary the start bay without
	# breaking the masonry or stretching the last bay to fit the room.
	var offset := rng.randi_range(0,1) * 2
	var grade: Color = GRADES[_plan.theme]
	draw_rect(Rect2(-15,-12,edge+30,745),INK)
	for start in range(-offset, _plan.bays, 4):
		draw_texture_rect(tex, Rect2(start*Plan.BAY,-20,span+1,475),false,grade)
	draw_rect(Rect2(-10,0,edge+20,455),Color("16152328"))
	var tile: Color = FLOORS[_plan.theme]
	var y := 453
	for row in 6:
		var depth := 32 + 4 * row
		var x := rng.randi_range(-140,-25)
		while x < edge+12:
			var width := rng.randi_range(115,192) + 11*row
			_stone(rng,x,y,width,depth,tile.darkened(0.038*row))
			x += width
		y += depth
	draw_rect(Rect2(0,453,edge,9), Color("13111b77"))
	for x in range(Plan.BAY, edge, Plan.BAY*2):
		draw_set_transform(Vector2(x,470),0,Vector2(1,0.44))
		for i in 7:
			draw_circle(Vector2.ZERO,155-i*19,Color("ffc06d06"))
	draw_set_transform(Vector2.ZERO)
	for pit in _plan.pits:
		_chasm(rng,pit)
	# Front lip with battered block ends.
	draw_rect(Rect2(-10,677,edge+20,48),Color("12111d"))
	for x in range(-25,edge+16,162):
		_stone(rng,x,673,162,13,tile.lightened(0.06))
		_stone(rng,x-4,688,162,51,tile.darkened(0.49))


func _stone(rng: RandomNumberGenerator, x: int, y: int, w: int, h: int, tone: Color) -> void:
	var cut := rng.randf_range(3,8)
	var edge := tone.darkened(rng.randf_range(0.0,0.15))
	draw_set_transform(Vector2(x,y))
	draw_rect(Rect2(0,0,w,h),tone.darkened(0.46))
	var face := PackedVector2Array([Vector2(1,4),Vector2(cut,1),Vector2(w-9,1), Vector2(w-1,5),
		Vector2(w-1,h-cut), Vector2(w-cut,h-1),Vector2(4,h-1),Vector2(1,h-4)])
	draw_colored_polygon(face,edge)
	draw_line(Vector2(cut,2),Vector2(w-cut*2,2),edge.lightened(0.11),1.8)
	var mark := rng.randf_range(18,w-35)
	if h > 20 and rng.randf() < 0.45:
		draw_polyline(PackedVector2Array([Vector2(mark,0),Vector2(mark-6,7),
			Vector2(mark+5,11),Vector2(mark-7,h*0.59)]),tone.darkened(0.48),1.5,true)
		draw_line(Vector2(mark+7,11),Vector2(mark-2,h*0.55),edge.lightened(0.1),1.1)
	for i in rng.randi_range(1,3):
		var p := Vector2(rng.randf_range(12,w-30),rng.randf_range(5,h-4))
		draw_colored_polygon(PackedVector2Array([p,p+Vector2(-3,2),p+Vector2(rng.randf_range(4,20),1)]),
			edge.darkened(0.2) if i else edge.lightened(0.08))
	draw_set_transform(Vector2.ZERO)


func _chasm(rng: RandomNumberGenerator, box: Rect2) -> void:
	# A broken opening with visible rear masonry and a dark projecting lip.
	var center := box.get_center()
	var half := box.size*0.5
	draw_set_transform(center)
	var rim := PackedVector2Array()
	var low := PackedVector2Array()
	var lip := PackedVector2Array()
	for i in 24:
		var axis := Vector2.RIGHT.rotated(TAU*i/24)
		var d := axis / maxf(absf(axis.x),absf(axis.y))
		# Keep each chipped block between two rays. Independent X/Y
		# offsets could make the short side faces fold across themselves.
		var p := d * half * rng.randf_range(0.95, 1.05)
		rim.append(p)
		lip.append(p * rng.randf_range(1.10, 1.17))
		low.append(p.lerp(Vector2(0, half.y * 0.50), 0.43))
	draw_colored_polygon(lip, INK)
	draw_colored_polygon(rim, Color("090710"))
	# A trace of furnace light and falling embers below the broken blocks.
	draw_set_transform(center + Vector2(0, 15), 0, Vector2(1, 0.24))
	for i in range(8, 0, -1):
		draw_circle(Vector2.ZERO, half.x * i / 10.0, Color("dd47230c"))
	draw_set_transform(center)
	for i in 11:
		var mote := Vector2(rng.randf_range(-half.x * 0.65, half.x * 0.65), rng.randf_range(1, 26))
		draw_line(mote, mote + Vector2(-1, rng.randf_range(1, 4)), Color("ef713cac"), 1.4, true)
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i+1)%rim.size()]
		var dir := (b-a).normalized()
		var out := Vector2(dir.y,-dir.x)
		var mid := a.lerp(b,0.51)
		var left := lip[i]
		var right := lip[(i + 1) % lip.size()]
		var v := left.lerp(right, 0.56)
		var rock: Color = FLOORS[_plan.theme].darkened(rng.randf_range(0.02, 0.37))
		draw_colored_polygon(PackedVector2Array([a, left, right, b]), rock)
		draw_line(left, right, INK, 1.5, true)
		draw_line(left, a, rock.darkened(0.54), 1.8, true)
		draw_line(left.lerp(a, 0.28), v, rock.lightened(0.21), 1.5, true)
		if i >= 12:
			var c := low[(i+1)%rim.size()]
			var d := low[i]
			draw_colored_polygon(PackedVector2Array([a,b,c,d]),Color("262433").darkened(rng.randf_range(0.0,0.6)))
			draw_line(a,d,Color("0b0913"),2)
			draw_line(a,b,Color("726876"),2)
			draw_line(a.lerp(d,0.64),b.lerp(c,0.64),Color("10101e"),2)
		else:
			draw_line(a, b, INK, 3.3, true)
			draw_line(a + out * 2, mid + out * 2, Color("bb9982"), 1.7, true)
		if i%4 == 1:
			draw_polyline(PackedVector2Array([mid,v,v+dir*6+out*3,v+out*17-dir*3]),Color("201e26"),2,true)
		if i%3 == 0:
			draw_colored_polygon(PackedVector2Array([a+out*6,a+out*12+dir*3,a+out*6+dir*10]),Color("827575"))
	draw_set_transform(Vector2.ZERO)
