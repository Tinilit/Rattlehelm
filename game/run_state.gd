class_name RunState
extends RefCounted

const WARDROBE_PARTS := preload("res://actors/ironpass/wardrobe/parts.gd")

var route: Array[StringName] = []
var route_index := 0
var health := 100
var flasks := 1
var weapon_id: StringName = &"sword"
var offhand_equipment: StringName
var next_strike_offhand := false
var appearance := PackedInt32Array(WARDROBE_PARTS.DEFAULT)
var practice := false
