extends Control
## One shared price list for touch, keyboard, gamepad and mouse. Only the
## backpack's unequipped stock is for sale. Right-click sells a whole stack.
signal closed
signal balance_changed(gold: int)

const Pack := preload("res://game/guard_backpack.gd")
const Merchant := preload("res://game/merchant.gd")
const SERIF := preload("res://ui/fonts/DisplaySerif.ttf")
const SANS := preload("res://ui/fonts/InterfaceSans.ttf")
const GOLD := Color("ffce78")
const BRASS := Color("95683f")
const BONE := Color("fff0da")
const MUTED := Color("cbb8a4")
const PANEL := Color("231e20")
const ACTIVE := Color("2d5347")
const Grid := preload("res://game/bag_grid.gd")
const LEFT := Rect2(21,27,607,662)
const RIGHT := Rect2(652,27,607,662)
const EXIT := Rect2(1133,44,104,54)
const PREV := Rect2(414,47,57,55)
const NEXT := Rect2(550,47,57,55)
const BAG_PREV := Rect2(1022,119,55,46)
const BAG_NEXT := Rect2(1158,119,55,46)
const ORIGIN := Vector2(685,180)
const DEAL := Rect2(1020,536,202,67)
const COLUMNS := 3
const COUNT := 2 * COLUMNS

var gold := 0
var _pack: Pack
var _offers: Array[Dictionary] = []
var _page := 0
var _bag_page := 0
var _selected := -1
var _bag_index := -1
var _notice := ""
var _notice_color := GOLD
var _pointer := Vector2(-1,-1)
var _pressed := Vector2.ZERO
var _holding := false
var _dragging := false
var _double_click := false
var _grab := Vector2i.ZERO


func _ready() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	get_window().focus_exited.connect(_cancel_drag)
	# The shop pauses the street. Keep the face moving in the trade window.
	var frame := Control.new()
	frame.name = "Portrait"
	frame.position = Vector2(40, 31)
	frame.size = Vector2(84, 84)
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	var portrait := Merchant.Idle.new()
	portrait.name = "Havel"
	portrait.scale = Vector2.ONE * 0.13
	portrait.position = Vector2(30, 94)
	frame.add_child(portrait)


