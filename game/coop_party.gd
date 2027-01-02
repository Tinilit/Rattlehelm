extends Node
## The host owns movement, weapon timing, the shared bag and damage.

const Doors := preload("res://game/party_doors.gd")
const Rescue := preload("res://game/party_rescue.gd")
const Menus := preload("res://game/party_menus.gd")
const Controls := preload("res://game/party_controls.gd")
const PartyAuto := preload("res://game/party_autoplay.gd")
const HERO := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Combat := preload("res://game/combat_contact.gd")
const Sweep := preload("res://game/blade_sweep.gd")
const Feedback := preload("res://game/combat_feedback.gd")
const SprintTrail := preload("res://game/sprint_trail.gd")
const Effects := preload("res://game/spell_effects.gd")
const Book := preload("res://game/spell_book.gd")
const Grenade := preload("res://game/grenade.gd")
const Flame := preload("res://game/flame_stream.gd")
const Breath := preload("res://game/ruby_breath.gd")
const Backpack := preload("res://game/guard_backpack.gd")
const Guns := preload("res://actors/ember_guard/guard_firearms.gd")
const FRIENDLY_DAMAGE_SCALE := 0.25
const PLAYER_TARGET := -100
const ATTACK := 1
const HEAL := 2
const JUMP := 4
const DASH := 8
const RELOAD := 16
# Stable silhouettes per slot. Apply only at join so the Workshop can
# override them and a room change never replaces a player's choices.
const LOOKS := {
	1: {hair = &"swept_back", color = &"dark_brown", beard = &"", moustache = &"handlebar"},
	2: {hair = &"messy_adventurer", color = &"auburn", beard = &"pointed", moustache = &"trimmed"},
	3: {hair = &"long_hair", color = &"silver", beard = &"full", moustache = &"trimmed"},
	4: {hair = &"short_crop", color = &"blond", beard = &"short_boxed", moustache = &"imperial"},
}

var yard
var bridge
var menus: Menus
var doors: Doors
var rescue: Rescue
var controls: Controls
var guests := {}
var friendly_fire := true
var _host := {}
var _arena
var _status_left := 0.0
var _previous_center := INF
var focus_y := INF


static func _style_player(actor: EmberGuard, slot: int) -> void:
	var look: Dictionary = LOOKS[slot]
	actor.equip_hairstyle(look.hair)
	actor.equip_beard(look.beard)
	actor.equip_moustache(look.moustache)
	actor.equip_hair_color(look.color)


func setup(game, browser = null) -> void:
	yard = game
	_style_player(yard.guard, 1)
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	bridge = browser
	doors = Doors.new(self)
	rescue = Rescue.new(self)
	menus = Menus.new(self)
	controls = Controls.new(self)
	_host = {slot = 1, rig = yard.guard, motion = yard.motion, serial = -1, touched = {}}
	yard.motion.strike_sampled.connect(_swing.bind(_host))
	yard.renewal_cast.connect(_renew)
	_sync_arena()


# Continue accepting bag gestures from everyone while combat is paused.
# During play the yard calls poll() itself, before stepping the simulation.
func _physics_process(_delta: float) -> void:
	poll()


func _sync_arena() -> void:
	if _arena != yard._encounter:
		if is_instance_valid(_arena):
			_arena.set_allies([])
			_arena.ally_hit.disconnect(_hurt)
		_arena = yard._encounter
		_arena.ally_hit.connect(_hurt)
	_arena.set_allies(guests.values() if yard._in_crypt else [])


