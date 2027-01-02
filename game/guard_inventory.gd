extends Control
## A modal paper doll and backpack. All changes go through the
## normal equipment API. The live figure is isolated from the paused room.

signal equipment_changed(slot: StringName, item: StringName)
signal closed

const Spells := preload("res://game/spell_book.gd")
const Book := preload("res://game/recipe_book.gd")
const Grid := preload("res://game/bag_grid.gd")
const Backpack := preload("res://game/guard_backpack.gd")
const Preview := preload("res://game/workshop_preview.gd")
const BodyPicker := preload("res://game/body_picker.gd")
const SERIF := preload("res://ui/fonts/DisplaySerif.ttf")
const SANS := preload("res://ui/fonts/InterfaceSans.ttf")
const INK := Color("0f0d10")
const BRASS := Color("967047")
const GOLD := Color("ecbc74")
const PAPER := Color("ffedd3")
const MUTED := Color("c4afa0")
const MANA_BLUE := Color("8ecaff")
const PLAYER_COLORS := [Color.WHITE, Color("ffcd71"), Color("66ebce"), Color("98c5ff"), Color("f79ac4")]
const SLOT_LABELS := {&"near": "Main hand", &"far": "Off hand", &"helmet": "Head",
	&"amulet": "Amulet", &"armor": "Body", &"legs": "Legs"}
const SLOTS := {
	&"helmet": Rect2(151,175,80,55), &"amulet": Rect2(151,256,80,55),
	&"armor": Rect2(151,337,80,55), &"legs": Rect2(151,418,80,55),
	&"near": Rect2(151,504,178,80), &"far": Rect2(343,504,178,80),
}
const GRID_ORIGIN := Vector2(579, 175)
const CELL := Grid.CELL
const BOOK := Rect2(399,68,181,40)
const TOUCH_BOOK := Rect2(527,17,199,92)
const PRESETS := [Rect2(661,68,44,40), Rect2(712,68,44,40)]
const TOUCH_PRESETS := [Rect2(30,17,96,92), Rect2(136,17,96,92)]
const EXIT := Rect2(1090, 73, 38, 36)
const PREV := Rect2(797, 130, 54, 31)
const NEXT := Rect2(935, 130, 54, 31)
const SORT := Rect2(1023, 130, 96, 31)
const MAIN := Rect2(868, 544, 115, 40)
const OFF := Rect2(993, 544, 115, 40)
# The Web game letterboxes the same 1280 × 720 playfield in both orientations.
# Each touch card is one selectable stack, independent of its desktop footprint.
const TOUCH_SLOTS := {
	&"helmet": Rect2(32, 126, 158, 90), &"amulet": Rect2(32, 228, 158, 90),
	&"armor": Rect2(32, 330, 158, 90), &"legs": Rect2(32, 432, 158, 90),
	&"near": Rect2(32, 548, 226, 140), &"far": Rect2(270, 548, 226, 140),
}
const TOUCH_COUNT := 15
const TOUCH_MAIN := Rect2(900, 560, 162, 116)
const TOUCH_OFF := Rect2(1076, 560, 162, 116)
const TOUCH_EXIT := Rect2(1050, 17, 198, 92)
const TOUCH_PREV := Rect2(740, 17, 98, 92)
const TOUCH_NEXT := Rect2(926, 17, 98, 92)

var pack := Backpack.new()
var book := Book.new()
var _direct_book := false
var touch_mode := false
var player_slot := 0
# Extra pointers never borrow the opener's selection, grab offset or mouse.
var _drags: Dictionary[int, Dictionary] = {}
var _page := 0
var _preview := Preview.new()
var _bodies := BodyPicker.new()
var _guard: EmberGuard
var _selected := -1
var _slot: StringName = &""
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
	add_child(_bodies)
	_bodies.changed.connect(func() -> void:
		if not _slot.is_empty() and pack.worn.get(_slot, -1) != _selected:
			_slot = &""
			_selected = -1
		_holding = false
		_dragging = false
		_preview.sync_appearance(_guard)
		queue_redraw())
	add_child(book)
	book.hide()
	book.crafted.connect(_on_crafted)