# Sample the catalogue, never the player's duplicates or current stock.
# The same house keeps its selection after purchases, exits and restarts.
static func stock(pack: Pack, room_seed: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = room_seed
	var armor: Array[Dictionary] = []
	var weapons: Array[Dictionary] = []
	var ammo: Array[Dictionary] = []
	for index in pack.catalog_size:
		var item := pack.items[index]
		match item.slot:
			&"armor", &"legs", &"helmet":
				if not Pack.is_base_outfit(item):
					armor.append(item)
			&"weapon":
				if item.shield:
					armor.append(item)
				elif item.id not in EmberGuard.STAFFS:
					weapons.append(item)
			&"ammo":
				ammo.append(item)
	var offers: Array[Dictionary] = [
		armor[rng.randi_range(0, armor.size() - 1)],
		weapons[rng.randi_range(0, weapons.size() - 1)],
	]
	for i in 2:
		offers.append(ammo.pop_at(rng.randi_range(0, ammo.size() - 1)))
	offers.append(pack.entry(Pack.POTION))
	offers.append(pack.entry(Pack.MANA_POTION))
	return offers


func open(pack: Pack, coins: int, room_seed: int) -> void:
	_pack = pack
	_pack.reconcile()
	gold = coins
	_notice = ""
	_bag_index = -1
	_selected = -1
	_bag_page = 0
	_pointer = get_local_mouse_position()
	show()
	get_tree().paused = true
	_offers = stock(pack, room_seed)
	_select(0)


func _cancel_drag() -> void:
	_holding = false
	_dragging = false
	_double_click = false
	queue_redraw()


func close() -> void:
	if visible:
		_cancel_drag()
		hide()
		get_tree().paused = false
		closed.emit()


static func price(item: Dictionary, sell: bool) -> int:
	var amount := 0
	match item.slot:
		&"resource": return item.value
		# A bundle must cost more than selling its rounds back one at a time.
		&"ammo": return 1 if sell else item.count + 2
		&"consumable": amount = 12
		&"amulet": amount = 36
		&"weapon":
			amount = 16
			if item.id in EmberGuard.STAFFS:
				amount = 36
			elif item.shield:
				amount = 12 + EmberGuard.shield_value(item.id) - 60
			elif item.two_handed:
				amount = 32
			elif item.firearm:
				amount = 22
		_: amount = 8 + Pack.armor_bonus(item)
	return amount / 2 if sell else amount


func _current() -> Dictionary:
	if _bag_index >= 0:
		return _pack.items[_bag_index]
	return _offers[_selected] if _selected >= 0 else {}


func transact(sell_stack := false) -> bool:
	if not visible or _current().is_empty():
		return false
	var item := _current()
	var selling := _bag_index >= 0
	if sell_stack and not selling:
		return false
	var quantity: int = item.available if sell_stack else 1
	var amount := price(item,selling) * quantity
	_notice_color = GOLD
	if selling:
		if Pack.is_base_outfit(item):
			_notice = "Your base outfit stays with you."
			queue_redraw()
			return false
		if not _pack.sell(item.index, quantity):
			return false
		gold += amount
		if item.available == 0:
			_bag_index = -1
			_bag_page = mini(_bag_page,_pack.pages()-1)
	else:
		if gold < amount:
			_notice = "Need %d more gold" % (amount-gold)
			queue_redraw()
			return false
		_pack.collect(item.id,item.slot,item.get(&"count",1))
		gold -= amount
	_notice = ("Sold " if selling else "Bought ") + item.label
	if sell_stack:
		_notice += " ×%d   ·   +%d gold" % [quantity, amount]
	_notice_color = Grid.name_color(item.id, GOLD)
	balance_changed.emit(gold)
	queue_redraw()
	return true


func _select(index: int) -> void:
	if _offers.is_empty():
		return
	_selected = clampi(index,0,_offers.size()-1)
	_page = _selected / COUNT
	_bag_index = -1
	_notice = ""
	queue_redraw()


func _select_bag(index: int) -> void:
	if index < 0 or index >= _pack.items.size() or _pack.items[index].available <= 0:
		return
	_bag_index = index
	_bag_page = _pack.items[index].cell.y / Pack.GRID.y
	_selected = -1
	_notice = ""
	queue_redraw()


func _next_bag_item(step: int) -> void:
	var owned := _pack.items.filter(func(it): return it.available > 0)
	if not owned.is_empty():
		owned.sort_custom(func(a,b): return a.cell.y < b.cell.y or (a.cell.y == b.cell.y and a.cell.x < b.cell.x))
		var i := owned.find(_current())
		_select_bag(owned[clampi(i+step,0,owned.size()-1)].index)


func _input(event: InputEvent) -> void:
	# The mouse shares yard_far_attack with the gamepad's side switch.
	# Let the grid handle mouse buttons at the actual pointer position.
	if not visible or event.is_echo() or event is InputEventMouseButton:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"yard_inventory"):
		close()
	elif _holding:
		return
	elif event.is_action_pressed(&"ui_accept"):
		transact()
	elif event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"yard_far_attack"):
		if _bag_index >= 0:
			_select(_page*COUNT)
		else:
			_next_bag_item(1)
	else:
		var step := 0
		for key in [&"ui_left",&"ui_right",&"ui_down",&"ui_up"]:
			if event.is_action_pressed(key):
				step = {&"ui_left":-1,&"ui_right":1,&"ui_down":COLUMNS,&"ui_up":-COLUMNS}[key]
		if step == 0:
			return
		if _bag_index >= 0:
			_next_bag_item(step)
		else:
			_select(_selected+step)
	get_viewport().set_input_as_handled()


func _row(i: int) -> Rect2:
	return Rect2(42+191*(i%COLUMNS),139+265*(i/COLUMNS),183,252)


func _gui_input(event: InputEvent) -> void:
	# Godot maps the first touch to a mouse, so the same drag only commits once.
	if event is InputEventMouseMotion:
		_pointer = event.position
		if _holding and _pressed.distance_to(_pointer) > 7.0:
			_dragging = true
		queue_redraw()
		return
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	accept_event()
	_pointer = event.position
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and not _holding:
			var index := _pack.item_at(Grid.cell_at(_pointer, ORIGIN, _bag_page))
			if index >= 0:
				_select_bag(index)
				transact(true)
		return
	if event.pressed:
		_press(event.double_click)
	else:
		if _holding and (_dragging or _pressed.distance_to(_pointer) > 7.0):
			if (LEFT if _bag_index >= 0 else RIGHT).has_point(_pointer):
				transact()
			elif _bag_index >= 0:
				_reorder(_drop_cell(), true)
		elif _holding and _double_click:
			transact()
		_cancel_drag()
	queue_redraw()