func join(slot: int) -> void:
	if slot < 2 or slot > 4 or guests.has(slot):
		return
	var rig: EmberGuard = HERO.instantiate()
	rig.name = "Player%d" % slot
	rig.show_ground_shadow = true
	rig.show_scarf = yard.guard.show_scarf
	yard.add_child(rig)
	yard.equip_new_player(rig)
	_style_player(rig, slot)
	var motion := Motion.new(rig, &"relaxed")
	motion.configure_player(yard.movement_multiplier, yard.dash_duration, yard.dash_cooldown, yard.dash_speed)
	motion.auto_relax_after = 1.0
	var effects := Effects.new()
	yard._effects.add_child(effects)
	motion.combo_kick_chance = yard.combo_kick_chance
	var hero := {rig = rig, motion = motion, slot = slot, effects = effects, serial = -1, touched = {},
		inputs = [], trail = [], sprint = SprintTrail.new(), feedback = Feedback.new(),
		running = true, attack = &"", auto = null, next_arc = 0.0,
		max_mana = yard.MAX_MANA, stream = Flame.new(), breath = Breath.new(), voice = AudioStreamPlayer.new(),
		health = yard.MAX_HEALTH, mana = yard.MAX_MANA, axis = Vector2.ZERO,
		aim = Vector2(0.8, 0.55), held = 0, kick_held = false, pressed = 0, idle = 0.0}
	effects.add_child(hero.feedback)
	yard.add_child(hero.sprint)
	effects.add_child(hero.stream)
	effects.add_child(hero.breath)
	effects.add_child(hero.voice)
	guests[slot] = hero
	menus.bind_guest(hero)
	yard.bind_guest_interactions(hero)
	motion.potion_drunk.connect(_sip.bind(hero))
	motion.ground_impact.connect(yard._on_ground_impact.bind(StringName("p%d" % slot)))
	effects.impacted.connect(func(kind: StringName, point: Vector2) -> void: yard._play_spell(kind, 2, point))
	rig.mana_multiplier_changed.connect(_resize_mana.bind(hero))
	motion.strike_sampled.connect(_swing.bind(hero))
	motion.spell_released.connect(_release.bind(hero))
	motion.breath_pulsed.connect(_breath_pulse.bind(hero))
	motion.breath_stopped.connect(hero.breath.hide)
	motion.breath_stopped.connect(hero.voice.stop)
	effects.contact_query = _guest_trace.bind(slot)
	effects.rail_query = yard._rail_contact.bind(slot)
	effects.struck.connect(_shot.bind(hero))
	effects.detonated.connect(yard._on_detonation.bind(slot))
	_spawn(hero)
	_sync_arena()


func leave(slot: int) -> void:
	if not guests.has(slot):
		return
	rescue.leave(slot)
	var hero: Dictionary = guests[slot]
	doors.ready.clear()
	menus.leave(slot)
	if yard.contracts.operator_slot == slot:
		yard.contracts.close()
	hero.pack.leave_party()
	guests.erase(slot)
	yard.inventory.pack.reconcile()
	menus.refresh_bag()
	_sync_arena()
	hero.sprint.queue_free()
	hero.effects.queue_free()
	hero.rig.queue_free()
	hero.clear()


func _exit_tree() -> void:
	# Release bound dictionaries which otherwise retain their own motion.
	_host.clear()
	for hero in guests.values():
		hero.clear()


func relocate(restart := false) -> void:
	_previous_center = INF
	rescue.clear()
	doors.ready.clear()
	_sync_arena()
	for hero in guests.values():
		if restart:
			hero.health = yard.MAX_HEALTH
			hero.mana = hero.max_mana
			hero.motion.reset_ammo()
		_spawn(hero)


func _spawn(hero: Dictionary) -> void:
	hero.motion.descent.restore(hero.rig)
	_previous_center = INF
	var offset: Vector2 = [Vector2(88, 16), Vector2(-82, 16), Vector2(30, -52)][hero.slot - 2]
	hero.rig.position = yard._floor.move(yard.guard.position + offset, Vector2.ZERO)
	hero.motion.reset(yard.motion.facing(), hero.health <= 0)
	hero.rig.reset_physics_interpolation()
	hero.effects.clear()
	hero.sprint.clear()
	hero.feedback.clear()
	hero.trail.clear()
	hero.stream.hide()
	hero.breath.hide()
	hero.voice.stop()
	reset_input(hero)
	if hero.auto != null:
		hero.auto = PartyAuto.new(self, hero)