func bind(actor: EmberGuard, ammo: Backpack.Ammo, allowed: Callable, shared: Backpack = null, player := 1) -> void:
	_guard = actor
	if shared:
		player_slot = player
	pack.bind(actor, ammo, shared, player)
	book.bind(pack, allowed)


func open(health: int, coins: int, recipes := false) -> void:
	_hp = health
	_gold = coins
	_page = 0
	_preview.position = Vector2(204, 171) if touch_mode else Vector2(238, 166)
	_bodies.bind(_guard, touch_mode)
	_bodies.position = Vector2(205, 126) if touch_mode else Vector2(151, 129)
	_bodies.size = Vector2(291, 54) if touch_mode else Vector2(167, 34)
	pack.reconcile()
	_slot = &""
	_selected = -1
	for item in pack.items:
		if item.available > 0:
			_selected = item.index
			break
	_pointer = get_local_mouse_position()
	_direct_book = recipes
	show()
	get_tree().paused = true
	_show_recipes(recipes)


func _show_recipes(recipes: bool) -> void:
	# Change only the contents of the left well. The bag keeps its page,
	# selected stack, cell positions and input handlers throughout.
	_holding = false
	_dragging = false
	_preview.visible = not recipes
	_bodies.visible = not recipes
	_preview.set_physics_process(not recipes)
	book.visible = recipes
	if recipes:
		book.fit(touch_mode)
	else:
		_preview.open(_guard)
	queue_redraw()


func _toggle_book() -> void:
	_direct_book = false
	_show_recipes(not book.visible)


func _on_crafted(_id: StringName) -> void:
	refresh_items()


func refresh_items() -> void:
	if _selected >= 0 and _slot.is_empty() and pack.items[_selected].available == 0:
		cancel_drag(player_slot)
		_selected = -1
	for slot: int in _drags.keys():
		var drag := _drags[slot]
		var item := pack.items[drag.index]
		if item.available <= 0 or item.cell != drag.origin:
			cancel_drag(slot)
	queue_redraw()


func close() -> void:
	if not visible:
		return
	if _preview.visible:
		_preview.close()
	_drags.clear()
	cancel_drag(player_slot)
	book.hide()
	hide()
	get_tree().paused = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var shortcut := Backpack.quick_key(event)
	if shortcut >= 0:
		get_viewport().set_input_as_handled()
		_assign_quick(shortcut)
	elif event.is_action_pressed(&"yard_craft"):
		get_viewport().set_input_as_handled()
		if _direct_book:
			close()
		else:
			_toggle_book()
	elif book.visible and book.navigate(event):
		get_viewport().set_input_as_handled()
	elif not book.visible and event.is_action_pressed(&"yard_preset"):
		get_viewport().set_input_as_handled()
		_switch_preset()
	elif event.is_action_pressed(&"yard_inventory") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _switch_preset() -> void:
	if not _drags.is_empty() or not pack.switch_preset():
		return
	# Either hand or a loose item may now occupy a different slot.
	_holding = false
	_dragging = false
	_selected = -1
	_slot = &""
	equipment_changed.emit(&"near", _guard.held_item(&"near"))
	_preview.sync_appearance(_guard)
	queue_redraw()


func _choose_preset(point: Vector2) -> bool:
	if book.visible:
		return false
	var tabs := TOUCH_PRESETS if touch_mode else PRESETS
	for i in tabs.size():
		if tabs[i].has_point(point):
			if i != pack.active_preset:
				_switch_preset()
			return true
	return false


func _cell(pos: Vector2) -> Vector2i:
	return Grid.cell_at(pos, GRID_ORIGIN, _page)


func _slot_at(pos: Vector2) -> StringName:
	if book.visible:
		return &""
	for key: StringName in SLOTS:
		if SLOTS[key].has_point(pos):
			return key
	return &""


func _into_offhand() -> bool:
	return _selected >= 0 and _slot.is_empty() and pack.can_equip(_selected, &"far")


