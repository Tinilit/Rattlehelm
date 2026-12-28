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
const FILTER := Rect2(155,17,164,42)
const TAB_AREA := Rect2(32,60,336,90)

var _pack: Pack
var _safe: Callable
var _index := 0
var product: StringName = Pack.POTION
var ingredients_only := false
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
	_made = 0
	_refresh_selection()


func _enabled(index: int) -> bool:
	return not ingredients_only or _pack.can_craft(Recipes.ALL.keys()[index])


func select(index: int) -> void:
	if index < 0 or index >= Recipes.ALL.size() or not _enabled(index):
		return
	_index = index
	product = Recipes.ALL.keys()[index]
	_made = 0
	queue_redraw()


func _refresh_selection() -> void:
	# Keep the current tab where possible. When ingredients run out, prefer
	# the next available recipe, wrapping once. Remember the tab on empty.
	for step in Recipes.ALL.size():
		var index := (_index + step) % Recipes.ALL.size()
		if _enabled(index):
			if product.is_empty() or index != _index:
				select(index)
			queue_redraw()
			return
	product = &""
	queue_redraw()


func _toggle_filter() -> void:
	ingredients_only = not ingredients_only
	_refresh_selection()


func craft() -> bool:
	if product.is_empty() or not is_visible_in_tree() or not _safe.call() or not _pack.craft(product):
		return false
	_made += Recipes.ALL[product].count
	crafted.emit(product)
	_refresh_selection()
	return true


func tab(i: int) -> Rect2:
	# Two rows inside the parchment. Centre the shorter row without
	# changing any hit targets when the ingredient filter is toggled.
	var columns := ceili(Recipes.ALL.size() / 2.0)
	var second := i >= columns
	var row_count := Recipes.ALL.size() - columns if second else columns
	var pitch := TAB_AREA.size.x / columns
	var x := TAB_AREA.position.x + (i % columns + (columns - row_count) * 0.5) * pitch
	var height := TAB_AREA.size.y * 0.5
	return Rect2(x, TAB_AREA.position.y + (height if second else 0.0), pitch, height)


func _product_icon(item: Dictionary, rect: Rect2) -> void:
	if item.id not in EmberGuard.STAFFS:
		Grid.icon(self, item, rect)
		return
	# The diagonal must stay inside the shorter edge, including its shadow.
	var extent := Vector2(minf(rect.size.x, rect.size.y) * 1.10 + 8, rect.size.y)
	draw_set_transform(rect.get_center(), -PI / 4)
	Grid.icon(self, item, Rect2(-extent * 0.5, extent))
	draw_set_transform(Vector2.ZERO)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover = event.position
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		if FILTER.has_point(event.position):
			_toggle_filter()
			return
		if CRAFT.has_point(event.position):
			craft()
			return
		for i in Recipes.ALL.size():
			if tab(i).has_point(event.position):
				select(i)
				return


func navigate(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F:
		_toggle_filter()
	elif event.is_action_pressed(&"ui_accept"):
		craft()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right"):
		_move_selection(1)
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left"):
		_move_selection(-1)
	else:
		return false
	return true


func _move_selection(step: int) -> void:
	var index := _index + step
	while index >= 0 and index < Recipes.ALL.size():
		if _enabled(index):
			select(index)
			return
		index += step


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
	_text("–" if product.is_empty() else "%02d" % (_index+1),326,38,18,GOLD,38,SERIF)


func _draw_filter() -> void:
	var box := Rect2(161,27,21,21)
	draw_rect(box, INK)
	draw_rect(box.grow(-2), GREEN if ingredients_only else Color("fff0c7"))
	if ingredients_only:
		draw_polyline(PackedVector2Array([Vector2(165,37),Vector2(170,42),Vector2(178,31)]), Color("fff0c7"), 3, true)
	_text("Have materials",188,43,15,GREEN if ingredients_only or FILTER.has_point(_hover) else INK)


func _draw() -> void:
	if not _pack:
		return
	_binding()
	_text("Recipes",35,47,25,INK,-1,SERIF)
	_draw_filter()
	for i in Recipes.ALL.size():
		var id: StringName = Recipes.ALL.keys()[i]
		var rect := tab(i).grow(-1)
		var active := id == product
		var available := _pack.can_craft(id)
		var disabled := ingredients_only and not available
		var fill := Color("75301f") if active else Color("deb87f")
		draw_rect(rect,fill.lightened(0.14) if not disabled and rect.has_point(_hover) else fill)
		draw_rect(rect,FADED if active else RULE,false,1)
		if active:
			draw_rect(rect.grow(-3),GOLD,false,1)
		_product_icon(_pack.recipe_product(id), rect)
		if disabled:
			draw_rect(rect, Color("c0a57cb5"))
		elif available:
			draw_circle(rect.end-Vector2(7,7),6,INK)
			draw_circle(rect.end-Vector2(7,7),4,Color("86c16c"))
	if product.is_empty():
		_rule(215)
		_text("No recipes available",32,257,24,INK,336,SERIF)
		_text("Uncheck the filter to see",32,293,17,FADED,336)
		_text("which ingredients you need.",32,316,17,FADED,336)
		_rule(351)
		return
	var recipe: Dictionary = Recipes.ALL[product]
	var output := _pack.recipe_product(product)
	for radius in [39,35]:
		draw_arc(Vector2(75,200),radius,0,TAU,60,RULE,1,true)
	_product_icon(output,Rect2(38,163,74,74))
	_text("%s  ×%d" % [output.label,recipe.count],126,177,20,Grid.name_color(product,RED,true),-1,SERIF)
	var description: String = output.description if product == Pack.MANA_POTION else recipe.description
	draw_multiline_string(SANS,Vector2(126,197),description,HORIZONTAL_ALIGNMENT_LEFT,245,15,-1,INK)
	_text("Owned  ×%d" % _pack.owned_count(product),126,238,15,FADED)
	if _made > 0:
		_text("Made  +%d" % _made,272,238,15,GREEN)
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