func reset_input(hero: Dictionary) -> void:
	yard._encounter.grapple.release(hero.rig)
	hero.axis = Vector2.ZERO
	hero.held = 0
	hero.kick_held = false
	hero.pressed = 0
	hero.inputs.clear()
	end_palm(hero)
	hero.motion.cancel_triggers()
	hero.motion.set_blocking(false)


func refresh_gear(hero: Dictionary) -> void:
	# A gear change interrupts the action but keeps the input edge latch.
	hero.inputs.clear()
	hero.trail.clear()
	hero.motion.cancel_for_equipment()
	hero.motion.set_blocking(false)
	hero.effects.stop_channel()
	hero.effects.show_charge(&"", Vector2.ZERO, Vector2.ZERO, 0.0)
	hero.stream.hide()
	hero.breath.hide()
	hero.voice.stop()
	if hero.rig.held_item(&"far") != EmberGuard.CRYSTAL_STAFF:
		hero.motion.clear_lightning_sprint()
		hero.sprint.clear()
	for side in EmberGuard.SIDES:
		hero.motion.ammunition().register_gun(hero.rig.held_item(side))
		hero.effects.stop_channel(side)
	hero.pack.reconcile()


func _resize_mana(previous: int, hero: Dictionary) -> void:
	var multiplier: int = hero.rig.mana_multiplier()
	hero.max_mana = yard.MAX_MANA * multiplier
	hero.mana = hero.mana * multiplier / previous


func equip(hero: Dictionary, id: StringName, training := false) -> bool:
	if not yard.LOADOUTS.has(id) or hero.health <= 0:
		return false
	var items: Array = yard.LOADOUTS[id]
	var rig: EmberGuard = hero.rig
	var main := rig.held_item(&"near")
	var off := rig.held_item(&"far")
	if items == [main, off]:
		return true
	if (not training or yard._in_crypt) and not hero.pack.owns_weapons(items[0], items[1]):
		return false
	if not rig.equip_hand(&"near", items[0]):
		return false
	if not rig.equip_hand(&"far", items[1]):
		rig.equip_hand(&"near", main)
		rig.equip_hand(&"far", off)
		return false
	refresh_gear(hero)
	return true


func toggle_auto(hero: Dictionary) -> void:
	reset_input(hero)
	doors.ready.erase(hero.slot)
	if hero.auto == null and yard._in_crypt:
		_arena.grapple.detach(_arena._guest(hero))
	hero.auto = PartyAuto.new(self, hero) if hero.auto == null else null


func use_potion(hero: Dictionary, automatic := false) -> bool:
	var pack: Backpack = hero.pack
	if pack.quick_item in Backpack.THROWABLES:
		return not automatic and yard._throws.toss(hero)
	if pack.quick_item in Backpack.BUFF_POTIONS:
		return not automatic and yard._request_tonic(hero)
	if automatic and pack.quick_item == Backpack.MANA_POTION and not yard.knows_lightning and hero.rig.staff_spell().is_empty():
		return false
	if pack.potion_amount(hero.health, yard.MAX_HEALTH, hero.mana, hero.max_mana, automatic) <= 0:
		return false
	return hero.motion.request_drink(pack.quick_item)


func _sip(hero: Dictionary) -> void:
	var pack: Backpack = hero.pack
	var item := pack.quick_item
	if hero.motion.drink_item() != item:
		return
	if item in Backpack.BUFF_POTIONS:
		yard._drink_tonic(pack, hero.motion)
		return
	var mana := item == Backpack.MANA_POTION
	var amount := pack.potion_amount(hero.health, yard.MAX_HEALTH, hero.mana, hero.max_mana)
	if amount <= 0 or not pack.consume_quick():
		return
	if mana:
		hero.mana += amount
	else:
		hero.health += amount
	yard._loot_popups.show_item(hero.rig.global_position, pack.entry(item).icon, "Mana" if mana else "HP", amount)


func cast_palm(hero: Dictionary) -> bool:
	if not yard.knows_lightning or not hero.rig.staff_hand().is_empty() or hero.mana < Book.SPELLS.lightning.mana:
		return false
	if not hero.motion.request_cast(&"lightning", true):
		return false
	hero.effects.stop_channel(hero.motion.cast_hand())
	yard._play_spell(&"lightning", 0, hero.rig.spell_origin(hero.motion.cast_hand()))
	return true