func _offhand_only() -> bool:
	return _into_offhand() and not pack.can_equip(_selected, &"near")


func _free_hand() -> StringName:
	# A two-handed weapon occupies both hands but only has one worn entry.
	if _guard.two_handed_item().is_empty():
		for hand: StringName in Backpack.HANDS:
			if not pack.worn.has(hand) and pack.can_equip(_selected, hand):
				return hand
	return &""


func _selected_consumable() -> bool:
	return _selected >= 0 and _slot.is_empty() and pack.items[_selected].slot == &"consumable"


func _quick_rect(slot: int) -> Rect2:
	if touch_mode:
		return Rect2(892 + 88 * slot, 566, 80, 104)
	return Rect2(857 + 64 * slot, 546, 56, 54)


func _quick_at(point: Vector2) -> int:
	if _selected_consumable():
		for i in pack.quick_slots.size():
			if _quick_rect(i).has_point(point):
				return i
	return -1


func _assign_quick(slot: int, toggle := true) -> void:
	if not _selected_consumable() or _claimed(_selected):
		return
	var clear: bool = toggle and pack.items[_selected].id == pack.quick_slots[slot]
	pack.select_consumable(-1 if clear else _selected, slot)
	queue_redraw()


func _draw_shortcuts(item: Dictionary) -> void:
	# During a shared session the four choices here are neutral controls.
	# Only the local browser displays the player's actual assignments.
	if not touch_mode:
		_label("Assign or clear  ·  1–4", Vector2(858,539), 14, MUTED)
	for i in pack.quick_slots.size():
		var rect := _quick_rect(i)
		var id := pack.quick_slots[i]
		var current: bool = not player_slot and id == item.id
		var hover := not touch_mode and rect.has_point(_pointer)
		_frame(rect, Color("703120") if current or hover else Color("342525"),
			GOLD if current or hover else BRASS, 3 if current else 1)
		if player_slot or id.is_empty():
			var height := 32 if touch_mode else 23
			_label(str(i + 1), rect.position + Vector2(0, rect.size.y / 2 + height * .33),
				height, PAPER, int(rect.size.x), SERIF)
		else:
			_icon(pack.entry(id), rect.grow(-3))
			Grid.quick_marker(self, rect, i, 25 if touch_mode else 17)


func _apply(target: StringName = &"") -> void:
	if _selected < 0 or (_slot.is_empty() and _claimed(_selected)):
		return
	var item := pack.items[_selected]
	if item.slot == &"consumable":
		if not target.is_empty():
			return
		var shortcut := pack.quick_slots.find(item.id)
		if shortcut < 0:
			shortcut = pack.quick_slots.find(&"")
		if shortcut >= 0:
			_assign_quick(shortcut)
		return
	if not _slot.is_empty():
		if not pack.remove(_slot):
			return
		equipment_changed.emit(_slot, &"")
		_slot = &""
	else:
		if target.is_empty():
			target = item.slot
			if item.slot == &"weapon":
				target = &"far" if _offhand_only() else &"near"
		if not pack.equip(_selected, target):
			return
		_slot = target
		equipment_changed.emit(target, item.id)
	pack.reconcile()
	if _preview.visible:
		_preview.sync_appearance(_guard)
	queue_redraw()


func _claimed(index: int) -> bool:
	for drag in _drags.values():
		if drag.index == index:
			return true
	return false


func cancel_drag(player: int) -> void:
	if player == player_slot:
		_holding = false
		_dragging = false
	else:
		_drags.erase(player)
	queue_redraw()


