extends RefCounted
## Bind the equipment canvases to Smith without moving his hips or feet.

const ART := preload("res://actors/ember_guard/guard_art.gd")

# All kits share one canvas per part. Seat the cuffs inside the trousers.
# Smith balances over the front of the near sole and the heel of the far one.
const BOOTS := {
	&"near_lower_leg": {units_per_px = 0.050, pivot_px = Vector2(250, 146), sole_px = Vector2(410, 842)},
	&"far_lower_leg": {units_per_px = 0.055, pivot_px = Vector2(220, 152), sole_px = Vector2(245, 835)},
}


static func apply(parts: Dictionary, textures: Dictionary) -> void:
	var hips: Dictionary = parts.pelvis
	var pelvis: Dictionary = ART.PARTS.pelvis.duplicate()
	var ratio: float = hips.units_per_px / pelvis.units_per_px
	pelvis.texture = textures.pelvis
	pelvis.end_px = pelvis.pivot_px + (hips.end_px - hips.pivot_px) * ratio
	pelvis.sockets_px = {}
	for socket: StringName in hips.sockets_px:
		pelvis.sockets_px[socket] = pelvis.pivot_px + (hips.sockets_px[socket] - hips.pivot_px) * ratio
	parts.pelvis = pelvis

	# _place_link fits the distance between these seams to the thigh bone.
	for id: StringName in [&"near_thigh", &"far_thigh"]:
		var thigh: Dictionary = ART.PARTS[id].duplicate()
		thigh.texture = textures[id]
		thigh.pivot_px += Vector2(0, 12)
		thigh.end_px -= Vector2(0, 22)
		parts[id] = thigh
	for id: StringName in BOOTS:
		var foot: Dictionary = parts[id]
		var boot: Dictionary = ART.PARTS[id].merged(BOOTS[id], true)
		boot.texture = textures[id]
		boot.level_cuff = true
		# Keep the ankle-to-sole offset in world units. The sole and contact
		# contours remain those of the equipped boot at every foot pitch.
		boot.end_px = boot.sole_px - (foot.sole_px - foot.end_px) * (foot.units_per_px / boot.units_per_px)
		parts[id] = boot
