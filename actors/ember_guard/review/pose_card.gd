extends SubViewport

const OVERLAY := preload("res://actors/ember_guard/review/pose_overlay.gd")
const LAYERS := preload("res://actors/ember_guard/review/layer_palette.gd")

var zoom := 1.0
var stance := 0
var family: StringName = &"stance"
var diagnostic_variant := 1
var view_mode: StringName = &"artwork"
var highlighted: StringName
var actor: Node2D
var snapshot: Dictionary = {}
var _guide := OVERLAY.new()
var _palette := LAYERS.new()
var _original_materials: Dictionary[StringName, Material] = {}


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
	show_pose(stance, view_mode, &"", family)


func show_pose(selected: int, mode: StringName, selected_layer: StringName = &"",
		pose_family: StringName = &"stance") -> void:
	stance = selected
	family = pose_family
	view_mode = mode
	highlighted = selected_layer
	if is_instance_valid(actor):
		apply_pose(actor, family, stance, diagnostic_variant)
		actor.call(&"set_silhouette", mode == &"silhouette")
		snapshot = actor.call(&"diagnostics")
		for layer: Dictionary in snapshot.get("layers", []):
			var id: StringName = layer.get("id", &"")
			var paint := actor.call(&"get_painted_part", id) as CanvasItem
			if paint == null:
				continue
			if not _original_materials.has(id):
				_original_materials[id] = paint.material
			if mode != &"layers":
				paint.material = _original_materials[id]
			elif family == &"grip":
				paint.material = _palette.grip_material_for(id, snapshot.get("hands", {}))
			else:
				paint.material = _palette.material_for(id)
			if mode == &"silhouette":
				continue
			paint.self_modulate.a = 0.23 if mode == &"layers" and highlighted != &"" and id != highlighted else 1.0
	_fit_to_card()


func _fit_to_card() -> void:
	var floor_y := float(snapshot.get("floor_y", 0.0))
	var bounds: Rect2 = snapshot.get("art_bounds", Rect2(-60.0, -156.0, 120.0, 156.0))
	var center := Vector2(float(size.x) * 0.5 - bounds.get_center().x * zoom, float(size.y) - 27.0 - floor_y * zoom)
	var transform_on_canvas := Transform2D(0.0, Vector2.ONE * zoom, 0.0, center)
	if is_instance_valid(actor):
		actor.transform = transform_on_canvas
	_guide.update_view(snapshot, transform_on_canvas, Vector2(size), view_mode, highlighted)


static func apply_pose(guard: Node2D, pose_family: StringName, index: int, variant: int) -> void:
	match pose_family:
		&"grip":
			guard.call(&"set_grip_pose", index)
		&"polish":
			guard.call(&"set_polish_variant", index)
		&"diagnostic":
			guard.call(&"set_polish_variant", variant)
			guard.call(&"set_diagnostic_pose", index)
		&"knee":
			guard.call(&"set_knee_study", index)
		_:
			guard.call(&"set_stance", index)