func shared_pointer(player: int, point: Vector2, button: int, pressed: bool) -> void:
	if not visible or button not in [0, MOUSE_BUTTON_LEFT]:
		return
	if button == MOUSE_BUTTON_LEFT and pressed:
		cancel_drag(player)
		var cell := _cell(point)
		var index := pack.item_at(cell)
		if index < 0 or _claimed(index) or (_holding and _slot.is_empty() and _selected == index):
			return
		var origin: Vector2i = pack.items[index].cell
		_drags[player] = {index = index, origin = origin, grab = cell - origin, point = point, start = point}
	elif _drags.has(player):
		var drag := _drags[player]
		drag.point = point
		if button == MOUSE_BUTTON_LEFT:
			_drags.erase(player)
			# Keep the original cells occupied until release. Recheck the destination
			# against every earlier drop, even those in the very same network batch.
			var item := pack.items[drag.index]
			if point.distance_to(drag.start) > 5 and item.available > 0 and item.cell == drag.origin:
				pack.move(drag.index, _cell(point) - Vector2i(drag.grab))
	else:
		return
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if touch_mode:
		# Godot sends the first finger as a mouse button on both native and
		# Web touchscreens. Consume only that stream to avoid double equips.
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if event.pressed:
				_touch(event.position)
		return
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
		if _holding and (_dragging or _pointer.distance_to(_pressed) > 5.0):
			_drop()
		_dragging = false
		_holding = false
		return
	if BOOK.has_point(_pointer):
		_toggle_book()
		return
	if _choose_preset(_pointer):
		return
	if EXIT.has_point(_pointer):
		close()
		return
	if (not _drags.is_empty() or _holding) and (PREV.has_point(_pointer) or NEXT.has_point(_pointer) or SORT.has_point(_pointer)):
		return
	if PREV.has_point(_pointer) or NEXT.has_point(_pointer):
		_page = clampi(_page + (-1 if PREV.has_point(_pointer) else 1), 0, pack.pages()-1)
		_selected = -1
		_slot = &""
		return
	if SORT.has_point(_pointer):
		_page = 0
		pack.arrange()
		return
	var shortcut := _quick_at(_pointer)
	if shortcut >= 0:
		_assign_quick(shortcut)
		return
	if MAIN.has_point(_pointer) and not _selected_consumable():
		if not _offhand_only():
			_apply()
		return
	if OFF.has_point(_pointer) and _into_offhand():
		_apply(&"far")
		return
	var place := _slot_at(_pointer)
	var index := int(pack.worn.get(place, -1)) if not place.is_empty() else pack.item_at(_cell(_pointer))
	if place.is_empty() and _claimed(index):
		return
	if index < 0:
		if not place.is_empty() and _slot.is_empty():
			_apply(place)
		return
	_slot = place
	_selected = index
	if event.double_click or event.button_index == MOUSE_BUTTON_RIGHT:
		_apply(_free_hand() if event.button_index == MOUSE_BUTTON_LEFT and place.is_empty() else &"")
		return
	_pressed = _pointer
	_holding = not Backpack.is_base_outfit(pack.items[index])
	_grab = _cell(_pressed) - Vector2i(pack.items[index].cell) if place.is_empty() else Vector2i.ZERO


func _drop() -> void:
	var shortcut := _quick_at(_pointer)
	if shortcut >= 0:
		_assign_quick(shortcut, false)
		return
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
	if cell.y < _page * Backpack.GRID.y or not pack.fits(_selected, cell):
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
	Grid.icon(self,item,rect)


func _draw_presets() -> void:
	if not touch_mode:
		_label("Set [E]", Vector2(590,94), 15, PAPER, 65)
	var tabs := TOUCH_PRESETS if touch_mode else PRESETS
	for i in tabs.size():
		var rect: Rect2 = tabs[i]
		var active := i == pack.active_preset
		var title := "I" if i == 0 else "II"
		if touch_mode:
			_touch_button(rect, "Set " + title, active)
		else:
			_button(rect, title, active)
		if active:
			draw_rect(rect, GOLD, false, 3 if touch_mode else 2)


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
		_label(SLOT_LABELS[key], box.position+Vector2(0,box.size.y+18),14,GOLD if active else MUTED,int(box.size.x))
		if pack.worn.has(key):
			_icon(pack.items[pack.worn[key]],box.grow(-4) if key in Backpack.HANDS else box)
			Grid.grade_marker(self,pack.items[pack.worn[key]],box)
		elif key == &"far" and not _guard.two_handed_item().is_empty():
			_label("Two-handed",box.position+Vector2(0,45),14,BRASS,int(box.size.x))
		else:
			_diamond(box.get_center(),9,BRASS)
			_diamond(box.get_center(),7,INK)