func _press(double: bool) -> void:
	if EXIT.has_point(_pointer):
		close()
		return
	if DEAL.has_point(_pointer):
		transact()
		return
	if BAG_PREV.has_point(_pointer) or BAG_NEXT.has_point(_pointer):
		_bag_page = clampi(_bag_page+(-1 if BAG_PREV.has_point(_pointer) else 1),0,_pack.pages()-1)
		_bag_index = -1
		return
	if LEFT.has_point(_pointer):
		if PREV.has_point(_pointer) or NEXT.has_point(_pointer):
			var page := _page + (-1 if PREV.has_point(_pointer) else 1)
			if page >= 0 and page*COUNT < _offers.size():
				_select(page*COUNT)
			return
		var index := -1
		for i in mini(COUNT,_offers.size()-_page*COUNT):
			if _row(i).has_point(_pointer):
				index = i + _page*COUNT
				break
		if index < 0:
			return
		_select(index)
	else:
		var index := _pack.item_at(Grid.cell_at(_pointer,ORIGIN,_bag_page))
		if index < 0:
			return
		_select_bag(index)
		_grab = Grid.cell_at(_pointer,ORIGIN,_bag_page) - Vector2i(_pack.items[index].cell)
	# A second press can start a drag. Only trade on release.
	_double_click = double
	_pressed = _pointer
	_holding = true


func _drop_cell() -> Vector2i:
	return Grid.cell_at(_pointer, ORIGIN, _bag_page) - _grab


func _reorder(cell: Vector2i, commit: bool) -> bool:
	if cell.y < _bag_page * Pack.GRID.y:
		return false
	if _pack.fits(_bag_index, cell):
		if commit:
			_pack.move(_bag_index, cell)
		return true
	# On a full page, two identical footprints can safely exchange places.
	var other := _pack.item_at(cell)
	if other < 0 or other == _bag_index:
		return false
	var target := _pack.items[other]
	var item := _pack.items[_bag_index]
	if target.cell != cell or target.size != item.size:
		return false
	if commit:
		target.cell = item.cell
		item.cell = cell
	return true


func _text(value: String, x: float, y: float, height: int, color := BONE, width := -1, font: Font = SANS) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font, Vector2(x,y), value, align, width, height, color)


func _button(rect: Rect2, title: String, hot := false, enabled := true) -> void:
	draw_rect(rect, ACTIVE if hot and enabled else Color("302628"))
	draw_rect(rect, GOLD if hot and enabled else BRASS, false, 2.0)
	_text(title, rect.position.x, rect.get_center().y + 8, 24, BONE if enabled else MUTED, int(rect.size.x))


func _hint(item: Dictionary) -> String:
	if item.slot == &"ammo":
		return item.fits
	if item.slot == &"resource":
		return "Crafting material"
	if item.slot in [&"consumable", &"amulet"]:
		return item.description
	if item.slot != &"weapon":
		return "%s   ·   %d%% armor" % [String(item.slot).capitalize(), Pack.armor_bonus(item)]
	if item.shield:
		return "Main hand   ·   %d%% block" % EmberGuard.shield_value(item.id)
	if item.id == EmberGuard.EMERALD_STAFF:
		return "Off hand   ·   Renewal"
	if item.id == &"ruby_staff":
		return "Off hand   ·   Fire breath"
	if item.id == &"crystal_staff":
		return "Off hand   ·   Chain lightning"
	return "Two hands" if item.two_handed else "One hand"


func _frame(rect: Rect2, tint: Color) -> void:
	draw_rect(rect.grow(5),Color("100c0f"))
	draw_rect(rect,PANEL)
	draw_rect(Rect2(rect.position,Vector2(rect.size.x,89)),tint)
	draw_rect(rect,BRASS,false,3)
	draw_rect(rect.grow(-7),Color("6a4b36"),false,1)
	draw_line(rect.position+Vector2(0,89),rect.position+Vector2(rect.size.x,89),BRASS,2)


func _pages(page: int, total: int, prev: Rect2, next: Rect2) -> void:
	if total <= 1:
		return
	_button(prev,"‹",false,page > 0)
	_text("%d / %d" % [page+1,total],prev.end.x,prev.get_center().y+7,19,MUTED,int(next.position.x-prev.end.x))
	_button(next,"›",false,page+1 < total)


