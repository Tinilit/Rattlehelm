extends Control
## Left-hand spread. Both the displayed availability and the transaction use
## the live pack, including the firearm reserves. The room owns the safety check.
signal crafted(id: StringName)

const Pack := preload("res://game/guard_backpack.gd")
const Grid := preload("res://game/bag_grid.gd")
const Recipes := preload("res://game/recipes.gd")
const SERIF := preload("res://ui/fonts/DisplaySerif.ttf")
const SANS := preload("res://ui/fonts/InterfaceSans.ttf")
const INK := Color("38201b")
const FADED := Color("704730")
const RED := Color("8c281c")
const GREEN := Color("21563b")
const RULE := Color("a67945")
const GOLD := Color("edbf72")
const CRAFT := Rect2(359,558,222,66)

var _pack: Pack
var _safe: Callable
var _index := 0
var product: StringName = Pack.POTION
var _hover := Vector2(-1,-1)


func open(pack: Pack, allowed: Callable) -> void:
	_pack = pack
	_safe = allowed
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(640,720)
	show()
	select(_index)


func ingredients() -> Dictionary:
	return Recipes.ALL[product].ingredients


func select(index: int) -> void:
	_index = clampi(index,0,Recipes.ALL.size()-1)
	product = Recipes.ALL.keys()[_index]
	queue_redraw()


func craft() -> bool:
	if not is_visible_in_tree() or not _safe.call() or not _pack.craft(product):
		return false
	crafted.emit(product)
	queue_redraw()
	return true


func row(i: int) -> Rect2:
	return Rect2(58,137+i*89,241,80)


func hover(point: Vector2) -> void:
	_hover = point
	queue_redraw()


func click(point: Vector2) -> void:
	if CRAFT.has_point(point):
		craft()
		return
	for i in Recipes.ALL.size():
		if row(i).has_point(point):
			select(i)
			return


