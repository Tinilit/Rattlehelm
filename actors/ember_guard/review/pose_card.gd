extends SubViewport

const OVERLAY := preload("res://actors/ember_guard/review/pose_overlay.gd")

var zoom := 1.0
var stance := 0
var view_mode: StringName = &"artwork"
var highlighted: StringName
var actor: Node2D
var snapshot: Dictionary = {}
var _guide := OVERLAY.new()


func mount(guard_scene: PackedScene, dimensions: Vector2i, magnification: float) -> void:
	var container := get_parent() as SubViewportContainer
	if container == null or not container.stretch:
		size = dimensions
	zoom = magnification
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	var background := ColorRect.new()
	background.color = OVERLAY.PAPER
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	if guard_scene != null:
		actor = guard_scene.instantiate() as Node2D
		if actor != null and actor.has_method(&"set_stance"):
			add_child(actor)
		elif actor != null:
			actor.free()
			actor = null
	add_child(_guide)
	_guide.z_index = 100
	size_changed.connect(_fit_to_card)
	show_pose(stance, view_mode)


func show_pose(selected: int, mode: StringName, selected_layer: StringName = &"") -> void:
	stance = selected
	view_mode = mode
	highlighted = selected_layer
	if is_instance_valid(actor):
		actor.call(&"set_stance", stance)
		actor.call(&"set_silhouette", mode == &"silhouette")
		snapshot = actor.call(&"diagnostics")
		for layer: Dictionary in snapshot.get("layers", []):
			var id: StringName = layer.get("id", &"")
			var sprite := actor.call(&"get_part", id) as Sprite2D
			if sprite == null or mode == &"silhouette":
				continue
			sprite.self_modulate.a = 0.23 if mode == &"layers" and highlighted != &"" and id != highlighted else 1.0
	_fit_to_card()


func _fit_to_card() -> void:
	var floor_y := float(snapshot.get("floor_y", 0.0))
	var bounds: Rect2 = snapshot.get("art_bounds", Rect2(-60.0, -156.0, 120.0, 156.0))
	var center := Vector2(float(size.x) * 0.5 - bounds.get_center().x * zoom, float(size.y) - 27.0 - floor_y * zoom)
	var transform_on_canvas := Transform2D(0.0, Vector2.ONE * zoom, 0.0, center)
	if is_instance_valid(actor):
		actor.transform = transform_on_canvas
	_guide.update_view(snapshot, transform_on_canvas, Vector2(size), view_mode, highlighted)
