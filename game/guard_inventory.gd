extends Control
## A modal, mouse-driven paper doll and grid. All changes go through the
## normal equipment API. The live figure is isolated from the paused room.

signal equipment_changed(slot: StringName, item: StringName)
signal closed

const Guns := preload("res://actors/ember_guard/guard_firearms.gd")
const Spells := preload("res://game/spell_book.gd")
const HELMETS := preload("res://actors/ember_guard/guard_helmet_textures.gd")
const Backpack := preload("res://game/guard_backpack.gd")
const Preview := preload("res://game/workshop_preview.gd")
const SERIF := preload("res://ui/fonts/DisplaySerif.ttf")
const SANS := preload("res://ui/fonts/InterfaceSans.ttf")
const INK := Color("0f0d10")
const BRASS := Color("967047")
const GOLD := Color("ecbc74")
const PAPER := Color("ffedd3")
const MUTED := Color("c4afa0")
const SLOT_LABELS := {&"near": "Main hand", &"far": "Off hand", &"helmet": "Head", &"armor": "Body", &"legs": "Legs"}
const SLOTS := {
	&"helmet": Rect2(151,175,80,78), &"armor": Rect2(151,283,80,78), &"legs": Rect2(151,391,80,78),
	&"near": Rect2(151,504,178,80), &"far": Rect2(343,504,178,80),
}
const GRID_ORIGIN := Vector2(579, 175)
const CELL := 54
const EXIT := Rect2(1090, 73, 38, 36)
const SORT := Rect2(1023, 130, 96, 31)
const MAIN := Rect2(868, 544, 115, 40)
const OFF := Rect2(993, 544, 115, 40)

var pack := Backpack.new()
var _preview := Preview.new()
var _guard: EmberGuard
var _selected := -1
var _slot: StringName = &""
var _editable := false
var _hp := 0
var _gold := 0
var _pointer := Vector2.ZERO
var _pressed := Vector2.ZERO
var _holding := false
var _dragging := false
var _grab := Vector2i.ZERO


func _ready() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var viewport := SubViewport.new()
	viewport.name = "Viewport"
	viewport.size = Vector2i(288, 312)
	viewport.transparent_bg = true
	_preview.add_child(viewport)
	_preview.position = Vector2(238, 166)
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.inventory_view = true
	add_child(_preview)


func bind(actor: EmberGuard, ammo: Backpack.Ammo) -> void:
	_guard = actor
	pack.bind(actor, ammo)


func open(health: int, coins: int, editable: bool) -> void:
	_hp = health
	_gold = coins
	_editable = editable
	pack.reconcile()
	_slot = &""
	_selected = -1
	for item in pack.items:
		if item.available > 0:
			_selected = item.index
			break
	_holding = false
	_dragging = false
	_pointer = get_local_mouse_position()
	show()
	_preview.open(_guard)
	get_tree().paused = true
	queue_redraw()


func close() -> void:
	if not visible:
		return
	_preview.close()
	hide()
	get_tree().paused = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"yard_inventory") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _cell(pos: Vector2) -> Vector2i:
	return Vector2i(((pos - GRID_ORIGIN) / CELL).floor())


func _slot_at(pos: Vector2) -> StringName:
	for key: StringName in SLOTS:
		if SLOTS[key].has_point(pos):
			return key
	return &""


func _into_offhand() -> bool:
	return _selected >= 0 and _slot.is_empty() and pack.can_equip(_selected, &"far")