func end_palm(hero: Dictionary) -> void:
	hero.motion.release_channel()
	hero.effects.stop_channel()


func training_hit(hero: Dictionary) -> void:
	var hit := Combat.apply_hit(hero.motion, hero.health, yard._reaction_preset, yard._debug_direction)
	if not hit.is_empty():
		hero.health -= hit.amount
		_hurt(hero.rig, yard._reaction_preset, yard._debug_direction, hit.amount, hit.fatal)


# Host JS assigns the slot from the authenticated connection, never the payload.
func poll() -> void:
	if bridge == null:
		return
	var batch: String = bridge.drain()
	if not batch.is_empty():
		for event in JSON.parse_string(batch):
			command(event)
	controls.sync_menu()


func command(event: Array) -> void:
	var slot := int(event[0])
	match event[1]:
		"join": join(slot)
		"leave": leave(slot)
		"friendly_fire":
			if slot == 1 and event.size() == 3 and event[2] is bool:
				friendly_fire = event[2]
				# Publish the rule even while a backpack has paused combat.
				if bridge != null:
					_status_left = 0.0
					report_vitals(0.0)
		"action": controls.action(slot, event)
		"input":
			if menus.owner or yard.get_tree().paused or not guests.has(slot) or event.size() != 7:
				return
			var hero: Dictionary = guests[slot]
			if hero.health <= 0 or hero.motion.descent.active:
				return
			var buttons := int(event[6]) & (ATTACK | HEAL | JUMP | DASH | RELOAD)
			if hero.auto != null and (buttons or event[2] or event[3]):
				toggle_auto(hero)
			hero.pressed |= buttons & ~int(hero.held)
			hero.held = buttons
			hero.axis = Vector2(event[2], event[3]).limit_length()
			hero.aim = Vector2(event[4], event[5]).clamp(Vector2.ZERO, Vector2.ONE)
			hero.idle = 0.0


func _vitals(hero: Dictionary) -> Dictionary:
	var leader: bool = hero.slot == 1
	var rig: EmberGuard = hero.rig
	var motion: Motion = hero.motion
	var supplies: Backpack = yard.inventory.pack if leader else hero.pack
	var stats := {
		friendlyFire = friendly_fire,
		slot = hero.slot, hp = yard._health.player if leader else hero.health, maxHp = yard.MAX_HEALTH,
		mana = yard.mana if leader else hero.mana, maxMana = yard.max_mana() if leader else hero.max_mana,
		gold = yard._gold,
		quick = supplies.quick_count(),
		quickName = supplies.entry(supplies.quick_item).get(&"label", ""),
		ammo = "", cost = "",
	}
	var spell := rig.staff_spell()
	if not motion.cheats_enabled:
		if not spell.is_empty():
			stats.cost = "%d / cast" % _cost(spell)
		elif yard.knows_lightning:
			stats.cost = "%d / pulse" % Book.SPELLS.lightning.mana
	if leader:
		stats.gear = yard._equipment.get_parsed_text()
		stats.ammo = yard._ammo.text
		stats.actions = yard._actions.text if yard._actions.visible else ""
		stats.status = yard._training_state.text
		stats.loot = yard._loot_notice.text if yard._loot_notice.visible else ""
	else:
		var gear := PackedStringArray()
		for side in EmberGuard.SIDES:
			var item := rig.held_item(side)
			if not item.is_empty():
				gear.append(rig.held_item_info(item).label)
		stats.gear = "Set %s  ·  %s" % ["I" if hero.pack.active_preset == 0 else "II",
			"  ·  ".join(gear) if not gear.is_empty() else "Unarmed"]
		if rig.has_firearm():
			stats.ammo = yard.ammo_label(motion.snapshot(), motion.cheats_enabled)
		stats.hint = yard.interaction_hint(hero)
		stats.auto = hero.auto != null
		stats.running = hero.running
		var buffs := PackedStringArray()
		if motion.haste_left > 0:
			buffs.append("3× Speed %ds" % ceili(motion.haste_left))
		if motion.titan_left > 0:
			buffs.append("Titan %ds" % ceili(motion.titan_left))
		if not buffs.is_empty():
			stats.status = " · ".join(buffs)
	return stats


