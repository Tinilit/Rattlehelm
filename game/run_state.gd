class_name RunState
extends RefCounted

var route: Array[StringName] = []
var route_index := 0
var health := 100
var flasks := 1
var weapon_id: StringName = &"sword"
var offhand_equipment: StringName
var appearance := Vector4i.ZERO
var practice := false
