extends RefCounted

const WALK := {
	&"duration": 0.79, &"duty": 0.58, &"stride": 19.5, &"spacing": 1.5,
	&"lean": 0.8, &"bob": 1.4, &"left_arm": 15.5, &"right_arm": 12.0,
	&"sword_low": 10.0, &"lift": 4.3, &"flight": 0.0, &"recovery": 0.50,
}
const RUN := {
	&"duration": 0.52, &"duty": 0.43, &"stride": 31.0, &"spacing": 1.5,
	&"lean": 9.0, &"bob": 2.2, &"left_arm": 24.0, &"right_arm": 17.0,
	&"sword_low": 15.0, &"lift": 8.0, &"flight": 2.4, &"recovery": 0.57,
	&"rear_hip_advance": 2.0,
}
const CHARGE := {
	&"duration": 0.50, &"duty": 0.43, &"stride": 33.0, &"spacing": 1.5,
	&"lean": 13.0, &"bob": 1.8, &"left_arm": 11.0, &"right_arm": 5.0,
	&"sword_low": 26.0, &"lift": 6.6, &"flight": 1.8, &"recovery": 0.57,
}

# Reserved variants. The standard movement and charge use the march profiles.
const SNEAK := {
	&"duration": 1.00, &"duty": 0.62, &"stride": 13.4, &"spacing": -3.5,
	&"lean": 0.7, &"bob": 0.6, &"left_arm": 4.0, &"right_arm": 2.5,
	&"sword_low": -5.0, &"lift": 3.4, &"flight": 0.0, &"recovery": 0.37,
}
const LOW_DASH := {
	&"duration": 0.45, &"duty": 0.44, &"stride": 34.6, &"spacing": -2.0,
	&"lean": 13.0, &"bob": 1.4, &"left_arm": 18.0, &"right_arm": 10.0,
	&"sword_low": 20.0, &"lift": 6.7, &"flight": 1.3, &"recovery": 0.38,
}
