extends RefCounted

const DEFAULT := &"fire"
const SPELLS := {
	&"fire": {&"label": "Вогонь", &"speed": 340.0, &"range": 365.0, &"radius": 7.0,
		&"damage": 18, &"reaction": &"hit_reaction", &"color": Color("fa7237"), &"light": Color("ffd979")},
	&"lightning": {&"label": "Блискавка", &"speed": 0.0, &"range": 300.0, &"radius": 2.0,
		&"damage": 16, &"reaction": &"stagger", &"color": Color("588fff"), &"light": Color("99ecff")},
	&"ice": {&"label": "Лід", &"speed": 525.0, &"range": 420.0, &"radius": 5.0,
		&"damage": 14, &"reaction": &"hit_reaction", &"color": Color("60c2fa"), &"light": Color("b7f6ff")},
}
