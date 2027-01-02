extends Control
## One shared price list for touch, keyboard, gamepad and mouse. Only the
## backpack's unequipped stock is for sale. Right-click sells a whole stack.
signal closed
signal balance_changed(gold: int)

const Pack := preload("res://game/guard_backpack.gd")
const Plan := preload("res://game/depth_room.gd")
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
const PREV := Rect2(391,119,55,46)
const NEXT := Rect2(527,119,55,46)
const BAG_PREV := Rect2(1022,119,55,46)
const BAG_NEXT := Rect2(1158,119,55,46)
const SORT := Rect2(867,119,110,46)
const STORE := Vector2(54,180)
const ORIGIN := Vector2(685,180)
const BUY := Rect2(389,536,202,67)
const DEAL := Rect2(1020,536,202,67)
const BUYBACK := Color("79d8c1")
const WEAPON_PRICE := {Pack.Grade.COMMON: 12, Pack.Grade.FINE: 16, Pack.Grade.RARE: 32, Pack.Grade.EPIC: 36}

var gold := 0
var _pack: Pack
var _house: Plan
var _offers: Array[Dictionary] = []
var _goods := Pack.new()
# Count purchases separately from older copies in the same shared stack.
var _bought_armor: Dictionary[int, int] = {}
var _portrait := Merchant.Idle.new()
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
	_portrait.name = "Havel"
	_portrait.scale = Vector2.ONE * 0.13
	_portrait.position = Vector2(30, 94)
	frame.add_child(_portrait)


# Sample the catalogue, never the player's duplicates or current stock.
# Each house keeps a stable selection for the current body across visits.
static func stock(pack: Pack, room_seed: int, amulet_sold := false) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = room_seed
	var armor: Array[Dictionary] = []
	var weapons: Array[Dictionary] = []
	var ammo: Array[Dictionary] = []
	for index in pack.catalog_size:
		var item := pack.items[index]
		match item.slot:
			&"armor", &"legs", &"helmet":
				if pack.armor_available(item):
					armor.append(item)
			&"weapon":
				if not pack.weapon_available(item.id):
					continue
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
	# Roll after the regular six lots so their seeded selection stays intact.
	if not amulet_sold:
		var id := EmberGuard.MANA_AMULET if rng.randi_range(0, 1) == 0 else EmberGuard.CRIT_MEDALLION
		offers.append(pack.entry(id))
	return offers


func open(pack: Pack, coins: int, house: Plan) -> void:
	_pack = pack
	_house = house
	_bought_armor.clear()
	_pack.reconcile()
	gold = coins
	_notice = ""
	_bag_index = -1
	_selected = -1
	_bag_page = 0
	_pointer = get_local_mouse_position()
	show()
	get_tree().paused = true
	_portrait.priest = house.church
	if house.church:
		_offers.assign([pack.entry(Pack.HOLY_WATER), pack.entry(Pack.POTION), pack.entry(Pack.MANA_POTION)])
	else:
		_offers = stock(pack, house.room_seed, house.amulet_sold)
	_goods.items.clear()
	_goods.quick_slots.fill(&"")
	for offer in _offers:
		_stock_item(offer, offer.count if offer.slot == &"ammo" else 1)
	_select(0)


# The shop grid is independent of the player's catalogue and equipped copies.
# A sold lot is only available for buyback once, during this visit.
func _stock_item(item: Dictionary, quantity: int, paid := 0, cell := Vector2i(-1,-1)) -> void:
	var entry := item.duplicate()
	entry.index = _goods.items.size()
	entry.stock = quantity
	entry.available = quantity
	entry.cell = Vector2i(-1,-1)
	if paid:
		entry.buyback = paid
	_goods.items.append(entry)
	if not _goods.move(entry.index, cell):
		_goods._place(entry.index)
	_page = entry.cell.y / Pack.GRID.y


func _cancel_drag() -> void:
	_holding = false
	_dragging = false
	_double_click = false
	queue_redraw()


func close() -> void:
	if visible:
		_cancel_drag()
		hide()
		_goods.items.clear()
		_selected = -1
		if not _bought_armor.is_empty():
			_pack.equip_upgrades(_bought_armor.keys())
			_bought_armor.clear()
		get_tree().paused = false
		closed.emit()


static func price(item: Dictionary, sell: bool) -> int:
	if not sell and item.has("buyback"):
		return item.buyback
	var amount := 0
	match item.slot:
		&"resource": return item.value
		# A bundle must cost more than selling its rounds back one at a time.
		&"ammo": return 1 if sell else item.count + 2
		&"consumable": amount = 12
		&"amulet": amount = 36
		&"weapon":
			if item.shield:
				amount = {&"oak_buckler": 12, &"griffin_shield": 17, &"ram_shield": 22}.get(item.id, 12)
			else:
				amount = WEAPON_PRICE[item.grade]
		_: amount = 8 + Pack.armor_bonus(item)
	return amount / 2 if sell else amount


