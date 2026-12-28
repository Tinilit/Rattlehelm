extends Button
## Q and tapping this button use the same selected stack.
const Pack := preload("res://game/guard_backpack.gd")
const SANS := preload("res://ui/fonts/InterfaceSans.ttf")
const SERIF := preload("res://ui/fonts/DisplaySerif.ttf")
const GOLD := Color("f1bf78")
const INK := Color("171216")
var _id: StringName
var _count := -1
var _description := ""


func _ready() -> void:
	focus_mode = FOCUS_NONE
	mouse_filter = MOUSE_FILTER_STOP
	flat = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_preset(PRESET_BOTTOM_LEFT)
	size = Vector2(94,88)
	offset_bottom = -22
	offset_top = -110


func refresh(pack: Pack, left: float) -> void:
	if offset_left != left:
		offset_left = left
		offset_right = left+94
	var count := pack.quick_count()
	var description: String = pack.entry(pack.quick_item).description if not pack.quick_item.is_empty() else ""
	if pack.quick_item == _id and _count == count and _description == description:
		return
	_id = pack.quick_item
	_count = count
	_description = description
	tooltip_text = "Assign a consumable in the inventory." if _id.is_empty() else \
		"Q   %s ×%d\n%s" % [pack.entry(_id).label,count,_description]
	accessibility_name = tooltip_text
	queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO,size)
	draw_rect(box.grow(3),INK)
	draw_rect(box,Color("462322") if is_hovered() else Color("271b1d"))
	draw_rect(box,GOLD if is_hovered() else Color("ae7845"),false,2)
	draw_rect(box.grow(-6),Color("79502f"),false,1)
	if Pack.CONSUMABLES.has(_id):
		var icon: Texture2D = Pack.CONSUMABLES[_id].icon
		draw_texture_rect(icon,Rect2(20,9,56,70),false,Color.WHITE if _count else Color("928785"))
		draw_rect(Rect2(56,54,34,30),INK)
		draw_string(SANS,Vector2(56,77),str(_count),HORIZONTAL_ALIGNMENT_CENTER,34,21,GOLD)
	else:
		draw_string(SERIF,Vector2(0,57),"+",HORIZONTAL_ALIGNMENT_CENTER,94,36,GOLD)
	draw_rect(Rect2(0,0,27,27),GOLD)
	draw_string(SERIF,Vector2(0,21),"Q",HORIZONTAL_ALIGNMENT_CENTER,27,20,INK)
