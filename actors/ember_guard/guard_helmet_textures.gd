extends RefCounted

## Original helmet layers and contact hulls in the shared head canvas.

const FRONT := {
	&"leather_hood": preload("res://actors/ember_guard/art/center/helmets/leather_hood-front.png"),
	&"open_iron": preload("res://actors/ember_guard/art/center/helmets/open_iron-front.png"),
	&"heavy_knight": preload("res://actors/ember_guard/art/center/helmets/heavy_knight-front.png"),
}

const REAR := {
	&"leather_hood": preload("res://actors/ember_guard/art/center/helmets/leather_hood-rear.png"),
	&"open_iron": preload("res://actors/ember_guard/art/center/helmets/open_iron-rear.png"),
}

const NAPE := preload("res://actors/ember_guard/art/center/helmets/compatible-nape.png")

const OUTLINES := {
	&"leather_hood": [
		Vector2(-10, 293), Vector2(-9, 178), Vector2(-8, 173), Vector2(-4, 161), Vector2(0, 151),
		Vector2(10, 127), Vector2(18, 109), Vector2(25, 95), Vector2(29, 89), Vector2(32, 85),
		Vector2(37, 79), Vector2(46, 69), Vector2(69, 46), Vector2(80, 37), Vector2(84, 34),
		Vector2(96, 26), Vector2(110, 19), Vector2(125, 14), Vector2(153, 6), Vector2(161, 4),
		Vector2(174, 1), Vector2(186, -1), Vector2(193, -2), Vector2(210, -3), Vector2(244, -3),
		Vector2(258, -2), Vector2(264, -1), Vector2(279, 2), Vector2(283, 3), Vector2(290, 5),
		Vector2(299, 8), Vector2(310, 12), Vector2(315, 14), Vector2(322, 17), Vector2(333, 22),
		Vector2(339, 25), Vector2(344, 28), Vector2(352, 33), Vector2(364, 41), Vector2(368, 44),
		Vector2(373, 48), Vector2(380, 54), Vector2(404, 77), Vector2(405, 78), Vector2(413, 87),
		Vector2(416, 91), Vector2(430, 112), Vector2(432, 117), Vector2(434, 123), Vector2(436, 138),
		Vector2(436, 154), Vector2(433, 269), Vector2(430, 383), Vector2(429, 387), Vector2(428, 390),
		Vector2(425, 396), Vector2(422, 400), Vector2(416, 406), Vector2(412, 409), Vector2(409, 411),
		Vector2(399, 416), Vector2(383, 421), Vector2(376, 423), Vector2(365, 425), Vector2(358, 426),
		Vector2(349, 427), Vector2(286, 430), Vector2(271, 430), Vector2(210, 429), Vector2(197, 428),
		Vector2(189, 427), Vector2(182, 426), Vector2(152, 421), Vector2(136, 418), Vector2(121, 415),
		Vector2(28, 396), Vector2(24, 395), Vector2(16, 392), Vector2(4, 386), Vector2(1, 384),
		Vector2(-6, 377), Vector2(-7, 375), Vector2(-8, 371), Vector2(-10, 300),
	],
	&"open_iron": [
		Vector2(4, 277), Vector2(-6, 190), Vector2(-7, 156), Vector2(-7, 132), Vector2(-5, 125),
		Vector2(-2, 117), Vector2(0, 112), Vector2(3, 105), Vector2(8, 95), Vector2(14, 85),
		Vector2(19, 78), Vector2(23, 73), Vector2(29, 66), Vector2(38, 57), Vector2(46, 50),
		Vector2(52, 45), Vector2(57, 41), Vector2(64, 36), Vector2(70, 32), Vector2(83, 24),
		Vector2(128, 1), Vector2(134, -2), Vector2(139, -4), Vector2(145, -6), Vector2(152, -8),
		Vector2(161, -10), Vector2(166, -11), Vector2(172, -12), Vector2(183, -13), Vector2(218, -13),
		Vector2(227, -12), Vector2(234, -11), Vector2(239, -10), Vector2(248, -8), Vector2(252, -7),
		Vector2(262, -4), Vector2(271, -1), Vector2(276, 1), Vector2(311, 16), Vector2(331, 26),
		Vector2(339, 31), Vector2(348, 37), Vector2(355, 42), Vector2(366, 51), Vector2(415, 96),
		Vector2(417, 99), Vector2(418, 101), Vector2(419, 104), Vector2(424, 127), Vector2(425, 132),
		Vector2(425, 138), Vector2(424, 143), Vector2(423, 146), Vector2(408, 181), Vector2(153, 317),
		Vector2(151, 318), Vector2(147, 319), Vector2(141, 319), Vector2(41, 295), Vector2(33, 293),
		Vector2(24, 290), Vector2(17, 287), Vector2(13, 285), Vector2(10, 283),
	],
	&"heavy_knight": [
		Vector2(-13, 346), Vector2(0, 161), Vector2(1, 156), Vector2(2, 152), Vector2(8, 137),
		Vector2(12, 128), Vector2(14, 124), Vector2(22, 109), Vector2(31, 94), Vector2(35, 88),
		Vector2(43, 77), Vector2(47, 72), Vector2(55, 63), Vector2(57, 61), Vector2(70, 49),
		Vector2(75, 45), Vector2(83, 39), Vector2(124, 9), Vector2(127, 7), Vector2(133, 4),
		Vector2(140, 1), Vector2(146, -1), Vector2(153, -3), Vector2(161, -5), Vector2(166, -6),
		Vector2(172, -7), Vector2(179, -8), Vector2(187, -9), Vector2(214, -9), Vector2(223, -8),
		Vector2(229, -7), Vector2(239, -5), Vector2(245, -3), Vector2(250, -1), Vector2(285, 16),
		Vector2(307, 27), Vector2(325, 38), Vector2(339, 48), Vector2(345, 53), Vector2(352, 59),
		Vector2(371, 78), Vector2(419, 135), Vector2(421, 139), Vector2(432, 165), Vector2(436, 238),
		Vector2(436, 241), Vector2(424, 384), Vector2(423, 388), Vector2(422, 391), Vector2(421, 393),
		Vector2(418, 397), Vector2(414, 402), Vector2(413, 403), Vector2(403, 411), Vector2(400, 413),
		Vector2(389, 420), Vector2(377, 426), Vector2(372, 428), Vector2(309, 430), Vector2(266, 430),
		Vector2(247, 429), Vector2(236, 428), Vector2(226, 427), Vector2(210, 425), Vector2(196, 423),
		Vector2(185, 421), Vector2(175, 419), Vector2(166, 417), Vector2(130, 408), Vector2(107, 402),
		Vector2(74, 393), Vector2(61, 389), Vector2(43, 383), Vector2(28, 377), Vector2(16, 372),
		Vector2(14, 371), Vector2(3, 365), Vector2(-2, 362), Vector2(-5, 360), Vector2(-9, 357),
		Vector2(-10, 356), Vector2(-12, 353), Vector2(-13, 351),
	],
}

const NAPE_OUTLINE := [
	Vector2(-21, 342), Vector2(8, 246), Vector2(9, 243), Vector2(117, 243), Vector2(122, 342),
	Vector2(122, 355), Vector2(121, 360), Vector2(120, 363), Vector2(118, 367), Vector2(79, 442),
	Vector2(77, 443), Vector2(66, 443), Vector2(62, 442), Vector2(56, 439), Vector2(14, 414),
	Vector2(11, 412), Vector2(8, 409), Vector2(4, 403), Vector2(3, 401), Vector2(-21, 344),
]