func _grid() -> void:
	Grid.draw(self,pack,GRID_ORIGIN,_page,_selected if _slot.is_empty() else -1,_pointer,player_slot == 0)


func _details() -> void:
	_frame(Rect2(579,520,540,89),Color("251e1d"),Color("594233"))
	if _selected < 0:
		_label("Select an item",Vector2(598,556),21,GOLD,0,SERIF)
		_label("Choose an item to view its details.",Vector2(598,584),14,MUTED)
		return
	var item := pack.items[_selected]
	if item.slot == &"consumable":
		_label(item.label,Vector2(596,548),21,Grid.name_color(item.id,GOLD),0,SERIF)
		draw_multiline_string(SANS, Vector2(596,573), Backpack.consumable_details(item.id),
			HORIZONTAL_ALIGNMENT_LEFT, 260, 15, 2, MUTED)
		_draw_shortcuts(item)
		return
	if item.slot == &"resource":
		_label(item.label,Vector2(596,556),21,GOLD,0,SERIF)
		_label(_description(item),Vector2(596,585),15,MUTED)
		_label("×%d" % item.available,Vector2(944,570),19,PAPER,155)
		return
	if item.slot == &"ammo":
		_label(item.label,Vector2(596,556),21,GOLD,0,SERIF)
		_label("Ammunition   /   " + item.fits,Vector2(596,585),14,MUTED)
		_label("%d in reserve" % item.available,Vector2(944,570),16,PAPER,155)
		return
	_label(Grid.grade_label(item),Vector2(596,542),14,Grid.GRADE_COLORS[item.grade])
	_label(item.label,Vector2(596,568),21,Grid.name_color(item.id,GOLD),0,SERIF)
	_label(_description(item),Vector2(596,593),15,MUTED)
	if not pack.fits_body(item):
		_label("Ember Guard only",Vector2(933,571),16,MUTED,178)
	elif not _slot.is_empty():
		if Backpack.is_base_outfit(item):
			_label("Base outfit",Vector2(993,571),14,MUTED)
		else:
			_button(MAIN,"Remove")
	elif _into_offhand():
		if not _offhand_only():
			_button(MAIN,"Main hand",true)
		_button(OFF,"Off hand",_offhand_only())
	else:
		_button(MAIN,"Equip",true)


func _description(item: Dictionary) -> String:
	if item.slot == &"consumable":
		return item.description
	if item.slot == &"ammo":
		return "%d in reserve" % item.available
	if item.slot == &"resource":
		return "Material   /   %d gold each" % item.value
	return pack.equipment_stats(item)