# Report after combat and ammo consumption. P1 needs a local HUD even while
# waiting for the first guest or after the last guest disconnects.
func report_vitals(delta: float) -> void:
	_status_left -= delta
	if _status_left > 0.0:
		return
	_status_left = 0.1
	bridge.vitals(1, JSON.stringify(_vitals(_host)))
	for hero in guests.values():
		bridge.vitals(hero.slot, JSON.stringify(_vitals(hero)))


func has_living_guest() -> bool:
	for hero in guests.values():
		if hero.health > 0:
			return true
	return false


func has_fallen_guest() -> bool:
	for hero in guests.values():
		if hero.health <= 0:
			return true
	return false


func advance(delta: float) -> void:
	if guests.is_empty():
		return
	var viewport: Rect2 = yard.get_viewport_rect()
	var world: Transform2D = yard.get_canvas_transform().affine_inverse()
	for hero in guests.values():
		hero.effects.advance(delta)
		hero.stream.advance(delta, hero.rig)
		if hero.voice.playing and (not yard.effects_enabled or (not hero.stream.visible and not hero.breath.visible)):
			hero.voice.stop()
		hero.idle += delta
		if hero.motion.descent.active:
			reset_input(hero)
			continue
		if hero.idle > 0.45 and hero.auto == null:
			reset_input(hero)
		if hero.health <= 0:
			hero.effects.show_charge(&"", Vector2.ZERO, Vector2.ZERO, 0)
			hero.effects.stop_channel(&"near")
			hero.effects.stop_channel(&"far")
			hero.motion.advance_2d(delta, Vector2.ZERO, false, yard._floor)
			hero.effects.rail_charge(hero.rig, hero.motion)
			continue
		var motion: Motion = hero.motion
		var rig: EmberGuard = hero.rig
		if hero.auto != null:
			hero.axis = Vector2.ZERO if doors.ready.has(hero.slot) else hero.auto.drive(delta)
		else:
			motion.aim_at(world * (hero.aim * viewport.size))
			var pressed: int = hero.pressed
			hero.pressed = 0
			if pressed & JUMP:
				if not motion.request_get_up():
					motion.request_jump(hero.axis, hero.running)
			if pressed & DASH:
				queue_action(hero, &"dash")
			if pressed & RELOAD:
				motion.request_reload()
			_actions(hero, pressed)
			yard._drain_inputs(delta, hero)
		motion.advance_2d(delta, hero.axis, hero.running, yard._floor, yard._tesla_aim(rig, motion, hero.slot))
		hero.effects.rail_charge(rig, motion)
		if motion.channel_active():
			yard._update_lightning(delta, hero)
		else:
			hero.effects.stop_channel()
		if rig.has_firearm():
			yard._update_tesla(delta, hero)
		if not motion.cast_hand().is_empty():
			var state := motion.snapshot()
			if state.spell == &"fire_breath":
				hero.breath.present(rig, motion.facing(), state.cast_time, motion.ranged_direction(state.spell))
			else:
				hero.effects.show_charge(state.spell, rig.spell_origin(), Vector2.ZERO, state.cast_time)
		else:
			hero.effects.show_charge(&"", Vector2.ZERO, Vector2.ZERO, 0)


func _living() -> Array[EmberGuard]:
	var heroes: Array[EmberGuard] = []
	if yard._health.player > 0:
		heroes.append(yard.guard)
	for hero in guests.values():
		if hero.health > 0:
			heroes.append(hero.rig)
	return heroes


