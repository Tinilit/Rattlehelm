extends RefCounted
## Facial hair paint is mounted in the same pixel space as the painted head.

const ART := preload("res://actors/ember_guard/guard_facial_hair_textures.gd")
const SLOTS: Array[StringName] = [&"beard", &"moustache"]
const BEARDS: Array[StringName] = [&"short_boxed", &"pointed", &"full"]
const MOUSTACHES: Array[StringName] = [&"trimmed", &"handlebar", &"imperial"]
const LABELS := {
	&"beard": {&"": "No beard", &"short_boxed": "Short Boxed", &"pointed": "Pointed", &"full": "Full Beard"},
	&"moustache": {&"": "No moustache", &"trimmed": "Trimmed", &"handlebar": "Handlebar", &"imperial": "Imperial"},
}
const ANCHORS := {
	&"adventurer": {
		&"beard": Vector2(285, 377),
		&"neutral": Vector2(334, 296), &"effort": Vector2(334, 289),
		&"pain": Vector2(334, 296), &"closed": Vector2(333, 300),
	},
	&"veteran": {
		&"beard": Vector2(287, 382),
		&"neutral": Vector2(336, 304), &"effort": Vector2(335, 298),
		&"pain": Vector2(334, 297), &"closed": Vector2(333, 307),
	},
	&"rogue": {
		&"beard": Vector2(283, 386),
		&"neutral": Vector2(344, 312), &"effort": Vector2(343, 306),
		&"pain": Vector2(342, 309), &"closed": Vector2(342, 318),
	},
}
static func info(slot: StringName, id: StringName) -> Dictionary:
	var labels: Dictionary = LABELS[slot]
	if not labels.has(id):
		return {}
	return {&"label": labels[id], &"icon": paint(slot, id).get(&"texture")}


static func paint(slot: StringName, id: StringName) -> Dictionary:
	return ART.PARTS[slot].get(id, {})


static func anchor_px(slot: StringName, head: StringName, expression: StringName) -> Vector2:
	var fit: Dictionary = ANCHORS[head]
	return fit[&"beard"] if slot == &"beard" else fit[expression]