func _hover_item() -> void:
	var slot := _slot_at(_pointer)
	var index := int(pack.worn.get(slot, -1)) if not slot.is_empty() else pack.item_at(_cell(_pointer))
	if index < 0:
		return
	var item := pack.items[index]
	var hint := _description(item)
	if item.slot == &"ammo":
		hint = "%s   /   ×%d" % [item.fits, item.available]
	var title: String = item.label
	if item.grade:
		title += "  ·  " + Grid.grade_label(item)
	var width := maxf(SERIF.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x,
		SANS.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) + 30
	var origin := _pointer + Vector2(18, -80)
	if _pointer.x < GRID_ORIGIN.x:
		origin.x = GRID_ORIGIN.x
	origin.x = minf(origin.x, size.x - width - 12)
	_frame(Rect2(origin, Vector2(width,65)), INK, BRASS)
	_label(title, origin+Vector2(14,26), 17, Grid.name_color(item.id, GOLD), 0, SERIF)
	_label(hint, origin+Vector2(14,49), 13, MUTED)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a080bd4"))
	if touch_mode:
		_draw_touch()
		return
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
	if player_slot:
		_label("P%d" % player_slot,Vector2(149,100),30,PLAYER_COLORS[player_slot],0,SERIF)
	_label("Inventory",Vector2(204 if player_slot else 149,100),33,PAPER,0,SERIF)
	_button(BOOK,"Equipment" if book.visible else "Recipe book   [J]",true)
	if not book.visible:
		_draw_presets()
		_draw_protection(Vector2(324,152), 218, 16)
		if _guard.body_type() == &"smith":
			_label(BodyPicker.SMITH_CAPTION,Vector2(244,494),14,GOLD,277)
		_paper_doll()
	_label("Shared bag" if player_slot else "Backpack",Vector2(579,152),20,GOLD,0,SERIF)
	_diamond(Vector2(777,90),10,Color("dc5443"))
	_diamond(Vector2(775,87),3,Color("ffb386"))
	_label("%d HP" % _hp,Vector2(797,96),17)
	draw_circle(Vector2(918,90),9,GOLD)
	draw_circle(Vector2(918,90),6,Color("b87532"))
	_diamond(Vector2(918,90),4,GOLD)
	_label("%d gold" % _gold,Vector2(938,96),17,GOLD)
	_button(EXIT,"×")
	var pages := pack.pages()
	_page = mini(_page, pages - 1)
	if pages > 1:
		_button(PREV, "‹")
		_label("%d / %d" % [_page+1, pages], Vector2(851,152), 16, GOLD, 84)
		_button(NEXT, "›")
	_button(SORT,"Sort")
	draw_line(Vector2(550,139),Vector2(550,609),Color("594233"))
	_diamond(Vector2(550,374),6,BRASS)
	_grid()
	_details()
	draw_line(Vector2(149,625),Vector2(1121,625),Color("594233"))
	var hint := "Drag to move or equip      •      Right-click to equip or remove"
	if player_slot:
		hint = "Everyone can drag items in the bag      •      P%d can equip items and manage recipes" % player_slot
	if _selected_consumable():
		hint = "Press 1–4 or drag to a slot     •     Pick the same slot again to clear it"
	_label(hint,Vector2(151,650),14,MUTED)
	_label("Tab / Esc   Close",Vector2(1000,650),14,GOLD)
	if player_slot and (_holding or not _drags.is_empty()):
		for player in _drags:
			var drag := _drags[player]
			_draw_drag(player, pack.items[drag.index], drag.point, drag.grab, true)
		if _holding:
			_draw_drag(player_slot, pack.items[_selected], _pointer, _grab, _slot.is_empty())
	elif _dragging:
		_icon(pack.items[_selected],Rect2(_pointer-Vector2(60,30),Vector2(120,60)))
	elif not _holding:
		_hover_item()


func _draw_drag(player: int, item: Dictionary, point: Vector2, grab: Vector2i, from_bag: bool) -> void:
	var color: Color = PLAYER_COLORS[player]
	var extent := Vector2(item.size) * CELL
	if from_bag:
		var origin := Vector2(item.cell.x, item.cell.y % Backpack.GRID.y)
		var source := Rect2(GRID_ORIGIN + origin * CELL, extent).grow(-2)
		draw_rect(source, Color("0a080bbf"))
		draw_rect(source, color, false, 2)
	var cell := _cell(point) - grab
	var valid := cell.y >= _page * Backpack.GRID.y and pack.fits(item.index, cell)
	if valid:
		var local := Vector2(cell.x, cell.y % Backpack.GRID.y)
		var target := Rect2(GRID_ORIGIN + local * CELL, extent).grow(-1)
		draw_rect(target, Color(color, 0.25))
		draw_rect(target, color, false, 2)
	var box := Rect2(point - (Vector2(grab) + Vector2.ONE * 0.5) * CELL, extent).grow(-4)
	var blocked := not valid and (not from_bag or player != player_slot or (_slot_at(point).is_empty() and _quick_at(point) < 0))
	_frame(box, Color("16131bea"), Color("e66756") if blocked else color, 2)
	Grid.icon(self, item, box)
	var tag := Rect2(point + Vector2(12, -32), Vector2(34, 21))
	_frame(tag, color, INK)
	_label("P%d" % player, tag.position + Vector2(0, 16), 15, INK, 34)
	_diamond(point, 6, INK)
	_diamond(point, 4, color)