func frame_party() -> float:
	focus_y = INF
	if guests.is_empty():
		_previous_center = INF
		return INF
	var heroes := _living()
	if heroes.is_empty():
		return INF
	var left := INF
	var right := -INF
	var far := INF
	var near := -INF
	for rig in heroes:
		left = minf(left, rig.position.x)
		right = maxf(right, rig.position.x)
		far = minf(far, rig.position.y)
		near = maxf(near, rig.position.y)
	focus_y = (far + near) * 0.5
	var center := (left + right) * 0.5
	# At the edge stop the outward mover, without dragging a stationary
	# teammate away from a door. Apply after both movement steps.
	const HALF_SPAN := 560.0
	if right - left > 2.0 * HALF_SPAN:
		if is_finite(_previous_center):
			center = clampf(_previous_center, left + HALF_SPAN, right - HALF_SPAN)
		for rig in heroes:
			var x := clampf(rig.position.x, center - HALF_SPAN, center + HALF_SPAN)
			if x != rig.position.x:
				var controller: Motion = yard.motion
				for hero in guests.values():
					if hero.rig == rig:
						controller = hero.motion
						break
				rig.position = yard._floor.move(rig.position, Vector2(x - rig.position.x, 0), controller.visual_height())
	_previous_center = center
	return center


func queue_action(hero: Dictionary, action: StringName, side := &"", button := 0) -> void:
	if action == &"dash":
		if hero.motion.snapshot().dash_cooldown > yard.input_buffer_time:
			return
		hero.inputs.clear()
	if hero.inputs.size() < 3:
		hero.inputs.append({action = action, item = side, axis = hero.axis, left = yard.input_buffer_time,
			held = (int(hero.held) & button) != 0, button = button})


func _actions(hero: Dictionary, pressed: int) -> void:
	var rig: EmberGuard = hero.rig
	var motion: Motion = hero.motion
	var held: int = hero.held
	if not (held & ATTACK):
		yard._encounter.grapple.release(rig, &"yard_attack")
	for command in hero.inputs:
		if command.action == &"kick":
			command.held = hero.kick_held
		elif not (held & int(command.button)):
			command.held = false
	var main := rig.primary_weapon_hand()
	for side in EmberGuard.SIDES:
		if (rig.is_automatic(side) or rig.held_item(side) == Guns.RAILGUN) \
				and not (held & (ATTACK if side == main else HEAL)):
			motion.set_trigger(side, false)
	var block := HEAL if rig.staff_hand().is_empty() else ATTACK
	var guarding := rig.has_shield() and ((pressed | held) & block) != 0 and motion.combat_state() != &"lift"
	if guarding and not motion.is_blocking():
		hero.inputs.clear()
		motion.cancel_triggers()
		end_palm(hero)
	motion.set_blocking(guarding)
	if motion.is_blocking():
		return
	if pressed & ATTACK:
		queue_action(hero, &"yard_attack", &"", ATTACK)
	if pressed & HEAL:
		queue_action(hero, &"yard_far_attack", &"far", HEAL)


func try_staff(hero: Dictionary, spell: StringName) -> bool:
	if hero.mana < _cost(spell):
		return true
	if not hero.motion.request_cast(spell):
		return false
	hero.effects.stop_channel(hero.motion.cast_hand())
	if spell == &"lightning":
		yard._play_spell(spell, 0, hero.rig.spell_origin(hero.motion.cast_hand()))
	return true


func _cost(kind: StringName) -> int:
	match kind:
		&"lightning": return Book.CHAIN_COST
		&"fire_breath": return Book.BREATH_COST
		_: return Book.RENEWAL_COST


func guests_need_well() -> bool:
	for hero in guests.values():
		if hero.health > 0 and (hero.health < yard.MAX_HEALTH or hero.mana < hero.max_mana):
			return true
	return false


func refill() -> void:
	for hero in guests.values():
		if hero.health > 0:
			hero.health = yard.MAX_HEALTH
			hero.mana = hero.max_mana


func _renew(origin: Vector2, radius: float) -> void:
	for hero in guests.values():
		if hero.health > 0 and hero.rig.position.distance_squared_to(origin) <= radius * radius:
			hero.health = yard.MAX_HEALTH


