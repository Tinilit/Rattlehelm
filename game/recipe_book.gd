extends Control
## A single illustrated page in the inventory's equipment well.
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
const PAGE := Vector2(404,488)
const CRAFT := Rect2(40,403,328,54)

var _pack: Pack
var _safe: Callable
var _index := 0
var product: StringName = Pack.POTION
var _hover := Vector2(-1,-1)
var _made := 0


func bind(pack: Pack, allowed: Callable) -> void:
	_pack = pack
	_safe = allowed
	size = PAGE
	mouse_exited.connect(func() -> void:
		_hover = Vector2(-1,-1)
		queue_redraw())


func fit(touch: bool) -> void:
	position = Vector2(32,126) if touch else Vector2(135,129)
	scale = Vector2.ONE * (1.15 if touch else 1.0)
	select(_index)


func select(index: int) -> void:
	_index = clampi(index,0,Recipes.ALL.size()-1)
	product = Recipes.ALL.keys()[_index]
	_made = 0
	queue_redraw()


func craft() -> bool:
	if not is_visible_in_tree() or not _safe.call() or not _pack.craft(product):
		return false
	_made += Recipes.ALL[product].count
	crafted.emit(product)
	queue_redraw()
	return true


func tab(i: int) -> Rect2:
	# Span the cover to retain 40px input targets for all ten recipes.
	var pitch := (PAGE.x - 4.0) / Recipes.ALL.size()
	return Rect2(2 + pitch * i, 62, pitch, 60)


func _product_icon(item: Dictionary, rect: Rect2) -> void:
	if item.id not in EmberGuard.STAFFS:
		Grid.icon(self, item, rect)
		return
	var extent := Vector2(rect.size.x * 1.32 + 6, rect.size.y)
	draw_set_transform(rect.get_center(), -PI / 4)
	Grid.icon(self, item, Rect2(-extent * 0.5, extent))
	draw_set_transform(Vector2.ZERO)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover = event.position
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		if CRAFT.has_point(event.position):
			craft()
			return
		for i in Recipes.ALL.size():
			if tab(i).has_point(event.position):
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


func _rule(y: int) -> void:
	draw_line(Vector2(35,y),Vector2(373,y),RULE,1)
	var m := Vector2(204,y)
	draw_colored_polygon(PackedVector2Array([m-Vector2(9,0),m-Vector2(0,5),m+Vector2(9,0),m+Vector2(0,5)]),FADED)
	draw_circle(m,2,GOLD)


func _binding() -> void:
	var cover := Rect2(Vector2.ZERO,PAGE)
	draw_rect(cover,INK)
	draw_rect(cover.grow(-2),Color("592819"))
	draw_rect(cover.grow(-3),RULE,false,1)
	for y in [9,479]:
		draw_dashed_line(Vector2(12,y),Vector2(394,y),Color("c4925d"),1.5,6)
	for x in [10,394]:
		draw_dashed_line(Vector2(x,11),Vector2(x,478),Color("c4925d"),1.5,6)
		for y in [10,478]:
			draw_circle(Vector2(x,y),7,INK)
			draw_circle(Vector2(x,y),5,GOLD)
			draw_circle(Vector2(x,y),2,FADED)
	# Layer the cut paper edges below the page. Shade the fold at the binding.
	for layer in range(3,0,-1):
		var sheet := Rect2(18,16+layer*3,364+layer*2,449)
		draw_rect(sheet,Color("c99b61"))
		draw_rect(sheet,FADED,false,1)
	var top := Color("f3dba7")
	var bottom := Color("dcb880")
	draw_polygon(PackedVector2Array([Vector2(18,16),Vector2(382,16),Vector2(382,465),Vector2(18,465)]),
		PackedColorArray([top,top,bottom,bottom]))
	for x in 18:
		draw_line(Vector2(18+x,16),Vector2(18+x,464),Color(0.32,0.15,0.08,0.44*pow(1-x/18.0,2)))
	draw_colored_polygon(PackedVector2Array([Vector2(326,6),Vector2(364,6),Vector2(364,57),
		Vector2(345,48),Vector2(326,57)]),RED)
	_text("%02d" % (_index+1),326,38,18,GOLD,38,SERIF)


func _draw() -> void:
	if not _pack:
		return
	_binding()
	_text("Recipes",40,48,28,INK,-1,SERIF)
	for i in Recipes.ALL.size():
		var id: StringName = Recipes.ALL.keys()[i]
		var rect := tab(i).grow(-1)
		var active := id == product
		var fill := Color("75301f") if active else Color("deb87f")
		draw_rect(rect,fill.lightened(0.14) if rect.has_point(_hover) else fill)
		draw_rect(rect,FADED if active else RULE,false,1)
		if active:
			draw_rect(rect.grow(-3),GOLD,false,1)
		_product_icon(_pack.recipe_product(id), rect)
		if _pack.can_craft(id):
			draw_circle(rect.end-Vector2(7,7),6,INK)
			draw_circle(rect.end-Vector2(7,7),4,Color("86c16c"))
	_rule(135)
	var recipe: Dictionary = Recipes.ALL[product]
	var output := _pack.recipe_product(product)
	for radius in [45,41]:
		draw_arc(Vector2(84,191),radius,0,TAU,60,RULE,1,true)
	_product_icon(output,Rect2(42,148,84,86))
	_text("%s  ×%d" % [output.label,recipe.count],141,167,21,Grid.name_color(product,RED,true),-1,SERIF)
	var description: String = output.description if product == Pack.MANA_POTION else recipe.description
	draw_multiline_string(SANS,Vector2(142,190),description,HORIZONTAL_ALIGNMENT_LEFT,228,16,-1,INK)
	_text("Owned  ×%d" % _pack.owned_count(product),142,235,15,FADED)
	if _made > 0:
		_text("Made  +%d" % _made,272,235,15,GREEN)
	_text("Ingredients",39,268,21,INK,-1,SERIF)
	_text("Held / Need",262,267,16,FADED,110)
	_rule(279)
	var y := 281
	for id: StringName in recipe.ingredients:
		var owned := _pack.item_count(id)
		var need: int = recipe.ingredients[id]
		Grid.icon(self,_pack.entry(id),Rect2(36,y,46,39))
		_text(_pack.entry(id).label,89,y+26,17)
		_text("%d/%d" % [owned,need],262,y+26,19,GREEN if owned >= need else RED,110)
		y += 38
	var allowed: bool = _safe.call()
	var can_make := allowed and _pack.can_craft(product)
	var title := "Craft  × %d" % recipe.count
	if not allowed:
		title = "Clear the room first"
	elif not can_make:
		title = "Missing ingredients"
	var fill := GREEN if can_make else Color("775e48")
	draw_rect(CRAFT.grow(2),INK)
	draw_rect(CRAFT,fill.lightened(0.1) if can_make and CRAFT.has_point(_hover) else fill)
	draw_rect(CRAFT.grow(-4),GOLD if can_make else RULE,false,1)
	_text(title,40,438,22,Color("fff1ce") if can_make else Color("f4dab2"),328,SERIF)