func _current() -> Dictionary:
	if _bag_index >= 0:
		return _pack.items[_bag_index]
	return _goods.items[_selected] if _selected >= 0 else {}


func _buy(item: Dictionary, destination: Vector2i) -> void:
	# Newly acquired copies may be placed at the drop point. Never displace
	# an existing stack, including one already on another backpack page.
	var previous := {}
	for copy in _pack.items:
		if copy.available and copy.id == item.id and copy.slot == item.slot:
			previous[copy.index] = true
	_pack.collect(item.id, item.slot, item.available, item.has("buyback"), false)
	for copy in _pack.items:
		if not copy.available or copy.id != item.id or copy.slot != item.slot:
			continue
		if copy.slot in Pack.OUTFIT:
			_bought_armor[copy.index] = _bought_armor.get(copy.index, 0) + item.available
		if not previous.has(copy.index):
			_pack.move(copy.index, destination)
			_bag_page = copy.cell.y / Pack.GRID.y
			break
	# The first rows mirror _offers. Player sales follow them and never
	# consume or replenish the trading house's single shared amulet.
	var limited: bool = item.slot == &"amulet" and not item.has("buyback")
	if limited:
		_house.amulet_sold = true
		_offers.remove_at(_selected)
	if limited or item.has("buyback"):
		_goods.items.remove_at(_selected)
		for i in range(_selected, _goods.items.size()):
			_goods.items[i].index = i
		_selected = -1
		_page = mini(_page, _goods.pages() - 1)


func transact(sell_stack := false, destination := Vector2i(-1,-1)) -> bool:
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
		if _bought_armor.has(item.index):
			_bought_armor[item.index] -= quantity
			if _bought_armor[item.index] <= 0:
				_bought_armor.erase(item.index)
		_stock_item(item, quantity, amount, destination)
		gold += amount
		if item.available == 0:
			_bag_index = -1
			_bag_page = mini(_bag_page,_pack.pages()-1)
	else:
		if gold < amount:
			_notice = "Need %d more gold" % (amount-gold)
			queue_redraw()
			return false
		_buy(item, destination)
		gold -= amount
	_notice = ("Sold " if selling else "Bought ") + item.label
	if item.has("buyback"):
		_notice = "Bought back " + item.label
	if sell_stack:
		_notice += " ×%d   ·   +%d gold" % [quantity, amount]
	elif not selling and item.available > 1:
		_notice += " ×%d" % item.available
	if not selling and item.slot in Pack.OUTFIT:
		_notice += " · Upgrades equip on exit."
	_notice_color = Grid.name_color(item.id, GOLD)
	balance_changed.emit(gold)
	queue_redraw()
	return true


func _select(index: int) -> void:
	if _goods.items.is_empty():
		return
	_selected = clampi(index,0,_goods.items.size()-1)
	_page = _goods.items[_selected].cell.y / Pack.GRID.y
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


func _next_item(bag: bool, step: int) -> void:
	var source := _pack if bag else _goods
	var owned := source.items.filter(func(it): return it.available > 0)
	if owned.is_empty():
		return
	owned.sort_custom(func(a,b): return a.cell.y < b.cell.y or (a.cell.y == b.cell.y and a.cell.x < b.cell.x))
	var i := owned.find(_current())
	if i < 0:
		var page := _bag_page if bag else _page
		i = maxi(0, owned.find_custom(func(it): return it.cell.y / Pack.GRID.y == page))
	else:
		i = clampi(i + step,0,owned.size()-1)
	if bag:
		_select_bag(owned[i].index)
	else:
		_select(owned[i].index)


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
		_next_item(_bag_index < 0, 0)
	else:
		var step := 0
		for key in [&"ui_left",&"ui_right",&"ui_down",&"ui_up"]:
			if event.is_action_pressed(key):
				step = {&"ui_left":-1,&"ui_right":1,&"ui_down":3,&"ui_up":-3}[key]
		if step == 0:
			return
		_next_item(_bag_index >= 0, step)
	_pointer = Vector2(-1,-1)
	get_viewport().set_input_as_handled()