func _release(kind: StringName, source: Vector2, _facing: int, elapsed: float, hero: Dictionary) -> void:
	var direction: Vector2 = hero.motion.ranged_direction(kind)
	if kind == &"lightning" and hero.motion.channel_active():
		hero.next_arc = -elapsed
		yard._play_spell(kind, 1, source)
		return
	if kind == hero.rig.staff_spell():
		var cost := _cost(kind)
		if hero.mana < cost:
			hero.motion.cancel_cast()
			return
		if not hero.motion.cheats_enabled:
			hero.mana -= cost
		match kind:
			&"renewal": yard.release_renewal(hero.rig.position)
			&"fire_breath":
				hero.voice.pitch_scale = 1.0
				yard._play_breath(hero.voice, source)
			&"lightning": yard._release_chain(source, direction, hero)
	elif kind == Guns.FLAMETHROWER:
		if not hero.stream.visible:
			yard.sound_event.emit(&"flamethrower", source)
		if yard.effects_enabled and not hero.voice.playing:
			hero.voice.stream = yard._burner.stream
			hero.voice.volume_db = yard._burner.volume_db
			hero.voice.pitch_scale = yard._burner.pitch_scale
			hero.voice.play()
		hero.stream.pulse(source, direction)
		yard._fire_cone(kind, source, direction, Book.FLAME_RANGE, hero)
	elif kind == Guns.TESLA:
		yard._tesla_pulse(hero.motion.firing_side(), source, direction, hero)
	elif Guns.ITEMS.has(kind):
		yard._play_spell(kind, 1, source)
		hero.effects.release(kind, source, direction, hero.rig.global_position,
			yard.global_transform * yard._floor.world_rect(), yard._spell_blockers(kind, source, hero.rig), elapsed, true)


func _breath_pulse(hero: Dictionary) -> void:
	yard._fire_cone(&"fire_breath", hero.rig.breath_origin(), hero.motion.ranged_direction(&"fire_breath"),
		Breath.reach(hero.rig), hero)


func _swing(side: StringName, serial: int, previous: PackedVector2Array, current: PackedVector2Array,
		hero: Dictionary) -> void:
	if previous.size() != 2 or current.size() != 2:
		return
	var attack: StringName = hero.motion.attack_name()
	if serial != hero.serial:
		hero.serial = serial
		hero.touched.clear()
		if hero.slot != 1:
			yard._play_swing(hero.rig, side, current[0], attack)
	var effect := Combat.attack_effect(hero.rig, side, attack, Combat.ATTACK_REACTIONS.get(attack, &"hit_reaction"))
	var damage := Combat.melee_damage(effect.kind, effect.scale)
	for other in friendly_targets(hero.slot):
		if hero.touched.has(other.slot):
			continue
		var contact := Combat.player_contact(hero.rig, other.rig, previous, current)
		if contact.is_finite():
			hero.touched[other.slot] = true
			if _friendly(other, damage, hero.rig.global_position) and attack == &"kick":
				_kick_contact(hero, contact)
	if hero.slot == 1:
		return
	if yard._in_crypt:
		yard._props.weapon_sweep(hero.rig, previous, current, hero.slot)
		var hit: Vector2 = _arena.ally_sweep(hero, side, serial, previous, current)
		if hit.is_finite():
			if attack == &"kick":
				_kick_contact(hero, hit)
			else:
				yard._show_impact(hit, attack)
	elif not hero.touched.has(0):
		if yard._training_target == &"straw":
			if yard.practice_target.accept_sweep(-serial * 4 - hero.slot, previous, current):
				yard._show_straw_damage(damage)
				hero.touched[0] = true
				if attack == &"kick":
					_kick_contact(hero, yard.practice_target.impact_point(current))
		else:
			var contact := Combat.player_contact(hero.rig, yard.opponent, previous, current)
			if not contact.is_finite():
				return
			var pause: float = yard._receive_training_damage(&"opponent", effect.kind, Vector2(hero.motion.facing(), 0), effect.scale, effect.pause)
			hero.touched[0] = true
			if pause >= 0 and attack == &"kick":
				_kick_contact(hero, contact)


