extends RefCounted

## Authored helmet paint and its alpha hull in the common head canvas.
## Hulls use the 180/255 alpha boundary in unpadded head pixels.

const FRONT := {
	&"ember_guard_helmet": preload("res://actors/ember_guard/art/center/helmets/ember_guard_helmet-front.png"),
	&"leather_cap": preload("res://actors/ember_guard/art/center/helmets/leather_cap-front.png"),
	&"chainmail_coif": preload("res://actors/ember_guard/art/center/helmets/chainmail_coif-front.png"),
	&"plate_helmet": preload("res://actors/ember_guard/art/center/helmets/plate_helmet-front.png"),
}

const REAR := {
	&"ember_guard_helmet": preload("res://actors/ember_guard/art/center/helmets/ember_guard_helmet-rear.png"),
	&"leather_cap": preload("res://actors/ember_guard/art/center/helmets/leather_cap-rear.png"),
	&"chainmail_coif": preload("res://actors/ember_guard/art/center/helmets/chainmail_coif-rear.png"),
}

const NAPE := preload("res://actors/ember_guard/art/center/helmets/compatible-nape.png")

const OUTLINES := {
	&"ember_guard_helmet": [
		Vector2(11, 190), Vector2(11, 148), Vector2(12, 143), Vector2(14, 135),
		Vector2(17, 127), Vector2(26, 109), Vector2(32, 100), Vector2(35, 96),
		Vector2(43, 87), Vector2(58, 72), Vector2(70, 62), Vector2(73, 60),
		Vector2(84, 53), Vector2(89, 50), Vector2(101, 44), Vector2(131, 30),
		Vector2(143, 25), Vector2(149, 23), Vector2(161, 20), Vector2(171, 18),
		Vector2(177, 17), Vector2(184, 16), Vector2(195, 15), Vector2(235, 15),
		Vector2(246, 16), Vector2(252, 17), Vector2(263, 19), Vector2(267, 20),
		Vector2(277, 23), Vector2(280, 24), Vector2(288, 27), Vector2(322, 42),
		Vector2(338, 50), Vector2(344, 54), Vector2(354, 61), Vector2(389, 89),
		Vector2(398, 98), Vector2(399, 100), Vector2(405, 115), Vector2(406, 118),
		Vector2(411, 134), Vector2(411, 138), Vector2(408, 144), Vector2(406, 147),
		Vector2(403, 151), Vector2(393, 164), Vector2(134, 298), Vector2(131, 299),
		Vector2(119, 299), Vector2(109, 297), Vector2(105, 296), Vector2(90, 291),
		Vector2(78, 285), Vector2(72, 281), Vector2(68, 278), Vector2(20, 219),
		Vector2(18, 215),
	],
	&"leather_cap": [
		Vector2(128, 302), Vector2(117, 302), Vector2(111, 301), Vector2(103, 299),
		Vector2(92, 295), Vector2(86, 292), Vector2(81, 288), Vector2(71, 278),
		Vector2(24, 230), Vector2(22, 226), Vector2(14, 202), Vector2(8, 155),
		Vector2(8, 154), Vector2(9, 147), Vector2(10, 144), Vector2(14, 134),
		Vector2(17, 127), Vector2(24, 113), Vector2(28, 106), Vector2(34, 97),
		Vector2(42, 86), Vector2(56, 72), Vector2(62, 67), Vector2(67, 63),
		Vector2(77, 56), Vector2(96, 43), Vector2(99, 41), Vector2(107, 37),
		Vector2(116, 33), Vector2(124, 30), Vector2(127, 29), Vector2(134, 27),
		Vector2(162, 20), Vector2(168, 19), Vector2(182, 17), Vector2(191, 16),
		Vector2(220, 16), Vector2(235, 17), Vector2(246, 18), Vector2(255, 19),
		Vector2(263, 20), Vector2(274, 22), Vector2(278, 23), Vector2(291, 27),
		Vector2(297, 29), Vector2(321, 39), Vector2(323, 40), Vector2(337, 48),
		Vector2(349, 56), Vector2(354, 60), Vector2(369, 75), Vector2(391, 101),
		Vector2(399, 117), Vector2(403, 133), Vector2(403, 142), Vector2(402, 146),
		Vector2(398, 154), Vector2(387, 171), Vector2(132, 300),
	],
	&"chainmail_coif": [
		Vector2(90, 340), Vector2(67, 335), Vector2(46, 328), Vector2(30, 322),
		Vector2(19, 317), Vector2(14, 314), Vector2(12, 312), Vector2(11, 310),
		Vector2(11, 305), Vector2(13, 194), Vector2(14, 172), Vector2(18, 155),
		Vector2(19, 151), Vector2(20, 148), Vector2(26, 131), Vector2(37, 109),
		Vector2(39, 106), Vector2(47, 95), Vector2(57, 82), Vector2(63, 76),
		Vector2(80, 61), Vector2(84, 58), Vector2(102, 47), Vector2(124, 35),
		Vector2(126, 34), Vector2(151, 25), Vector2(155, 24), Vector2(183, 19),
		Vector2(210, 17), Vector2(223, 17), Vector2(244, 19), Vector2(262, 22),
		Vector2(282, 27), Vector2(285, 28), Vector2(301, 34), Vector2(320, 43),
		Vector2(322, 44), Vector2(341, 56), Vector2(345, 59), Vector2(363, 74),
		Vector2(367, 78), Vector2(380, 93), Vector2(389, 105), Vector2(391, 108),
		Vector2(397, 120), Vector2(398, 123), Vector2(404, 143), Vector2(404, 149),
		Vector2(403, 153), Vector2(402, 156), Vector2(399, 162), Vector2(396, 167),
		Vector2(394, 170), Vector2(387, 180), Vector2(386, 181), Vector2(177, 340),
		Vector2(173, 342), Vector2(166, 343), Vector2(164, 343), Vector2(132, 342),
		Vector2(110, 341),
	],
	&"plate_helmet": [
		Vector2(17, 365), Vector2(16, 363), Vector2(14, 218), Vector2(14, 202),
		Vector2(15, 194), Vector2(16, 189), Vector2(17, 185), Vector2(18, 182),
		Vector2(23, 168), Vector2(25, 163), Vector2(31, 151), Vector2(38, 139),
		Vector2(41, 134), Vector2(48, 124), Vector2(51, 120), Vector2(55, 115),
		Vector2(63, 106), Vector2(72, 97), Vector2(80, 90), Vector2(84, 87),
		Vector2(98, 77), Vector2(101, 75), Vector2(133, 54), Vector2(138, 51),
		Vector2(144, 48), Vector2(149, 46), Vector2(164, 41), Vector2(177, 38),
		Vector2(183, 37), Vector2(192, 36), Vector2(206, 35), Vector2(210, 35),
		Vector2(224, 36), Vector2(236, 38), Vector2(248, 41), Vector2(251, 42),
		Vector2(261, 46), Vector2(275, 53), Vector2(311, 74), Vector2(314, 76),
		Vector2(322, 82), Vector2(333, 91), Vector2(344, 102), Vector2(367, 127),
		Vector2(410, 200), Vector2(410, 205), Vector2(404, 252), Vector2(376, 378),
		Vector2(374, 384), Vector2(371, 390), Vector2(367, 396), Vector2(364, 400),
		Vector2(355, 409), Vector2(350, 413), Vector2(344, 417), Vector2(336, 421),
		Vector2(333, 422), Vector2(329, 423), Vector2(310, 423), Vector2(169, 407),
		Vector2(162, 406), Vector2(150, 404), Vector2(134, 401), Vector2(118, 397),
		Vector2(30, 371), Vector2(24, 369), Vector2(20, 367),
	],
}

const NAPE_OUTLINE := [
		Vector2(115, 244), Vector2(122, 344), Vector2(122, 354), Vector2(121, 360),
		Vector2(120, 363), Vector2(118, 367), Vector2(79, 442), Vector2(76, 443),
		Vector2(66, 443), Vector2(60, 441), Vector2(58, 440), Vector2(14, 414),
		Vector2(6, 406), Vector2(2, 398), Vector2(-20, 346), Vector2(-21, 343),
		Vector2(-21, 342), Vector2(8, 247), Vector2(9, 244),
]
