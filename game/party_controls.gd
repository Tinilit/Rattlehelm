extends RefCounted
## Remote commands target the sender's own hero. Only the player who opened
## a native menu can send pointer events to it, and only while it is open.
const MENU_KEYS := {
	"Tab": KEY_TAB, "Escape": KEY_ESCAPE, "Enter": KEY_ENTER, "KeyJ": KEY_J, "KeyQ": KEY_Q,
	"ArrowUp": KEY_UP, "ArrowDown": KEY_DOWN, "ArrowLeft": KEY_LEFT, "ArrowRight": KEY_RIGHT,
	"Space": KEY_SPACE, "KeyI": KEY_I, "KeyF": KEY_F,
}
var party
var yard
var _last_owner := -1
var _button_mask := 0
var _pointer := Vector2.ZERO


func _init(group) -> void:
	party = group
	yard = group.yard


func sync_menu() -> void:
	var owner: int = party.menus.owner
	if not owner and (yard.inventory.visible or yard.trade.visible or yard.equipment_stand.is_open()):
		owner = 1
	if owner != _last_owner:
		_last_owner = owner
		_button_mask = 0
		for hero in party.guests.values():
			party.reset_input(hero)
		if party.bridge:
			party.bridge.menu(owner)


func _menu_input(event: Array) -> void:
	var viewport: Viewport = yard.get_viewport()
	if event[2] == "pointer" and event.size() == 8:
		var pos := Vector2(clampf(event[3], 0, 1) * 1280, clampf(event[4], 0, 1) * 720)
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
	if event.size() < 3 or not party.guests.has(slot) or party.exchange.active():
		return
	var op: String = event[2]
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
	if hero.health <= 0:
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
		"potion":
			party.use_potion(hero)
		"pace":
			hero.running = not hero.running
		"stance":
			motion.toggle_stance()
		"getup":
			motion.request_get_up()
		"thrust":
			party.queue_action(hero, &"thrust")
		"main":
			party.queue_action(hero, &"yard_main_attack", &"near")
		"cheat":
			motion.cheats_enabled = not motion.cheats_enabled
			hero.health = yard.MAX_HEALTH
			hero.mana = hero.max_mana
		"cycle":
			if event.size() == 4:
				_cycle(hero, signi(int(event[3])))
		"hotbar":
			if event.size() == 4:
				var i := int(event[3])
				var order: Array = yard.HOTBAR if yard._in_crypt else yard.LOADOUT_KEYS.values()
				if i >= 0 and i < order.size():
					party.equip(hero, order[i])
		"auto":
			party.toggle_auto(hero)
		"tools", "training":
			if not yard._in_crypt:
				_training(hero, event)


func _cycle(hero: Dictionary, step: int) -> void:
	var order: Array = yard.HOTBAR.duplicate()
	for id: StringName in yard.LOADOUTS:
		if id not in order and not yard.LOADOUTS[id][0].is_empty():
			order.append(id)
	var pair := [hero.rig.held_item(&"near"), hero.rig.held_item(&"far")]
	if pair[0] == &"" and pair[1] in [&"falchion", &"pistol"]:
		pair.reverse()
	var start := order.find(yard.LOADOUTS.find_key(pair))
	if start < 0 and step < 0:
		start = 0
	for n in range(1, order.size() + 1):
		var id: StringName = order[posmod(start + n * step, order.size())]
		if yard.LOADOUTS[id] != pair and party.equip(hero, id):
			return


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
