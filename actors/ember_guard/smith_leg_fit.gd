extends RefCounted
## Bind the equipment canvases to Smith without moving his hips or feet.

const ART := preload("res://actors/ember_guard/guard_art.gd")
const LEGS := preload("res://actors/ember_guard/guard_leg_equipment.gd")

# All kits share one canvas per part. Seat the cuffs inside the trousers.
# Smith balances over the front of the near sole and the heel of the far one.
const BOOTS := {
	&"near_lower_leg": {units_per_px = 0.050, pivot_px = Vector2(250, 146), sole_px = Vector2(410, 842)},
	&"far_lower_leg": {units_per_px = 0.055, pivot_px = Vector2(220, 152), sole_px = Vector2(245, 835)},
}

# Each cuff and its trouser folds share one registration at the knee.
# Widths follow the near and far shin axes and taper to the rigid foot.
const WORK_BOOTS := {
	&"hauberk": {knee = 34.0, width = Vector2(1.30, 1.34), edge = Vector2(443, 395)},
	&"scale": {knee = 34.0, width = Vector2(1.32, 1.40), edge = Vector2(510, 435)},
	&"blacksteel": {knee = 16.0, width = Vector2(1.39, 1.51), edge = Vector2(495, 387)},
}


static func apply(parts: Dictionary, kit: StringName) -> void:
	var textures: Dictionary = LEGS.TEXTURES[kit]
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
		if WORK_BOOTS.has(kit):
			var fit: Dictionary = WORK_BOOTS[kit]
			var near := id == &"near_lower_leg"
			boot.pivot_px = Vector2(290 if near else 221, fit.knee)
			boot.shaft_width = fit.width.x if near else fit.width.y
			# Rightmost painted texel above the ankle, including the filtering margin.
			boot.shaft_right_px = fit.edge.x if near else fit.edge.y
		# Keep the ankle-to-sole offset in world units. The sole and contact
		# contours remain those of the equipped boot at every foot pitch.
		boot.end_px = boot.sole_px - (foot.sole_px - foot.end_px) * (foot.units_per_px / boot.units_per_px)
		parts[id] = boot
