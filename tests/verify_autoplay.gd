extends SceneTree
## Exercise the same controls, actors, drops and exits as the Web game.

const MAIN := preload("res://game/Main.tscn")
const SpellBook := preload("res://game/spell_book.gd")
const STEP := 1.0 / 60.0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	if not ok:
		_failed += 1
		push_error(detail)


func _run() -> void:
	seed(53)
	var yard := MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	_check(yard._autoplay == null, "Manual play must be the default")
	if not DisplayServer.is_touchscreen_available() and not OS.has_feature("mobile"):
		_check(yard._auto_button == null, "No extra desktop HUD")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	yard._input(touch)
	var toggle: Button = yard._auto_button
	_check(toggle.visible and not toggle.button_pressed, "First touch exposes the control without opting in")
	toggle.button_pressed = true
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	yard._input(key)
	_check(yard._autoplay == null and not toggle.button_pressed, "Manual movement cancels autoplay")
	toggle.button_pressed = true
	yard.set_debug_panel_visible(true)
	_check(yard._autoplay == null, "Opening tools stops autoplay")
	yard.set_debug_panel_visible(false)

	# Fix the loot roll and wave size, then play from spawn with no injected
	# movement or health changes. A timeout catches navigation deadlocks.
	yard.chest._reward = &"greatsword"
	yard._stage.run_seed = 53
	yard._encounter.wave_max = 10
	toggle.button_pressed = true
	var released: Array[StringName] = []
	yard.motion.spell_released.connect(func(id, _origin, _facing, _remaining): released.append(id))
	var melee := false
	var boss_melee := false
	var reward := false
	var fell := false
	for frame in 60 * 80:
		yard.tick(STEP, Vector2.ZERO, false)
		melee = melee or yard.motion.combat_state() == &"attack"
		if yard._encounter.progress().phase == &"boss" and yard.motion.combat_state() == &"attack":
			boss_melee = true
		reward = reward or (yard.boss_chest.landed() and not yard.boss_chest.has_loot())
		fell = fell or yard._stage.falling
		if yard._stage.plan.number == 2 or not toggle.button_pressed:
			break
	_check(yard._yard_supplies_checked and melee, "Loot the starter chest and swing the equipped weapon")
	_check(boss_melee and reward, "Engage the boss in melee and collect its reward")
	_check(released.is_empty(), "The sword must clear the arena without spells")
	_check(yard._stage.plan.number == 2 and not fell and toggle.button_pressed, "Avoid the pit and continue through the exit")
	toggle.button_pressed = false
	_check(yard._autoplay == null and not yard.motion.has_aim(), "Stop clears targeting")

	# Use a known automatic weapon regardless of the random boss reward.
	_check(yard.set_loadout(&"rifle"), "Equip rifle for the next patrol")
	toggle.button_pressed = true
	for frame in 600:
		yard.tick(STEP, Vector2.ZERO, false)
		if released.has(&"rifle") and yard.motion.trigger_held(&"near"):
			break
	_check(released.has(&"rifle") and yard.motion.trigger_held(&"near"), "Fire real rounds at the patrol")
	yard.get_window().focus_exited.emit()
	_check(not toggle.button_pressed and not yard.motion.channel_active() and not yard.motion.trigger_held(&"near"),
		"Focus loss must release held attacks")
	toggle.button_pressed = true
	var reloaded := false
	for frame in 1200:
		yard.tick(STEP, Vector2.ZERO, false)
		reloaded = reloaded or yard.motion.is_reloading()
		if yard.guard.held_item(&"near") == &"greatsword":
			break
	_check(reloaded and yard.guard.held_item(&"near") == &"greatsword",
		"Reload, then fall back to the acquired greatsword when rounds run out")
	for id in released:
		_check(not SpellBook.SPELLS.has(id), "No spell while aiming, reloading or switching weapons")
	yard._health.player = 0
	yard._refresh_passage()
	_check(yard._autoplay == null and not toggle.visible and yard._restart.visible, "Death returns control to Restart")
	yard._restart.pressed.emit()
	_check(toggle.visible and not toggle.button_pressed and yard._health.player > 0, "Restart waits for a new tap")
	yard.free()
	print("Autoplay failures: %d" % _failed)
	quit(int(_failed != 0))
