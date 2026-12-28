extends SceneTree
## Exercise the real release signal, channel clock and finisher impact.

const MAIN := preload("res://game/Main.tscn")
const CAST := preload("res://actors/ember_guard/guard_cast.gd")
var _yard
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed += 1
		push_error(message)


func _tick(seconds: float) -> void:
	_yard.tick(seconds, Vector2.ZERO, false)


func _run() -> void:
	_yard = MAIN.instantiate()
	root.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.set_combat_effects(false)
	_check(_yard.snapshot().mana == 90, "New runs start with a full pool")
	_yard.set_loadout(&"near")
	_check(not _yard.knows_lightning and _yard.snapshot().selected_spell.is_empty()
		and not _yard._mana_meter.visible and not _yard.request_spell() and _yard._inputs.is_empty(),
		"Without a staff or grimoire there is no queued magic or mana bar")
	var hp = _yard._health_meter
	_check(hp.visible and hp.health and hp._amount == 100 and hp.get_index() + 1 == _yard._mana_meter.get_index(),
		"Health stays above the mana row even before magic unlocks")
	_yard.set_training_health(&"player", 42)
	_check(hp._amount == 42 and hp._capacity == 100 and _yard.mana == 90,
		"The health row tracks actual HP without changing mana")
	_yard.reset_training()
	_check(hp._amount == 100, "Restart restores the health row")
	_firearms()
	_casts()
	_channel()
	_finishers()
	_yard._enable_touch()
	_check(hp._touch and _yard._mana_meter._touch and hp.custom_minimum_size == _yard._mana_meter.custom_minimum_size,
		"Both meters scale together on touch")
	_yard.free()
	print("Mana failures: %d" % _failed)
	quit(int(_failed != 0))


func _casts() -> void:
	_yard.reset_training()
	_yard.set_loadout(&"near")
	_check(_yard.learn_lightning() and not _yard.learn_lightning()
		and _yard._mana_meter.visible and _yard.snapshot().selected_spell == &"lightning",
		"The first grimoire unlocks lightning and its mana meter exactly once")
	var cost: int = _yard.SpellBook.SPELLS.lightning.mana
	_yard.mana = cost
	_check(_yard.request_spell() and not _yard.request_spell(), "One accepted lightning cast")
	_tick(CAST.RELEASE - 0.03)
	_check(_yard.mana == cost, "No charge before release")
	_tick(0.06)
	_check(_yard.mana == 0, "Spend exactly one lightning cost on release")
	_tick(3.0)
	_check(not _yard.request_spell() and _yard._inputs.is_empty() and _yard.mana == 0,
		"An empty pool never recharges or blocks the next weapon command")
	_yard.refill_mana()
	_check(_yard.mana == _yard.MAX_MANA and _yard.request_spell(), "A refill enables lightning")
	_tick(0.11)
	_yard.get_window().focus_exited.emit()
	_tick(0.7)
	_check(_yard.mana == _yard.MAX_MANA and not _yard.motion.channel_active(),
		"Focus loss before release cancels lightning without charge")


func _channel() -> void:
	_yard.reset_training()
	_yard.mana = 20
	_yard._cast(&"lightning", true)
	_tick(CAST.RELEASE + 0.01)
	_check(_yard.motion.channel_active() and _yard.mana == 14, "Opening pulse charges once")
	_tick(_yard.ARC_INTERVAL)
	_check(_yard.mana == 8, "The next pulse spends another six")
	_tick(1.0)
	_check(_yard.mana == 2 and not _yard.motion.channel_active() and not _yard._magic.channel_active(),
		"A long frame stops the channel after its last affordable pulse")
	_tick(1.0)
	_check(_yard.mana == 2 and not _yard.request_spell(), "Keep the remainder below one pulse")
	_yard.refill_mana()
	_yard._cast(&"lightning", true)
	_tick(1.0)
	_yard.get_window().focus_exited.emit()
	_tick(0.7)
	_check(_yard.mana == 72 and not _yard.motion.channel_active(), "Focus loss stops a live channel")


func _firearms() -> void:
	for id: StringName in [&"pistol", &"tesla"]:
		for start: int in [0, 90]:
			_yard.reset_training()
			_yard.mana = start
			_yard.set_loadout(id)
			var rounds: int = _yard.motion.ammo(&"near").loaded
			_check(_yard.request_selected_attack(&"near", 0.0, true), "Fire %s at %d mana" % [id, start])
			_tick(0.5)
			_check(_yard.motion.ammo(&"near").loaded < rounds and _yard.mana == start,
				"%s consumes ammunition without needing magic" % id)


func _finishers() -> void:
	_yard.reset_training()
	_yard.set_loadout(&"near")
	_yard.mana = 7
	_yard._encounter.demon_types = 1
	_yard.guard.position = _yard.YARD_DOOR
	_check(_yard.request_passage() and _yard.mana == 7, "Switching rooms preserves mana")
	_yard._encounter.critical_chance = 1.0
	_yard.set_training_health(&"player", 60)
	var fiend = _yard._encounter._enemies[0]
	fiend.rig.position = _yard.guard.position + Vector2(104, 0)
	_yard.motion.aim_at(fiend.rig.global_position - Vector2(0, 95))
	_check(_yard.request_attack(&"horizontal", &"near"), "Attack the uninjured fiend")
	_tick(0.4)
	_check(fiend.health == fiend.health_max - 24 and not _yard.motion.execution_invulnerable
		and fiend.execution == null and _yard.mana == 7 and _yard.snapshot().player_health == 60,
		"A nonlethal sword critical deals double damage without a finisher, healing or mana")
	for start: int in [7, 78]:
		_yard.restart_encounter()
		_check(_yard.mana == _yard.MAX_MANA, "Restart resets mana")
		_yard.mana = start
		var living: int = _yard._encounter.living_count()
		_yard._encounter._enemies[0].health = 24
		var victim: EmberGuard = _yard.get_node(^"Demon1")
		victim.position = _yard.guard.position + Vector2(104, 0)
		_yard.motion.aim_at(victim.global_position - Vector2(0, 95))
		_check(_yard.request_attack(&"horizontal", &"near"), "Attack a fiend on exactly twice the base damage")
		for frame in 30:
			_tick(1.0 / 60)
			if _yard.motion.execution_invulnerable:
				break
		_check(_yard.motion.execution_invulnerable and _yard.mana == start, "No mana before the critical impact")
		_tick(0.6)
		_check(_yard.mana == mini(start + 30, _yard.MAX_MANA) and _yard._encounter.living_count() == living - 1
			and _yard._encounter._enemies[0].health == 0,
			"A lethal critical restores a third once, capped at full")
