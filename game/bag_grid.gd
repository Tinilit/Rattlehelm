extends RefCounted
## The same physical cells, icons and quick-use marker in every backpack view.
const Pack := preload("res://game/guard_backpack.gd")
const HELMETS := preload("res://actors/ember_guard/guard_helmet_textures.gd")
const SANS := preload("res://ui/fonts/InterfaceSans.ttf")
const CELL := 54
const INK := Color("0f0d10")
const GOLD := Color("ecbc74")


static func cell_at(point: Vector2, origin: Vector2, page: int) -> Vector2i:
	var cell := Vector2i(((point - origin) / CELL).floor())
	if not Rect2i(Vector2i.ZERO, Pack.GRID).has_point(cell):
		return Vector2i(-1, -1)
	return cell + Vector2i(0, page * Pack.GRID.y)


static func icon(canvas: CanvasItem, item: Dictionary, rect: Rect2) -> void:
	var texture: Texture2D = item.icon
	var source := texture.get_size()
	var factor := minf((rect.size.x-12)/source.x,(rect.size.y-9)/source.y)
	var area := Rect2(rect.get_center()-source*factor/2.0,source*factor)
	canvas.draw_texture_rect(texture, Rect2(area.position + Vector2(1,3),area.size), false, Color("000000aa"))
	if item.slot == &"helmet" and HELMETS.REAR.has(item.id):
		canvas.draw_texture_rect(HELMETS.REAR[item.id],area,false)
	canvas.draw_texture_rect(texture, area, false)


static func quick_marker(canvas: CanvasItem, box: Rect2, extent := 17) -> void:
	canvas.draw_rect(Rect2(box.position,Vector2.ONE*extent),GOLD)
	canvas.draw_string(SANS,box.position+Vector2(0,extent*0.76),"Q",HORIZONTAL_ALIGNMENT_CENTER,extent,int(extent*0.76),INK)


static func draw(canvas: CanvasItem, pack: Pack, origin: Vector2, page: int,
		selected: int, pointer: Vector2, required: Dictionary = {}) -> void:
	var frame := Rect2(origin,Vector2(Pack.GRID)*CELL).grow(3)
	canvas.draw_rect(frame,INK)
	canvas.draw_rect(frame,Color("967047"),false,1)
	for row in Pack.GRID.y:
		for column in Pack.GRID.x:
			var pos := origin + Vector2(column,row)*CELL
			canvas.draw_rect(Rect2(pos+Vector2.ONE,Vector2.ONE*(CELL-2)),Color("242024"))
			canvas.draw_circle(pos+Vector2.ONE*CELL/2,2.5,Color("453633"))
	for item in pack.items:
		if item.available <= 0 or item.cell.y / Pack.GRID.y != page:
			continue
		var local := Vector2(item.cell.x, item.cell.y % Pack.GRID.y)
		var box := Rect2(origin + local*CELL, Vector2(item.size)*CELL).grow(-2)
		var focus: bool = selected == item.index or box.has_point(pointer)
		var fill := Color("392b24") if item.slot == &"weapon" else Color("292c32")
		var edge := Color("635143")
		if required.has(item.id):
			fill = Color("294139")
			edge = Color("8bc994") if item.available >= required[item.id] else Color("e28362")
		canvas.draw_rect(box, fill.lightened(0.11) if focus else fill)
		canvas.draw_rect(box, GOLD if focus else edge, false, 2 if focus or required.has(item.id) else 1)
		icon(canvas,item,box)
		if item.id == pack.quick_item:
			quick_marker(canvas,box)
		if item.available > 1 or item.slot == &"ammo":
			var count := str(item.available)
			var width := maxi(19, 6 + 9 * count.length())
			canvas.draw_rect(Rect2(box.end-Vector2(width+1,19),Vector2(width,18)),INK)
			canvas.draw_string(SANS,box.end-Vector2(width+1,5),count,HORIZONTAL_ALIGNMENT_CENTER,width,14,Color("ffedd3"))