func _shop() -> void:
	_frame(LEFT,Color("183c34"))
	_text("Havel",135,73,32,GOLD,-1,SERIF)
	_text("Arms & supplies",136,99,18)
	_pages(_page,ceili(float(_offers.size())/COUNT),PREV,NEXT)
	for i in mini(COUNT,_offers.size()-_page*COUNT):
		var index := i + _page*COUNT
		var item := _offers[index]
		var rect := _row(i)
		var p := rect.position
		var width := int(rect.size.x)
		var focus := index == _selected or rect.has_point(_pointer)
		draw_rect(rect,Color("493323") if focus else Color("30282a"))
		draw_rect(rect,GOLD if focus else Color("634c3e"),false,2)
		var category := String(item.slot).capitalize()
		if item.get(&"shield", false):
			category = "Shield"
		elif item.slot == &"consumable":
			category = "Potion"
		_text(category, p.x, p.y+29, 16, MUTED, width)
		# Long handles fill a square card better on the diagonal.
		var art: Texture2D = item.icon
		if item.slot == &"weapon" and art.get_width() >= 3 * art.get_height():
			draw_set_transform(p+Vector2(width * 0.5,99), -PI/4)
			Grid.icon(self,item,Rect2(-85,-60,170,120))
			draw_set_transform(Vector2.ZERO)
		else:
			Grid.icon(self,item,Rect2(p+Vector2(5,36),Vector2(width-10,125)))
		var title: String = item.label
		if item.slot == &"ammo":
			title += " ×%d" % item.count
		var h := mini(17,int((width-10) * 17.0 / SANS.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x))
		_text(title,p.x,p.y+182,h,BONE,width)
		var amount := price(item,false)
		draw_line(p+Vector2(14,196),p+Vector2(width-14,196),BRASS)
		_text("%d gold" % amount,p.x,p.y+229,19,GOLD if amount <= gold else Color("ef9d82"),width)


func _backpack() -> void:
	_frame(RIGHT,Color("452021"))
	_text("Backpack",682,83,34,BONE,-1,SERIF)
	draw_circle(Vector2(970,71),12,GOLD,true,-1,true)
	draw_circle(Vector2(970,71),9,BRASS,true,-1,true)
	draw_rect(Rect2(968,65,4,12),GOLD)
	_text("%d gold" % gold,990,79,22,GOLD)
	_button(EXIT,"Close")
	_pages(_bag_page,_pack.pages(),BAG_PREV,BAG_NEXT)
	_text("Your goods",683,151,21,GOLD,-1,SERIF)
	Grid.draw(self,_pack,ORIGIN,_bag_page,_bag_index,_pointer)
	var item := _current()
	if not item.is_empty():
		Grid.icon(self,item,Rect2(674,526,92,85))
		var title_size := mini(22,int(238.0*22/SERIF.get_string_size(item.label,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x))
		_text(item.label,773,563,title_size,Grid.name_color(item.id,GOLD),-1,SERIF)
		_text(_hint(item),773,592,16,MUTED)
		if Pack.is_base_outfit(item):
			_text("Base outfit",1020,578,20,MUTED,202)
		else:
			var sell := _bag_index >= 0
			var amount := price(item,sell)
			_button(DEAL,("Sell" if sell else "Buy")+" · %d g" % amount,true,sell or gold>=amount)
	else:
		_text("Select an item to trade.",685,576,22,GOLD,-1,SERIF)
	draw_line(Vector2(684,621),Vector2(1225,621),BRASS)
	var tip := "Drag to sort or trade. Double-click trades one. RMB sells a stack."
	if _bag_index >= 0 and item.available > 1:
		tip = "Right-click the stack to sell all %d for %d gold." % [item.available, price(item,true) * item.available]
	_text(_notice if _notice else tip,666,660,18,_notice_color if _notice else MUTED,578)


func _draw() -> void:
	if not _pack:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("09090cd9"))
	_shop()
	_backpack()
	if _dragging:
		if _bag_index >= 0 and Grid.cell_at(_pointer, ORIGIN, _bag_page).x >= 0:
			var cell := _drop_cell()
			var local := Vector2(cell.x, cell.y - _bag_page * Pack.GRID.y)
			var box := Rect2(ORIGIN + local * Grid.CELL, Vector2(_current().size) * Grid.CELL)
			var valid := _reorder(cell, false)
			box = box.intersection(Rect2(ORIGIN, Vector2(Pack.GRID) * Grid.CELL)).grow(-2)
			draw_rect(box, ACTIVE if valid else Color("732f29"))
			draw_rect(box, GOLD if valid else Color("ff9d84"), false, 2)
			Grid.icon(self, _current(), box)
			return
		var dest := LEFT if _bag_index >= 0 else RIGHT
		draw_rect(dest,GOLD if dest.has_point(_pointer) else BRASS,false,5)
		var ghost := Rect2(_pointer-Vector2(54,37),Vector2(108,74))
		draw_rect(ghost,Color("181116da"))
		draw_rect(ghost,GOLD,false,2)
		Grid.icon(self,_current(),ghost)
