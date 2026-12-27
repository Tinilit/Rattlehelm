extends Control
## One shared price list for touch, keyboard, gamepad and mouse. Only the
## backpack's unequipped stock is for sale. A sale always removes one copy.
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
const EXIT := Rect2(1067, 45, 148, 65)
const BUY := Rect2(365, 142, 170, 66)
const SELL := Rect2(545, 142, 170, 66)
const PREV := Rect2(917, 142, 90, 66)
const NEXT := Rect2(1125, 142, 90, 66)
const DEAL := Rect2(922, 579, 293, 82)
const COUNT := 8

var gold := 0
var _pack: Pack
var _selling := false
var _page := 0
var _selected := -1
var _offers: Array[Dictionary] = []
var _notice := ""


func _ready() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func open(pack: Pack, coins: int) -> void:
	_pack = pack
	_pack.reconcile()
	gold = coins
	_switch(false)
	show()
	get_tree().paused = true


func close() -> void:
	if visible:
		hide()
		get_tree().paused = false
		closed.emit()


func _switch(sell: bool) -> void:
	_selling = sell
	_page = 0
	_selected = 0
	_notice = ""
	_refresh()


func _refresh() -> void:
	_offers.clear()
	for item in _pack.items:
		if item.id == &"ember_guard":
			continue
		if _selling:
			if item.available <= 0 or item.slot == &"ammo":
				continue
		elif item.index >= _pack.catalog_size or item.slot == &"resource":
			continue
		_offers.append(item)
	_selected = mini(_selected, _offers.size()-1)
	_page = maxi(0, _selected / COUNT)
	queue_redraw()


static func _armor(item: Dictionary) -> int:
	return EmberGuard.armor_value(&"torso" if item.slot == &"armor" else item.slot, item.id)


static func price(item: Dictionary, sell: bool) -> int:
	var amount := 0
	match item.slot:
		&"resource": return item.value
		&"ammo": return 6
		&"weapon":
			amount = 16
			if item.id == &"ruby_staff":
				amount = 36
			elif item.shield:
				amount = 12 + EmberGuard.shield_value(item.id) - 60
			elif item.two_handed:
				amount = 32
			elif item.firearm:
				amount = 22
		_: amount = 8 + _armor(item)
	return amount / 2 if sell else amount


func transact() -> bool:
	if not visible or _selected < 0 or _selected >= _offers.size():
		return false
	var item := _offers[_selected]
	var amount := price(item, _selling)
	if _selling:
		if not _pack.sell(item.index):
			return false
		gold += amount
	else:
		if gold < amount:
			return false
		_pack.collect(item.id, item.slot, item.get(&"count", 1))
		gold -= amount
	_notice = ("Sold " if _selling else "Bought ") + item.label
	balance_changed.emit(gold)
	var exhausted: bool = _selling and item.available == 0
	_refresh()
	# Never let a second tap sell an unrelated item that moved into this row.
	if exhausted:
		_selected = -1
	return true


func _select(index: int) -> void:
	if _offers.is_empty():
		return
	_selected = clampi(index, 0, _offers.size()-1)
	_page = _selected / COUNT
	_notice = ""
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"yard_inventory"):
		close()
	elif event.is_action_pressed(&"ui_accept"):
		transact()
	elif event.is_action_pressed(&"ui_left"):
		_select(_selected-1)
	elif event.is_action_pressed(&"ui_right"):
		_select(_selected+1)
	elif event.is_action_pressed(&"ui_up"):
		_select(_selected-2)
	elif event.is_action_pressed(&"ui_down"):
		_select(_selected+2)
	elif event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"yard_far_attack"):
		_switch(not _selling)
	else:
		return
	get_viewport().set_input_as_handled()


func _row(i: int) -> Rect2:
	return Rect2(365 + 431*(i%2), 223 + 87*(i/2), 419, 78)


func _gui_input(event: InputEvent) -> void:
	# Touch already produces mouse events on Web. Handle one stream per tap.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_click(event.position)
		accept_event()