func _touch_items() -> Array[Dictionary]:
	return pack.items.filter(func(item: Dictionary) -> bool: return item.available > 0)


func _card(index: int) -> Rect2:
	return Rect2(532 + 146 * (index % 5), 126 + 136 * (index / 5), 132, 124)


func _touch(point: Vector2) -> void:
	if TOUCH_BOOK.has_point(point):
		_toggle_book()
		return
	if _choose_preset(point):
		return
	if TOUCH_EXIT.has_point(point):
		close()
		return
	queue_redraw()
	var items := _touch_items()
	if TOUCH_PREV.has_point(point) or TOUCH_NEXT.has_point(point):
		var page := _page + (1 if TOUCH_NEXT.has_point(point) else -1)
		if page >= 0 and page * TOUCH_COUNT < items.size():
			_page = page
			_selected = items[page * TOUCH_COUNT].index
			_slot = &""
		return
	if not book.visible:
		for key: StringName in TOUCH_SLOTS:
			if TOUCH_SLOTS[key].has_point(point) and pack.worn.has(key):
				_selected = pack.worn[key]
				_slot = key
				return
	for i in mini(TOUCH_COUNT, items.size() - _page * TOUCH_COUNT):
		if _card(i).has_point(point):
			_selected = items[_page * TOUCH_COUNT + i].index
			_slot = &""
			return
	if _selected < 0 or Backpack.is_base_outfit(pack.items[_selected]):
		return
	var shortcut := _quick_at(point)
	if shortcut >= 0:
		_assign_quick(shortcut)
	elif TOUCH_MAIN.has_point(point) and not _offhand_only() and not _selected_consumable():
		_apply()
	elif TOUCH_OFF.has_point(point) and _into_offhand():
		_apply(&"far")


func _touch_button(rect: Rect2, title: String, primary := false) -> void:
	_frame(rect, Color("722d1f") if primary else Color("3b2b23"), GOLD if primary else BRASS, 3)
	_label(title, Vector2(rect.position.x, rect.get_center().y + 10), 28, PAPER, int(rect.size.x))