func _row(i: int) -> Rect2:
	var item := _goods.items[i]
	var local := Vector2(item.cell.x,item.cell.y % Pack.GRID.y)
	return Rect2(STORE + local * Grid.CELL,Vector2(item.size) * Grid.CELL)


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
			if _bag_index >= 0 and LEFT.has_point(_pointer):
				transact(false, Grid.cell_at(_pointer, STORE, _page) - _grab)
			elif _selected >= 0 and RIGHT.has_point(_pointer):
				transact(false, _drop_cell())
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
	if (DEAL if _bag_index >= 0 else BUY).has_point(_pointer):
		transact()
		return
	if SORT.has_point(_pointer):
		_pack.arrange()
		_bag_page = _pack.items[_bag_index].cell.y / Pack.GRID.y if _bag_index >= 0 else 0
		return
	if BAG_PREV.has_point(_pointer) or BAG_NEXT.has_point(_pointer):
		_bag_page = clampi(_bag_page+(-1 if BAG_PREV.has_point(_pointer) else 1),0,_pack.pages()-1)
		_bag_index = -1
		return
	if LEFT.has_point(_pointer):
		if PREV.has_point(_pointer) or NEXT.has_point(_pointer):
			_page = clampi(_page + (-1 if PREV.has_point(_pointer) else 1),0,_goods.pages()-1)
			_selected = -1
			return
		var cell := Grid.cell_at(_pointer, STORE, _page)
		var index := _goods.item_at(cell)
		if index < 0:
			return
		_select(index)
		_grab = cell - Vector2i(_goods.items[index].cell)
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
	var width := SANS.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
	var height := mini(24, int((rect.size.x-12) * 24 / width))
	_text(title, rect.position.x, rect.get_center().y + height * 0.33, height, BONE if enabled else MUTED, int(rect.size.x))


func _hint(item: Dictionary) -> String:
	if item.slot == &"ammo":
		return item.fits
	if item.slot == &"resource":
		return "Crafting material"
	if item.slot == &"consumable":
		return item.description
	return (_pack if _pack else _goods).equipment_stats(item)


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


func _details(bag: bool) -> void:
	var origin := ORIGIN if bag else STORE
	var pack := _pack if bag else _goods
	var page := _bag_page if bag else _page
	var selected := _bag_index if bag else _selected
	var button := DEAL if bag else BUY
	var hover := pack.item_at(Grid.cell_at(_pointer, origin, page))
	var index := hover if hover >= 0 and not _dragging else selected
	draw_line(Vector2(origin.x,621),Vector2(origin.x+540,621),BRASS)
	if index < 0:
		var prompt := "Drop here to buy" if bag else "Drop here to sell"
		_text(prompt,origin.x,578,23,GOLD if _dragging else MUTED,540,SERIF)
		return
	var item := pack.items[index]
	Grid.icon(self,item,Rect2(origin.x-11,526,92,85))
	var title: String = item.label
	if not bag and item.available > 1:
		title += " ×%d" % item.available
	var title_size := mini(22,int(238.0*22/SERIF.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x))
	var x := origin.x+88
	if item.grade:
		_text(Grid.grade_label(item),x,546,14,Grid.GRADE_COLORS[item.grade])
	_text(title,x,573 if item.grade else 563,title_size,Grid.name_color(item.id,GOLD),-1,SERIF)
	_text(_hint(item),x,598 if item.grade else 592,16,MUTED)
	var amount := price(item, bag)
	var action := "Sell" if bag else ("Buy back" if item.has("buyback") else "Buy")
	if selected == index:
		_button(button,"%s · %d g" % [action, amount],true,bag or gold >= amount)
	else:
		_text("%d gold" % amount,button.position.x,578,22,GOLD if bag or gold >= amount else Color("ef9d82"),202)


func _shop() -> void:
	_frame(LEFT,Color("302443") if _house.church else Color("183c34"))
	_text("Father Elias" if _house.church else "Havel",135,73,32,GOLD,-1,SERIF)
	_text("Village priest" if _house.church else "Arms & supplies",136,99,18)
	_text("Holy water & potions" if _house.church else "Merchant’s goods",52,151,21,GOLD,-1,SERIF)
	_pages(_page,_goods.pages(),PREV,NEXT)
	Grid.draw(self,_goods,STORE,_page,_selected,_pointer)
	for i in range(_offers.size(), _goods.items.size()):
		if _goods.items[i].cell.y / Pack.GRID.y == _page:
			draw_rect(_row(i).grow(-4),BUYBACK,false,2)
	_details(false)
	if _goods.items.size() > _offers.size():
		_text("Buy back teal items at the sale price until you leave.",36,660,18,BUYBACK,578)
	else:
		_text("Drag between bags or double-click to trade.",36,660,18,MUTED,578)


func _backpack() -> void:
	_frame(RIGHT,Color("452021"))
	_text("Shared bag" if _pack.shared_with_party() else "Backpack",682,83,34,BONE,-1,SERIF)
	draw_circle(Vector2(970,71),12,GOLD,true,-1,true)
	draw_circle(Vector2(970,71),9,BRASS,true,-1,true)
	draw_rect(Rect2(968,65,4,12),GOLD)
	_text("%d gold" % gold,990,79,22,GOLD)
	_button(EXIT,"Close")
	_pages(_bag_page,_pack.pages(),BAG_PREV,BAG_NEXT)
	_text("Your goods",683,151,21,GOLD,-1,SERIF)
	_button(SORT,"Sort")
	Grid.draw(self,_pack,ORIGIN,_bag_page,_bag_index,_pointer)
	_details(true)
	var tip := "Drag to rearrange. Right-click to sell a whole stack."
	if _bag_index >= 0 and _current().available > 1:
		var item := _current()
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