func _apply(target: StringName = &"") -> void:
	if not _editable or _selected < 0:
		return
	var item := pack.items[_selected]
	if not _slot.is_empty():
		if not pack.remove(_slot):
			return
		equipment_changed.emit(_slot, &"")
		_slot = &""
	else:
		if target.is_empty():
			target = &"near" if item.slot == &"weapon" else item.slot
		if not pack.equip(_selected, target):
			return
		_slot = target
		equipment_changed.emit(target, item.id)
	pack.reconcile()
	_preview.sync_appearance(_guard)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pointer = event.position
		if _holding and _pointer.distance_to(_pressed) > 5.0:
			_dragging = true
		queue_redraw()
		return
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	accept_event()
	_pointer = event.position
	queue_redraw()
	if not event.pressed:
		if _dragging and _holding:
			_drop()
		_dragging = false
		_holding = false
		return
	if EXIT.has_point(_pointer):
		close()
		return
	if SORT.has_point(_pointer):
		pack.arrange()
		return
	if MAIN.has_point(_pointer):
		_apply()
		return
	if OFF.has_point(_pointer) and _into_offhand():
		_apply(&"far")
		return
	var place := _slot_at(_pointer)
	var index := int(pack.worn.get(place, -1)) if not place.is_empty() else pack.item_at(_cell(_pointer))
	if index < 0:
		if not place.is_empty() and _slot.is_empty():
			_apply(place)
		return
	_slot = place
	_selected = index
	if event.double_click or event.button_index == MOUSE_BUTTON_RIGHT:
		_apply()
		return
	_pressed = _pointer
	_holding = _editable
	_grab = _cell(_pressed) - Vector2i(pack.items[index].cell) if place.is_empty() else Vector2i.ZERO


func _drop() -> void:
	var target := _slot_at(_pointer)
	if not target.is_empty():
		if _slot.is_empty():
			_apply(target)
		elif _slot != target and _slot in Backpack.HANDS and target in Backpack.HANDS and pack.swap_hands():
			_slot = target
			equipment_changed.emit(target, pack.items[_selected].id)
			_preview.sync_appearance(_guard)
		return
	var cell := _cell(_pointer) - _grab
	if not pack.fits(_selected, cell):
		return
	if not _slot.is_empty():
		_apply()
		if not _slot.is_empty():
			return
	pack.move(_selected, cell)


func _label(text: String, point: Vector2, height: int, color := PAPER, width := 0, font: Font = SANS) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if width else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font, point, text, align, width if width else -1, height, color)


func _frame(rect: Rect2, fill: Color, edge: Color, depth := 1.0) -> void:
	draw_rect(rect.grow(2.0), INK)
	draw_rect(rect, fill)
	draw_rect(rect, edge, false, depth)
	draw_line(rect.position + Vector2.ONE*2, rect.position + Vector2(rect.size.x-2,2), Color("ffffff12"))


func _diamond(p: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*radius,p+Vector2.RIGHT*radius,
		p+Vector2.DOWN*radius,p+Vector2.LEFT*radius]), color)


func _button(rect: Rect2, title: String, accent := false) -> void:
	var hover := rect.has_point(_pointer)
	var fill := Color("742f21") if accent else Color("392a23")
	_frame(rect, fill.lightened(0.13) if hover else fill, GOLD if hover else BRASS)
	_label(title, rect.position+Vector2(0,rect.size.y/2+5), 15, PAPER, int(rect.size.x))


func _icon(item: Dictionary, rect: Rect2) -> void:
	var icon: Texture2D = item.icon
	var source := icon.get_size()
	var factor := minf((rect.size.x-12)/source.x,(rect.size.y-9)/source.y)
	var area := Rect2(rect.get_center()-source*factor/2.0,source*factor)
	draw_texture_rect(icon, Rect2(area.position + Vector2(1,3),area.size), false, Color("000000aa"))
	if item.slot == &"helmet" and HELMETS.REAR.has(item.id):
		draw_texture_rect(HELMETS.REAR[item.id],area,false)
	draw_texture_rect(icon, area, false)


