extends RefCounted

const BODY := preload("res://actors/ironpass/ironpass_body.gd")
const ART := preload("res://actors/ironpass/ironpass_art.gd")
const PARTS := preload("res://actors/ironpass/wardrobe/parts.gd")
const ARMS := [&"arm_screen_left", &"arm_screen_right"]
const BOOT_PARTS := [&"leg_screen_left", &"leg_screen_right"]

var _body: BODY
var _helmet: Sprite2D
var _selection := Vector4i.ZERO
var _originals: Dictionary[StringName, Array]
var _pauldrons: Dictionary[StringName, Sprite2D]
static var _images: Dictionary[Texture2D, Image]
static var _pieces: Dictionary[Array, Array]


func attach(body: BODY) -> void:
	_body = body
	for id: StringName in BOOT_PARTS + [&"torso", &"head"]:
		var sprite := body.get_part(id)
		_originals[id] = [sprite.texture, sprite.position, sprite.scale]
	for id: StringName in ARMS:
		_pauldrons[id] = _overlay(body.pivot_for(id), &"Pauldron")
	_helmet = _overlay(body.pivot_for(&"head"), &"FittedHelmet")


static func valid_selection(selection: Vector4i) -> Vector4i:
	return Vector4i(
		clampi(selection.x, 0, PARTS.ARMOR.size() - 1),
		clampi(selection.y, 0, PARTS.BOOTS.size() - 1),
		clampi(selection.z, 0, PARTS.HEADS.size() - 1),
		clampi(selection.w, 0, PARTS.HELMETS.size() - 1)
	)


func apply(selection: Vector4i) -> void:
	if selection.x != _selection.x:
		_apply_part(&"torso", PARTS.ARMOR[selection.x].get(&"torso", []))
		for id: StringName in ARMS:
			_apply_pauldron(id, PARTS.PAULDRONS[selection.x].get(id, []))
	if selection.y != _selection.y:
		for id: StringName in BOOT_PARTS:
			_apply_part(id, PARTS.BOOTS[selection.y].get(id, []))
	if selection.z != _selection.z:
		_apply_part(&"head", PARTS.HEADS[selection.z])
	if selection.w != _selection.w:
		_apply_helmet(PARTS.HELMETS[selection.w])
	_selection = selection


func _apply_part(id: StringName, spec: Array) -> void:
	var sprite := _body.get_part(id)
	if spec.is_empty():
		var original := _originals[id]
		sprite.texture = original[0]
		sprite.position = original[1]
		sprite.scale = original[2]
		_body.set_part_outline(id, PackedVector2Array())
		return
	var piece := _piece(spec)
	_display(sprite, piece)
	_body.set_part_outline(id, piece[3])


func _apply_helmet(spec: Array) -> void:
	_helmet.visible = not spec.is_empty()
	if spec.is_empty():
		_body.set_helmet_outline(null, PackedVector2Array())
		return
	var piece := _piece(spec)
	_display(_helmet, piece)
	_body.set_helmet_outline(_body.pivot_for(&"head"), piece[3])


func _apply_pauldron(id: StringName, spec: Array) -> void:
	var sprite := _pauldrons[id]
	sprite.visible = not spec.is_empty()
	if spec.is_empty():
		_body.set_part_outline(id, PackedVector2Array())
		return
	var piece := _piece(spec)
	_display(sprite, piece)
	var contour := PackedVector2Array(ART.OUTLINES[id])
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
