extends RefCounted
## Recipe keys and ingredient keys reference the backpack's catalogue IDs.
## Counts are per craft, independently of chest drops and shop bundle sizes.

const Spells := preload("res://game/spell_book.gd")
const POTION_HEAL := 40
const POTION_MANA := Spells.MAX_MANA / 3
const ALL := {
	&"healing_potion": {
		description = "Drink to restore %d HP." % POTION_HEAL,
		count = 1,
		ingredients = {&"sage": 1, &"yarrow": 1},
	},
	&"mana_potion": {
		description = "Drink to restore %d mana." % POTION_MANA,
		count = 1,
		ingredients = {&"mint": 1, &"sage": 1},
	},
	&"light": {
		description = "Ammunition for the Ember Pistol and SMG.",
		count = 6,
		ingredients = {&"casings": 6, &"powder": 1},
	},
	&"rifle_round": {
		description = "Heavy rounds for the Ember Rifle.",
		count = 3,
		ingredients = {&"casings": 3, &"powder": 1, &"ingot": 1},
	},
	&"shell": {
		description = "Scattershot shells for the Ember Shotgun.",
		count = 2,
		ingredients = {&"casings": 2, &"powder": 2},
	},
	&"battery": {
		description = "Power cells for the Tesla Gun.",
		count = 4,
		ingredients = {&"ingot": 1, &"mint": 1},
	},
	&"ruby_staff": {
		description = "Off-hand chain lightning.\n%d damage for %d mana." % [Spells.CHAIN_DAMAGE, Spells.CHAIN_COST],
		count = 1,
		ingredients = {&"ingot": 2, &"ruby": 1},
	},
}
