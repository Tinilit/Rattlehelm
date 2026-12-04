extends RefCounted

const BODY := preload("res://actors/ironpass/ironpass_body.gd")
const ART := preload("res://actors/ironpass/ironpass_art.gd")
const PARTS := preload("res://actors/ironpass/wardrobe/parts.gd")
const GOBLIN := preload("res://actors/ironpass/goblin/parts.gd")
const ARMS := [&"arm_screen_left", &"arm_screen_right"]
const ARMOR_PARTS := [&"torso", &"grip_fingers"] + ARMS
const BOOT_PARTS := [&"leg_screen_left", &"leg_screen_right"]
const HEAD_SCALE := 0.92
const HEAD_LAYERS := {
	PARTS.Slot.HAIR: &"FittedHair",
	PARTS.Slot.BEARD: &"FittedBeard",
	PARTS.Slot.MUSTACHE: &"FittedMustache",
	PARTS.Slot.HELMET: &"FittedHelmet",
}

var _body: BODY
var _head_pivot: Node2D
var _head_layers: Dictionary[int, Sprite2D]
var _selection := PackedInt32Array([-1, -1, -1, -1, -1, -1, -1])
var _originals: Dictionary[StringName, Array]
var _pauldrons: Dictionary[StringName, Sprite2D]
static var _images: Dictionary[Texture2D, Image]
static var _pieces: Dictionary[Array, Array]


func attach(body: BODY) -> void:
	_body = body
	for id: StringName in BOOT_PARTS + ARMOR_PARTS:
		var sprite := body.get_part(id)
		_originals[id] = [sprite.texture, sprite.position, sprite.scale]
	for id: StringName in ARMS:
		_pauldrons[id] = _overlay(body.pivot_for(id), &"Pauldron")
	_head_pivot = body.pivot_for(&"head")
	_head_pivot.scale = Vector2.ONE * HEAD_SCALE
	for slot: int in HEAD_LAYERS:
		_head_layers[slot] = _overlay(_head_pivot, HEAD_LAYERS[slot])


func feature_visible(slot: int) -> bool:
	var layer: Sprite2D = _head_layers.get(slot)
	return layer != null and layer.visible


func apply_goblin() -> void:
	for id: StringName in GOBLIN.PARTS:
		_apply_part(id, GOBLIN.PARTS[id])
	_body.refresh_offhand_art()


func apply(selection: PackedInt32Array) -> void:
	var armor := PARTS.Slot.ARMOR
	var boots := PARTS.Slot.BOOTS
	var new_armor := selection[armor] != _selection[armor]
	var new_boots := selection[boots] != _selection[boots]
	if new_armor:
		var armor_kit := PARTS.ARMOR[selection[armor]]
		var pauldrons := PARTS.PAULDRONS[selection[armor]]
		for id: StringName in ARMOR_PARTS:
			var outline := _apply_part(id, armor_kit.get(id, []))
			if id in ARMS:
				_apply_pauldron(id, pauldrons.get(id, []), outline)
	if new_boots:
		for id: StringName in BOOT_PARTS:
			_apply_part(id, PARTS.BOOTS[selection[boots]].get(id, []))
	if selection.slice(PARTS.Slot.HEAD) != _selection.slice(PARTS.Slot.HEAD):
		_apply_head(selection)
	if new_armor or new_boots or selection[PARTS.Slot.HEAD] != _selection[PARTS.Slot.HEAD]:
		_match_skin_tone(selection)
		_body.refresh_offhand_art()
	_selection = selection


func _apply_part(id: StringName, spec: Array) -> PackedVector2Array:
	var sprite := _body.get_part(id)
	if spec.is_empty():
		var original := _originals[id]
		sprite.texture = original[0]
		sprite.position = original[1]
		sprite.scale = original[2]
		_body.set_part_outline(id, PackedVector2Array())
		return PackedVector2Array()
	var piece := _piece(spec)
	_display(sprite, piece)
	_body.set_part_outline(id, piece[3])
	return piece[3]