func _draw_touch() -> void:
	var items := _touch_items()
	var pages := maxi(1, ceili(float(items.size()) / TOUCH_COUNT))
	_page = mini(_page, pages - 1)
	_frame(Rect2(10, 8, 1260, 704), Color("1c181b"), BRASS, 3)
	draw_rect(Rect2(15, 13, 1250, 99), Color("432020"))
	if book.visible:
		_label("Inventory", Vector2(35, 77), 41, PAPER, 0, SERIF)
	else:
		_draw_presets()
	_label("%d HP" % _hp, Vector2(257, 72), 28)
	_label("%d gold" % _gold, Vector2(372, 72), 28, GOLD)
	_touch_button(TOUCH_BOOK, "Equipment" if book.visible else "Recipes")
	if pages > 1:
		if _page > 0:
			_touch_button(TOUCH_PREV, "Prev")
		_label("%d/%d" % [_page+1, pages], Vector2(838, 71), 25, MUTED, 88)
		if _page + 1 < pages:
			_touch_button(TOUCH_NEXT, "Next")
	_touch_button(TOUCH_EXIT, "Close", true)
	if not book.visible:
		_touch_equipment()
	for i in TOUCH_COUNT:
		var rect := _card(i)
		var index := _page * TOUCH_COUNT + i
		if index >= items.size():
			_frame(rect, Color("242024"), Color("443531"))
			_diamond(rect.get_center(), 6, Color("503d32"))
			continue
		var item := items[index]
		var active: bool = item.index == _selected and _slot.is_empty()
		_frame(rect, Color("473225") if active else Color("302728"), GOLD if active else BRASS, 4 if active else 2)
		_icon(item, rect.grow(-4))
		Grid.grade_marker(self, item, rect, 25)
		if not player_slot and item.id in pack.quick_slots:
			Grid.quick_marker(self, rect, pack.quick_slots.find(item.id), 30)
		if item.available > 1 or item.slot == &"ammo":
			draw_rect(Rect2(rect.end - Vector2(57, 35), Vector2(54, 32)), INK)
			_label(str(item.available), rect.end - Vector2(57, 10), 22, PAPER, 54)
	_frame(Rect2(532, 548, 716, 140), Color("251e1d"), BRASS, 2)
	if _selected < 0:
		_label("Backpack empty" if items.is_empty() else "Select an item", Vector2(553, 624), 30, GOLD, 0, SERIF)
		return
	var selected := pack.items[_selected]
	if selected.grade:
		_label(Grid.grade_label(selected), Vector2(548, 581), 21, Grid.GRADE_COLORS[selected.grade])
	_label(selected.label, Vector2(548, 622 if selected.grade else 604), 28, Grid.name_color(selected.id, GOLD), 0, SERIF)
	if selected.slot == &"consumable":
		draw_multiline_string(SANS, Vector2(548,636), Backpack.consumable_details(selected.id),
			HORIZONTAL_ALIGNMENT_LEFT, 340, 20, 2, MUTED)
		_draw_shortcuts(selected)
		return
	_label(_description(selected), Vector2(548, 661 if selected.grade else 646), 22, MUTED)
	if selected.slot == &"resource":
		_label("×%d" % selected.available, Vector2(887,625),25,PAPER,353)
	elif selected.slot == &"ammo":
		_label(selected.fits, Vector2(887, 625), 21, PAPER, 353)
	elif not pack.fits_body(selected):
		_label("Ember Guard only", Vector2(887, 625), 23, MUTED, 353)
	elif not _slot.is_empty():
		if Backpack.is_base_outfit(selected):
			_label("Base outfit", Vector2(887, 625), 23, MUTED, 353)
		else:
			_touch_button(TOUCH_MAIN, "Remove")
	elif _into_offhand():
		if not _offhand_only():
			_touch_button(TOUCH_MAIN, "Main hand", true)
		_touch_button(TOUCH_OFF, "Off hand", _offhand_only())
	else:
		_touch_button(TOUCH_MAIN, "Equip", true)


func _draw_protection(origin: Vector2, width: int, font_size: int) -> void:
	var full := _guard.has_armor_set()
	var mp_width := int(width * (0.30 if full else 0.5))
	var mp := Spells.MAX_MANA * _guard.mana_multiplier()
	_label(("%d MP" if full else "%d max MP") % mp, origin, font_size, MANA_BLUE, mp_width)
	var armor := "%d%% armor" % _guard.armor_rating()
	if full:
		armor += " (+%d%%)" % EmberGuard.SET_ARMOR
	_label(armor, origin + Vector2(mp_width, 0), font_size, GOLD if full or touch_mode else MUTED, width - mp_width)


func _touch_equipment() -> void:
	_frame(Rect2(205, 126, 291, 396), Color("251d1d"), BRASS)
	if _guard.body_type() == &"smith":
		_label(BodyPicker.SMITH_CAPTION,Vector2(205,201),16,GOLD,291)
	_draw_protection(Vector2(205, 500), 291, 21)
	for key: StringName in TOUCH_SLOTS:
		var rect: Rect2 = TOUCH_SLOTS[key]
		var active := key == _slot
		_frame(rect, Color("352922"), GOLD if active else BRASS, 4 if active else 2)
		var hand := key in Backpack.HANDS
		var icon := rect.grow_individual(-8, -2, -8, -36) if hand else rect.grow_individual(-2, -4, -84, -4)
		if pack.worn.has(key):
			_icon(pack.items[pack.worn[key]], icon)
			Grid.grade_marker(self, pack.items[pack.worn[key]], rect, 23)
		else:
			_diamond(icon.get_center(), 10, BRASS)
		var label := Vector2(rect.position.x, rect.end.y - 11) if hand else rect.position + Vector2(72, 53)
		_label(SLOT_LABELS[key], label, 24 if hand else 21, GOLD if active else PAPER, int(rect.size.x) if hand else 84)