func _paper_doll() -> void:
	var center := Vector2(375,314)
	_frame(Rect2(244,175,277,302),Color("211c20"),Color("524034"))
	# Etched sun behind the figure. Keep all engraving inside the well.
	for i in range(12,0,-1):
		draw_circle(center, 10.8*i, Color("b76f2510"))
	for r in [104,115,122,126]:
		draw_arc(center,r,0,TAU,100,Color("a87a464a"),1.0,true)
	for i in 36:
		var axis := Vector2.UP.rotated(TAU*i/36)
		draw_line(center+axis*76,center+axis*121,Color("a87a463b"),1,true)
		if i%3 == 0:
			_diamond(center+axis*115,4,BRASS)
	for key: StringName in SLOTS:
		var box: Rect2 = SLOTS[key]
		var active := _slot == key or box.has_point(_pointer) or (_dragging and pack.can_equip(_selected,key))
		_frame(box,Color("322a28") if active else Color("19171b"),GOLD if active else BRASS,2 if active else 1)
		_label(SLOT_LABELS[key], box.position+Vector2(0,box.size.y+20),14,GOLD if active else MUTED,int(box.size.x))
		if pack.worn.has(key):
			_icon(pack.items[pack.worn[key]],box.grow(-4))
		elif key == &"far" and not _guard.two_handed_item().is_empty():
			_label("Two-handed",box.position+Vector2(0,45),14,BRASS,int(box.size.x))
		else:
			_diamond(box.get_center(),9,BRASS)
			_diamond(box.get_center(),7,INK)


func _grid() -> void:
	_frame(Rect2(GRID_ORIGIN,Vector2(Backpack.GRID)*CELL).grow(3),INK,BRASS)
	for row in Backpack.GRID.y:
		for column in Backpack.GRID.x:
			var origin := GRID_ORIGIN + Vector2(column,row)*CELL
			draw_rect(Rect2(origin+Vector2.ONE,Vector2.ONE*(CELL-2)),Color("242024"))
			_diamond(origin+Vector2.ONE*CELL/2,3,Color("453633"))
	for item in pack.items:
		if item.available <= 0:
			continue
		var box := Rect2(GRID_ORIGIN + Vector2(item.cell)*CELL, Vector2(item.size)*CELL).grow(-2)
		var focus: bool = _selected == item.index and _slot.is_empty()
		var hover := box.has_point(_pointer)
		var fill := Color("392b24") if item.slot == &"weapon" else Color("292c32")
		_frame(box, fill.lightened(0.11) if hover or focus else fill, GOLD if focus or hover else Color("635143"),2 if focus else 1)
		_icon(item,box)
		if item.available > 1 or item.slot == &"ammo":
			var count := str(item.available)
			var width := maxi(19, 6 + 8 * count.length())
			draw_rect(Rect2(box.end-Vector2(width+1,19),Vector2(width,18)),INK)
			_label(count,box.end-Vector2(width+1,5),12,PAPER,width)


func _details() -> void:
	_frame(Rect2(579,520,540,89),Color("251e1d"),Color("594233"))
	if _selected < 0:
		_label("Backpack empty",Vector2(598,556),21,GOLD,0,SERIF)
		_label("Open a chest or change gear at the Workshop.",Vector2(598,584),14,MUTED)
		return
	var item := pack.items[_selected]
	if item.slot == &"ammo":
		_label(item.label,Vector2(596,556),21,GOLD,0,SERIF)
		_label("Ammunition   /   " + item.fits,Vector2(596,585),14,MUTED)
		_label("%d in reserve" % item.available,Vector2(944,570),16,PAPER,155)
		return
	var kind: String
	if item.slot == &"weapon":
		kind = "Two-handed" if item.two_handed else "One-handed"
		kind += "   /   " + ("Ranged" if item.firearm else "Melee")
	else:
		kind = SLOT_LABELS[item.slot] + "   /   Armor"
	if not _slot.is_empty():
		kind += "   /   Equipped"
	_label(item.label,Vector2(596,556),21,GOLD,0,SERIF)
	_label(kind,Vector2(596,585),13,MUTED)
	if not _editable:
		_label("Finish action to equip",Vector2(913,571),15,MUTED)
	elif not _slot.is_empty():
		if _slot in [&"armor", &"legs"] and item.id == &"ember_guard":
			_label("Base outfit",Vector2(993,571),14,MUTED)
		else:
			_button(MAIN,"Remove")
	elif _into_offhand():
		_button(MAIN,"Main hand",true)
		_button(OFF,"Off hand")
	else:
		_button(MAIN,"Equip",true)


