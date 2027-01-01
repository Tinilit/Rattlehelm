extends Node2D
## A through passage starts open. Combat houses and finales lift the grille on victory.
const FRAME := preload("res://content/rooms/town/archway.png")
const INK := Color("110e15")
const DURATION := 0.62
const PATH_Y := 55.0
var lift := 0.0
var _time := 0.0
var _entry := false
var _indoors := false
var _path := false
var _lights := Node2D.new()


func _ready() -> void:
	add_child(_lights)
	_lights.draw.connect(_draw_lights)


func setup(x: float, entry: bool, indoors := false, path := false) -> void:
	position = Vector2(x, 475)
	_entry = entry
	_indoors = indoors
	_path = path
	lift = 1.0 if entry else 0.0
	visible = entry or indoors
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()
	_lights.queue_redraw()


func advance(delta: float, cleared: bool) -> void:
	var previous := lift
	lift = move_toward(lift, 1.0 if cleared or _entry else 0.0, delta / DURATION)
	_time += delta
	if visible:
		if lift != previous:
			queue_redraw()
		_lights.queue_redraw()


func _draw() -> void:
	var glow := Color("f1a351") if _entry else Color("69eed4")
	if _path:
		# Continue along the paving without covering shoreline or tombs.
		if lift > 0.8:
			draw_set_transform(Vector2(0, PATH_Y), 0, Vector2(1, 0.68))
			for i in range(6, 0, -1):
				draw_circle(Vector2.ZERO, i * 12, Color(glow, 0.05))
		return
	draw_set_transform(Vector2(0,-5),0,Vector2(1,0.12))
	draw_circle(Vector2.ZERO, 142, Color("180e1599"))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(FRAME, Rect2(-166, -293, 332, 304), false, Color("ebe1dc"))
	var opened := smoothstep(0.0, 1.0, lift)
	if opened > 0:
		draw_colored_polygon(PackedVector2Array([Vector2(-66,-18),Vector2(-39,-185),
			Vector2(0,-211),Vector2(46,-176),Vector2(69,-18)]),Color(glow,0.08*opened))
		for i in range(9,0,-1):
			draw_circle(Vector2(0,-88),i*7,Color(glow,0.039*opened))
		draw_set_transform(Vector2(0,9),0,Vector2(1,0.23))
		for i in range(8,0,-1):
			draw_circle(Vector2.ZERO,16*i,Color(glow,0.04*opened))
		draw_set_transform(Vector2.ZERO)
	if opened < 1.0:
		_grille(200.0 * opened)
	var signal_color := glow if lift > 0 else Color("ed5436")
	_gem(Vector2(0,-255),signal_color)


# The grille and its rivets only change when the door lifts. The flames
# and direction marks have a separate draw list for their ongoing motion.
func _draw_lights() -> void:
	if not _path:
		for side in [-1,1]:
			var lamp := Vector2(side * 111, -128)
			var pulse := 0.044 + 0.009 * sin(6.0 * _time + side)
			for i in range(6, 0, -1):
				_lights.draw_circle(lamp, i * 7, Color(1, 0.55, 0.1, pulse))
	if smoothstep(0.0, 1.0, lift) > 0.8:
		var glow := Color("f1a351") if _entry else Color("69eed4")
		if _indoors:
			# Indicate a return through the back wall, above the player's head.
			_lights.draw_set_transform(Vector2(0,-161), -PI * 0.5)
		var sign_x := -1 if _entry else 1
		var x := sign_x * sin(3*_time) * 4
		var y := PATH_Y if _path else (0.0 if _indoors else -86.0)
		for offset in [-9,10]:
			var base := Vector2(x + sign_x*offset, y)
			var arrow := PackedVector2Array([base+Vector2(-8*sign_x,-14),
				base+Vector2(6*sign_x,0),base+Vector2(-8*sign_x,14)])
			_lights.draw_polyline(arrow,INK,8,true)
			_lights.draw_polyline(arrow,glow,4,true)


func _grille(travel: float) -> void:
	for i in range(-3,4):
		var x := float(i * 21)
		# Bolt each rail to the inside curve of the pointed arch.
		var top := -207.0 + 3.9 * i * i
		var bottom := -32.0 - travel
		if bottom <= top + 16:
			continue
		draw_rect(Rect2(x-7,top,14,bottom-top-10),INK)
		draw_rect(Rect2(x-5,top+3,9,bottom-top-16),Color("44424c"))
		draw_line(Vector2(x-4,top+6),Vector2(x-4,bottom-15),Color("8e8480"),2)
		draw_rect(Rect2(x - 9, top - 7, 18, 14), INK)
		draw_rect(Rect2(x - 7, top - 5, 14, 9), Color("604534"))
		draw_line(Vector2(x - 6, top - 5), Vector2(x + 6, top - 5), Color("b8895d"), 1.6)
		draw_circle(Vector2(x, top), 2, Color("e7b971"))
		draw_colored_polygon(PackedVector2Array([Vector2(x-9,bottom-25),Vector2(x+9,bottom-25),
			Vector2(x+7,bottom-12),Vector2(x,bottom),Vector2(x-7,bottom-12)]),INK)
		draw_colored_polygon(PackedVector2Array([Vector2(x-6,bottom-22),
			Vector2(x+2,bottom-21),Vector2(x,bottom-5)]),Color("8f7561"))
	for y in [-159,-116,-69]:
		var cy: float = y-travel
		if cy < -190:
			continue
		var half := minf(70, (204+cy)*0.78)
		draw_rect(Rect2(-half,cy-8,half*2,16), INK)
		draw_rect(Rect2(-half,cy-5,half*2,9), Color("5c473a"))
		draw_line(Vector2(-half,cy-5),Vector2(half,cy-5),Color("ae784a"),2)
		for x in range(-63,64,21):
			if absf(x) < half:
				draw_circle(Vector2(x,cy),3,INK)
				draw_circle(Vector2(x,cy-1),1.8,Color("e1ad69"))
	if travel < 70:
		var latch := Vector2(0,-116-travel)
		draw_set_transform(latch, PI/4)
		draw_rect(Rect2(-24,-24,48,48),INK)
		draw_rect(Rect2(-20,-20,40,40),Color("97633b"))
		draw_rect(Rect2(-15,-15,30,30),Color("382629"))
		draw_set_transform(Vector2.ZERO)
		_gem(latch,Color("ed5436"))


func _gem(center: Vector2, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([center+Vector2(0,-15), center+Vector2(10,-2),
		center+Vector2(0,14),center+Vector2(-10,-2)]),tint.darkened(0.28))
	draw_colored_polygon(PackedVector2Array([center+Vector2(0,-12),center+Vector2(2,4),
		center+Vector2(-8,-2)]),tint.lightened(0.45))
