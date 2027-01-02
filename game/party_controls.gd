extends RefCounted
## Only the opener drives the native UI. Other pointers have access to the
## shared grid without changing Godot's single mouse position or focus.
const MENU_KEYS := {
	"Tab": KEY_TAB, "Escape": KEY_ESCAPE, "Enter": KEY_ENTER, "KeyJ": KEY_J, "KeyE": KEY_E,
	"ArrowUp": KEY_UP, "ArrowDown": KEY_DOWN, "ArrowLeft": KEY_LEFT, "ArrowRight": KEY_RIGHT,
	"Space": KEY_SPACE, "KeyI": KEY_I, "KeyF": KEY_F,
	"Digit1": KEY_1, "Digit2": KEY_2, "Digit3": KEY_3, "Digit4": KEY_4,
}
var party
var yard
var _last_owner := -1
var _shared := false
var _button_mask := 0
var _pointer := Vector2.ZERO


func _init(group) -> void:
	party = group
	yard = group.yard


func sync_menu() -> void:
	var owner: int = yard.contracts.operator_slot if yard.contracts.visible else party.menus.owner
	if not owner and (yard.inventory.visible or yard.trade.visible or yard.equipment_stand.is_open()):
		owner = 1
	var shared: bool = party.menus.shared_inventory() != null
	if owner != _last_owner or _shared != shared:
		_last_owner = owner
		_shared = shared
		_button_mask = 0
		for hero in party.guests.values():
			party.reset_input(hero)
		if party.bridge:
			party.bridge.menu(owner, shared)


func _position(event: Array) -> Vector2:
	return Vector2(clampf(event[3], 0, 1) * 1280, clampf(event[4], 0, 1) * 720)


func _menu_input(event: Array) -> void:
	var viewport: Viewport = yard.get_viewport()
	if event[2] == "pointer" and event.size() == 8:
		var pos := _position(event)
		var index := int(event[5])
		if index < 0 or index > MOUSE_BUTTON_WHEEL_DOWN:
			return
		var mouse: InputEventMouse
		if index:
			var button := InputEventMouseButton.new()
			button.button_index = index
			button.pressed = bool(event[6])
			button.double_click = bool(event[7])
			if button.pressed:
				_button_mask |= 1 << (index - 1)
			else:
				_button_mask &= ~(1 << (index - 1))
			mouse = button
		else:
			var move := InputEventMouseMotion.new()
			move.relative = pos - _pointer
			mouse = move
		_pointer = pos
		mouse.position = pos
		mouse.global_position = pos
		mouse.button_mask = _button_mask
		viewport.push_input(mouse, true)
	elif event[2] == "key" and event.size() == 4 and event[3] in MENU_KEYS:
		var key := InputEventKey.new()
		key.physical_keycode = MENU_KEYS[event[3]]
		key.keycode = key.physical_keycode
		key.pressed = true
		viewport.push_input(key, true)
		key.pressed = false
		viewport.push_input(key, true)