func _kick_contact(hero: Dictionary, point: Vector2) -> void:
	# The same boot can touch a teammate and an enemy in a single swing.
	if hero.slot == 1:
		if yard._swing_impacted:
			return
		yard._swing_impacted = true
	elif hero.touched.has(&"kick"):
		return
	hero.touched[&"kick"] = true
	yard._show_impact(point, &"kick")


func _others(slot: int) -> Array:
	var others := []
	if slot != 1 and yard._health.player > 0:
		others.append(_host)
	for hero in guests.values():
		if hero.slot != slot and hero.health > 0:
			others.append(hero)
	return others


# Skip allies before choosing the first impact, including at the muzzle.
# Healing always uses the complete list of living teammates.
func friendly_targets(slot: int) -> Array:
	return _others(slot) if friendly_fire else []


func _guest_trace(height: float, start: Vector2, end: Vector2, radius: float, firearm: bool, slot: int) -> Dictionary:
	var hit: Dictionary = yard._world_contact(height, start, end, radius, firearm, slot)
	return trace_shot(slot, hit, height, start, end, radius)


func trace_shot(slot: int, hit: Dictionary, height: float, start: Vector2, end: Vector2, radius: float) -> Dictionary:
	for other in friendly_targets(slot):
		var fraction := Sweep.spell_fraction(other.rig, start, end, radius, height, Combat.LANE_REACH, true)
		if fraction < hit.fraction:
			hit = {fraction = fraction, target = PLAYER_TARGET - other.slot}
	return hit


func _shot(target: int, kind: StringName, point: Vector2, direction: Vector2, rolls: Dictionary, hero: Dictionary) -> void:
	yard._on_spell_struck(target, kind, point, direction, rolls, false, false, hero)


func shot_friend(target: int, kind: StringName, point: Vector2, direction: Vector2) -> bool:
	if not friendly_fire:
		return false
	var slot := PLAYER_TARGET - target
	var other: Dictionary = _host if slot == 1 else guests.get(slot, {})
	if other.is_empty():
		return false
	_friendly(other, Book.projectile(kind).damage, point - direction * 100)
	return true


func blast(point: Vector2, target: int, shooter := 1, radius := Grenade.Book.BLAST_RADIUS, power: int = Grenade.Book.GRENADE.damage) -> void:
	for hero in friendly_targets(shooter):
		var chest: Sprite2D = hero.rig.get_part(&"torso")
		var center := chest.to_global(chest.get_rect().get_center())
		_friendly(hero, Grenade.damage(center.distance_to(point), target == PLAYER_TARGET - hero.slot, radius, power), point)


func flame(kind: StringName, source: Vector2, axis: Vector2, reach: float, shooter := 1) -> void:
	for hero in friendly_targets(shooter):
		if Flame.touches(hero.rig, source, axis, reach):
			_friendly(hero, Book.projectile(kind).damage, source)


func _friendly(other: Dictionary, raw: int, source: Vector2) -> bool:
	if not friendly_fire or raw <= 0:
		return false
	var away: Vector2 = (other.rig.global_position - source).normalized()
	var health: int = yard._health.player if other.slot == 1 else other.health
	var hit := Combat.apply_damage(other.motion, health, &"hit_reaction", away, maxi(1, roundi(raw * FRIENDLY_DAMAGE_SCALE)), 0, true)
	if hit.is_empty():
		return false
	if other.slot == 1:
		yard._on_crypt_player_hit(&"hit_reaction", away, hit.amount, hit.fatal)
		_arena.update_player_health(yard._health.player)
	else:
		other.health -= hit.amount
		_hurt(other.rig, &"hit_reaction", away, hit.amount, hit.fatal)
	return true


func _hurt(rig: EmberGuard, kind: StringName, direction: Vector2, amount: int, _fatal: bool) -> void:
	if amount > 0:
		for hero in guests.values():
			if hero.rig == rig:
				rescue.interrupt(hero.slot)
				break
	yard._show_damage(rig, amount)
	if kind != &"chasm":
		yard._feedback_event(&"blood", rig.global_position - Vector2(0, 94), direction)
