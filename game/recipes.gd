extends RefCounted
## Recipe keys and ingredient keys reference the backpack's catalogue IDs.
## Counts are per craft, independently of chest drops and shop bundle sizes.

const Spells := preload("res://game/spell_book.gd")
const ALL := {
	&"healing_potion": {
		description = "Drink to restore all HP.",
		count = 1,
		ingredients = {&"sage": 1, &"yarrow": 1},
	},
	&"mana_potion": {
		description = "Drink to restore all mana.",
		count = 1,
		ingredients = {&"mint": 1, &"sage": 1},
	},
	&"light": {
		description = "For the Ember Pistol and SMG.",
		count = 12,
		ingredients = {&"casings": 6, &"powder": 1},
	},
	&"rifle_round": {
		description = "Heavy rounds for the Musket\nand Ember Rifle.",
		count = 6,
		ingredients = {&"casings": 3, &"powder": 1, &"ingot": 1},
	},
	&"shell": {
		description = "Shells for the Ember Shotgun\nand Sawed-Off.",
		count = 4,
		ingredients = {&"casings": 2, &"powder": 2},
	},
	&"battery": {
		description = "For the Tesla Gun and Railgun.",
		count = 8,
		ingredients = {&"ingot": 1, &"mint": 1},
	},
	&"grenade": {
		description = "Grenades for both launchers.",
		count = 8,
		ingredients = {&"ingot": 1, &"powder": 2, &"casings": 4},
	},
	&"fuel": {
		description = "Fuel for the Flamethrower.",
		count = 50,
		ingredients = {&"powder": 1, &"yarrow": 1},
	},
	&"bolt": {
		description = "Iron-tipped crossbow bolts.",
		count = 5,
		ingredients = {&"ingot": 1},
	},
	&"bomb": {
		description = "Throw to blast nearby foes for\nup to 100 damage.",
		count = 1,
		ingredients = {&"ingot": 1, &"powder": 2},
	},
	&"molotov": {
		description = "Burn the ground for 5s.\nDeal 15 damage every 0.5s.",
		count = 1,
		ingredients = {&"powder": 1, &"yarrow": 1},
	},
	&"haste_potion": {
		description = "Triple movement speed for 30s.",
		count = 1,
		ingredients = {&"mint": 2, &"sage": 1, &"yarrow": 1},
	},
	&"titan_potion": {
		description = "30s · 2× size & melee, +25% crit\nKnockback, ½ damage taken.",
		count = 1,
		ingredients = {&"ruby": 1, &"crystal": 1, &"yarrow": 3},
	},
	&"ruby_staff": {
		description = "Off-hand fire breath.\n%d × %d pulses for %d mana." % [Spells.BREATH_DAMAGE, Spells.BREATH_PULSES, Spells.BREATH_COST],
		count = 1,
		ingredients = {&"ingot": 2, &"ruby": 1},
	},
	&"crystal_staff": {
		description = "Off-hand chain lightning.\n%d × %d targets for %d mana." % [Spells.CHAIN_DAMAGE, Spells.CHAIN_TARGETS, Spells.CHAIN_COST],
		count = 1,
		ingredients = {&"ingot": 2, &"crystal": 1},
	},
	&"emerald_staff": {
		description = "Full heal for you and allies.\nRepel foes for %d mana." % Spells.RENEWAL_COST,
		count = 1,
		ingredients = {&"ingot": 2, &"sage": 1},
	},
}