func navigate(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_accept"):
		craft()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right"):
		select(_index+1)
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left"):
		select(_index-1)
	else:
		return false
	return true


func _text(value: String, x: float, y: float, height: int, color := INK, width := -1, font: Font = SANS) -> void:
	draw_string(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width,height,color)


func _rule(x: int, y: int, width: int) -> void:
	draw_line(Vector2(x,y),Vector2(x+width,y),RULE,1)
	var m := Vector2(x+width/2,y)
	draw_colored_polygon(PackedVector2Array([m-Vector2(9,0),m-Vector2(0,5),m+Vector2(9,0),m+Vector2(0,5)]),FADED)
	draw_circle(m,2,GOLD)


func _binding() -> void:
	# Project each half of the spread onto a shallow arc at the spine.
	draw_rect(Rect2(16,33,612,666),Color("0b0609d4"))
	draw_rect(Rect2(17,27,610,662),Color("522619"))
	draw_rect(Rect2(19,29,606,658),RULE,false,2)
	for y in [39,677]:
		draw_dashed_line(Vector2(30,y),Vector2(615,y),Color("c4925d"),1.5,6)
	for x in [28,616]:
		draw_dashed_line(Vector2(x,41),Vector2(x,674),Color("c4925d"),1.5,6)
		for y in [39,677]:
			draw_circle(Vector2(x,y),8,INK)
			draw_circle(Vector2(x,y),6,GOLD)
			draw_circle(Vector2(x,y),3,FADED)
	for side in [-1,1]:
		for layer in range(4,-1,-1):
			var shift: int = layer*2
			var sheet := PackedVector2Array()
			var shades := PackedColorArray()
			for i in range(17):
				var u := i/16.0
				var x: float = 322 + side*(282+shift)*u
				var bend := 16.0*pow(1-u,5)+3.0*u
				var color := Color("c59760").lerp(Color("f2d79d"),1.0-pow(1-u,11))
				color = color.darkened(layer*0.075+0.09*pow(u,6))
				sheet.append(Vector2(x,46+bend+shift))
				sheet.insert(0,Vector2(x,646+bend+shift))
				shades.append(color)
				shades.insert(0,color.darkened(0.08))
			# Shade across the fold, independent of polygon triangulation.
			for i in 16:
				var strip := PackedVector2Array()
				var colors := PackedColorArray()
				for j in [i,i+1,32-i,33-i]:
					strip.append(sheet[j])
					colors.append(shades[j])
				draw_polygon(strip,colors)
			sheet.append(sheet[0])
			draw_polyline(sheet,Color("815431"),1.25,true)
	draw_line(Vector2(322,61),Vector2(322,662),Color("74411e"),3)
	draw_colored_polygon(PackedVector2Array([Vector2(270,36),Vector2(295,36),Vector2(295,106),
		Vector2(282,95),Vector2(270,106)]),RED)
	draw_line(Vector2(276,45),Vector2(276,91),GOLD,1)
	draw_line(Vector2(289,45),Vector2(289,91),GOLD,1)


func _draw() -> void:
	if not _pack:
		return
	_binding()
	_text("Recipes",73,102,36,INK,-1,SERIF)
	_rule(60,119,232)
	for i in Recipes.ALL.size():
		var id: StringName = Recipes.ALL.keys()[i]
		var item := _pack.entry(id)
		var rect := row(i)
		var active := id == product
		if active or rect.has_point(_hover):
			draw_rect(rect,Color("75301f") if active else Color("c5a06b"))
			draw_rect(rect.grow(-4),GOLD if active else FADED,false,1)
		else:
			draw_line(rect.end-Vector2(230,0),rect.end-Vector2(11,0),Color("ac783f77"))
		Grid.icon(self,item,Rect2(rect.position+Vector2(6,8),Vector2(65,64)))
		_text(item.label,rect.position.x+72,rect.position.y+36,19,Color("fff1d0") if active else INK,-1,SERIF)
		_text("Makes %d" % Recipes.ALL[id].count,rect.position.x+73,rect.position.y+59,15,GOLD if active else FADED)
		if _pack.can_craft(id):
			draw_circle(rect.end-Vector2(23,25),8,INK)
			draw_circle(rect.end-Vector2(23,25),6,Color("86c16c"))
	_rule(63,597,228)
	_text("Folio  %02d   /   %02d" % [_index+1, Recipes.ALL.size()],58,625,16,FADED,241,SERIF)
	var recipe: Dictionary = Recipes.ALL[product]
	var output := _pack.entry(product)
	_text(output.label,337,101,27,RED,266,SERIF)
	_rule(356,118,228)
	for radius in [62,56]:
		draw_arc(Vector2(470,189),radius,0,TAU,60,RULE,1.0,true)
	Grid.icon(self,output,Rect2(407,127,126,124))
	draw_multiline_string(SANS,Vector2(353,276),recipe.description,HORIZONTAL_ALIGNMENT_CENTER,234,17,-1,INK)
	_text("Ingredients",355,341,22,INK,-1,SERIF)
	_text("Held / Need",495,340,15,FADED,92)
	_rule(355,354,231)
	var y := 358
	for id: StringName in recipe.ingredients:
		var owned := _pack.item_count(id)
		var need: int = recipe.ingredients[id]
		Grid.icon(self,_pack.entry(id),Rect2(344,y,52,49))
		_text(_pack.entry(id).label,396,y+31,16)
		_text("%d/%d" % [owned,need],513,y+32,20,GREEN if owned >= need else RED,79)
		y += 50
	var allowed: bool = _safe.call()
	var can_make := allowed and _pack.can_craft(product)
	var hint := "Ready to craft" if can_make else "Missing ingredients"
	if not allowed:
		hint = "Clear the room first"
	_text(hint,345,541,17,GREEN if can_make else RED,250)
	var fill := GREEN if can_make else Color("775e48")
	draw_rect(CRAFT.grow(3),INK)
	draw_rect(CRAFT,fill.lightened(0.1) if can_make and CRAFT.has_point(_hover) else fill)
	draw_rect(CRAFT.grow(-4),GOLD if can_make else RULE,false,1)
	_text("Craft  × %d" % recipe.count,359,600,25,Color("fff1ce") if can_make else Color("e2c9a6"),222,SERIF)