func action(slot: int, event: Array) -> void:
	if event.size() < 3 or (slot != 1 and not party.guests.has(slot)):
		return
	var op: String = event[2]
	if yard._victory > 0.0:
		return
	if yard.contracts.visible:
		if slot == yard.contracts.operator_slot:
			if op == "close":
				yard.contracts.close()
			else:
				_menu_input(event)
		return
	var bag = party.menus.shared_inventory()
	if bag and op == "cancel_drag":
		bag.cancel_drag(slot)
		if slot == bag.player_slot:
			_button_mask = 0
		return
	if bag and slot != bag.player_slot:
		if op == "pointer" and event.size() == 8:
			bag.shared_pointer(slot, _position(event), int(event[5]), bool(event[6]))
		return
	if op == "quick":
		if event.size() != 4 or party.menus.owner or yard.get_tree().paused:
			return
		# Browser JSON numbers arrive as floats. Accept only exact indices.
		if typeof(event[3]) not in [TYPE_INT, TYPE_FLOAT] or event[3] != int(event[3]):
			return
		yard.request_consumable(int(event[3]), {} if slot == 1 else party.guests[slot])
		return
	if slot == 1:
		if party.menus.owner:
			return
		if op == "close":
			if yard.inventory.visible:
				yard.inventory.close()
			elif yard.trade.visible:
				yard.trade.close()
			elif yard.equipment_stand.is_open():
				yard.equipment_stand.close()
		elif bag:
			_menu_input(event)
		elif op == "inventory":
			yard._open_inventory()
		return
	if party.menus.owner:
		if party.menus.owner == slot:
			if op == "key" and event.size() == 4 and event[3] == "KeyI":
				party.menus.request(slot, "workshop")
			elif op == "close":
				party.menus.request(slot, "close")
			else:
				_menu_input(event)
		return
	if yard.get_tree().paused or yard.equipment_stand.is_open() or yard._menu_navigation:
		return
	var hero: Dictionary = party.guests[slot]
	if hero.health <= 0 or hero.motion.descent.active:
		return
	if op == "restart":
		if yard._in_crypt:
			yard.restart_encounter()
		else:
			yard.reset_training()
		return
	var motion = hero.motion
	match op:
		"cancel":
			party.reset_input(hero)
		"inventory", "recipes", "workshop":
			party.menus.request(slot, op)
		"interact":
			yard.guest_interact(hero)
		"pace":
			hero.running = not hero.running
		"stance":
			motion.toggle_stance()
		"getup":
			motion.request_get_up()
		"thrust":
			party.queue_action(hero, &"thrust")
		"kick", "grab":
			if hero.auto != null:
				party.toggle_auto(hero)
			if op == "kick":
				hero.kick_held = true
			party.queue_action(hero, StringName(op))
		"kick_stop":
			hero.kick_held = false
			yard._encounter.grapple.release(hero.rig, &"kick")
		"main":
			party.queue_action(hero, &"yard_main_attack", &"near")
		"cheat":
			motion.cheats_enabled = not motion.cheats_enabled
			hero.health = yard.MAX_HEALTH
			hero.mana = hero.max_mana
		"preset":
			if hero.auto != null:
				party.toggle_auto(hero)
			if hero.pack.switch_preset():
				party.refresh_gear(hero)
		"auto":
			party.toggle_auto(hero)
		"tools", "training":
			if not yard._in_crypt:
				_training(hero, event)


func _training(hero: Dictionary, event: Array) -> void:
	if event[2] == "tools":
		if party.bridge:
			var kits: Array = yard.LOADOUT_LABELS.values()
			for i in kits.size():
				if not yard.training_kit_available(i, hero.pack, hero.motion.cheats_enabled):
					kits[i] = ""
			party.bridge.tools(hero.slot, JSON.stringify([kits,
				yard.ATTACK_LABELS.values(), yard.REACTIONS.values()]))
		return
	if event.size() != 5:
		return
	var i := int(event[4])
	match event[3]:
		"loadout":
			if yard.training_kit_available(i, hero.pack, hero.motion.cheats_enabled):
				party.equip(hero, yard.LOADOUTS.keys()[i], true)
		"attack":
			if i >= 0 and i < yard.ATTACK_LABELS.size():
				hero.attack = yard.ATTACK_LABELS.keys()[i]
		"target":
			yard.set_training_target(&"opponent" if yard._training_target == &"straw" else &"straw")
		"reaction":
			if i >= 0 and i < yard.REACTIONS.size():
				yard.set_reaction_preset(yard.REACTIONS.keys()[i])
		"heal":
			hero.health = yard.MAX_HEALTH
			hero.mana = hero.max_mana
			yard.heal_training(&"opponent")
		"player":
			party.training_hit(hero)
		"opponent":
			yard.apply_training_hit(&"opponent")
		"impulse":
			yard._flip_impulse()
		"speed":
			yard.set_training_speed(yard.TRAINING_SPEEDS[posmod(i, yard.TRAINING_SPEEDS.size())])
		"effects":
			yard.set_combat_effects(not yard.effects_enabled)
		"bones":
			yard.set_skeleton_visible(not yard._diagnostics.show_skeleton)
		"hitboxes":
			yard.set_hitboxes_visible(not yard._diagnostics.show_hitboxes)
