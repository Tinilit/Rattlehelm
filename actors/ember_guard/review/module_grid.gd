extends GridContainer

const FONT := preload("res://ui/fonts/InterfaceSans.ttf")
const PAPER := Color("efe9df")
const INK := Color("372c26")


func display(actor: Node2D, ordered_layers: Array, tile_size: Vector2) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	if actor == null:
		return
	add_theme_constant_override("h_separation", 12)
	add_theme_constant_override("v_separation", 12)
	for layer: Dictionary in ordered_layers:
		var id: StringName = layer.get("id", &"")
		var spec: Dictionary = actor.call(&"module_spec", id)
		var texture := spec.get("texture") as Texture2D
		var part := actor.call(&"get_painted_part", id) as CanvasItem
		if part is Sprite2D or part is MeshInstance2D:
			texture = part.get("texture") as Texture2D
		if texture != null:
			_add_part(id, texture, tile_size)


func _add_part(id: StringName, texture: Texture2D, tile_size: Vector2) -> void:
	var cell := PanelContainer.new()
	cell.custom_minimum_size = tile_size
	var panel := StyleBoxFlat.new()
	panel.bg_color = PAPER
	panel.content_margin_left = 11.0
	panel.content_margin_right = 11.0
	panel.content_margin_top = 7.0
	panel.content_margin_bottom = 7.0
	cell.add_theme_stylebox_override("panel", panel)
	add_child(cell)
	var stack := VBoxContainer.new()
	cell.add_child(stack)
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(image)
	var caption := Label.new()
	caption.text = String(id).capitalize()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_color_override("font_color", INK)
	caption.add_theme_font_override("font", FONT)
	caption.add_theme_font_size_override("font_size", 13)
	stack.add_child(caption)
