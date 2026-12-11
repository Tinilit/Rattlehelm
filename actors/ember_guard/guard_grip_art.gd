extends RefCounted


# Pixel registrations for right and left hand art and additional held props.
const HANDS := {
	&"near": {
		&"closed": {
			&"palm": {
				"texture": preload("res://actors/ember_guard/art/hands/near-closed.png"),
				"units_per_px": 0.021751427,
				"pivot_px": Vector2(223.044, 347.378),
				"end_px": Vector2(590.208, 368.861),
				"palm_center_px": Vector2(590.208, 368.861),
				"grip_px": Vector2(590.208, 368.861),
				"anatomical_hand": &"right",
				"view": &"dorsal_three_quarter",
				"thumb_side": &"upper_far",
				"grip_axis_offset_deg": -81.8,
			},
		},
		&"support": {
			&"palm": {
				"texture": preload("res://actors/ember_guard/art/hands/near-support.png"),
				"units_per_px": 0.020434494,
				"pivot_px": Vector2(226.308, 426.756),
				"end_px": Vector2(616.536, 395.286),
				"palm_center_px": Vector2(616.536, 395.286),
				"grip_px": Vector2(616.536, 395.286),
				"anatomical_hand": &"right",
				"view": &"dorsal_three_quarter",
				"thumb_side": &"upper_far",
				"grip_axis_offset_deg": -81.8,
			},
		},
		&"weapon_grip": {
			&"palm": {
				"texture": preload("res://actors/ember_guard/art/hands/near-grip-palm.png"),
				"units_per_px": 0.021698238,
				"pivot_px": Vector2(214.1, 357.719),
				"end_px": Vector2(580.196759, 401.400584),
				"palm_center_px": Vector2(580.196759, 401.400584),
				"grip_px": Vector2(580.196759, 401.400584),
				"anatomical_hand": &"right",
				"view": &"dorsal_three_quarter",
				"thumb_side": &"upper_far",
				"grip_axis_offset_deg": -81.8,
			},
			&"fingers": {
				"texture": preload("res://actors/ember_guard/art/hands/near-grip-fingers.png"),
				"units_per_px": 0.021698238,
				"pivot_px": Vector2(214.1, 357.719),
				"end_px": Vector2(580.196759, 401.400584),
				"palm_center_px": Vector2(580.196759, 401.400584),
				"grip_px": Vector2(580.196759, 401.400584),
				"anatomical_hand": &"right",
				"view": &"dorsal_three_quarter",
				"thumb_side": &"upper_far",
				"grip_axis_offset_deg": -81.8,
			},
		},
	},
	&"far": {
		&"closed": {
			&"palm": {
				"texture": preload("res://actors/ember_guard/art/hands/far-closed.png"),
				"units_per_px": 0.022095524,
				"pivot_px": Vector2(197.873, 319.425),
				"end_px": Vector2(559.178, 342.861),
				"palm_center_px": Vector2(559.178, 342.861),
				"grip_px": Vector2(559.178, 342.861),
				"anatomical_hand": &"left",
				"view": &"palmar_three_quarter",
				"thumb_side": &"upper_near",
				"grip_axis_offset_deg": -81.8,
			},
		},
		&"support": {
			&"palm": {
				"texture": preload("res://actors/ember_guard/art/hands/far-support.png"),
				"units_per_px": 0.020713578,
				"pivot_px": Vector2(178.426, 428.756),
				"end_px": Vector2(562.36, 386.796),
				"palm_center_px": Vector2(562.36, 386.796),
				"grip_px": Vector2(562.36, 386.796),
				"anatomical_hand": &"left",
				"view": &"palmar_three_quarter",
				"thumb_side": &"upper_near",
				"grip_axis_offset_deg": -81.8,
			},
		},
		&"weapon_grip": {
			&"palm": {
				"texture": preload("res://actors/ember_guard/art/hands/far-grip-palm.png"),
				"units_per_px": 0.022707613,
				"pivot_px": Vector2(188.675, 342.719),
				"end_px": Vector2(537.710726, 390.601194),
				"palm_center_px": Vector2(537.710726, 390.601194),
				"grip_px": Vector2(537.710726, 390.601194),
				"anatomical_hand": &"left",
				"view": &"palmar_three_quarter",
				"thumb_side": &"upper_near",
				"grip_axis_offset_deg": -81.8,
			},
			&"fingers": {
				"texture": preload("res://actors/ember_guard/art/hands/far-grip-fingers.png"),
				"units_per_px": 0.022707613,
				"pivot_px": Vector2(188.675, 342.719),
				"end_px": Vector2(537.710726, 390.601194),
				"palm_center_px": Vector2(537.710726, 390.601194),
				"grip_px": Vector2(537.710726, 390.601194),
				"anatomical_hand": &"left",
				"view": &"palmar_three_quarter",
				"thumb_side": &"upper_near",
				"grip_axis_offset_deg": -81.8,
			},
		},
	},
}

const ITEMS := {
	&"torch": {
		"texture": preload("res://actors/ember_guard/art/props/torch.png"),
		"units_per_px": 0.07385019,
		"pivot_px": Vector2(125.4778, 67.9293),
		"end_px": Vector2(623.1067, 67.5222),
		"handle_radius": 1.846,
	},
}
