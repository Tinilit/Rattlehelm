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
			&"thumb_order": &"behind_item",
			&"thumb": {
				"texture": preload("res://actors/ember_guard/art/hands/near-grip-thumb.png"),
				"units_per_px": 0.021698238,
				"pivot_px": Vector2(214.1, 357.719),
				"end_px": Vector2(580.196759, 401.400584),
				"palm_center_px": Vector2(580.196759, 401.400584),
				"grip_px": Vector2(580.196759, 401.400584),
				"anatomical_hand": &"right",
				"view": &"dorsal_three_quarter",
				"thumb_side": &"upper_far",
				"grip_axis_offset_deg": -81.8,
				"thumb_tip_px": Vector2(609, 86),
			},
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
		&"rifle_support": {
			&"palm": {
				"texture": preload("res://actors/ember_guard/art/hands/far-rifle-support.png"),
				"units_per_px": 0.0128,
				"pivot_px": Vector2(275, 650),
				"end_px": Vector2(858.487767, 426.020032),
				"palm_center_px": Vector2(858.487767, 426.020032),
				"grip_px": Vector2(858.487767, 426.020032),
				"anatomical_hand": &"left",
				"view": &"cupped_under_barrel",
				"thumb_side": &"upper_far",
				"grip_axis_offset_deg": -81.8,
			},
		},
		&"weapon_grip": {
			&"thumb_order": &"in_front_of_item",
			&"thumb": {
				"texture": preload("res://actors/ember_guard/art/hands/far-grip-thumb.png"),
				"units_per_px": 0.022707613,
				"pivot_px": Vector2(188.675, 342.719),
				"end_px": Vector2(537.710726, 390.601194),
				"palm_center_px": Vector2(537.710726, 390.601194),
				"grip_px": Vector2(537.710726, 390.601194),
				"anatomical_hand": &"left",
				"view": &"palmar_three_quarter",
				"thumb_side": &"upper_near",
				"grip_axis_offset_deg": -81.8,
				"thumb_tip_px": Vector2(630, 174),
			},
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

const SWORD_SWING := preload("res://content/audio/sword_swing.wav")
const BLUNT_SWING := preload("res://content/audio/club_swing.wav")

# The grip is behind each shield's boss. The upper endpoint registers the
# vertical axis of the artwork and never participates in a damage sweep.
const SHIELDS := {
	&"oak_buckler": {
		&"label": "Oak Buckler", &"profile": &"none",
		&"texture": preload("res://actors/ember_guard/art/props/shields/oak-buckler.png"),
		&"units_per_px": 0.139, &"pivot_px": Vector2(204, 190), &"end_px": Vector2(204, 15),
	},
	&"griffin_shield": {
		&"label": "Griffin Shield", &"profile": &"none",
		&"texture": preload("res://actors/ember_guard/art/props/shields/griffin-shield.png"),
		&"units_per_px": 0.166, &"pivot_px": Vector2(194, 168), &"end_px": Vector2(194, 10),
	},
	&"ram_shield": {
		&"label": "Ram Shield", &"profile": &"none",
		&"texture": preload("res://actors/ember_guard/art/props/shields/ram-shield.png"),
		&"units_per_px": 0.163, &"pivot_px": Vector2(193, 181), &"end_px": Vector2(193, 22),
	},
}

const ITEMS := {
	&"dagger": {
		"texture": preload("res://actors/ember_guard/art/props/dagger.svg"),
		"units_per_px": 0.035,
		"pivot_px": Vector2(235, 132),
		"end_px": Vector2(1373, 126),
		"hit_from_px": Vector2(389, 132),
		"profile": &"short",
		# A quarter of the standard 12-damage cut, for every dagger strike.
		"impact_scale": 0.25,
		"strike_pause": 0.034,
	},
	&"ruby_staff": {
		"label": "Ruby Staff", "profile": &"none",
		"texture": preload("res://actors/ember_guard/art/props/ruby-staff.svg"),
		"units_per_px": 0.138,
		"pivot_px": Vector2(443, 120), "end_px": Vector2(988, 120),
	},
	&"crystal_staff": {
		"label": "Crystal Staff", "profile": &"none",
		"texture": preload("res://actors/ember_guard/art/props/crystal-staff.svg"),
		"units_per_px": 0.138,
		"pivot_px": Vector2(443, 120), "end_px": Vector2(988, 120),
	},
	&"emerald_staff": {
		"label": "Emerald Staff", "profile": &"none",
		"texture": preload("res://actors/ember_guard/art/props/emerald-staff.svg"),
		"units_per_px": 0.138,
		"pivot_px": Vector2(443, 120), "end_px": Vector2(888, 112),
	},
}
