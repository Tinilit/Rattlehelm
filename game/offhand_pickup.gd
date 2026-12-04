class_name OffhandPickup
extends Node2D

const ATLAS := preload("res://actors/ironpass/ironpass_atlas.png")
const ART := preload("res://actors/ironpass/ironpass_art.gd")
const SWORD := preload("res://content/weapons/sword/sword_texture.tres")
const BRASS := Color("#ca9364")
const INTERACT_RANGE := 50.0

const LABELS := {
	&"shield": &"OFFHAND_SHIELD",
	&"sword": &"OFFHAND_SWORD",
}

@export var equipment: StringName = &"shield":
	set(value):
		equipment = value
		visible = LABELS.has(value)
		queue_redraw()

var _shield: AtlasTexture


func _ready() -> void:
	_shield = AtlasTexture.new()
	_shield.atlas = ATLAS
	_shield.region = ART.PARTS[&"shield"][0]
	_shield.filter_clip = true
	visible = LABELS.has(equipment)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	if not LABELS.has(equipment):
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.40))
	draw_circle(Vector2.ZERO, 29.0, Color("#2a1e23"), true, -1.0, true)
	draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 32, BRASS, 1.8, true)
	draw_set_transform(Vector2.ZERO)
	if equipment == &"shield":
		var shield_size: Vector2 = ART.PARTS[&"shield"][1]
		var width := 54.0 * shield_size.aspect() * ART.SHIELD_FRONT_SCALE
		draw_texture_rect(_shield, Rect2(-width * 0.5, -54, width, 54), false)
	else:
		draw_texture_rect(SWORD, Rect2(-16, -64, 35, 64), false)


static func label_key(kind: StringName) -> StringName:
	return LABELS.get(kind, &"OFFHAND_EMPTY")
