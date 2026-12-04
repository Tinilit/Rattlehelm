class_name EncounterDef
extends Resource

@export var id: StringName
@export var roster: Array[EnemyDef] = []
@export var reinforcement: EnemyDef
@export var reinforcement_interval_ticks := 0
@export var first_reinforcement_required := false
