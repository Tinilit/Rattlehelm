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
	_casts()
	_channel()
	_firearms()
	_finishers()
	_yard.free()
	print("Mana failures: %d" % _failed)
	quit(int(_failed != 0))


func _casts() -> void:
	for kind: StringName in [&"fire", &"ice", &"lightning"]:
		var cost: int = _yard.SpellBook.SPELLS[kind].mana
		_yard.reset_training()
		_yard.set_spell(kind)
		_yard.mana = cost
		_check(_yard.request_spell() and not _yard.request_spell(), "One accepted %s cast" % kind)
		_tick(CAST.RELEASE - 0.03)
		_check(_yard.mana == cost, "No charge before %s release" % kind)
		_tick(0.06)
		_check(_yard.mana == 0, "Spend exactly one %s cost on release" % kind)
		_tick(3.0)
		_yard._submit(&"yard_cast", kind)
		_check(not _yard.request_spell() and _yard._inputs.is_empty() and _yard.mana == 0,
			"An empty pool never recharges or blocks the next weapon command")
		_yard.refill_mana()
		_check(_yard.mana == _yard.MAX_MANA and _yard.request_spell(), "A refill enables %s" % kind)
		_tick(0.11)
		_yard.get_window().focus_exited.emit()
		_tick(0.7)
		_check(_yard.mana == _yard.MAX_MANA and not _yard.motion.channel_active(),
			"Focus loss before release cancels %s without charge" % kind)


func _channel() -> void:
	_yard.reset_training()
	_yard.mana = 20
	_yard.set_spell(&"lightning")
	_yard._submit(&"yard_cast", &"lightning")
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
	_yard._submit(&"yard_cast", &"lightning")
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
	_check(not _yard.request_execution() and _yard.mana == 7, "No reward without a marked victim")
	for start: int in [7, 78]:
		if start != 7:
			_yard.restart_encounter()
			_check(_yard.mana == _yard.MAX_MANA, "Restart resets mana")
			_yard.mana = start
		var victim: EmberGuard = _yard.get_node(^"Demon1")
		victim.position = _yard.guard.position + Vector2(64, 0)
		var health: int = _yard._encounter.snapshot()[0].health
		_yard._encounter.spell_hit(0, {&"damage": health - 1, &"reaction": &"hit_reaction"}, Vector2.RIGHT)
		_yard._submit(&"execute")
		_tick(0.1)
		_check(_yard.motion.execution_invulnerable and _yard.mana == start, "Marking a victim pays nothing")
		_tick(0.6)
		_check(_yard.mana == mini(start + 30, _yard.MAX_MANA) and _yard._encounter.living_count() == 0,
			"A successful F restores a third once, capped at full")