func _click(point: Vector2) -> void:
	if EXIT.has_point(point):
		close()
	elif BUY.has_point(point) or SELL.has_point(point):
		_switch(SELL.has_point(point))
	elif PREV.has_point(point) and _page > 0:
		_select((_page-1)*COUNT)
	elif NEXT.has_point(point) and (_page+1)*COUNT < _offers.size():
		_select((_page+1)*COUNT)
	elif DEAL.has_point(point):
		transact()
	else:
		for i in mini(COUNT, _offers.size() - _page * COUNT):
			if _row(i).has_point(point):
				_select(_page*COUNT+i)
				return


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
		return "Material   ·   Sell one"
	if item.slot != &"weapon":
		return "%s   ·   %d%% armor" % [String(item.slot).capitalize(), _armor(item)]
	if item.shield:
		return "Main hand   ·   %d%% block" % EmberGuard.shield_value(item.id)
	if item.id == &"ruby_staff":
		return "Chain lightning   ·   2 s"
	return "Two hands" if item.two_handed else "One hand"


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("09090cd9"))
	draw_rect(Rect2(39,25,1202,670),PANEL)
	draw_rect(Rect2(41,27,1198,100),Color("183c34"))
	draw_rect(Rect2(39,25,1202,670),BRASS,false,3)
	draw_line(Vector2(41,127),Vector2(1239,127),BRASS,2)
	draw_line(Vector2(342,146),Vector2(342,661),Color("5d4535"),2)
	_text("Trader’s House",72,91,40,BONE,-1,SERIF)
	draw_circle(Vector2(840,76),15,GOLD,true,-1,true)
	draw_circle(Vector2(840,76),11,BRASS,true,-1,true)
	draw_rect(Rect2(838,69,4,14),GOLD)
	_text("%d gold" % gold,870,86,28,GOLD)
	_button(EXIT,"Close")
	var art := Merchant.PORTRAIT
	var extent := art.get_size() * (279.0 / art.get_width())
	draw_texture_rect(art,Rect2(Vector2(53,161),extent),false)
	_text("Havel",45,579,34,GOLD,291,SERIF)
	_text("Arms & supplies",45,618,21,MUTED,291)
	_button(BUY,"Buy",not _selling)
	_button(SELL,"Sell",_selling)
	var pages := maxi(1,ceili(float(_offers.size())/COUNT))
	if pages > 1:
		_button(PREV,"‹",false,_page>0)
		_text("%d / %d" % [_page+1,pages],1007,184,22,MUTED,118)
		_button(NEXT,"›",false,_page+1<pages)
	if _offers.is_empty():
		_text("No spare gear or materials",365,381,28,MUTED,850)
		return
	for i in mini(COUNT, _offers.size() - _page*COUNT):
		var index := _page*COUNT+i
		var item := _offers[index]
		var row := _row(i)
		var pos := row.position
		draw_rect(row,Color("493323") if index == _selected else Color("30282a"))
		draw_rect(row,GOLD if index == _selected else Color("5c4539"),false,2)
		var icon: Texture2D = item.icon
		var dims := icon.get_size() * minf(96.0/icon.get_width(),60.0/icon.get_height())
		draw_texture_rect(icon,Rect2(pos+Vector2(55,39)-dims*0.5,dims),false)
		var title: String = item.label
		var count := int(item.available if _selling else item.get(&"count",1))
		if count > 1:
			title += " ×%d" % count
		var font_size := mini(22, int(244.0 * 22 / SANS.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x))
		_text(title,pos.x+113,pos.y+32,font_size)
		_text(_hint(item),pos.x+113,pos.y+59,17,MUTED)
		_text(str(price(item,_selling)),pos.x+355,pos.y+47,23,GOLD,56)
	if _selected < 0:
		_text(_notice,365,610,26,GOLD,-1,SERIF)
		_text("Select another item to sell.",365,646,19,MUTED)
		return
	var current := _offers[_selected]
	var amount := price(current,_selling)
	var enough := _selling or amount <= gold
	_text(current.label,365,610,26,GOLD,-1,SERIF)
	var note := "Equipped items stay with you." if _selling else "Purchases go to your backpack."
	if current.id == &"ruby_staff" and not _selling:
		note = "Chain lightning strikes up to 3 enemies. No book needed."
	_text(_notice if not _notice.is_empty() else note,365,646,19,MUTED)
	var action := ("Sell" if _selling else "Buy") + "  ·  %d gold" % amount
	_button(DEAL,action if enough else "Not enough gold",true,enough)
