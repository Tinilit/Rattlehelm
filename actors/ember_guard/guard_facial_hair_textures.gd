extends RefCounted

## Transparent facial overlays with source pivots and opaque contour hulls.

const PARTS := {
	&"beard": {
		&"short_boxed": {
			&"texture": preload("res://actors/ember_guard/art/center/facial_hair/beard-short_boxed.png"),
			&"pivot_px": Vector2(167, 111),
			&"outline_px": [
				Vector2(2, 60), Vector2(3, 36), Vector2(10, 2), Vector2(11, 2), Vector2(287, 71),
				Vector2(288, 73), Vector2(289, 76), Vector2(290, 80), Vector2(292, 113), Vector2(292, 115),
				Vector2(291, 130), Vector2(290, 134), Vector2(289, 136), Vector2(286, 141), Vector2(283, 144),
				Vector2(280, 146), Vector2(276, 148), Vector2(269, 150), Vector2(255, 152), Vector2(229, 153),
				Vector2(184, 153), Vector2(171, 152), Vector2(148, 149), Vector2(122, 145), Vector2(97, 140),
				Vector2(69, 134), Vector2(65, 133), Vector2(54, 130), Vector2(47, 128), Vector2(44, 127),
				Vector2(30, 122), Vector2(22, 119), Vector2(20, 118), Vector2(17, 116), Vector2(9, 108),
				Vector2(7, 105), Vector2(3, 94), Vector2(2, 62),
			],
		},
		&"pointed": {
			&"texture": preload("res://actors/ember_guard/art/center/facial_hair/beard-pointed.png"),
			&"pivot_px": Vector2(141, 108),
			&"outline_px": [
				Vector2(2, 44), Vector2(5, 2), Vector2(6, 2), Vector2(268, 68), Vector2(269, 76),
				Vector2(270, 96), Vector2(270, 112), Vector2(266, 121), Vector2(265, 123), Vector2(262, 128),
				Vector2(245, 145), Vector2(226, 159), Vector2(209, 170), Vector2(135, 142), Vector2(28, 100),
				Vector2(26, 99), Vector2(10, 89), Vector2(9, 88), Vector2(5, 70), Vector2(2, 46),
			],
		},
		&"full": {
			&"texture": preload("res://actors/ember_guard/art/center/facial_hair/beard-full.png"),
			&"pivot_px": Vector2(177, 111),
			&"outline_px": [
				Vector2(8, 30), Vector2(18, 2), Vector2(303, 66), Vector2(310, 99), Vector2(310, 127),
				Vector2(309, 130), Vector2(303, 147), Vector2(301, 151), Vector2(296, 156), Vector2(293, 158),
				Vector2(283, 164), Vector2(273, 169), Vector2(249, 177), Vector2(238, 180), Vector2(233, 180),
				Vector2(147, 171), Vector2(141, 170), Vector2(101, 163), Vector2(81, 159), Vector2(77, 158),
				Vector2(71, 156), Vector2(44, 145), Vector2(38, 142), Vector2(23, 133), Vector2(20, 131),
				Vector2(15, 126), Vector2(13, 123), Vector2(12, 120), Vector2(5, 94), Vector2(2, 77),
				Vector2(2, 74), Vector2(5, 46),
			],
		},
	},
	&"moustache": {
		&"trimmed": {
			&"texture": preload("res://actors/ember_guard/art/center/facial_hair/moustache-trimmed.png"),
			&"pivot_px": Vector2(107, 20),
			&"outline_px": [
				Vector2(2, 29), Vector2(1, 28), Vector2(2, 26), Vector2(5, 22), Vector2(7, 20),
				Vector2(12, 16), Vector2(15, 14), Vector2(19, 12), Vector2(59, 4), Vector2(72, 2),
				Vector2(80, 1), Vector2(88, 1), Vector2(121, 2), Vector2(131, 4), Vector2(134, 5),
				Vector2(142, 8), Vector2(147, 13), Vector2(148, 15), Vector2(149, 18), Vector2(149, 19),
				Vector2(148, 24), Vector2(147, 26), Vector2(145, 28),
			],
		},
		&"handlebar": {
			&"texture": preload("res://actors/ember_guard/art/center/facial_hair/moustache-handlebar.png"),
			&"pivot_px": Vector2(115, 22),
			&"outline_px": [
				Vector2(54, 34), Vector2(31, 34), Vector2(23, 32), Vector2(17, 30), Vector2(11, 27),
				Vector2(9, 25), Vector2(3, 18), Vector2(2, 16), Vector2(2, 13), Vector2(3, 7),
				Vector2(4, 5), Vector2(7, 2), Vector2(9, 1), Vector2(10, 1), Vector2(168, 2),
				Vector2(170, 3), Vector2(173, 6), Vector2(175, 10), Vector2(175, 14), Vector2(171, 22),
				Vector2(169, 24), Vector2(163, 27), Vector2(157, 29),
			],
		},
		&"imperial": {
			&"texture": preload("res://actors/ember_guard/art/center/facial_hair/moustache-imperial.png"),
			&"pivot_px": Vector2(105, 23),
			&"outline_px": [
				Vector2(44, 35), Vector2(29, 35), Vector2(24, 34), Vector2(20, 33), Vector2(16, 31),
				Vector2(11, 28), Vector2(8, 26), Vector2(4, 22), Vector2(1, 13), Vector2(2, 8),
				Vector2(68, 4), Vector2(155, 2), Vector2(156, 3), Vector2(157, 6), Vector2(157, 10),
				Vector2(154, 19), Vector2(152, 22), Vector2(146, 28), Vector2(144, 29), Vector2(140, 30),
			],
		},
	},
}