func _hover_item() -> void:
	var slot := _slot_at(_pointer)
	var index := int(pack.worn.get(slot, -1)) if not slot.is_empty() else pack.item_at(_cell(_pointer))
	if index < 0:
		return
	var item := pack.items[index]
	var hint: String
	if item.slot == &"ammo":
		hint = "%s   /   ×%d" % [item.fits, item.available]
	elif item.slot != &"weapon":
		hint = SLOT_LABELS[item.slot] + "   /   Armor"
	elif item.id == Guns.TESLA:
		hint = "Continuous arc   /   %d cells" % Guns.AMMUNITION[item.id].x
	elif Guns.AMMUNITION.has(item.id):
		var damage := str(Spells.projectile(item.id).damage)
		if item.id == Guns.SHOTGUN:
			damage = "%d × %s" % [Spells.SHOTGUN_SPREAD.size(), damage]
		hint = "%s damage   /   %d rounds" % [damage, Guns.AMMUNITION[item.id].x]
	elif item.two_handed:
		hint = "Two-handed   /   Heavy cut"
	else:
		hint = "One-handed   /   Combo"
	var width := maxf(SERIF.get_string_size(item.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x,
		SANS.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) + 30
	var origin := _pointer + Vector2(18, -80)
	if _pointer.x < GRID_ORIGIN.x:
		origin.x = GRID_ORIGIN.x
	origin.x = minf(origin.x, size.x - width - 12)
	_frame(Rect2(origin, Vector2(width,65)), INK, BRASS)
	_label(item.label, origin+Vector2(14,26), 17, GOLD, 0, SERIF)
	_label(hint, origin+Vector2(14,49), 13, MUTED)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a080bd4"))
	var panel := Rect2(116,52,1048,616)
	_frame(panel.grow(6),Color("211610"),Color("735234"),2)
	_frame(panel,Color("1c181b"),BRASS,2)
	draw_rect(Rect2(120,57,1040,63),Color("432020"))
	draw_rect(Rect2(120,108,1040,12),Color("361d1d"))
	draw_line(Vector2(120,120),Vector2(1160,120),BRASS,2)
	for x in [118,1162]:
		for y in [54,666]:
			var p := Vector2(x,y)
			_diamond(p,14,INK)
			_diamond(p,11,BRASS)
			_diamond(p,7,Color("57311e"))
			_diamond(p,3,GOLD)
	_label("Inventory",Vector2(149,100),33,PAPER,0,SERIF)
	_label("Ember Guard",Vector2(151,152),20,GOLD,0,SERIF)
	_label("Backpack",Vector2(579,152),20,GOLD,0,SERIF)
	_diamond(Vector2(777,90),10,Color("dc5443"))
	_diamond(Vector2(775,87),3,Color("ffb386"))
	_label("%d HP" % _hp,Vector2(797,96),17)
	draw_circle(Vector2(918,90),9,GOLD)
	draw_circle(Vector2(918,90),6,Color("b87532"))
	_diamond(Vector2(918,90),4,GOLD)
	_label("%d gold" % _gold,Vector2(938,96),17,GOLD)
	_button(EXIT,"×")
	_button(SORT,"Sort")
	draw_line(Vector2(550,139),Vector2(550,609),Color("594233"))
	_diamond(Vector2(550,374),6,BRASS)
	_paper_doll()
	_grid()
	_details()
	draw_line(Vector2(149,625),Vector2(1121,625),Color("594233"))
	_label("Drag to move or equip      •      Right-click to equip or remove",Vector2(151,650),14,MUTED)
	_label("Tab / Esc   Close",Vector2(1000,650),14,GOLD)
	if _dragging:
		_icon(pack.items[_selected],Rect2(_pointer-Vector2(60,30),Vector2(120,60)))
	elif not _holding:
		_hover_item()