func _match_skin_tone(selection: PackedInt32Array) -> void:
	var tone: Color = PARTS.BARE_TONES[selection[PARTS.Slot.HEAD]]
	var body_tone := tone if selection[PARTS.Slot.ARMOR] == PARTS.LOINCLOTH_ARMOR else Color.WHITE
	var feet_tone := tone if selection[PARTS.Slot.BOOTS] == PARTS.BARE_FEET else Color.WHITE
	for id: StringName in ARMOR_PARTS:
		_body.get_part(id).self_modulate = body_tone
	for id: StringName in BOOT_PARTS:
		_body.get_part(id).self_modulate = feet_tone


func _apply_head(selection: PackedInt32Array) -> void:
	var base := _body.get_part(&"head")
	var head_piece := _piece(PARTS.HEADS[selection[PARTS.Slot.HEAD]])
	var helmet := selection[PARTS.Slot.HELMET]
	var closed := helmet == PARTS.CLOSED_HELMET
	_display(base, head_piece)
	base.visible = not closed
	var contour := (head_piece[3] as PackedVector2Array).duplicate()
	for slot: int in [PARTS.Slot.HAIR, PARTS.Slot.BEARD, PARTS.Slot.MUSTACHE]:
		var covered := closed or (slot == PARTS.Slot.HAIR and helmet != 0)
		var spec: Array = [] if covered else PARTS.CHOICES[slot][selection[slot]]
		contour.append_array(_show_overlay(_head_layers[slot], spec))
	_body.set_part_outline(&"head", Geometry2D.convex_hull(contour))
	var helmet_contour := _show_overlay(_head_layers[PARTS.Slot.HELMET], PARTS.HELMETS[helmet])
	_body.set_helmet_outline(_head_pivot if not helmet_contour.is_empty() else null, helmet_contour)


func _show_overlay(sprite: Sprite2D, spec: Array) -> PackedVector2Array:
	sprite.visible = not spec.is_empty()
	if spec.is_empty():
		return PackedVector2Array()
	var piece := _piece(spec)
	_display(sprite, piece)
	return piece[3]


func _apply_pauldron(id: StringName, spec: Array, arm_outline: PackedVector2Array) -> void:
	var sprite := _pauldrons[id]
	sprite.visible = not spec.is_empty()
	if spec.is_empty():
		return
	var piece := _piece(spec)
	_display(sprite, piece)
	var contour := PackedVector2Array(ART.OUTLINES[id]) if arm_outline.is_empty() else arm_outline.duplicate()
	contour.append_array(piece[3])
	_body.set_part_outline(id, Geometry2D.convex_hull(contour))


func _overlay(pivot: Node2D, id: StringName) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = id
	sprite.centered = false
	sprite.hide()
	pivot.add_child(sprite)
	return sprite


func _display(sprite: Sprite2D, piece: Array) -> void:
	sprite.texture = piece[0]
	sprite.position = piece[1]
	sprite.scale = piece[2]


func _piece(spec: Array) -> Array:
	if _pieces.has(spec):
		return _pieces[spec]
	var texture: Texture2D = spec[0]
	var region: Rect2i = spec[1]
	var draw: Rect2 = spec[2]
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = Rect2(region)
	atlas.filter_clip = true
	var pixel_scale := draw.size / Vector2(region.size)
	if not _images.has(texture):
		_images[texture] = texture.get_image()
	var contour := _outline(_images[texture], region, draw.position, pixel_scale)
	var piece := [atlas, draw.position, pixel_scale, contour]
	_pieces[spec] = piece
	return piece


func _outline(image: Image, region: Rect2i, offset: Vector2, pixel_scale: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for y in range(region.position.y, region.end.y):
		var left := region.position.x
		var right := region.end.x - 1
		while left <= right and image.get_pixel(left, y).a < 0.5:
			left += 1
		if left > right:
			continue
		while image.get_pixel(right, y).a < 0.5:
			right -= 1
		points.append(offset + (Vector2(left, y) - Vector2(region.position)) * pixel_scale)
		points.append(offset + (Vector2(right, y) - Vector2(region.position)) * pixel_scale)
	return Geometry2D.convex_hull(points)
