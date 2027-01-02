extends Node2D
## Active blade sweeps are supplied by the same motion controller used for reviews.

signal renewal_cast(origin: Vector2, radius: float)
signal strike_contact(side: StringName, attack_id: int, position: Vector2)
signal sound_event(id: StringName, position: Vector2)
signal damage_event(target: StringName, kind: StringName, direction: Vector2, amount: int, fatal: bool)
signal ground_contact(target: StringName, position: Vector2, fatal: bool)

const Party := preload("res://game/coop_party.gd")
const PlayerVitals := preload("res://game/player_vitals.gd")
const Autoplay := preload("res://game/autoplay.gd")
const AutoButton := preload("res://game/autoplay_button.gd")
const QuickSlot := preload("res://game/quick_slot.gd")
const Trade := preload("res://game/trade_screen.gd")
const Inventory := preload("res://game/guard_inventory.gd")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Target := preload("res://game/practice_target.gd")
const Diagnostics := preload("res://game/training_diagnostics.gd")
const WalkableArea := preload("res://actors/ember_guard/guard_walkable_area.gd")
const Combat := preload("res://game/combat_contact.gd")
const Sweep := preload("res://game/blade_sweep.gd")
const Flame := preload("res://game/flame_stream.gd")
const RubyBreath := preload("res://game/ruby_breath.gd")
const SpellBook := preload("res://game/spell_book.gd")
const VitalMeter := preload("res://game/vital_meter.gd")
const SpellEffects := preload("res://game/spell_effects.gd")
const Flight := preload("res://game/ranged_trajectory.gd")
const LootChest := preload("res://game/loot_chest.gd")
const Guns := preload("res://actors/ember_guard/guard_firearms.gd")
const PISTOL_SHOT := preload("res://content/audio/pistol_shot.wav")
const GUNSHOTS := {
	Guns.PISTOL.ID: {clip = PISTOL_SHOT, event = &"pistol_shot", db = -8.0},
	Guns.SMG: {clip = PISTOL_SHOT, event = &"smg_shot", db = -10.5},
	Guns.CROSSBOW: {clip = preload("res://content/audio/crossbow.wav"), event = &"crossbow_shot", db = -5.0},
	Guns.MUSKET: {clip = preload("res://content/audio/rifle_shot.wav"), event = &"rifle_shot", db = -6.0},
	Guns.RIFLE: {clip = preload("res://content/audio/rifle_shot.wav"), event = &"rifle_shot", db = -9.0},
	Guns.SHOTGUN: {clip = preload("res://content/audio/shotgun_shot.wav"), event = &"shotgun_shot", db = -8.0},
	Guns.SAWED_OFF: {clip = preload("res://content/audio/shotgun_shot.wav"), event = &"shotgun_shot", db = -8.0},
	Guns.RAILGUN: {clip = preload("res://content/audio/railgun_shot.wav"), event = &"railgun_shot", db = -8.0},
	Guns.LAUNCHER: {clip = preload("res://content/audio/launcher_shot.wav"), event = &"grenade_launch", db = -9.0},
	Guns.HAND_LAUNCHER: {clip = preload("res://content/audio/hand_launcher_shot.wav"), event = &"grenade_launch", db = -9.0},
}
const PISTOL_IMPACT := preload("res://content/audio/pistol_impact.wav")
const SHOTGUN_RELOAD := preload("res://content/audio/shotgun_reload.wav")
const RETICLE := preload("res://ui/ranged-reticle.png")
const Feedback := preload("res://game/combat_feedback.gd")
const SprintTrail := preload("res://game/sprint_trail.gd")
const LootPopups := preload("res://game/loot_popups.gd")
const Stage := preload("res://game/depth_stage.gd")
const Contracts := preload("res://game/guild_contracts.gd")
const GuildHall := preload("res://game/guild_hall.gd")
const AmmoDrop := preload("res://game/ammo_drop.gd")
const BlastRemains := preload("res://game/blast_remains.gd")
const Grenade := preload("res://game/grenade.gd")
const Throws := preload("res://game/throwables.gd")
const Props := preload("res://game/arena_props.gd")
const CryptEncounter := preload("res://game/crypt_encounter.gd")
const STRAW_SOUND := preload("res://content/audio/straw_contact.wav")
const GUARD_SOUND := preload("res://content/audio/flesh_contact.wav")
const KICK_SOUND := preload("res://content/audio/kick_impact.wav")
const STAKE_SOUND := preload("res://content/audio/stake_impact.wav")
const HAMMER_SOUNDS := {
	&"hammer_1": preload("res://content/audio/hammer_1.wav"),
	&"hammer_2": preload("res://content/audio/hammer_2.wav"),
	&"hammer_3": preload("res://content/audio/hammer_3.wav"),
	&"hammer_finish": preload("res://content/audio/hammer_finish.wav"),
}
const SPELL_AUDIO := {
	&"lightning": [preload("res://content/audio/spell_lightning_charge.wav"), preload("res://content/audio/spell_lightning_release.wav"),
		preload("res://content/audio/spell_lightning_impact.wav")],
}
const FOOTPRINT_HALF_EXTENT := Vector2(14.0, 7.0)
const IMPACT_LENGTH := 0.14
const TRAIL_LENGTH := 0.095
const HIT_FLASH_LENGTH := 0.085
const GROUND_EFFECT_LENGTH := 0.19
const MAX_HEALTH := 100
const MAX_MANA := SpellBook.MAX_MANA
const EXECUTION_MANA := 30
const ARC_INTERVAL := 0.25
const ARC_DAMAGE := SpellBook.ARC_DAMAGE
const CRYPT_DOOR := Stage.Plan.ENTRY
const PASSAGE_REACH := Vector2(85, 79)
const COMBATANTS := [&"player", &"opponent"]
const STARTING_LOADOUT := &"dagger"
const LOADOUTS := {
	&"near": [&"falchion", &""],
	&"far": [&"", &"falchion"],
	&"dual": [&"falchion", &"falchion"],
	&"dagger": [&"dagger", &""],
	&"dual_daggers": [&"dagger", &"dagger"],
	&"mixed": [&"falchion", &"dagger"],
	&"greatsword": [&"greatsword", &""],
	&"battle_axe": [&"battle_axe", &""],
	&"shotgun": [Guns.SHOTGUN, &""],
	&"pistol": [&"pistol", &""],
	&"far_pistol": [&"", &"pistol"],
	&"dual_pistols": [&"pistol", &"pistol"],
	&"falchion_pistol": [&"falchion", &"pistol"],
	&"pistol_falchion": [&"pistol", &"falchion"],
	&"rifle": [Guns.RIFLE, &""], &"smg": [Guns.SMG, &""],
	&"dual_smgs": [Guns.SMG, Guns.SMG], &"falchion_smg": [&"falchion", Guns.SMG],
	Guns.TESLA: [Guns.TESLA, &""],
	&"oak_buckler": [&"oak_buckler", &"falchion"],
	&"griffin_shield": [&"griffin_shield", &"falchion"],
	&"ram_shield": [&"ram_shield", &"falchion"],
	&"ruby_staff": [&"", &"ruby_staff"],
	&"falchion_staff": [&"falchion", EmberGuard.RUBY_STAFF],
	&"crystal_staff": [&"", EmberGuard.CRYSTAL_STAFF],
	&"falchion_crystal_staff": [&"falchion", EmberGuard.CRYSTAL_STAFF],
	Guns.LAUNCHER: [Guns.LAUNCHER, &""],
	Guns.FLAMETHROWER: [Guns.FLAMETHROWER, &""],
	Guns.RAILGUN: [Guns.RAILGUN, &""],
	Guns.SAWED_OFF: [Guns.SAWED_OFF, &""],
	&"far_sawed_off": [&"", Guns.SAWED_OFF],
	Guns.HAND_LAUNCHER: [Guns.HAND_LAUNCHER, &""],
	&"far_hand_launcher": [&"", Guns.HAND_LAUNCHER],
	EmberGuard.EMERALD_STAFF: [&"", EmberGuard.EMERALD_STAFF],
	&"falchion_emerald_staff": [&"falchion", EmberGuard.EMERALD_STAFF],
	Guns.MUSKET: [Guns.MUSKET, &""],
	Guns.CROSSBOW: [Guns.CROSSBOW, &""],
}
const LOADOUT_LABELS := {
	&"near": "Main falchion", &"far": "Far falchion", &"dual": "Dual falchions",
	&"dagger": "Main dagger", &"dual_daggers": "Dual daggers", &"mixed": "Falchion and dagger",
	&"greatsword": "Greatsword", &"battle_axe": "Battle Axe", &"shotgun": "Ember Shotgun", &"pistol": "Ember Pistol",
	&"far_pistol": "Off-hand pistol", &"dual_pistols": "Dual pistols",
	&"falchion_pistol": "Falchion and pistol", &"pistol_falchion": "Pistol and falchion",
	&"rifle": "Ember Rifle", &"smg": "Ember SMG", &"dual_smgs": "Dual SMGs", &"falchion_smg": "Falchion and SMG",
	Guns.TESLA: Guns.ITEMS[Guns.TESLA].label,
	&"oak_buckler": "Oak Buckler and falchion",
	&"griffin_shield": "Griffin Shield and falchion",
	&"ram_shield": "Ram Shield and falchion",
	&"ruby_staff": "Ruby Staff",
	&"falchion_staff": "Falchion and Ruby Staff",
	&"crystal_staff": "Crystal Staff",
	&"falchion_crystal_staff": "Falchion and Crystal Staff",
	Guns.LAUNCHER: Guns.ITEMS[Guns.LAUNCHER].label,
	Guns.FLAMETHROWER: Guns.ITEMS[Guns.FLAMETHROWER].label,
	Guns.RAILGUN: Guns.ITEMS[Guns.RAILGUN].label,
	Guns.SAWED_OFF: Guns.ITEMS[Guns.SAWED_OFF].label,
	&"far_sawed_off": "Off-hand sawed-off",
	Guns.HAND_LAUNCHER: Guns.ITEMS[Guns.HAND_LAUNCHER].label,
	&"far_hand_launcher": "Off-hand launcher",
	EmberGuard.EMERALD_STAFF: "Emerald Staff",
	&"falchion_emerald_staff": "Falchion and Emerald Staff",
	Guns.MUSKET: Guns.ITEMS[Guns.MUSKET].label,
	Guns.CROSSBOW: Guns.ITEMS[Guns.CROSSBOW].label,
}
const STAFF_ACTIONS := {
	&"lightning": "Chain Lightning",
	&"fire_breath": "Fire Breath",
	&"renewal": "Renewal",
}
const ATTACK_LABELS := {
	&"": "Combo",
	&"horizontal": "Horizontal Slash",
	&"reverse": "Reverse Slash",
	&"overhead": "Overhead Slash",
	&"thrust": "Thrust",
	&"heavy": "Heavy (two-handed)",
}
const TRAINING_SPEEDS := [1.0, 0.5, 0.25]
const REACTIONS := {
	&"hit_reaction": "Light hit",
	&"stagger": "Stagger",
	&"ground_knockback": "Ground knockback",
	&"airborne_knockback": "Airborne knockback",
	&"knockdown": "Knockdown",
	&"death": "Fatal hit",
	&"stumbling_back": "Stumble back",
}
const REACTION_KEYS := {
	&"yard_react_light": &"hit_reaction", &"yard_react_stagger": &"stagger",
	&"yard_react_ground": &"ground_knockback", &"yard_react_air": &"airborne_knockback",
	&"yard_react_knockdown": &"knockdown", &"yard_react_death": &"death",
}

@export var effects_enabled := true
@export var show_controls := true

@export_group("Player movement")
@export_range(0.5, 2.5, 0.05) var movement_multiplier := 1.35
@export_range(0.06, 0.4, 0.01) var dash_duration := 0.18
@export_range(0.1, 2.0, 0.01) var dash_cooldown := 0.6
@export_range(300.0, 1500.0, 10.0) var dash_speed := 920.0
@export_range(0.05, 0.35, 0.01) var input_buffer_time := 0.20
@export_range(0.0, 1.0, 0.01) var combo_kick_chance := 0.05

@export_group("Finisher")
@export_range(0.0, 1.0, 0.01) var execution_heal := 0.1

@export_group("Hitstop in seconds")
@export_range(0.001, 0.11, 0.001) var light_pause := 0.025
@export_range(0.001, 0.11, 0.001) var heavy_pause := 0.060
@export_range(0.001, 0.11, 0.001) var two_hand_pause := 0.080
@export_range(0.001, 0.11, 0.001) var kick_pause := 0.035
@export_range(0.001, 0.11, 0.001) var firearm_pause := 0.020
@export_range(0.001, 0.11, 0.001) var spell_pause := 0.050

@export_group("Impact camera")
@export_range(0.0, 12.0, 0.1) var shake_intensity := 2.0
@export_range(0.03, 0.35, 0.01) var shake_duration := 0.12

@onready var guard: EmberGuard = $EmberGuard
@onready var opponent: EmberGuard = $TrainingOpponent
@onready var boss_chest: LootChest = $BossChest
@onready var _ammo: Label = %Ammo
@onready var _health_meter: VitalMeter = %Health
@onready var _mana_meter: VitalMeter = %Mana
@onready var _loot_notice: Label = %LootNotice
@onready var _boss_ability: Label = %BossAbility
@onready var practice_target: Target = $PracticeTarget
@onready var equipment_stand = $EquipmentStand
@onready var _crypt: Node2D = $WatchCrypt
@onready var _encounter: CryptEncounter = $CryptEncounter
@onready var _camera: Camera2D = $TrainingYard/Camera
@onready var _effects: Node2D = $Effects
@onready var _diagnostics: Diagnostics = $TrainingDiagnostics
@onready var _equipment: RichTextLabel = %Equipment
@onready var _actions: Label = %Actions
@onready var _sounds: AudioStreamPlayer2D = $SwingSound
@onready var _impact_sound: AudioStreamPlayer2D = $ImpactSound
@onready var _craft_sound: AudioStreamPlayer2D = $CraftSound
@onready var _ground_sound: AudioStreamPlayer2D = $GroundSound
@onready var _training_state: Label = %TrainingState
@onready var _debug_panel: PanelContainer = %DebugPanel
@onready var _debug_toggle: Button = %DebugToggle
@onready var _attack_picker: OptionButton = %AttackPicker
@onready var _loadout_picker: OptionButton = %LoadoutPicker
@onready var _target_button: Button = %TargetButton
@onready var _reaction_picker: OptionButton = %ReactionPicker
@onready var _impulse_button: Button = %ImpulseButton
@onready var _get_up_button: Button = %GetUp
@onready var _effects_toggle: CheckBox = %EffectsToggle
@onready var _hitboxes_toggle: CheckBox = %HitboxesToggle
@onready var _skeleton_toggle: CheckBox = %SkeletonToggle
@onready var _speed_picker: OptionButton = %SpeedPicker
@onready var _shortcuts: Label = %Shortcuts
@onready var _room_status: Label = %RoomStatus
@onready var _room_detail: Label = %RoomDetail
@onready var _boss_health: ProgressBar = %BossHealth
@onready var _passage: Button = %Passage

var motion: Motion
var opponent_motion: Motion
var _floor: WalkableArea
var _yard_floor: WalkableArea
var _crypt_floor: WalkableArea
var _in_crypt := false
var _stage := Stage.new()
var _street_stage := _stage
var _home_stage: Stage
var _shop_plan: Stage.Plan
var _street_started := false
var party: Party
var _home_encounter: CryptEncounter
var _from_yard := false
var _yard_hut: Stage.Plan
var _guild := GuildHall.new()
var contracts := Contracts.new()
var _victory := 0.0
var _runout := false
var _yard_marker := Stage.HouseMarker.new()
var _boss_reward_launched := false
var _loadout: StringName = STARTING_LOADOUT
var _last_swing := -1
var _swing_paused := false
var _swing_impacted := false
var _last_opponent_attack := -1
var _opponent_hits := 0
var _training_target: StringName = &"straw"
var _reaction_preset: StringName = &"hit_reaction"
var _attack_selection: StringName = &""
var knows_lightning := false
var mana := MAX_MANA:
	set(value):
		var capacity := max_mana()
		mana = capacity if motion != null and motion.cheats_enabled else clampi(value, 0, capacity)
		if is_node_ready():
			_refresh_mana()
var _magic := SpellEffects.new()
var _remains: Array[BlastRemains] = []
var _opponent_shattered := false
var _next_arc := 0.0
var _feedback := Feedback.new()
var _sprint_trail := SprintTrail.new()
var _breath := RubyBreath.new()
var _stream := Flame.new()
var _burner := AudioStreamPlayer.new()
var _shot_voices: Array[AudioStreamPlayer2D] = []
var _next_shot_voice := 0
var _shot_random := RandomNumberGenerator.new()
var _recent_reports: Array[int] = []
var _loot_popups := LootPopups.new()
var _props := Props.new()
var _throws := Throws.new()
var _supply_check := 0.0
var _inputs: Array[Dictionary] = []
var _shake_age := INF
var _shake_weight := 0.0
var _reticle_active := false
var _training_speed := 1.0
var _menu_navigation := false
var _run_locked := true
var _auto_button: AutoButton
var _inventory_button: AutoButton
var _autoplay: Autoplay
var trade := Trade.new()
var inventory := Inventory.new()
var _quick_slots: Array[QuickSlot] = []
var _crafted := false
var _gold := 0
var _notice_time := 0.0
var _last_input_was_gamepad := false
var _menu_controls: Array[Control] = []
var _debug_direction := Vector2.RIGHT
var _health: Dictionary[StringName, int] = {&"player": MAX_HEALTH, &"opponent": MAX_HEALTH}
var _spawn: Dictionary[StringName, Vector2] = {}
var _flash_time: Dictionary[StringName, float] = {&"player": 0.0, &"opponent": 0.0}
var _impact_age := IMPACT_LENGTH
var _impact_position := Vector2.ZERO
var _ground_age := GROUND_EFFECT_LENGTH
var _ground_position := Vector2.ZERO
var _trail: Array[Dictionary] = []
var _effects_drawn := false


# Shared by new solo, host and guest characters. Room changes and revives
# preserve the items a player actually found.
func equip_new_player(actor: EmberGuard) -> void:
	actor.plain_clothes = true
	actor.set_body_type(&"smith")
	var hands: Array = LOADOUTS[STARTING_LOADOUT]
	actor.equip_hand(&"near", hands[0])
	actor.equip_hand(&"far", hands[1])


func _ready() -> void:
	if "--training-review" in OS.get_cmdline_user_args():
		effects_enabled = false
		show_controls = false
	$Overlay.visible = show_controls
	_effects.draw.connect(_draw_effects)
	_effects.add_child(_magic)
	_effects.add_child(_breath)
	_effects.add_child(_stream)
	_burner.stream = $RubyBreathSound.stream
	_burner.volume_db = -16
	_burner.pitch_scale = 1.22
	add_child(_burner)
	# Leave room for the tail of each report at the slowest pitch.
	_add_shot_voices(10)
	_effects.add_child(_feedback)
	add_child(_sprint_trail)
	add_child(_loot_popups)
	_props.setup(self)
	_throws.setup(self)
	_props.broken.connect(_on_prop_broken)
	_props.ammo_collected.connect(_collect_ammo)
	_magic.contact_query = _spell_contact
	_magic.rail_query = _rail_contact.bind(1)
	_magic.struck.connect(_on_spell_struck)
	_magic.detonated.connect(_on_detonation)
	_magic.impacted.connect(func(kind: StringName, at: Vector2) -> void: _play_spell(kind, 2, at))
	# Fit only the player before sampling the first pose and binding the bag.
	equip_new_player(guard)
	motion = Motion.new(guard, &"relaxed")
	motion.auto_relax_after = 1.0
	motion.configure_player(movement_multiplier, dash_duration, dash_cooldown, dash_speed)
	motion.combo_kick_chance = combo_kick_chance
	get_window().focus_exited.connect(_release_inputs)
	opponent.set_facing(-1)
	opponent_motion = Motion.new(opponent)
	_yard_floor = WalkableArea.new(_room_floor(^"TrainingYard"), [], FOOTPRINT_HALF_EXTENT)
	_crypt.add_child(_stage)
	_crypt_floor = WalkableArea.new(_stage.plan.bounds, [], FOOTPRINT_HALF_EXTENT)
	_floor = _yard_floor
	_connect_arena(_encounter)
	_setup_square()
	_passage.pressed.connect(request_interaction)
	_diagnostics.setup(guard, opponent, practice_target)
	_spawn = {&"player": guard.position, &"opponent": opponent.position}
	motion.strike_sampled.connect(_on_strike_sampled)
	motion.spell_released.connect(_on_spell_released)
	motion.breath_pulsed.connect(_breath_pulse)
	motion.breath_stopped.connect(_stop_breath)
	motion.reaction_started.connect(func(_kind: StringName, _direction: Vector2, _fatal: bool) -> void:
		_inputs.clear()
		_craft_sound.stop())
	boss_chest.reset_boss()
	motion.loot_opened.connect(_open_chest.bind(guard))
	motion.loot_taken.connect(_take_chest_loot)
	motion.search_taken.connect(_take_search_loot)
	motion.display_taken.connect(_take_display_loot)
	motion.potion_drunk.connect(_on_potion_drunk)
	guard.mana_multiplier_changed.connect(_on_mana_multiplier_changed)
	motion.ground_impact.connect(_on_ground_impact.bind(&"player"))
	opponent_motion.ground_impact.connect(_on_ground_impact.bind(&"opponent"))
	$Overlay.add_child(trade)
	trade.balance_changed.connect(func(gold: int) -> void: _gold = gold)
	trade.closed.connect(func() -> void:
		$Overlay/Controls.show()
		if _autoplay != null:
			_autoplay.resume()
		_refresh_passage()
		_update_pointer())
	$Overlay.add_child(contracts)
	contracts.selected.connect(_choose_contract)
	contracts.closed.connect(func(accepted: bool) -> void:
		if not accepted:
			set_autoplay(false)
		$Overlay/Controls.show()
		_refresh_passage())
	$Overlay.add_child(inventory)
	inventory.bind(guard, motion.ammunition(), crafting_allowed)
	inventory.pack.outfit_upgraded.connect(_refresh_controls)
	for i in Inventory.Backpack.QUICK_ACTIONS.size():
		var button := QuickSlot.new()
		button.slot = i
		$Overlay/Controls.add_child(button)
		button.pressed.connect(request_consumable.bind(i))
		_quick_slots.append(button)
	inventory.book.crafted.connect(func(_id: StringName) -> void: _crafted = true)
	inventory.equipment_changed.connect(_manual_equipment_changed)
	inventory.closed.connect(func() -> void:
		if _crafted:
			_crafted = false
			request_craft()
		$Overlay/Controls.show()
		_refresh_passage()
		if _autoplay != null:
			_autoplay.resume()
		_refresh_stand()
		_update_pointer())
	equipment_stand.bind(guard, inventory.pack)
	equipment_stand.opened.connect(func() -> void:
		_inputs.clear()
		set_debug_panel_visible(false))
	equipment_stand.equipment_changed.connect(_on_equipment_changed)
	_setup_training_controls()
	if show_controls and (DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")):
		_enable_touch()
	_on_equipment_changed(&"near", guard.held_item(&"near"))
	_refresh_training_state(motion.snapshot())
	_refresh_stand()
	_refresh_passage()
	add_child(PlayerVitals.new())
	if OS.has_feature("web"):
		var bridge = JavaScriptBridge.get_interface("RattleParty")
		if bridge != null and bridge.hosting:
			start_coop(bridge)


func start_coop(bridge = null) -> void:
	if party == null:
		party = Party.new()
		inventory.player_slot = 1
		inventory.touch_mode = false
		_add_shot_voices(9) # Three guest pistols, up to three voices each.
		add_child(party)
		party.setup(self, bridge)
		# The canvas is also the outgoing video. Personal status is drawn by
		# each browser, including P1's, outside the shared picture.
		if bridge != null:
			$Overlay/Controls/Panel.hide()
			for button in _quick_slots:
				button.hide()


func _connect_arena(arena: CryptEncounter) -> void:
	arena.terrain_changed.connect(func(): _stage._background.queue_redraw())
	arena.shattered.connect(_scatter)
	arena.obstacle_hit.connect(_props.crash)
	arena.feedback.connect(_feedback_event)
	arena.impact.connect(_show_impact)
	arena.chasm_drop.connect(_play_world_sound.bind(&"chasm_drop", preload("res://content/audio/chasm_drop.wav"), -10.0))
	arena.shield_broken.connect(_play_world_sound.bind(&"necroshield_break",
		preload("res://content/audio/necroshield_break.wav"), -13.0))
	arena.swing.connect(_play_swing)
	arena.breath_started.connect(_play_breath)
	arena.knight_exhale.connect(_play_knight_exhale)
	arena.ground_impact.connect(_on_ground_impact)
	arena.player_hit.connect(_on_crypt_player_hit)
	arena.enemy_hit.connect(damage_event.emit)
	arena.damage_number.connect(_show_damage)
	arena.critical_kill.connect(_reward_critical)


func _setup_square() -> void:
	var square := $TrainingYard
	square.get_node(^"Fortress").hide()
	square.add_child(_guild)
	square.move_child(_guild, 0)
	_guild.start_run(_street_stage.run_seed)
	square.add_child(_yard_marker)
	_yard_marker.place(Stage.Plan.YARD_HOUSE, false, true)


func _enable_touch() -> void:
	if _auto_button != null:
		return
	_auto_button = AutoButton.new()
	_auto_button.name = &"Autoplay"
	$Overlay/Controls.add_child(_auto_button)
	_auto_button.toggled.connect(set_autoplay)
	_inventory_button = AutoButton.new()
	_inventory_button.name = &"Inventory"
	_inventory_button.inventory_button = true
	$Overlay/Controls.add_child(_inventory_button)
	_inventory_button.pressed.connect(_open_inventory)
	# In co-op every pointer uses the same grid, including on touch screens.
	inventory.touch_mode = party == null
	_actions.hide()
	_debug_toggle.text = "Training tools"
	_passage.custom_minimum_size = Vector2(290, 80)
	_passage.add_theme_font_size_override(&"font_size", 23)
	_equipment.add_theme_font_size_override(&"normal_font_size", 22)
	for line: Label in [_training_state, _room_status, _room_detail, _ammo]:
		line.add_theme_font_size_override(&"font_size", 22)
	_refresh_mana()
	_refresh_training_state(motion.snapshot())
	_refresh_controls()
	_refresh_passage()


func crafting_allowed(guest := {}) -> bool:
	return guest.get(&"health", _health.player) > 0 and not guest.get(&"motion", motion).descent.active


func _room_cleared() -> bool:
	# Portal intermissions can have zero living demons before the next wave.
	if _in_crypt:
		return _encounter.cleared() and _encounter.living_count() == 0
	return _training_target != &"opponent" or _health.opponent <= 0


func _open_inventory(recipes := false) -> void:
	if party and party.menus.owner:
		return
	if _health.player <= 0 or trade.visible or inventory.visible or _stage.falling or _menu_navigation or equipment_stand.is_open():
		return
	# Release held buttons when the menu takes input. An action already in
	# progress stays paused until a real equipment change or inventory close.
	_inputs.clear()
	_encounter.grapple.release(guard)
	motion.set_blocking(false)
	_cancel_triggers()
	_end_lightning()
	$Overlay/Controls.hide()
	inventory.open(_health.player, _gold, recipes)
	_update_pointer()


func set_autoplay(enabled: bool) -> void:
	if enabled and (_health[&"player"] <= 0 or trade.visible or inventory.visible or equipment_stand.is_open()
			or _debug_panel.visible or _stage.falling):
		enabled = false
	if _auto_button != null:
		_auto_button.set_pressed_no_signal(enabled)
	if enabled == (_autoplay != null):
		return
	_release_inputs()
	if enabled and _in_crypt:
		_encounter.grapple.detach(_encounter._host)
	_autoplay = Autoplay.new(self) if enabled else null
	motion.clear_aim()


func _physics_process(delta: float) -> void:
	var axis := Vector2.ZERO
	if not _menu_navigation and not equipment_stand.is_open():
		axis = Input.get_vector(&"yard_left", &"yard_right", &"yard_up", &"yard_down")
	_update_pointer()
	tick(delta, axis, _run_requested())


func _run_requested() -> bool:
	return _run_locked != Input.is_action_pressed(&"yard_run")


func _pointer_over_menu() -> bool:
	return trade.visible or inventory.visible or equipment_stand.is_open() or get_viewport().gui_get_hovered_control() != null \
		or (_debug_panel.visible and _debug_panel.get_global_rect().has_point(get_viewport().get_mouse_position()))


func _update_pointer() -> void:
	var active := show_controls and _health[&"player"] > 0 and not _stage.falling \
		and _autoplay == null and not _last_input_was_gamepad and not _pointer_over_menu()
	if active:
		motion.aim_at(get_global_mouse_position())
	if active != _reticle_active:
		_reticle_active = active
		Input.set_custom_mouse_cursor(RETICLE if active else null, Input.CURSOR_ARROW, Vector2(12, 12))


func _exit_tree() -> void:
	if _reticle_active:
		Input.set_custom_mouse_cursor(null)


func _block_action() -> StringName:
	# A shield normally leaves the primary button for the off-hand weapon.
	# A staff always casts on the off-hand button, so guard with the other one.
	return &"yard_far_attack" if guard.staff_hand().is_empty() else &"yard_attack"


func _input(event: InputEvent) -> void:
	if contracts.visible or _victory > 0.0:
		return
	if event is InputEventKey and event.physical_keycode == KEY_G:
		return
	if event.is_action(&"yard_cheats", true):
		if event.is_action_pressed(&"yard_cheats") and show_controls and _health.player > 0 \
				and not _stage.falling and not _menu_navigation and not equipment_stand.is_open() \
				and not inventory.visible and not trade.visible:
			motion.cheats_enabled = not motion.cheats_enabled
			if _debug_panel.visible:
				_refresh_training_kits()
			refill_mana()
			set_training_health(&"player", MAX_HEALTH)
			get_viewport().set_input_as_handled()
		return
	if show_controls and _auto_button == null and event is InputEventScreenTouch and event.pressed:
		_enable_touch()
	if _autoplay != null and not event.is_action_pressed(&"yard_inventory") and not event.is_action_pressed(&"yard_craft"):
		if (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
			set_autoplay(false)
		elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
			set_autoplay(false)
	# A tap buffered during hitstop still fires once, never a stuck burst.
	for command in _inputs:
		if command.held and event.is_action_released(command.action):
			command.held = false
	if _in_crypt and not event.is_pressed() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		for action in [&"yard_attack", &"yard_main_attack"]:
			if event.is_action_released(action):
				_encounter.grapple.release(guard, action)
	# Releases must reach the trigger even over UI that consumes mouse events.
	if guard.has_shield() and event.is_action_released(_block_action()):
		motion.set_blocking(false)
	elif event.is_action_released(&"yard_attack"):
		_release_trigger(guard.primary_weapon_hand())
	elif event.is_action_released(&"yard_main_attack"):
		_release_trigger(&"near")
	elif event.is_action_released(&"yard_far_attack"):
		_release_trigger(&"far")
	if event is InputEventJoypadButton and event.pressed:
		_set_controls_hint(true)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		_set_controls_hint(true)
	elif (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
		_set_controls_hint(false)
	if _stage.falling or not show_controls or event.is_echo():
		return
	var recipes := event.is_action_pressed(&"yard_craft")
	if (recipes or event.is_action_pressed(&"yard_inventory")) and not equipment_stand.is_open() and not _menu_navigation:
		_open_inventory(recipes)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"yard_toggle_run") and not equipment_stand.is_open() and not _debug_panel.visible:
		_run_locked = not _run_locked
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"yard_passage") and request_interaction():
		get_viewport().set_input_as_handled()
	elif not _in_crypt and event.is_action_pressed(&"yard_equipment"):
		if equipment_stand.is_open():
			equipment_stand.close()
		else:
			_refresh_stand()
			equipment_stand.try_open()
		get_viewport().set_input_as_handled()
	elif not _in_crypt and not equipment_stand.is_open() and event.is_action_pressed(&"yard_debug"):
		set_debug_panel_visible(not _debug_panel.visible, true)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if contracts.visible or _victory > 0.0:
		return
	if not _in_crypt and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var world: Vector2 = get_canvas_transform().affine_inverse() * event.position
		# Desktop aim can cross the notice board from the other side of the hall.
		# A touch player on Auto can still tap it without steering to the wall.
		var touch := event.device == InputEvent.DEVICE_ID_EMULATION and _auto_button != null
		if (_near_board(guard) or touch) and GuildHall.BOARD_RECT.grow(-6).has_point(world) \
				and not equipment_stand.is_open() and not inventory.visible:
			_open_contracts(1)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.pressed:
		if _autoplay != null:
			set_autoplay(false)
		elif _auto_button != null and _yard_marker.is_visible_in_tree() and event.button_index == MOUSE_BUTTON_LEFT:
			# Tapping the shield takes a touch player to the starting weapon rack.
			var local: Vector2 = _yard_marker.get_global_transform_with_canvas().affine_inverse() * event.position
			if _yard_marker.hit_test(local):
				set_autoplay(true)
				if _autoplay != null:
					_autoplay.visit_square_house = true
					get_viewport().set_input_as_handled()
					return
	if _stage.falling or event.is_echo() or equipment_stand.is_open() or inventory.visible:
		return
	var shortcut := Inventory.Backpack.quick_key(event)
	if shortcut >= 0:
		request_consumable(shortcut)
		get_viewport().set_input_as_handled()
		return
	if _training_input(event):
		get_viewport().set_input_as_handled()
		return
	if _menu_navigation and (event is InputEventJoypadButton or event is InputEventJoypadMotion
			or event is InputEventMouseButton):
		return
	if event is InputEventMouseButton and _debug_panel.visible \
			and _debug_panel.get_global_rect().has_point(event.position):
		return
	var direction := Vector2.ZERO if _menu_navigation else Input.get_vector(&"yard_left", &"yard_right", &"yard_up", &"yard_down")
	if event is InputEventMouseButton and event.pressed and (guard.has_firearm() \
			or (event.is_action_pressed(&"yard_far_attack") and not guard.staff_hand().is_empty())):
		motion.aim_at(get_canvas_transform().affine_inverse() * event.position)
	if event.is_action_pressed(&"yard_dash"):
		if not _menu_navigation and not trade.visible:
			_submit(&"dash", &"", direction)
	elif event.is_action_pressed(&"yard_jump") and not _menu_navigation:
		request_jump(direction, _run_requested())
	elif _in_crypt and event.is_action_pressed(&"yard_grab") and not _menu_navigation and not trade.visible:
		_update_pointer()
		_submit(&"grab", &"", direction)
	elif motion.combat_state() == &"lift" and event.is_action_pressed(&"yard_attack"):
		_submit(&"yard_attack", &"", direction)
	elif guard.has_shield() and event.is_action_pressed(_block_action()):
		_inputs.clear()
		_cancel_triggers()
		_end_lightning()
		motion.set_blocking(true)
	elif event.is_action_pressed(&"yard_attack"):
		_submit(&"yard_attack", &"", direction)
	elif event.is_action_pressed(&"yard_main_attack"):
		_submit(&"yard_main_attack", &"near", direction)
	elif event.is_action_pressed(&"yard_far_attack"):
		_submit(&"yard_far_attack", &"far", direction)
	elif event.is_action_pressed(&"yard_thrust"):
		_submit(&"thrust", &"", direction)
	elif event.is_action_pressed(&"yard_preset"):
		if not _menu_navigation and not trade.visible and _health.player > 0 and inventory.pack.switch_preset():
			_manual_equipment_changed(&"near", guard.held_item(&"near"))
	else:
		return
	get_viewport().set_input_as_handled()


func _owns_loadout(id: StringName) -> bool:
	if not LOADOUTS.has(id):
		return false
	var pair: Array = LOADOUTS[id]
	return inventory.pack.owns_weapons(pair[0], pair[1])


# A successful equipment change immediately supersedes buffered actions.
# Accepted commands leave this queue immediately, even if Motion queues a combo.
func _submit(action: StringName, item: StringName = &"", axis := Vector2.ZERO) -> void:
	if action == &"dash":
		if motion.snapshot().dash_cooldown > input_buffer_time:
			return
		_inputs.clear()
	if _inputs.size() >= 3 or _health[&"player"] == 0:
		return
	var held := action in [&"yard_attack", &"yard_main_attack", &"yard_far_attack"]
	_inputs.append({&"action": action, &"item": item, &"axis": axis, &"left": input_buffer_time, &"held": held})
	_drain_inputs(0.0)


func _drain_inputs(delta: float, guest := {}) -> void:
	var queue: Array = guest.get(&"inputs", _inputs)
	for command: Dictionary in queue:
		command.left -= delta
	while not queue.is_empty():
		var first: Dictionary = queue[0]
		if first.left <= 0.0:
			queue.pop_front()
			continue
		if not _try_command(first.action, first.item, first.axis, first.held, guest):
			break
		queue.pop_front()


func _try_command(action: StringName, item: StringName, axis: Vector2, held: bool, guest := {}) -> bool:
	var controller: Motion = guest.get(&"motion", motion)
	var actor: EmberGuard = guest.get(&"rig", guard)
	# Discard attacks during guard instead of buffering one for button-up.
	if controller.is_blocking() and action != &"dash":
		return true
	if _throws.command(guest, action, axis) or _encounter.grapple.command(guest, action, held, axis):
		return true
	match action:
		&"dash":
			if not controller.request_dash(axis):
				return false
			var trail: Array = guest.get(&"trail", _trail)
			trail.clear()
			var direction := axis if not axis.is_zero_approx() else Vector2(controller.facing(), 0)
			if guest.is_empty():
				_feedback_event(&"dash", actor.global_position, direction)
			elif effects_enabled:
				guest.feedback.burst(&"dash", actor.global_position, direction)
			return true
		&"thrust":
			return not controller.attack_available(&"thrust") or controller.request_attack(action, &"", axis.x)
		&"kick":
			return controller.request_kick(axis)
		&"yard_far_attack":
			if not actor.staff_hand().is_empty():
				var spell := actor.staff_spell()
				if not controller.cast_hand().is_empty():
					return true
				if not guest.is_empty():
					return party.try_staff(guest, spell)
				return not _can_afford_spell(spell) or request_selected_attack(&"far")
			if not actor.two_handed_item().is_empty():
				return actor.is_firearm(&"near") or controller.request_attack(&"heavy", &"near", axis.x)
	# Invalid hand presses and repeats after Motion has already accepted a
	# combo must not block the next input or start an unintended fourth hit.
	var side := item if not item.is_empty() else actor.primary_weapon_hand()
	if side == controller.cast_hand() or actor.held_profile(side) == &"none" or not controller.snapshot().queued_attack.is_empty():
		return true
	return request_selected_attack(item, axis.x, held, guest)


func _reward_critical(slot := 1) -> void:
	if slot != 1:
		if party and party.guests.has(slot):
			var hero: Dictionary = party.guests[slot]
			if hero.health > 0:
				hero.health = mini(MAX_HEALTH, hero.health + roundi(MAX_HEALTH * execution_heal))
				hero.mana = mini(hero.max_mana, hero.mana + EXECUTION_MANA)
		return
	if _health.player <= 0:
		return
	_health.player = mini(MAX_HEALTH, _health.player + roundi(MAX_HEALTH * execution_heal))
	_encounter.update_player_health(_health.player)
	mana += EXECUTION_MANA


func tick(delta: float, move_axis: Variant, running: bool) -> void:
	if party:
		party.poll()
		if party.menus.owner:
			return
	if trade.visible or inventory.visible or contracts.visible:
		return
	if _victory > 0.0:
		_victory_lap(delta)
		return
	var axis: Vector2 = move_axis if move_axis is Vector2 else Vector2(float(move_axis), 0.0)
	delta *= _training_speed
	for i in range(_remains.size() - 1, -1, -1):
		if _remains[i].advance(delta):
			_remains[i].queue_free()
			_remains.remove_at(i)
	_loot_popups.advance(delta)
	if _notice_time > 0.0:
		_notice_time = maxf(0.0, _notice_time - delta)
		_loot_notice.modulate.a = minf(1.0, _notice_time * 3.0)
		_loot_notice.visible = _notice_time > 0.0
	if _autoplay != null and not _stage.falling:
		axis = Vector2.ZERO if party and party.doors.ready.has(1) else _autoplay.drive(delta)
		if contracts.visible:
			return
		running = true
	_drain_inputs(delta)
	if party:
		party.advance(delta)
	if _in_crypt:
		_encounter.tick(delta)
		if _stage.plan.has_portal and not _stage.plan.finale:
			_advance_boss_reward(delta)
		elif _stage.room_chest != null:
			_stage.room_chest.advance(delta)
		var obstacles := _room_obstacles()
		if boss_chest.landed():
			var box := global_transform.affine_inverse() * boss_chest.footprint()
			# A chest landing on the player must not push them out of the way.
			if not Rect2(guard.position - FOOTPRINT_HALF_EXTENT, FOOTPRINT_HALF_EXTENT * 2).intersects(box):
				obstacles.append(box)
		if not motion.is_dashing():
			obstacles.append_array(_encounter.footprints())
		_floor.set_solid_footprints(obstacles)
	elif _training_target == &"opponent":
		opponent_motion.advance_2d(delta, Vector2.ZERO, false, _floor)
	_magic.advance(delta)
	_stream.advance(delta, guard)
	if not _stage.falling:
		motion.advance_2d(delta, axis, running, _floor, _tesla_aim(guard, motion, 1))
	_throws.advance(delta)
	_magic.rail_charge(guard, motion)
	var state := motion.snapshot()
	if _in_crypt:
		var focus_x := party.frame_party() if party else INF
		_stage.advance(delta, guard, state.visual_height, _encounter, _health[&"player"] > 0,
			focus_x, party.focus_y if party else INF)
		if _stage.falling:
			_release_inputs(false)
		_props.update_visibility(guard.position)
		var can_collect: bool = _health.player > 0 and state.visual_height <= 0.0 and not _stage.falling
		var coins := _props.advance_loot(delta, guard.position, can_collect, party.guests if party else {}, _guest_pickup)
		_supply_check -= delta
		if _supply_check <= 0.0:
			_supply_check = 0.35
			if _encounter.fighting_boss():
				if _health.player > 0:
					_boss_supplies(guard, motion, inventory.pack)
				if party:
					for hero in party.guests.values():
						if hero.health > 0:
							_boss_supplies(hero.rig, hero.motion, hero.pack)
		if coins > 0:
			_gold += coins
			# The gold pile already plays its own coin jingle.
			_loot_popups.show_item(guard.global_position, Props.GoldPile.icon(), "Gold", coins)
	elif not _street_started and _can_read_board(guard):
		# Prepare one hidden spare while the party is choosing an adventure.
		_encounter.prepare_slots(1)
	_update_loot_context(delta, state.can_switch_stance)
	if state.spell == &"fire_breath":
		_breath.present(guard, motion.facing(), state.cast_time, motion.ranged_direction(&"fire_breath"))
	if state.spell.is_empty() or state.spell == &"fire_breath":
		_magic.show_charge(&"", Vector2.ZERO, Vector2.ZERO, 0.0)
	else:
		var offset := motion.ranged_direction(state.spell) if guard.staff_hand().is_empty() else Vector2.ZERO
		_magic.show_charge(state.spell, guard.spell_origin(), offset, state.cast_time)
	if state.channeling:
		_update_lightning(delta)
	else:
		_magic.stop_channel()
	if _stream.visible:
		if motion.is_reloading() or motion.is_dashing() or not state.reaction.is_empty():
			_stream.hide()
		else:
			_stream.advance(0.0, guard)
	if not _stream.visible and _burner.playing:
		_burner.stop()
	_update_tesla(delta)
	if party and _player_down():
		party.rescue.advance()
	if _player_down() and _resolve_defeat():
		state = motion.snapshot()
	if _in_crypt and _stage.plan.finale and _room_cleared() and not _player_down() and not _stage.falling:
		_begin_victory()
		return
	_update_effects(delta, state)
	_refresh_diagnostics(state)
	_refresh_stand()
	_refresh_passage()
	if show_controls:
		_refresh_training_state(state)
		if party and party.bridge != null:
			party.report_vitals(delta)
	# Finish any automatic door confirmations after all players have moved.
	if party:
		party.doors.follow_host()


func request_attack(attack: StringName = &"", side: StringName = &"", move_axis: float = 0.0) -> bool:
	return not equipment_stand.is_open() and motion.request_attack(attack, side, move_axis)


func request_consumable(slot := 0, guest := {}) -> bool:
	if inventory.visible or trade.visible or equipment_stand.is_open() or _menu_navigation or get_tree().paused:
		return false
	var pack: Inventory.Backpack = guest.get(&"pack", inventory.pack)
	if not crafting_allowed(guest) or pack.quick_count(slot) <= 0:
		return false
	var item := pack.quick_slots[slot]
	if item in Inventory.Backpack.THROWABLES:
		return _throws.toss(guest, slot)
	var controller: Motion = guest.get(&"motion", motion)
	if item in Inventory.Backpack.BUFF_POTIONS:
		if not _tonic_available(item, controller):
			return false
	elif pack.potion_amount(guest.get(&"health", _health.player), MAX_HEALTH,
			guest.get(&"mana", mana), guest.get(&"max_mana", max_mana()), slot) <= 0:
		return false
	return controller.request_drink(item, slot)


func _tonic_available(item: StringName, controller: Motion) -> bool:
	return controller.haste_left <= 0 if item == Inventory.Backpack.HASTE_POTION else controller.titan_left <= 0


func _drink_tonic(pack: Inventory.Backpack, controller: Motion) -> void:
	var item := controller.drink_item()
	if _tonic_available(item, controller) and pack.consume_quick(controller.drink_slot):
		controller.apply_tonic(item)


func _on_potion_drunk() -> void:
	var pack := inventory.pack
	var item := motion.drink_item()
	var slot := motion.drink_slot
	if item != pack.quick_slots[slot]:
		return
	if item in pack.BUFF_POTIONS:
		_drink_tonic(pack, motion)
		return
	var amount := pack.potion_amount(_health.player, MAX_HEALTH, mana, max_mana(), slot)
	if amount <= 0 or not pack.consume_quick(slot):
		return
	if item == pack.MANA_POTION:
		mana += amount
		_show_loot("%d mana" % amount)
	else:
		_health.player += amount
		_encounter.update_player_health(_health.player)
		_show_loot("%d HP" % amount)


func request_craft() -> bool:
	if not crafting_allowed() or _menu_navigation or equipment_stand.is_open() or not motion.request_craft():
		return false
	sound_event.emit(&"craft", guard.global_position)
	if effects_enabled:
		_craft_sound.global_position = guard.global_position
		_craft_sound.play()
	return true


func request_spell(held := false) -> bool:
	return _cast(selected_spell(), held)


func max_mana() -> int:
	return MAX_MANA * guard.mana_multiplier() if guard != null else MAX_MANA


func _on_mana_multiplier_changed(previous: int) -> void:
	# Preserve the filled fraction. Integer division rounds down so a
	# repeated swap can never recharge an empty or partially spent pool.
	mana = mana * guard.mana_multiplier() / previous


func refill_mana() -> void:
	mana = max_mana()


# An equipped staff takes precedence over the book, even on an empty meter.
func selected_spell() -> StringName:
	var bound := guard.staff_spell()
	if bound.is_empty() and knows_lightning:
		return &"lightning"
	return bound


func lightning_available() -> bool:
	return selected_spell() == &"lightning"


func _refresh_mana() -> void:
	var kind := selected_spell()
	_mana_meter.visible = not kind.is_empty() or guard.amulet_id() == EmberGuard.MANA_AMULET
	if _mana_meter.visible:
		var cost := 0 if kind.is_empty() or motion.cheats_enabled else _spell_cost(kind)
		_mana_meter.display(mana, max_mana(), _auto_button != null, cost,
			not guard.staff_hand().is_empty())


func _spell_cost(kind: StringName) -> int:
	if kind == &"renewal":
		return SpellBook.RENEWAL_COST
	if kind == &"fire_breath":
		return SpellBook.BREATH_COST
	if kind == &"lightning" and not guard.staff_hand().is_empty():
		return SpellBook.CHAIN_COST
	return SpellBook.SPELLS[kind].mana


func _can_afford_spell(kind: StringName) -> bool:
	return not kind.is_empty() and kind == selected_spell() and mana >= _spell_cost(kind)


func _cast(kind: StringName, held := false) -> bool:
	if not _can_afford_spell(kind):
		return false
	if equipment_stand.is_open() or not motion.request_cast(kind, held):
		return false
	var hand := motion.cast_hand()
	_magic.stop_channel(hand)
	if kind == &"lightning":
		_play_spell(kind, 0, guard.spell_origin(hand))
	return true


func request_pistol(side: StringName = &"near") -> bool:
	return not equipment_stand.is_open() and motion.request_shot(side)


# Knowledge belongs to this run, like equipment. A room restart keeps it.
func learn_lightning() -> bool:
	if knows_lightning:
		return false
	knows_lightning = true
	_refresh_mana()
	_refresh_action_hint()
	return true


# Each caster pays on their own release frame. Both local and remote waves
# use feet in room coordinates and never query the offensive aiming system.
func release_renewal(origin: Vector2) -> void:
	const RADIUS := SpellBook.RENEWAL_RADIUS
	if _health.player > 0 and guard.position.distance_squared_to(origin) <= RADIUS * RADIUS:
		set_training_health(&"player", MAX_HEALTH)
	if _in_crypt:
		_encounter.repel_enemies(origin, RADIUS)
	elif _training_target == &"opponent" and _health.opponent > 0:
		var offset := opponent.position - origin
		if offset.length_squared() <= RADIUS * RADIUS:
			var direction := offset.normalized() if not offset.is_zero_approx() else Vector2(-opponent_motion.facing(), 0)
			var push := GuardDamageProfile.preset(&"ground_knockback")
			push.hitstun = SpellBook.RENEWAL_STUN - push.hitstop_duration
			push.interrupt_priority = 3
			opponent_motion.receive_hit(push, direction)
	_magic.show_renewal(to_global(origin), RADIUS)
	sound_event.emit(&"emerald_wave", origin)
	if effects_enabled:
		$EmeraldWave.play()
	renewal_cast.emit(origin, RADIUS)


func _on_spell_released(kind: StringName, source: Vector2, _facing: int, frame_remaining: float) -> void:
	if kind in [&"renewal", &"fire_breath"]:
		if not _can_afford_spell(kind):
			motion.cancel_cast()
			return
		mana -= _spell_cost(kind)
		if kind == &"renewal":
			release_renewal(guard.position)
			return
		_play_breath($RubyBreathSound, source)
		return
	var direction := motion.ranged_direction(kind)
	if kind == &"lightning" and motion.channel_active():
		_next_arc = -frame_remaining
		_play_spell(kind, 1, source)
		return
	if kind == Guns.FLAMETHROWER:
		if not _stream.visible:
			sound_event.emit(&"flamethrower", source)
		if effects_enabled and not _burner.playing:
			_burner.play()
		_stream.pulse(source, direction)
		_fire_cone(kind, source, direction, SpellBook.FLAME_RANGE)
		return
	if kind == Guns.TESLA:
		_tesla_pulse(motion.firing_side(), source, direction)
		return
	# Pay on release from the palm or the crystal. The channel pays per pulse
	# below, including its first one. Firearms already paid from their magazines.
	if SpellBook.SPELLS.has(kind):
		var cost := _spell_cost(kind)
		if mana < cost:
			return
		mana -= cost
	_play_spell(kind, 1, source)
	if kind == &"lightning" and not guard.staff_hand().is_empty():
		_release_chain(source, direction)
		return
	_magic.release(kind, source, direction, guard.global_position, global_transform * _floor.world_rect(),
		_spell_blockers(kind, source), frame_remaining, _in_crypt or Guns.ITEMS.has(kind))


func _play_world_sound(source: Vector2, id: StringName, sound: AudioStream, volume: float) -> void:
	sound_event.emit(id, source)
	if effects_enabled:
		var voice := _shot_voices[_next_shot_voice]
		_next_shot_voice = (_next_shot_voice + 1) % _shot_voices.size()
		voice.global_position = source
		voice.stream = sound
		voice.volume_db = volume
		voice.pitch_scale = 1.0
		voice.play()


func _play_knight_exhale(voice: AudioStreamPlayer2D, source: Vector2) -> void:
	sound_event.emit(&"knight_exhale", source)
	if effects_enabled:
		voice.play()


func _play_breath(voice: AudioStreamPlayer, source: Vector2) -> void:
	sound_event.emit(&"ruby_breath", source)
	if effects_enabled:
		var reference: AudioStreamPlayer = $RubyBreathSound
		if voice.stream != reference.stream:
			voice.stream = reference.stream
			voice.volume_db = reference.volume_db
			voice.bus = reference.bus
		voice.play()


func _stop_breath() -> void:
	_breath.hide()
	$RubyBreathSound.stop()


func _breath_pulse() -> void:
	_fire_cone(&"fire_breath", guard.breath_origin(), motion.ranged_direction(&"fire_breath"), RubyBreath.reach(guard))


func _fire_cone(kind: StringName, source: Vector2, axis: Vector2, reach: float, guest := {}) -> void:
	# A long nozzle can pass right through an adjacent enemy. Include the
	# segment under the barrel without extending the far end of the jet.
	if kind == Guns.FLAMETHROWER:
		var caster: EmberGuard = guest.get(&"rig", guard)
		var controller: Motion = guest.get(&"motion", motion)
		var back := clampf((source - caster.global_position).x * controller.facing(), 0.0, 65.0)
		source -= axis * back
		reach += back
		if party:
			party.flame(kind, source, axis, reach, guest.get(&"slot", 1))
	if _in_crypt:
		for id in _encounter.flame_contacts(source, axis, reach):
			_on_spell_struck(id, kind, _encounter.aim_point(id), axis, {}, false, false, guest)
		_props.scorch(source, axis, reach, guest.get(&"slot", 1))
		return
	if _training_target == &"straw":
		var center := practice_target.contact_center()
		if Flame.covers(center, Target.TARGET_RADIUS, source, axis, reach):
			_on_spell_struck(0, kind, center, axis, {}, false, false, guest)
	elif _health.opponent > 0 and Flame.touches(opponent, source, axis, reach):
		_on_spell_struck(0, kind, opponent.global_position - Vector2(0, 95), axis, {}, false, false, guest)


func _spell_blockers(kind: StringName, source: Vector2, shooter: EmberGuard = guard) -> Array[Rect2]:
	var obstacles: Array[Rect2] = []
	if not _in_crypt:
		var rack := equipment_stand.get_node(^"Rack") as Sprite2D
		var base: Rect2 = equipment_stand.footprint()
		var picture := rack.global_transform * rack.get_rect()
		var height := shooter.global_position.y - source.y
		if height <= base.get_center().y - picture.position.y:
			obstacles.append(base.grow(float(SpellBook.projectile(kind).radius)))
	return obstacles


func _staff_target(caster: EmberGuard = guard, slot := 1, prefer_enemies := false) -> Dictionary:
	# Acquire on release, after movement. A crate, the cursor or another body
	# on the painted line must never divert a bolt from a living enemy.
	if _in_crypt:
		var first := _encounter.next_lightning_target(caster.global_position, [], slot, prefer_enemies)
		if first >= 0:
			return {&"target": first, &"point": _encounter.aim_point(first)}
	elif _training_target == &"straw":
		return {&"target": 0, &"point": practice_target.contact_center()}
	elif _health.opponent > 0:
		var torso := opponent.get_part(&"torso")
		return {&"target": 0, &"point": torso.to_global(torso.get_rect().get_center())}
	return {}


func _lightning_target(cursor: Vector2, staff: bool, slot := 1) -> Dictionary:
	if not cursor.is_finite():
		return {}
	if _in_crypt:
		# The staff can still break scenery after the last enemy dies.
		return _props.lightning_target(cursor) if staff else _encounter.lightning_target(cursor, slot)
	if _training_target == &"opponent" and _health[&"opponent"] > 0:
		var point := Sweep.lightning_contact(opponent, cursor)
		if point.is_finite():
			return {&"target": 0, &"point": point, &"feet": opponent.global_position}
	return {}


func _arc_path(source: Vector2, axis: Vector2, staff := false, guest := {}, max_reach := INF) -> Dictionary:
	var caster: EmberGuard = guest.get(&"rig", guard)
	var controller: Motion = guest.get(&"motion", motion)
	var feet := caster.global_position
	var height := feet.y - source.y
	var radius: float = SpellBook.SPELLS.lightning.radius
	var bounds := (global_transform * _floor.world_rect()).grow(-radius)
	var blockers := _spell_blockers(&"lightning", source, caster)
	var obstructed := false
	var slot: int = guest.get(&"slot", 1)
	# A free arc without a Tesla lock is only a short forward discharge.
	var selected := {} if is_finite(max_reach) else _lightning_target(controller.aim_target(), staff, slot)
	# A hovered body supplies the depth independently of the height of the
	# body part under the pointer. Another demon cannot steal this selection.
	var base := Vector2(source.x, feet.y)
	var origin := source if staff else Vector2(feet.x, source.y)
	var end: Vector2
	var contact: Dictionary
	if not selected.is_empty():
		end = selected.point
		var floor_end: Vector2 = selected.feet
		var floor_start := base if staff else feet
		var path := floor_end - floor_start
		var limit := Flight.ray_exit(floor_start, path.normalized(), bounds, blockers)
		var blocked := limit < path.length()
		if blocked:
			end = origin.lerp(end, limit / path.length())
		contact = {&"fraction": INF if blocked else 1.0, &"target": selected.target}
		if _in_crypt:
			var prop := _props.contact(height, origin, end, radius, floor_end.y - end.y)
			if prop.fraction < contact.fraction:
				contact = prop
	elif staff:
		end = source + axis * Flight.ray_exit(base, axis, bounds, blockers)
		contact = _world_contact(height, source, end, radius, false, slot)
	else:
		# Check the reach of the extended hand as well as the forward ray.
		var reach := base - feet
		var safe := Flight.ray_exit(feet, reach.normalized(), bounds, blockers)
		if safe <= reach.length() and not reach.is_zero_approx():
			obstructed = true
			end = origin + reach.normalized() * safe
			contact = _world_contact(height, origin, end, radius, false, slot)
		else:
			end = source
			contact = _world_contact(height, origin, source, radius, false, slot)
			if not is_finite(contact.fraction):
				origin = source
				end = source + axis * minf(max_reach, Flight.ray_exit(base, axis, bounds, blockers))
				contact = _world_contact(height, origin, end, radius, false, slot)
	var hit := is_finite(contact.fraction)
	if hit:
		end = origin.lerp(end, contact.fraction)
	var impulse := origin.direction_to(end)
	return {&"end": end, &"hit": hit, &"target": contact.target, &"obstructed": obstructed,
		&"direction": axis if impulse.is_zero_approx() else impulse}


func _release_chain(source: Vector2, direction: Vector2, guest := {}) -> void:
	var controller: Motion = guest.get(&"motion", motion)
	var effects: SpellEffects = guest.get(&"effects", _magic)
	var locked := _staff_target(guest.get(&"rig", guard), guest.get(&"slot", 1))
	if locked.is_empty():
		var ray := _arc_path(source, direction, true, guest)
		if not ray.hit:
			effects.muzzle_flash(&"lightning", source, ray.direction)
			effects.show_lightning(source, ray.end, true)
			return
		locked = {&"target": ray.target, &"point": ray.end}

	var target: int = locked.target
	var point: Vector2 = locked.point
	var struck: Array[int] = []
	var charged := false
	for hop in SpellBook.CHAIN_TARGETS:
		# Cache the next search origin before a lethal impact changes the rig.
		var enemy := _in_crypt and target >= 0
		var feet := _encounter.target_position(target) if enemy else Vector2.ZERO
		if source != point:
			direction = source.direction_to(point)
		if hop == 0:
			effects.muzzle_flash(&"lightning", source, direction)
			sound_event.emit(&"staff_thunder", point)
			if effects_enabled:
				$StaffThunder.play()
		effects.show_lightning(source, point, true)
		effects.channel_impact(point)
		# A ward can absorb its own hit without grounding the rest of the chain.
		var hit := _on_spell_struck(target, &"lightning", point, direction, {}, false, true, guest)
		if hit and target >= 0 and not charged:
			controller.charge_lightning_sprint()
			charged = true
		if not enemy or hop + 1 == SpellBook.CHAIN_TARGETS:
			return
		struck.append(target)
		target = _encounter.next_lightning_target(feet, struck, guest.get(&"slot", 1))
		if target < 0:
			return
		source = point
		point = _encounter.aim_point(target)


func _update_lightning(delta: float, guest := {}) -> void:
	var actor: EmberGuard = guest.get(&"rig", guard)
	var controller: Motion = guest.get(&"motion", motion)
	var effects: SpellEffects = guest.get(&"effects", _magic)
	var palm := actor.spell_origin()
	var ray := _arc_path(palm, controller.ranged_direction(&"lightning"), false, guest)
	var first := not effects.channel_active()
	effects.channel(palm, ray.end, delta)
	var next: float = guest.get(&"next_arc", _next_arc)
	if not first:
		next -= delta
	# Changing targets moves the arc immediately but never resets the damage clock.
	while next <= 0.0:
		if guest.is_empty():
			mana -= SpellBook.SPELLS.lightning.mana
		elif not controller.cheats_enabled:
			guest.mana -= SpellBook.SPELLS.lightning.mana
		next += ARC_INTERVAL
		if ray.hit:
			_on_spell_struck(ray.target, &"lightning", ray.end, ray.direction, {}, not first, false, guest)
			effects.channel_impact(ray.end)
		if guest.get(&"mana", mana) < SpellBook.SPELLS.lightning.mana:
			controller.release_channel()
			effects.stop_channel()
			effects.show_lightning(palm, ray.end)
			break
		first = false
	if guest.is_empty():
		_next_arc = next
	else:
		guest.next_arc = next


func _tesla_aim(actor: EmberGuard, controller: Motion, slot: int) -> Vector2:
	if not controller.needs_tesla_aim() or (not _in_crypt and _training_target != &"opponent"):
		return Vector2.INF
	return _staff_target(actor, slot, true).get(&"point", Vector2.INF)


func _tesla_path(source: Vector2, axis: Vector2, guest: Dictionary) -> Dictionary:
	# Lock from the wearer's feet, so facing, a long muzzle, cover and other
	# players cannot redirect a pulse. Keep the free arc for empty rooms.
	var locked := _staff_target(guest.get(&"rig", guard), guest.get(&"slot", 1), true)
	if locked.is_empty():
		return _arc_path(source, axis, false, guest, SpellBook.TESLA_IDLE_REACH)
	var impulse := source.direction_to(locked.point)
	return {&"end": locked.point, &"hit": true, &"target": locked.target, &"obstructed": false,
		&"direction": axis if impulse.is_zero_approx() else impulse}


func _tesla_pulse(side: StringName, source: Vector2, axis: Vector2, guest := {}) -> void:
	var controller: Motion = guest.get(&"motion", motion)
	var effects: SpellEffects = guest.get(&"effects", _magic)
	# Damage follows the firearm clock. The visible beam tracks the muzzle every tick.
	var ray := _tesla_path(source, axis, guest)
	if not effects.channel_active(side):
		_play_spell(&"lightning", 1, source)
	var links := PackedVector2Array()
	if ray.hit:
		if _in_crypt and ray.target >= 0 and ray.target < CryptEncounter.Lord.Targets.FIRST:
			links = _encounter.tesla_discharge(ray.target, ray.direction, guest)
		elif _on_spell_struck(ray.target, &"lightning", ray.end, ray.direction, {}, true, false, guest):
			if not _in_crypt and _training_target == &"opponent":
				opponent_motion.hold_hit_reaction(SpellBook.TESLA_STUN)
	# A killing pulse has no live target on the next tracking update. Keep
	# its path as a short flash so the jumps still reach the screen.
	var lethal := not links.is_empty() and not _encounter.aim_point(ray.target).is_finite()
	if ray.obstructed:
		effects.stop_channel(side)
	elif controller.trigger_held(side) and not lethal:
		effects.channel(source, ray.end, 0.0, side, links)
		effects.arc(side).target = ray.target
	else:
		if lethal:
			effects.stop_channel(side)
		effects.show_lightning(source, ray.end)
		var previous: Vector2 = ray.end
		for point in links:
			effects.show_lightning(previous, point)
			previous = point
	if ray.hit or ray.obstructed:
		effects.channel_impact(ray.end)


func _update_tesla(delta: float, guest := {}) -> void:
	var caster: EmberGuard = guest.get(&"rig", guard)
	var controller: Motion = guest.get(&"motion", motion)
	var effects: SpellEffects = guest.get(&"effects", _magic)
	for side: StringName in EmberGuard.SIDES:
		if not effects.channel_active(side):
			continue
		if not controller.trigger_held(side) or caster.held_item(side) != Guns.TESLA:
			effects.stop_channel(side)
			continue
		var muzzle := caster.pistol_origin(side)
		var ray := _tesla_path(muzzle, caster.pistol_direction(side), guest)
		if ray.obstructed:
			effects.stop_channel(side)
		else:
			var beam := effects.arc(side)
			# Retarget the muzzle immediately. New jumps wait for the next paid pulse.
			var keep: bool = ray.hit and ray.target == beam.get(&"target", -1)
			effects.channel(muzzle, ray.end, delta, side, beam.bounces if keep else PackedVector2Array())


func _spell_contact(height: float, start: Vector2, end: Vector2, radius: float, firearm := false,
		kind: StringName = &"") -> Dictionary:
	var hit := _world_contact(height, start, end, radius, firearm, 1, -1, kind)
	if party and firearm:
		return party.trace_shot(1, hit, height, start, end, radius)
	return hit


func _rail_contact(height: float, start: Vector2, end: Vector2, radius: float, hits: Dictionary,
		shooter: int) -> Dictionary:
	# Walls clip the ray in SpellEffects. Only enemies are penetrable.
	var stop := _props.contact(height, start, end, radius, INF, true) if _in_crypt \
		else _world_contact(height, start, end, radius, true)
	if party:
		stop = party.trace_shot(shooter, stop, height, start, end, radius)
	if _in_crypt:
		stop = _encounter.rail_contacts(height, start, end, radius, stop, hits, shooter)
	return stop


func _world_contact(height: float, start: Vector2, end: Vector2, radius: float, firearm := false,
		shooter := 1, ignore_index := -1, kind: StringName = &"") -> Dictionary:
	if _in_crypt:
		var enemy := _encounter.spell_contact(height, start, end, radius, firearm, shooter, ignore_index, kind)
		var prop := _props.contact(height, start, end, radius, INF, firearm)
		return prop if prop.fraction < enemy.fraction else enemy
	var fraction := INF
	if _training_target == &"opponent":
		if _health[&"opponent"] > 0:
			fraction = Sweep.spell_fraction(opponent, start, end, radius, height, Combat.LANE_REACH, firearm)
	elif firearm:
		fraction = Sweep.circle_fraction(practice_target.contact_center(), Target.TARGET_RADIUS + radius, start, end)
	else:
		var span := Flight.depth_span(start, end, height, practice_target.global_position.y, Combat.LANE_REACH)
		if span.x <= span.y:
			var touch := Sweep.circle_fraction(practice_target.contact_center(), Target.TARGET_RADIUS + radius,
				start.lerp(end, span.x), start.lerp(end, span.y))
			if is_finite(touch):
				fraction = lerpf(span.x, span.y, touch)
	return {&"fraction": fraction, &"target": 0}


func _ricochet(target: int, kind: StringName, point: Vector2, direction: Vector2, rolls: Dictionary,
		guest: Dictionary, bounces: int) -> void:
	var effects: SpellEffects = guest.get(&"effects", _magic)
	var slot: int = guest.get(&"slot", 1)
	var spec := SpellBook.projectile(kind)
	var room: Rect2 = global_transform * _floor.world_rect()
	room = room.grow_side(SIDE_TOP, 400)
	var reach := SpellBook.SHOTGUN_RANGE if SpellBook.is_shotgun(kind) else 540.0
	var axis := _encounter.ricochet_direction(target, point, direction, guest.get(&"rig", guard), reach)
	var tip := point + axis * minf(reach, Flight.ray_exit(point, axis, room, []))
	var hit := _world_contact(0.0, point, tip, spec.radius, true, slot, target, kind)
	if hit.fraction < INF:
		tip = point.lerp(tip, hit.fraction)
	_feedback_event(&"armour", point, axis)
	var intercepted := _encounter.intercept_ricochet(point, tip, axis, spec)
	if intercepted.is_finite():
		effects.ricochet(kind, point, intercepted)
		return
	effects.ricochet(kind, point, tip)
	if hit.fraction < INF:
		_on_spell_struck(hit.target, kind, tip, axis, rolls, false, false, guest, bounces + 1)


func _on_spell_struck(target: int, kind: StringName, point: Vector2, direction: Vector2,
		shell_rolls: Dictionary, sustained := false, chained := false, guest := {}, bounces := 0) -> bool:
	if party and target < Party.PLAYER_TARGET:
		return party.shot_friend(target, kind, point, direction)
	if _in_crypt and SpellBook.is_bullet(kind) and _encounter.block_bullet(target, SpellBook.projectile(kind).damage):
		# Bound the return path between two overlapping shields.
		if bounces < 2:
			_ricochet(target, kind, point, direction, shell_rolls, guest, bounces)
		return false
	var spec := SpellBook.projectile(kind).duplicate()
	var firearm := Guns.ITEMS.has(kind)
	spec.pause = spec.get(&"pause", firearm_pause if firearm else spell_pause)
	if sustained:
		spec.damage = ARC_DAMAGE
		spec.pause = 0.0
		spec.reaction = &"hit_reaction"
	elif chained:
		spec.damage = SpellBook.CHAIN_DAMAGE
		spec.reaction = &"knockdown"
	if _in_crypt:
		if target < 0:
			if not _props.break_object(-target - 1, direction, guest.get(&"slot", 1)):
				return false
		elif not guest.is_empty():
			if not _encounter.ally_spell_hit(guest, target, spec.damage, direction, kind, chained, shell_rolls):
				return false
		elif not _encounter.spell_hit(target, spec, direction, kind, shell_rolls):
			return false
	elif _training_target == &"opponent":
		# Like the arena, count both hands' impacts even if one has already
		# staggered the target. Launched spells can outlive their cast pose.
		var hit := Combat.apply_damage(opponent_motion, _health[&"opponent"], spec.reaction, direction, spec.damage, spec.pause, true)
		if _record_training_hit(&"opponent", spec.reaction, direction, hit) >= 0.0:
			_opponent_hits += 1
			if not sustained:
				_feedback_event(&"blood", point, direction)
		else:
			return false
	else:
		practice_target.hits += 1
		_show_straw_damage(spec.damage)
	var controller: Motion = guest.get(&"motion", motion)
	if not controller.channel_active():
		controller.hitstop(spec.pause)
	if not sustained:
		var effect := &"bullet" if firearm else kind
		if kind == &"fire_breath":
			effect = &"fire"
		elif kind == Guns.FLAMETHROWER:
			# The burner already supplies a continuous sound and flame.
			effect = &"ember"
		_feedback_event(effect, point, direction)
	_refresh_controls()
	return true


func _scatter(actor: EmberGuard, point: Vector2) -> void:
	var pieces := BlastRemains.new()
	add_child(pieces)
	pieces.launch(actor, to_local(point), _floor.world_rect())
	_remains.append(pieces)


func _clear_remains() -> void:
	for pieces in _remains:
		pieces.hide()
		pieces.queue_free()
	_remains.clear()


func _on_detonation(point: Vector2, target: int, shooter := 1, radius := Grenade.Book.BLAST_RADIUS, power: int = Grenade.Book.GRENADE.damage) -> void:
	if party:
		party.blast(point, target, shooter, radius, power)
	_feedback_event(&"explosion", point, Vector2.UP)
	if _in_crypt:
		_encounter.detonate(point, target, shooter, radius, power)
		_props.blast(point, radius, target, shooter)
		return
	var straw := _training_target == &"straw"
	var chest := opponent.get_part(&"torso")
	var center := practice_target.contact_center() if straw else chest.to_global(chest.get_rect().get_center())
	var damage := Grenade.damage(center.distance_to(point), target == 0, radius, power)
	if damage == 0:
		return
	if straw:
		practice_target.hits += 1
		_show_straw_damage(damage)
	else:
		var away := point.direction_to(center)
		var hit := Combat.apply_damage(opponent_motion, _health.opponent, &"knockdown", away, damage, firearm_pause, true)
		if _record_training_hit(&"opponent", &"knockdown", away, hit) < 0.0:
			return
		_opponent_hits += 1
		if hit.fatal:
			_scatter(opponent, point)
			_opponent_shattered = true
			opponent.hide()
			_refresh_solids()
	_refresh_controls()


func _add_shot_voices(count: int) -> void:
	for i in count:
		var voice := AudioStreamPlayer2D.new()
		voice.bus = &"SFX"
		add_child(voice)
		_shot_voices.append(voice)


# Shots mixed within the same pressure peak can add coherently, especially
# for dual pistols and three guests. Preserve the first two at full level.
func _report_gain_db(now_ms: int) -> float:
	while not _recent_reports.is_empty() and now_ms - _recent_reports.front() >= 25:
		_recent_reports.pop_front()
	_recent_reports.append(now_ms)
	return -linear_to_db(maxi(1, _recent_reports.size() - 1))


func _play_spell(kind: StringName, phase: int, point: Vector2) -> void:
	if phase == 1 and GUNSHOTS.has(kind):
		var shot: Dictionary = GUNSHOTS[kind]
		sound_event.emit(shot.event, point)
		if effects_enabled:
			var voice := _shot_voices[_next_shot_voice]
			_next_shot_voice = (_next_shot_voice + 1) % _shot_voices.size()
			voice.global_position = point
			voice.stream = shot.clip
			voice.volume_db = shot.db + _report_gain_db(Time.get_ticks_msec())
			voice.pitch_scale = _shot_random.randf_range(0.96, 1.04)
			voice.play()
		return
	if Guns.is_launcher(kind):
		# CombatFeedback already supplies the explosion at the point of impact.
		sound_event.emit(&"explosion", point)
		return
	var clip: AudioStream
	if SpellBook.is_shotgun(kind):
		if phase == 2:  # No extra discharge for each pellet.
			return
		sound_event.emit(&"shotgun_reload", point)
		clip = SHOTGUN_RELOAD
	elif kind == Guns.CROSSBOW:
		sound_event.emit(&"bolt_impact", point)
		clip = STAKE_SOUND
	elif Guns.ITEMS.has(kind):
		sound_event.emit(&"pistol_impact", point)
		clip = PISTOL_IMPACT
	else:
		sound_event.emit([&"spell_charge", &"spell_release", &"spell_impact"][phase], point)
		clip = SPELL_AUDIO[kind][phase]
	if effects_enabled:
		var speaker := _impact_sound if phase == 2 else _sounds
		speaker.global_position = point
		speaker.stream = clip
		speaker.pitch_scale = randf_range(0.94, 1.06)
		speaker.play()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_inputs()


func _release_trigger(side: StringName) -> void:
	motion.set_trigger(side, false)
	_magic.stop_channel(side)


func _cancel_triggers() -> void:
	_stream.hide()
	_burner.stop()
	motion.cancel_triggers()
	for side in EmberGuard.SIDES:
		_magic.stop_channel(side)


func _release_inputs(stop_auto := true) -> void:
	if stop_auto and _autoplay != null:
		_autoplay = null
		if _auto_button != null:
			_auto_button.set_pressed_no_signal(false)
		motion.clear_aim()
	_inputs.clear()
	if motion != null:
		if _in_crypt:
			_encounter.grapple.release(guard)
		motion.set_blocking(false)
		_cancel_triggers()
		motion.cancel_cast()
		_magic.stop_channel()


func _end_lightning() -> void:
	motion.release_channel()
	_magic.stop_channel()


func request_jump(axis := Vector2.ZERO, running := false) -> bool:
	return not equipment_stand.is_open() and not _menu_navigation and motion.request_jump(axis, running)


func _unlock_advanced_gear() -> void:
	if inventory.pack.advanced_gear:
		return
	inventory.pack.advanced_gear = true
	if party:
		for hero in party.guests.values():
			hero.pack.advanced_gear = true


func _advance_boss_reward(delta: float) -> void:
	if not _stage.plan.has_portal or not _encounter.cleared():
		return
	_unlock_advanced_gear()
	if not _boss_reward_launched:
		if not _encounter.progress().portal_destroyed:
			return
		_boss_reward_launched = true
		boss_chest.launch(to_global(_encounter.portal_position - Vector2(0, 140)),
			to_global(_crypt_floor.world_rect().get_center()))
	var airborne := not boss_chest.landed()
	boss_chest.advance(delta)
	if airborne and boss_chest.landed():
		_on_ground_impact(boss_chest.global_position, false, &"chest")


func _active_chest() -> LootChest:
	if not _in_crypt:
		return null
	if _stage.plan.has_portal:
		return boss_chest
	# The shared indoor stage can still own the last house's hidden chest.
	return null if _stage.plan.chest_reward.is_empty() else _stage.room_chest


func _room_obstacles() -> Array[Rect2]:
	var solids := _props.footprints()
	if _in_crypt:
		solids.append_array(_stage.plan.barriers)
		solids.append_array(_stage.plan.monuments)
	if _stage.room_chest != null and _stage.room_chest.landed():
		solids.append(global_transform.affine_inverse() * _stage.room_chest.footprint())
	return solids


func _reachable_chest(actor: EmberGuard) -> LootChest:
	var box := _active_chest()
	if box == null or not box.has_loot() or not box.in_reach(actor.global_position):
		return null
	return box if not _stage.plan.indoors or _encounter.cleared() else null


func bind_guest_interactions(hero: Dictionary) -> void:
	hero.pack.advanced_gear = inventory.pack.advanced_gear
	var controller: Motion = hero.motion
	controller.loot_opened.connect(_open_chest.bind(hero.rig))
	controller.loot_taken.connect(_take_chest_loot.bind(hero))
	controller.search_taken.connect(_take_search_loot.bind(hero))
	controller.display_taken.connect(_take_display_loot.bind(hero))


func _update_loot_context(delta: float, ready: bool) -> void:
	if _stage.plan.smithy:
		_fit_smithy_set()
	var box := _active_chest()
	var searcher := guard
	var opener := guard
	# A nearby teammate must keep the lid up from the opening frame to
	# hand contact. A second player's distance cannot close it in between.
	if party:
		for hero in party.guests.values():
			if hero.health <= 0:
				continue
			var actor: EmberGuard = hero.rig
			if box != null and box.in_reach(actor.global_position) \
					and (not box.in_reach(opener.global_position) or _health.player <= 0):
				opener = actor
			if _props.search.nearby(actor.position) and not _props.search.nearby(searcher.position):
				searcher = actor
	_props.search.advance(delta, searcher.position, show_controls and not _stage.falling and (
		searcher != guard or (_autoplay == null and _health.player > 0)))
	if box != null:
		box.update_context(opener.global_position, show_controls and opener == guard and _autoplay == null and ready
			and (not party or not party.rescue.target(1))
			and not equipment_stand.is_open() and not _menu_navigation and _reachable_chest(guard) != null,
			_last_input_was_gamepad)


func _open_chest(actor: EmberGuard) -> void:
	var box := _reachable_chest(actor)
	if box != null:
		box.open(not knows_lightning)


func request_chest(guest := {}) -> bool:
	var actor: EmberGuard = guest.get(&"rig", guard)
	var controller: Motion = guest.get(&"motion", motion)
	var box := _reachable_chest(actor)
	if box == null or _menu_navigation or equipment_stand.is_open():
		return false
	var facing := 1 if actor.global_position.x < box.global_position.x else -1
	var spot := to_local(box.global_position) + LootChest.LOOT.CHEST_OFFSET * Vector2(-facing, -1)
	return controller.request_loot(spot, facing, box.reward())


func _take_chest_loot(equip: bool, guest := {}) -> void:
	var actor: EmberGuard = guest.get(&"rig", guard)
	var pack: Inventory.Backpack = guest.get(&"pack", inventory.pack)
	var box := _reachable_chest(actor)
	if box == null or not box.take_loot():
		return
	if box.has_grimoire and learn_lightning():
		_loot_popups.show_item(actor.global_position, LootChest.GRIMOIRE, "Lightning book", 1)
	pack.collect(box.reward())
	_item_popup(actor.held_item_info(box.reward()), 1, LootPopups.PAPER, actor)
	_play_pickup(actor)
	if equip and actor.equip_hand(&"near", box.reward()):
		if guest.is_empty():
			_on_equipment_changed(&"near", box.reward())
		else:
			# Preserve the end of the kneeling animation on automatic equip.
			guest.motion.ammunition().register_gun(box.reward())
			pack.reconcile()
	var rng := RandomNumberGenerator.new()
	rng.seed = _stage.plan.room_seed ^ (0xB055 if box == boss_chest else 0xC4357)
	if box == _stage.room_chest:
		var armor := pack.roll_armor(rng, _stage.plan.cemetery)
		pack.collect(armor.id, armor.slot, 1, _stage.plan.cemetery)
		_item_popup(armor, 1, LootPopups.PAPER, actor)
	var kind := AmmoDrop.roll(rng, AmmoDrop.CHEST_CHANCE, [box.reward()])
	if not kind.is_empty():
		_collect_ammo(kind, AmmoDrop.TYPES[kind].count, true, guest)


func _near_display(actor: EmberGuard = guard) -> bool:
	return _in_crypt and _stage.display.in_reach(actor.position)


func _fit_smithy_set() -> void:
	var plan := _stage.plan
	if not plan.smithy or plan.stand_items.is_empty():
		return
	var weakest := guard.outfit_rating()
	if party:
		for hero in party.guests.values():
			weakest = mini(weakest, hero.rig.outfit_rating())
	_stage.display.fit_armor(weakest, inventory.pack.advanced_gear)


func _take_display_loot(guest := {}) -> void:
	var actor: EmberGuard = guest.get(&"rig", guard)
	if not _near_display(actor):
		return
	var pack: Inventory.Backpack = guest.get(&"pack", inventory.pack)
	# Equipment can change in the house.
	_fit_smithy_set()
	# Leave both hands as chosen by the player, including on autoplay.
	for id in _stage.display.take():
		if _stage.plan.church:
			pack.collect(id, &"consumable")
			_item_popup(pack.entry(id), 1, LootPopups.PAPER, actor)
			continue
		if _stage.plan.smithy:
			var helmet := EmberGuard.HELMET_EQUIPMENT.for_armor(id)
			pack.collect(id, &"armor")
			pack.collect(id, &"legs")
			pack.collect(helmet, &"helmet")
			_item_popup(actor.armor_info(id), 1, LootPopups.PAPER, actor)
			_item_popup(actor.leg_set_info(id), 1, LootPopups.PAPER, actor)
			_item_popup(actor.helmet_info(helmet), 1, LootPopups.PAPER, actor)
			continue
		pack.collect(id)
		_item_popup(actor.held_item_info(id), 1, Inventory.Grid.name_color(id, LootPopups.PAPER), actor)
	_play_pickup(actor)


func _take_search_loot(guest := {}) -> void:
	# The search site remains available until the hand closes on the item.
	var actor: EmberGuard = guest.get(&"rig", guard)
	var found := _props.search.take(actor.position)
	if found.is_empty():
		return
	var pack: Inventory.Backpack = guest.get(&"pack", inventory.pack)
	pack.add_resource(found.id, found.amount)
	_item_popup(pack.entry(found.id), found.amount, LootPopups.PAPER, actor)
	_play_pickup(actor)


func _boss_supplies(actor: EmberGuard, controller: Motion, pack: Inventory.Backpack) -> void:
	# Stowing an empty gun for a blade should not cancel its resupply.
	var ammo := controller.ammunition()
	for gun: StringName in Guns.AMMUNITION:
		if ammo.depleted(gun) and pack.owned_count(gun) > 0:
			_props.resupply(gun, actor.position, _floor)


func _guest_pickup(hero: Dictionary, kind: StringName, count: int) -> void:
	if kind == &"gold":
		_gold += count
		_loot_popups.show_item(hero.rig.global_position, Props.GoldPile.icon(), "Gold", count)
	else:
		_collect_ammo(kind, count, false, hero)


func _collect_ammo(kind: StringName, count: int, from_chest := false, guest := {}) -> void:
	var actor: EmberGuard = guest.get(&"rig", guard)
	var controller: Motion = guest.get(&"motion", motion)
	var supply: Dictionary = AmmoDrop.TYPES[kind]
	controller.ammunition().collect(kind, count)
	_item_popup(supply, count, LootPopups.PAPER, actor)
	if not from_chest:
		_play_pickup(actor)


func _item_popup(item: Dictionary, count := 1, name_color := LootPopups.PAPER, actor: EmberGuard = guard) -> void:
	_loot_popups.show_item(actor.global_position, item.icon, item.label, count, name_color)


func _play_pickup(actor: EmberGuard = guard) -> void:
	# One sound per pickup, even for a chest with several rewards.
	sound_event.emit(&"loot_pickup", actor.global_position)
	if effects_enabled:
		$LootPickup.play()


func _show_loot(title: String) -> void:
	_loot_notice.text = (_loot_notice.text + "   ·   " if _notice_time > 1.9 else "+  ") + title
	_loot_notice.modulate.a = 1.0
	_notice_time = 2.0
	_loot_notice.show()


func _can_trade(actor: EmberGuard = guard) -> bool:
	return _in_crypt and _stage.plan.merchant and ((actor == guard and _autoplay != null)
		or _stage.merchant.in_reach(actor.position))


func guest_interact(hero: Dictionary) -> bool:
	if party == null or hero.is_empty() or not is_same(party.guests.get(hero.slot), hero):
		return false
	return request_interaction(hero)


func request_interaction(guest := {}) -> bool:
	if contracts.visible or _victory > 0.0:
		return false
	if trade.visible or inventory.visible or guest.get(&"health", _health.player) <= 0 or equipment_stand.is_open() or _menu_navigation:
		return false
	if party and party.rescue.begin(guest.get(&"slot", 1)):
		return true
	if request_chest(guest):
		return true
	var actor: EmberGuard = guest.get(&"rig", guard)
	var controller: Motion = guest.get(&"motion", motion)
	if controller.descent.active or not controller.can_switch_stance():
		return false
	if _can_read_board(actor):
		_open_contracts(guest.get(&"slot", 1))
		return true
	if _near_display(actor):
		var facing := 1 if actor.position.x < _stage.display.position.x else -1
		return controller.request_display(_stage.display.approach(facing), facing)
	if not guest.is_empty() or _autoplay == null or (party and not party.guests.is_empty()):
		if request_passage(guest):
			return true
		var facing := _props.search.facing(actor.position, controller.facing())
		if facing != 0:
			return controller.request_search(facing)
	if not _can_trade(actor):
		return false
	if not guest.is_empty():
		return party.menus.open_shop(guest)
	_release_inputs(false)
	$Overlay/Controls.hide()
	trade.open(inventory.pack, _gold, _stage.plan)
	_update_pointer()
	return true


func request_passage(guest := {}) -> bool:
	if guest.get(&"health", _health.player) <= 0:
		return false
	var actor: EmberGuard = guest.get(&"rig", guard)
	var controller: Motion = guest.get(&"motion", motion)
	if _menu_navigation or equipment_stand.is_open() or controller.descent.active or not controller.can_switch_stance() or not _near_passage(actor):
		return false
	if _near_well(actor):
		if needs_well():
			if _health.player > 0:
				refill_mana()
				set_training_health(&"player", MAX_HEALTH)
			if party:
				party.refill()
			_stage.plan.well_spent = true
			_stage.well.spent = true
			_show_loot("HP and mana restored")
		return true
	var door := _door_at(actor)
	if door.is_empty():
		return false
	if party and not party.guests.is_empty() and not party.doors.confirm(guest.get(&"slot", 1), door):
		_refresh_passage()
		return true
	if door == &"house":
		_enter_house()
	elif door == &"outside":
		_leave_house()
	elif door == &"next":
		_next_room()
	elif door == &"street" and _in_crypt:
		_set_room(false)
	return true


func _door_at(actor: EmberGuard) -> StringName:
	if not _near_passage(actor) or _near_well(actor):
		return &""
	if _near_house(actor):
		return &"house"
	if _stage.plan.indoors:
		return &"outside"
	return &"next" if _near_exit(actor) else &"street"


func needs_well() -> bool:
	return (_health.player > 0 and (_health.player < MAX_HEALTH or mana < max_mana())) \
		or (party != null and party.guests_need_well())


func _near_well(actor: EmberGuard = guard) -> bool:
	return _in_crypt and _stage.well.in_reach(actor.global_position)


func _near_house(actor: EmberGuard = guard) -> bool:
	if _in_crypt:
		if _stage.plan.house.is_zero_approx() or not _encounter.cleared():
			return false
		if _stage.plan.house_cleared and not (_stage.plan.merchant_house or _stage.plan.special_house):
			return false
	return ((actor.position - _door_point(&"house")) / PASSAGE_REACH).length_squared() <= 1.0


func _enter_house() -> void:
	# Keep the cleared street and its loot parked. Reuse one small patrol
	# pool for every house, without mutating the original portal wave.
	_from_yard = not _in_crypt
	if _home_stage == null:
		_home_stage = Stage.new()
		_crypt.add_child(_home_stage)
		_home_encounter = CryptEncounter.new()
		add_child(_home_encounter)
		_connect_arena(_home_encounter)
	if _in_crypt:
		_encounter.set_active(false, _health.player)
	_stage.configure(false)
	var street := _stage.plan
	_stage = _home_stage
	if _from_yard:
		if _yard_hut == null:
			_yard_hut = Stage.Plan.new(0, _street_stage.run_seed, Stage.Plan.WATCHMAN_DISTRICT, false, &"watchman")
		_stage.plan = _yard_hut
	elif street.special_house:
		_stage.plan = street.special_plan()
	elif street.merchant_house:
		if _shop_plan == null:
			var refuge: int = Stage.Plan.REFUGES[street.painting_id].interior if street.cemetery else 0
			_shop_plan = Stage.Plan.new(0, street.room_seed, street.scenery, true, &"", true, refuge)
		_stage.plan = _shop_plan
	else:
		_stage.plan = Stage.Plan.new(0, street.room_seed, street.scenery, false, &"", inventory.pack.advanced_gear)
	_encounter = _home_encounter
	_encounter.cemetery = _stage.plan.cemetery
	# The guild can still have a later street parked behind it.
	_encounter.start_room(_stage.plan.bounds, _stage.plan.enemies, [], not _from_yard and street.allows_elite_patrol)
	_crypt_floor = WalkableArea.new(_stage.plan.bounds, [], FOOTPRINT_HALF_EXTENT)
	_set_room(true)


func _leave_house() -> void:
	_encounter.set_active(false, _health.player)
	_stage.configure(false)
	_stage = _street_stage
	_encounter = $CryptEncounter
	_crypt_floor = WalkableArea.new(_stage.plan.bounds, [], FOOTPRINT_HALF_EXTENT)
	if not _from_yard:
		_stage.plan.house_cleared = true
	_set_room(not _from_yard)
	var threshold := Stage.Plan.YARD_HOUSE if _from_yard else _stage.plan.house
	_place_player(threshold + Vector2(0, 28), 1)
	if not _from_yard:
		_stage.gate.advance(1.0, true)
		_camera.position.x = guard.position.x + 90
		_camera.reset_smoothing()
		_camera.force_update_scroll()
	_refresh_passage()


func _start_street() -> void:
	var plan := _stage.plan
	_encounter.cemetery = plan.cemetery
	if plan.number > Stage.Plan.PORTAL_STREET:
		_unlock_advanced_gear()
	if plan.has_portal:
		_encounter.start_portal_room(plan.bounds, plan.pits, plan.number == Stage.Plan.SECOND_PORTAL, plan.room_seed)
	else:
		_encounter.start_room(plan.bounds, plan.enemies, plan.pits, plan.allows_elite_patrol, plan)
	_street_started = true


func _next_room() -> void:
	if _stage.plan.finale:
		return
	_shop_plan = null
	_boss_reward_launched = false
	boss_chest.reset_boss()
	_stage.next()
	var plan := _stage.plan
	_crypt_floor = WalkableArea.new(plan.bounds, [], FOOTPRINT_HALF_EXTENT)
	_floor = _crypt_floor
	_place_player(_stage.plan.entry, 1)
	_reset_room_props(true)
	_start_street()
	_refresh_passage()


func _reset_room_props(enabled: bool) -> void:
	_throws.clear()
	var equipped := [guard.held_item(&"near"), guard.held_item(&"far")]
	if party:
		for hero in party.guests.values():
			equipped.append_array([hero.rig.held_item(&"near"), hero.rig.held_item(&"far")])
	_props.reset(enabled, _stage.plan, equipped)
	var solids := _room_obstacles()
	_encounter.set_obstacles(solids)
	if enabled:
		_floor.set_platforms(_stage.plan.barriers, _stage.plan.platform_heights)
		_floor.set_solid_footprints(solids)


func _player_down() -> bool:
	return _health.player <= 0 or (party != null and party.has_fallen_guest())


# Resolve the whole tick together. A simultaneous wipe takes precedence
# over a final projectile killing the last enemy.
func _resolve_defeat() -> bool:
	if motion.descent.active:
		return false
	if party:
		for hero in party.guests.values():
			if hero.motion.descent.active:
				return false
	if _health.player <= 0 and (party == null or not party.has_living_guest()):
		if motion.combat_state() == &"dying":
			return false
		if party:
			for hero in party.guests.values():
				if hero.motion.combat_state() == &"dying":
					return false
		_new_run()
		return true
	return false


func _reset_player(actor: EmberGuard, controller: Motion) -> void:
	controller.clear_tonics()
	controller.cheats_enabled = false
	actor.equip_armor(&"")
	actor.equip_leg_set(&"")
	actor.equip_helmet(&"")
	actor.equip_amulet(&"")
	equip_new_player(actor)
	controller.reset(1)
	controller.set_stance(&"relaxed")


# Keep the scene, browser transport, player slots and Workshop looks.
# Rebuild the run, including any street parked behind a house visit.
func _near_board(actor: EmberGuard) -> bool:
	return not _in_crypt and ((actor.position - Contracts.BOARD) / Vector2(86, 93)).length_squared() < 1.0


# F / RT at the party spawn opens the same board. Mouse aim still requires
# proximity to the actual board so a shot across the hall never opens a menu.
func _can_read_board(actor: EmberGuard) -> bool:
	return _near_board(actor) or (not _in_crypt
		and ((actor.position - _spawn.player) / Vector2(109, 60)).length_squared() <= 1.0
		and not _props.search.nearby(actor.position))


func _open_contracts(slot: int) -> void:
	_release_inputs(false)
	set_debug_panel_visible(false)
	if party:
		party.doors.ready.clear()
		for hero in party.guests.values():
			party.reset_input(hero)
	$Overlay/Controls.hide()
	var active := 2 if _stage.plan.cemetery else 1
	contracts.open(slot, active if _street_started else 0)


func _choose_contract(contract: int) -> void:
	if _in_crypt or not contracts.available(contract):
		return
	# The west passage parks a street. Rejoin it through the board without
	# resetting its patrol, loot or shops. A different quest starts fresh.
	if not _street_started or _stage.plan.cemetery != (contract == 2):
		_prepare_contract(contract)
	_set_room(true)
	if _autoplay != null:
		_autoplay.resume()


func _prepare_contract(contract: int) -> void:
	_street_started = false
	_stage.start_run(contract == 2)
	_crypt_floor = WalkableArea.new(_stage.plan.bounds, [], FOOTPRINT_HALF_EXTENT)
	_shop_plan = null
	_boss_reward_launched = false
	boss_chest.reset_boss()


func _begin_victory() -> void:
	_victory = 0.001
	_release_inputs()
	contracts.finish(2 if _stage.plan.cemetery else 1)
	_room_status.text = "Contract complete"
	_set_room_detail("Returning to the Adventurers' Guild")
	_boss_health.hide()
	_boss_ability.hide()
	_passage.hide()
	_magic.clear()
	if party:
		party.doors.ready.clear()
		for hero in party.guests.values():
			party.reset_input(hero)
			hero.effects.clear()


func _victory_lap(delta: float) -> void:
	_victory += delta
	# Let the final death pose and portal collapse finish before the party runs.
	if _victory < 2.5:
		_encounter.tick(delta)
		_stage.gate.advance(delta, true)
		motion.advance_2d(delta, Vector2.ZERO, false, _floor)
		return
	var runners := [motion]
	if party:
		for hero in party.guests.values():
			runners.append(hero.motion)
	if not _runout:
		_runout = true
		for runner in runners:
			runner.reset(1)
	var leftmost := INF
	for runner in runners:
		# The camera stays on the last arena. The normal running gait continues
		# past its right wall, outside the combat collision plane.
		runner.clear_aim()
		runner.advance(delta, 1.0, true)
		leftmost = minf(leftmost, runner._rig.position.x)
	if leftmost < _camera.get_screen_center_position().x + 750 and _victory < 10:
		return
	_victory = 0.0
	_runout = false
	_set_room(false)
	_prepare_contract(1)
	set_training_health(&"player", MAX_HEALTH)
	refill_mana()
	if party:
		party.refill()
	_refresh_passage()
	_show_loot("Contract complete  ·  Choose a quest at the board")


func _new_run() -> void:
	set_autoplay(false)
	_encounter.set_active(false, MAX_HEALTH)
	_stage.configure(false)
	_stage = _street_stage
	_encounter = $CryptEncounter
	_stage.start_run()
	_guild.start_run(_street_stage.run_seed)
	_props.search.start_run()
	_crypt_floor = WalkableArea.new(_stage.plan.bounds, [], FOOTPRINT_HALF_EXTENT)
	_street_started = false
	_shop_plan = null
	_from_yard = false
	_yard_hut = null
	_boss_reward_launched = false
	boss_chest.reset_boss()
	_notice_time = 0.0
	_loot_notice.hide()
	knows_lightning = false
	_gold = 0
	_training_target = &"straw"
	_health.player = MAX_HEALTH
	# Reset every rig before clearing stock. Body changes emit a sync signal
	# which could otherwise carry a guest's old weapon into the new run.
	_reset_player(guard, motion)
	if party:
		for hero in party.guests.values():
			hero.health = MAX_HEALTH
			_reset_player(hero.rig, hero.motion)
	inventory.pack.start_run()
	if party:
		for hero in party.guests.values():
			hero.pack.start_run()
	_set_room(false)
	reset_training()
	_on_equipment_changed(&"near", guard.held_item(&"near"))


func restart_encounter() -> bool:
	if not _in_crypt or _player_down():
		return false
	if not _stage.plan.indoors:
		_boss_reward_launched = false
		boss_chest.reset_boss()
	motion.reset_ammo()
	refill_mana()
	_stage.configure(true)
	_place_player(_stage.plan.entry, 1, true)
	_reset_room_props(true)
	_encounter.reset()
	_health[&"player"] = MAX_HEALTH
	_encounter.update_player_health(MAX_HEALTH)
	_refresh_passage()
	return true


func _set_room(crypt: bool) -> void:
	var box := _active_chest()
	if box != null and box.has_loot():
		box.close()
	boss_chest.visible = crypt and _boss_reward_launched and not _stage.plan.indoors
	set_debug_panel_visible(false)
	_in_crypt = crypt
	_floor = _crypt_floor if crypt else _yard_floor
	var yard: Node2D = $TrainingYard
	yard.visible = not crypt
	_crypt.visible = crypt
	var next_camera: Camera2D = _crypt.get_node(^"Camera") if crypt else yard.get_node(^"Camera")
	_camera.offset = Vector2.ZERO
	if _camera != next_camera:
		next_camera.enabled = true
		_camera.enabled = false
		_camera = next_camera
		_camera.make_current()
	_camera.reset_smoothing()
	equipment_stand.visible = not crypt
	_debug_toggle.visible = not crypt
	_diagnostics.visible = not crypt and (_diagnostics.show_hitboxes or _diagnostics.show_skeleton)
	_stage.configure(crypt)
	if crypt:
		_fit_smithy_set()
		_encounter.props = _props
		_encounter.setup(guard, motion, _stage.plan.bounds, _stage.plan.pits)
		opponent.hide()
		practice_target.hide()
	_place_player(_stage.plan.entry if crypt else Contracts.BOARD, 1 if crypt else -1)
	_reset_room_props(crypt)
	if crypt and not _stage.plan.indoors and not _street_started:
		_start_street()
	_encounter.set_active(crypt, _health[&"player"])
	if not crypt:
		set_training_target(_training_target)
	_refresh_controls()
	_refresh_training_state(motion.snapshot())
	_refresh_stand()
	_refresh_passage()


func _place_player(point: Vector2, facing: int, restart := false) -> void:
	_clear_remains()
	_sprint_trail.clear()
	_inputs.clear()
	_feedback.clear()
	_loot_popups.clear()
	_shake_age = INF
	_magic.clear()
	motion.descent.restore(guard)
	guard.position = point
	motion.reset(facing, _health.player <= 0 and not restart)
	if party:
		party.relocate(restart)
	_craft_sound.stop()
	guard.reset_physics_interpolation()
	guard.modulate = Color.WHITE
	_flash_time[&"player"] = 0.0
	_last_swing = -1
	_last_opponent_attack = -1
	practice_target.last_attack_id = -1
	_trail.clear()
	_impact_age = IMPACT_LENGTH
	_ground_age = GROUND_EFFECT_LENGTH


func _door_point(door: StringName) -> Vector2:
	if door == &"house":
		return _stage.plan.house if _in_crypt else Stage.Plan.YARD_HOUSE
	if door == &"outside" or door == &"next":
		return _stage.plan.exit
	return CRYPT_DOOR if _in_crypt else Vector2.INF


func _near_exit(actor: EmberGuard = guard) -> bool:
	return _in_crypt and ((actor.position - _stage.plan.exit) / PASSAGE_REACH).length_squared() <= 1.0


func _near_passage(actor: EmberGuard = guard) -> bool:
	if _near_house(actor) or _near_well(actor):
		return true
	if not _in_crypt:
		return false
	if _near_exit(actor):
		return not _stage.plan.finale and _stage.gate.lift >= 1.0
	if _stage.plan.indoors:
		return false
	return ((actor.position - _door_point(&"street")) / PASSAGE_REACH).length_squared() <= 1.0


func interaction_hint(hero: Dictionary) -> String:
	if hero.health <= 0 or hero.motion.descent.active or not hero.motion.can_switch_stance() or equipment_stand.is_open():
		return ""
	var rescue := party.rescue.hint(hero.slot) if party else ""
	if not rescue.is_empty():
		return rescue
	var actor: EmberGuard = hero.rig
	if _reachable_chest(actor) != null:
		return "Open chest"
	return _interaction_label(actor)


func _interaction_label(actor: EmberGuard) -> String:
	if _can_read_board(actor):
		return "Guild contracts"
	var manual := actor != guard or _autoplay == null or (party != null and not party.guests.is_empty())
	if manual and _near_display(actor):
		if _stage.plan.church:
			return "Take holy water"
		if _stage.plan.smithy:
			return "Take " + actor.armor_info(_stage.plan.stand_items[0]).label + " set"
		return "Take weapons" if _stage.plan.watchman else "Take " + actor.held_item_info(_stage.plan.stand_items[0]).label
	if manual and _near_passage(actor):
		if _near_well(actor):
			return "Drink · HP + mana" if needs_well() else "HP and mana full"
		if _near_house(actor):
			if not _in_crypt:
				return "Enter Watchman's Hut"
			if _stage.plan.church_house:
				return "Enter church"
			if _stage.plan.merchant_house:
				return "Visit trader"
			if _stage.plan.special_house:
				return "Enter " + _stage.plan.special_plan().location_name()
			return "Enter house"
		if _stage.plan.indoors:
			return "Return outside"
		if _near_exit(actor):
			if _stage.plan.cemetery:
				return "Enter " + Stage.Plan.NECROPOLIS[_stage.plan.number]
			return "Enter street %d" % (_stage.plan.number + 1)
		return "Return to the Guild"
	if manual and _props.search.nearby(actor.position):
		return "Search"
	if _can_trade(actor):
		return "Trade with priest" if _stage.plan.church else "Trade"
	return ""


func _set_room_detail(detail := "") -> void:
	var personal := party != null and party.bridge != null
	_room_detail.visible = not personal or not detail.is_empty()
	_room_detail.text = detail if personal else ("%d gold" % _gold + ("   ·   " + detail if detail else ""))


func _refresh_passage() -> void:
	if party and not party.doors.ready.is_empty():
		party.doors.update()
	if _autoplay != null and _health[&"player"] <= 0:
		set_autoplay(false)
	if _auto_button != null:
		_auto_button.visible = _health[&"player"] > 0 and not _stage.falling \
			and not _debug_panel.visible and not equipment_stand.is_open()
		_inventory_button.visible = _auto_button.visible
	var rescue := party.rescue.hint(1) if party else ""
	var label := _interaction_label(guard) if rescue.is_empty() else rescue
	_passage.visible = show_controls and not equipment_stand.is_open() and not _menu_navigation \
		and _health.player > 0 and _can_equip() and not label.is_empty() \
		and (not rescue.is_empty() or _reachable_chest(guard) == null)
	var key := "RT" if _last_input_was_gamepad else "F"
	var restart := "Menu" if _last_input_was_gamepad else "Backspace"
	Inventory.Grid.highlight_staff(_passage, _near_display() and _stage.plan.herbalist)
	_passage.text = label if _auto_button != null else "%s   %s" % [key, label]
	# Never composite any player's shortcuts into the shared WebRTC frame.
	if not party or party.bridge == null:
		var show_bar: bool = show_controls and _health.player > 0 and not _stage.falling and not equipment_stand.is_open()
		for button in _quick_slots:
			button.visible = show_bar
			if show_bar:
				button.refresh(inventory.pack, _inventory_button != null, _passage.visible)
	if not _in_crypt:
		_boss_health.hide()
		_boss_ability.hide()
		_room_status.text = "Adventurers' Guild"
		if _autoplay == null and (_yard_hut == null or not _yard_hut.stand_items.is_empty()):
			_room_status.text += "   ·   Tap shield" if _auto_button != null else "   ·   Watchman's Hut"
		_set_room_detail("Choose a quest at the board")
		return
	var playing: bool = _health.player > 0 or (party != null and party.has_living_guest())
	var wave := _encounter.progress()
	_boss_health.visible = wave.phase == &"boss" and playing
	_boss_ability.visible = _boss_health.visible
	var title := "Demons defeated   %d / %d" % [wave.killed, wave.total]
	if not playing:
		title = "Party defeated" if party != null else "Defeated"
	elif wave.phase == &"boss":
		var hint: String = wave.hint if wave.gate_lord else "Axe strike"
		if wave.ability == &"charge":
			hint = "Return · Dodge" if wave.return_pass else "Charge · Dodge"
		elif wave.ability == &"whirlwind":
			var spin := _encounter.special_attack(wave.boss_index)
			hint = "Spin · Dodge" if spin.spinning() else "Spin · Windup"
			if spin.spin_recovering():
				hint = "Recovering"
			elif wave.return_pass:
				hint = "Spin · Return"
		elif wave.ability == &"breath_leap":
			hint = "Leap · Get ready"
		elif wave.ability == &"fire_breath":
			hint = "Breath · Move"
		_boss_ability.text = hint if wave.gate_lord else "Phase %d   %s" % [wave.boss_phase, hint]
		_boss_ability.modulate.a = 0.78 if wave.ability == &"" else 1.0
		_boss_health.max_value = wave.boss_health_max
		_boss_health.value = wave.boss_health
		title = "%s   %d / %d" % [wave.boss_name, wave.boss_health, wave.boss_health_max]
	elif wave.phase == &"cleared":
		title = "Exit open"
		if _boss_reward_launched:
			if not boss_chest.landed():
				title = "Victory · Chest incoming"
			elif boss_chest.has_loot():
				title = "Victory · Claim your loot"
	if _stage.plan.merchant or _stage.display.visible:
		title = _stage.plan.location_name() + "   ·   Safe"
	elif _stage.plan.indoors and playing:
		title = _stage.plan.location_name() + "   ·   " + ("House cleared" if _encounter.cleared() else "%d left" % (wave.total - wave.killed))
	elif not _stage.plan.has_portal and playing:
		title = "%02d   %s   ·   %s" % [_stage.plan.number, _stage.plan.location_name(),
			"Exit open" if _encounter.cleared() else "%d left" % (wave.total - wave.killed)]
	_room_status.text = title
	if _player_down():
		_set_room_detail("Help a fallen ally · %s" % key if playing else "New run")
	elif _encounter.cleared() and playing:
		var destination := "Return outside" if _stage.plan.indoors else "East passage"
		if _stage.marker.visible:
			destination = "Trader available" if _stage.plan.merchant_house else "House available"
			if _stage.plan.special_house:
				destination = _stage.plan.special_plan().location_name()
		elif _stage.plan.church:
			destination = "Priest →" if _stage.plan.stand_items.is_empty() else "← Holy water   ·   Priest →"
		elif not _stage.plan.stand_items.is_empty():
			if _stage.plan.smithy:
				destination = "Armor stand →"
			else:
				destination = "← Weapon rack" if _stage.plan.watchman else "Altar →"
		_set_room_detail(destination)
	elif wave.wave_number > 0:
		var waves := CryptEncounter.ESCORTS.size()
		if wave.wave_number < waves:
			_set_room_detail("Wave %d/%d · Next in %ds" % [wave.wave_number, waves, wave.next_wave])
		elif wave.spawned < wave.total:
			_set_room_detail("Gate Lord incoming")
		else:
			_set_room_detail("Final wave · %d left" % (wave.total - wave.killed))
	else:
		var hint := _encounter.grapple.hint() if _auto_button == null and not _last_input_was_gamepad else ""
		if hint.is_empty() and _auto_button == null and not _last_input_was_gamepad and _props.nearest_barrel(guard.position) >= 0:
			hint = "Q   Lift barrel"
		_set_room_detail(hint if not hint.is_empty() or _auto_button != null else "%s Restart" % restart)


func _on_crypt_player_hit(kind: StringName, direction: Vector2, amount: int, fatal: bool) -> void:
	if party and amount > 0:
		party.rescue.interrupt(1)
	_health[&"player"] -= amount
	_show_damage(guard, amount)
	if kind == &"block":
		_feedback_event(&"armour", guard.get_grip_point(&"near").global_position, direction)
	elif kind != &"chasm":
		_flash_time[&"player"] = HIT_FLASH_LENGTH
		_feedback_event(&"blood", guard.global_position - Vector2(0, 94), direction)
	damage_event.emit(&"player", kind, direction, amount, fatal)


func request_selected_attack(side: StringName = &"", move_axis: float = 0.0, held := false, guest := {}) -> bool:
	var actor: EmberGuard = guest.get(&"rig", guard)
	var controller: Motion = guest.get(&"motion", motion)
	if guest.is_empty() and equipment_stand.is_open():
		return false
	if side == &"far" and not actor.staff_hand().is_empty():
		return request_spell() if guest.is_empty() else party.try_staff(guest, actor.staff_spell())
	var selected_side := actor.primary_weapon_hand() if side.is_empty() else side
	if actor.is_firearm(selected_side):
		if held and (actor.is_automatic(selected_side) or actor.held_item(selected_side) == Guns.RAILGUN):
			return controller.set_trigger(selected_side, true)
		return controller.request_shot(selected_side)
	var attack: StringName = &"" if _in_crypt else guest.get(&"attack", _attack_selection)
	if not actor.two_handed_item().is_empty() and not actor.is_firearm(&"near"):
		attack = &"heavy"
	elif attack == &"heavy":
		attack = &""
	if side.is_empty() and attack.is_empty():
		selected_side = &""
	return controller.request_attack(attack, selected_side, move_axis)


func set_training_stance(mode: StringName) -> bool:
	return not equipment_stand.is_open() and motion.set_stance(mode)


func _heavy_only() -> bool:
	return not guard.two_handed_item().is_empty() and not guard.is_firearm(&"near")


func set_attack_selection(id: StringName) -> bool:
	if not ATTACK_LABELS.has(id) or _heavy_only() != (id == &"heavy"):
		return false
	_attack_selection = id
	_attack_picker.select(ATTACK_LABELS.keys().find(id))
	return true


func set_loadout(id: StringName) -> bool:
	if not LOADOUTS.has(id) or equipment_stand.is_open() or _stage.falling or _health.player <= 0:
		return false
	var items: Array = LOADOUTS[id]
	var previous_near := guard.held_item(&"near")
	var previous_far := guard.held_item(&"far")
	if items == [previous_near, previous_far]:
		return true
	if not guard.equip_hand(&"near", items[0]):
		return false
	if not guard.equip_hand(&"far", items[1]):
		guard.equip_hand(&"near", previous_near)
		guard.equip_hand(&"far", previous_far)
		return false
	_manual_equipment_changed(&"near", items[0])
	return true


func set_training_target(target: StringName) -> bool:
	if _in_crypt or target not in [&"straw", &"opponent"]:
		return false
	_training_target = target
	opponent.visible = target == &"opponent" and not _opponent_shattered
	practice_target.visible = target == &"straw"
	_refresh_solids()
	_target_button.set_pressed_no_signal(opponent.visible)
	_target_button.text = "Sparring guard" if opponent.visible else "Straw target"
	var state := motion.snapshot()
	_refresh_training_state(state)
	_refresh_diagnostics(state)
	return true


func set_reaction_preset(kind: StringName) -> bool:
	if not REACTIONS.has(kind):
		return false
	_reaction_preset = kind
	_reaction_picker.select(REACTIONS.keys().find(kind))
	return true


func set_training_health(target: StringName, hit_points: int) -> bool:
	if target not in COMBATANTS or _health[target] == 0 or hit_points < 1 or hit_points > MAX_HEALTH:
		return false
	if target == &"player" and motion.cheats_enabled and hit_points < MAX_HEALTH:
		return false
	_health[target] = hit_points
	if _in_crypt and target == &"player":
		_encounter.update_player_health(hit_points)
	_refresh_training_state(motion.snapshot())
	return true


func heal_training(target: StringName = &"both") -> bool:
	if target != &"both":
		return set_training_health(target, MAX_HEALTH)
	var healed_player := set_training_health(&"player", MAX_HEALTH)
	var healed_opponent := set_training_health(&"opponent", MAX_HEALTH)
	return healed_player or healed_opponent


func training_kit_available(index: int, pack: Inventory.Backpack, cheats: bool) -> bool:
	if index < 0 or index >= LOADOUTS.size():
		return false
	var hands: Array = LOADOUTS.values()[index]
	return cheats or (pack.weapon_available(hands[0]) and pack.weapon_available(hands[1]))


func _refresh_training_kits() -> void:
	for i in LOADOUTS.size():
		_loadout_picker.set_item_disabled(i, not training_kit_available(i, inventory.pack, motion.cheats_enabled))


func set_debug_panel_visible(enabled: bool, navigate: bool = false) -> void:
	_debug_panel.visible = show_controls and enabled and not equipment_stand.is_open()
	_debug_toggle.set_pressed_no_signal(_debug_panel.visible)
	_menu_navigation = _debug_panel.visible and navigate
	if enabled:
		_refresh_training_kits()
		_release_inputs()
	for control: Control in _menu_controls:
		control.focus_mode = Control.FOCUS_ALL if _menu_navigation else Control.FOCUS_NONE
	if _menu_navigation:
		_attack_picker.grab_focus()


func set_hitboxes_visible(enabled: bool) -> void:
	_diagnostics.show_hitboxes = enabled
	_hitboxes_toggle.set_pressed_no_signal(enabled)
	_refresh_diagnostics(motion.snapshot())


func set_skeleton_visible(enabled: bool) -> void:
	_diagnostics.show_skeleton = enabled
	_skeleton_toggle.set_pressed_no_signal(enabled)
	_refresh_diagnostics(motion.snapshot())


func set_combat_effects(enabled: bool) -> void:
	effects_enabled = enabled
	_effects_toggle.set_pressed_no_signal(enabled)
	_effects.visible = enabled
	_props.set_effects_enabled(enabled)
	if not enabled:
		_sprint_trail.clear()
		_feedback.clear()
		_shake_age = INF
	if enabled:
		return
	_trail.clear()
	_impact_age = IMPACT_LENGTH
	_ground_age = GROUND_EFFECT_LENGTH
	_camera.offset = Vector2.ZERO
	_sounds.stop()
	_recent_reports.clear()
	for voice in _shot_voices:
		voice.stop()
	_impact_sound.stop()
	_encounter.stop_breath_audio()
	$RubyBreathSound.stop()
	_burner.stop()
	$StaffThunder.stop()
	$EmeraldWave.stop()
	$LootPickup.stop()
	_ground_sound.stop()
	_craft_sound.stop()
	for target: StringName in COMBATANTS:
		_flash_time[target] = 0.0
		_combatant(target).modulate = Color.WHITE


func set_training_speed(speed: float) -> bool:
	var index := TRAINING_SPEEDS.find(speed)
	if index < 0:
		return false
	_training_speed = speed
	_craft_sound.pitch_scale = speed
	_speed_picker.select(index)
	return true


func apply_training_hit(target: StringName, kind: StringName = &"", impulse_direction := Vector2.ZERO) -> bool:
	if target not in COMBATANTS:
		return false
	if kind.is_empty():
		kind = _reaction_preset
	var direction := _debug_direction if impulse_direction == Vector2.ZERO else impulse_direction
	if _receive_training_damage(target, kind, direction) < 0.0:
		return false
	if target == &"opponent":
		set_training_target(&"opponent")
	var hit_actor := _combatant(target)
	var torso := hit_actor.get_part(&"torso")
	_show_impact(torso.to_global(torso.get_rect().get_center()))
	return true


func request_training_get_up(target: StringName = &"opponent") -> bool:
	return target in COMBATANTS and _combatant_motion(target).request_get_up()


func reset_training(target: StringName = &"both") -> bool:
	if _in_crypt:
		return target != &"opponent" and restart_encounter()
	if party and not party.guests.is_empty() and _player_down() and target != &"opponent":
		return false
	if target != &"both" and target not in COMBATANTS:
		return false
	if target != &"player" and _opponent_shattered:
		_opponent_shattered = false
		_clear_remains()
		set_training_target(_training_target)
	if target == &"opponent":
		_feedback.numbers.clear()
	if target != &"opponent":
		_sprint_trail.clear()
		_inputs.clear()
		_feedback.clear()
		_loot_popups.clear()
		_shake_age = INF
		equipment_stand.close()
		motion.reset_ammo()
		refill_mana()
		_magic.clear()
		_craft_sound.stop()
	for id: StringName in COMBATANTS:
		if target != &"both" and target != id:
			continue
		var actor := _combatant(id)
		actor.position = _spawn[id]
		actor.modulate = Color.WHITE
		_health[id] = MAX_HEALTH
		_flash_time[id] = 0.0
		_combatant_motion(id).reset(1 if id == &"player" else -1)
		actor.reset_physics_interpolation()
	if target != &"opponent":
		if party:
			party.relocate(true)
		_last_swing = -1
		_last_opponent_attack = -1
		practice_target.last_attack_id = -1
		_trail.clear()
	if target == &"both":
		practice_target.hits = 0
		_opponent_hits = 0
	_impact_age = IMPACT_LENGTH
	_ground_age = GROUND_EFFECT_LENGTH
	_refresh_controls()
	var state := motion.snapshot()
	_refresh_training_state(state)
	_refresh_diagnostics(state)
	_refresh_stand()
	_refresh_passage()
	return true


func snapshot() -> Dictionary:
	var result := motion.snapshot()
	var opponent_state := opponent_motion.snapshot()
	result.merge({
		&"room": &"house" if _stage.plan.indoors else (&"watch_crypt" if _in_crypt else &"training_yard"),
		&"well_available": _in_crypt and _stage.well.visible and not _stage.well.spent,
		&"depth": _stage.plan.number if _in_crypt else 0,
		&"exit_open": _in_crypt and _stage.gate.lift >= 1.0,
		&"room_width": _stage.plan.width if _in_crypt else 1280,
		&"encounter": _encounter.snapshot() if _in_crypt else [],
		&"cleared": _in_crypt and _encounter.cleared(),
		&"breakables": _props.footprints().size(),
		&"arena": _encounter.progress() if _in_crypt else {},
		&"gold": _gold, &"gold_piles": _props.gold_piles(), &"run_locked": _run_locked,
		&"buffered_inputs": _inputs.size(),
		&"passage_ready": _near_passage() and _can_equip(),
		&"loadout": _loadout,
		&"selected_spell": selected_spell(),
		&"mana": mana, &"mana_max": max_mana(), &"amulet": guard.amulet_id(),
		&"leg_set": guard.equipped_leg_set(),
		&"equipment_open": equipment_stand.is_open(),
		&"position": guard.global_position,
		&"impact_count": practice_target.hits + _opponent_hits,
		&"last_impact_attack": _last_opponent_attack if _training_target == &"opponent" else practice_target.last_attack_id,
		&"target_center": practice_target.contact_center(),
		&"target_radius": Target.TARGET_RADIUS,
		&"target_mode": _training_target,
		&"reaction_preset": _reaction_preset,
		&"attack_selection": _attack_selection,
		&"training_speed": _training_speed,
		&"debug_panel_open": _debug_panel.visible,
		&"hitboxes_visible": _diagnostics.show_hitboxes,
		&"skeleton_visible": _diagnostics.show_skeleton,
		&"combat_effects": effects_enabled,
		&"opponent_state": opponent_state.state,
		&"opponent_health": _health[&"opponent"],
		&"player_health": _health[&"player"],
		&"opponent_position": opponent.global_position,
	})
	return result


func _combatant(target: StringName) -> EmberGuard:
	return guard if target == &"player" else opponent


func _combatant_motion(target: StringName) -> Motion:
	return motion if target == &"player" else opponent_motion


func _room_floor(room: NodePath) -> Rect2:
	var walls := str(room) + "/Walls/"
	var left := _wall_box(NodePath(walls + "WestWall")).end.x
	var right := _wall_box(NodePath(walls + "EastWall")).position.x
	var back := _wall_box(NodePath(walls + "BackWall")).end.y
	var front := _wall_box(NodePath(walls + "FrontEdge")).position.y
	return Rect2(left, back, right - left, front - back)


func _wall_box(path: NodePath) -> Rect2:
	var wall := get_node(path) as CollisionShape2D
	var size := (wall.shape as RectangleShape2D).size
	return (global_transform.affine_inverse() * wall.global_transform) * Rect2(-size * 0.5, size)


func _yard_obstacles() -> Array[Rect2]:
	var world_to_floor := global_transform.affine_inverse()
	var solids: Array[Rect2] = [world_to_floor * equipment_stand.footprint()]
	if practice_target.visible:
		solids.append(world_to_floor * practice_target.footprint())
	return solids


func _refresh_solids() -> void:
	if not _in_crypt:
		_floor.set_solid_footprints(_yard_obstacles())


func _can_equip() -> bool:
	return not _stage.falling and motion.can_switch_stance()


func _refresh_stand() -> void:
	equipment_stand.update_context(guard.global_position, not _in_crypt and _can_equip(),
		show_controls and _autoplay == null and not _in_crypt, _last_input_was_gamepad)


func _manual_equipment_changed(slot: StringName, item: StringName) -> void:
	# Automatic chest rewards still finish their pickup animation.
	_inputs.clear()
	motion.cancel_for_equipment()
	_craft_sound.stop()
	_magic.stop_channel()
	_magic.show_charge(&"", Vector2.ZERO, Vector2.ZERO, 0.0)
	_on_equipment_changed(slot, item)


func _on_equipment_changed(_slot: StringName, _item: StringName) -> void:
	if guard.held_item(&"far") != EmberGuard.CRYSTAL_STAFF:
		motion.clear_lightning_sprint()
		_sprint_trail.clear()
	motion.set_blocking(false)
	_cancel_triggers()
	var current_items := [guard.held_item(&"near"), guard.held_item(&"far")]
	for gun: StringName in current_items:
		motion.ammunition().register_gun(gun)
	inventory.pack.reconcile()
	_loadout = &"custom"
	for id: StringName in LOADOUTS:
		if LOADOUTS[id] == current_items:
			_loadout = id
			break
	_refresh_loadout_picker()
	_refresh_mana()
	var heavy := _heavy_only()
	(%MainAttack as Button).text = "Charge / release" if guard.held_item(&"near") == Guns.RAILGUN \
		else ("Heavy attack" if heavy else "Main attack")
	(%FarAttack as Button).visible = not heavy
	(%FarAttack as Button).text = STAFF_ACTIONS.get(guard.staff_spell(), "Far attack")
	for i in _attack_picker.item_count:
		_attack_picker.set_item_disabled(i, (ATTACK_LABELS.keys()[i] == &"heavy") != heavy)
	if heavy or _attack_selection == &"heavy":
		set_attack_selection(&"heavy" if heavy else &"")
	_trail.clear()
	_refresh_controls()


func _refresh_loadout_picker() -> void:
	var index := LOADOUTS.keys().find(_loadout)
	_loadout_picker.select(LOADOUTS.size() if index < 0 else index)
	Inventory.Grid.highlight_staff(_loadout_picker, index >= 0 and not guard.staff_hand().is_empty())


func _receive_training_damage(target: StringName, kind: StringName, direction: Vector2,
		impact_scale: float = 1.0, weapon_pause: float = 0.0) -> float:
	var paired := target == &"opponent" and not motion.cast_hand().is_empty()
	var hit := Combat.apply_hit(_combatant_motion(target), _health[target], kind, direction, impact_scale, weapon_pause, paired)
	return _record_training_hit(target, kind, direction, hit)


func _record_training_hit(target: StringName, kind: StringName, direction: Vector2, hit: Dictionary) -> float:
	if hit.is_empty():
		return -1.0
	_health[target] -= hit.amount
	_show_damage(_combatant(target), hit.amount)
	if hit.get(&"blocked", false):
		kind = &"block"
		_feedback_event(&"armour", _combatant(target).get_grip_point(&"near").global_position, direction)
	else:
		_flash_time[target] = HIT_FLASH_LENGTH
	damage_event.emit(target, kind, direction, hit.amount, hit.fatal)
	return hit.pause


func _on_strike_sampled(side: StringName, attack_id: int, previous: PackedVector2Array, current: PackedVector2Array) -> void:
	if current.size() != 2:
		return
	_diagnostics.record_sweep(previous, current)
	var attack: StringName = motion.attack_name()
	if attack_id != _last_swing:
		_last_swing = attack_id
		_swing_paused = false
		_swing_impacted = false
		_play_swing(guard, side, current[0], attack)
	var pause := _strike_pause(attack)
	if _in_crypt:
		# A single arc can reach new targets on successive samples. Each
		# target still reacts once, but the attacker freezes only once.
		var prop_hit := _props.weapon_sweep(guard, previous, current)
		var crypt_hit := _encounter.player_sweep(side, attack_id, previous, current, pause)
		if not _swing_paused and (prop_hit or crypt_hit.is_finite()):
			_swing_paused = true
			motion.hitstop(pause)
		if crypt_hit.is_finite():
			strike_contact.emit(side, attack_id, crypt_hit)
			if not _swing_impacted:
				_swing_impacted = true
				_show_impact(crypt_hit, attack)
				_strike_feedback(attack, crypt_hit)
		return
	var point: Vector2
	var fallback: StringName = _reaction_preset if _training_target == &"opponent" \
		else Combat.ATTACK_REACTIONS.get(attack, &"hit_reaction")
	var effect := Combat.attack_effect(guard, side, attack, fallback)
	var sound := STRAW_SOUND
	if _training_target == &"opponent":
		if attack_id == _last_opponent_attack or _health[&"opponent"] == 0:
			return
		point = Combat.player_contact(guard, opponent, previous, current)
		if not point.is_finite():
			return
		var away := (opponent.global_position - guard.global_position).normalized()
		if not motion.kick_direction().is_zero_approx():
			away = motion.kick_direction()
			effect = {kind = &"airborne_knockback", scale = 5.0 / Combat.DAMAGE_BY_REACTION.airborne_knockback}
		elif away.is_zero_approx():
			away = Vector2.RIGHT if current[1].x >= current[0].x else Vector2.LEFT
		pause = _receive_training_damage(&"opponent", effect.kind, away, effect.scale, pause)
		if pause < 0.0:
			return
		_last_opponent_attack = attack_id
		_opponent_hits += 1
		sound = GUARD_SOUND
		_feedback_event(&"blood", point, away)
	else:
		if not Combat.lane_ok(guard, practice_target) or not practice_target.accept_sweep(attack_id, previous, current):
			return
		_show_straw_damage(Combat.melee_damage(effect.kind, effect.scale))
		point = practice_target.impact_point(current)
	motion.hitstop(pause)
	strike_contact.emit(side, attack_id, point)
	_swing_impacted = true
	_show_impact(point, attack, sound)
	_strike_feedback(attack, point)
	_refresh_controls()


func _play_swing(actor: EmberGuard, side: StringName, point: Vector2, attack: StringName = &"") -> void:
	sound_event.emit(&"attack_swing", point)
	if effects_enabled:
		_sounds.global_position = point
		_sounds.stream = actor.held_swing_sound(side, attack)
		_sounds.pitch_scale = randf_range(0.93, 1.07) * (0.84 if attack == &"heavy" else 1.0)
		_sounds.play()


func _show_damage(actor: EmberGuard, amount: int, critical := false) -> void:
	if not effects_enabled:
		return
	var gap := 38 if _in_crypt and actor != guard else 24
	var anchor := CryptEncounter.Vitals.head_top(actor) - Vector2(0, gap)
	_feedback.numbers.add(amount, anchor, actor == guard, critical)


func _show_straw_damage(amount: int) -> void:
	if effects_enabled:
		_feedback.numbers.add(amount, practice_target.contact_center() - Vector2(0, Target.TARGET_RADIUS + 25))


func _show_impact(point: Vector2, attack: StringName = &"", sound: AudioStream = GUARD_SOUND) -> void:
	_impact_position = point
	_impact_age = 0.0
	sound_event.emit(&"attack_impact", point)
	if effects_enabled:
		match attack:
			&"kick": sound = KICK_SOUND
			&"stake": sound = STAKE_SOUND
			_: sound = HAMMER_SOUNDS.get(attack, sound)
		_impact_sound.global_position = point
		_impact_sound.stream = sound
		_impact_sound.pitch_scale = 1.0 if HAMMER_SOUNDS.has(attack) else randf_range(0.9, 1.1)
		_impact_sound.play()


func _on_ground_impact(position: Vector2, fatal: bool, target: StringName) -> void:
	if target == &"opponent" and _training_target != &"opponent":
		return
	_ground_position = position
	_ground_age = 0.0
	_feedback_event(&"dust", position, Vector2.UP)
	ground_contact.emit(target, position, fatal)
	sound_event.emit(&"ground_impact", position)
	if effects_enabled:
		_ground_sound.global_position = position
		_ground_sound.pitch_scale = 0.76 if fatal else 0.87
		_ground_sound.play()


func _setup_training_controls() -> void:
	for node: Node in _debug_panel.find_children("*", "BaseButton", true, false):
		_menu_controls.append(node as Control)
	for label: String in ATTACK_LABELS.values():
		_attack_picker.add_item(label)
	for label: String in LOADOUT_LABELS.values():
		_loadout_picker.add_item(label)
	_loadout_picker.add_item("Custom kit")
	_loadout_picker.set_item_disabled(LOADOUTS.size(), true)
	for kind: StringName in REACTIONS:
		_reaction_picker.add_item(REACTIONS[kind])
	for speed: float in TRAINING_SPEEDS:
		_speed_picker.add_item("%d%%" % roundi(speed * 100.0))
	_debug_toggle.toggled.connect(func(enabled: bool) -> void: set_debug_panel_visible(enabled))
	_attack_picker.item_selected.connect(func(index: int) -> void:
		set_attack_selection(ATTACK_LABELS.keys()[index]))
	_loadout_picker.item_selected.connect(func(index: int) -> void:
		if not training_kit_available(index, inventory.pack, motion.cheats_enabled) or not set_loadout(LOADOUTS.keys()[index]):
			_refresh_loadout_picker())
	_reaction_picker.item_selected.connect(func(index: int) -> void:
		set_reaction_preset(REACTIONS.keys()[index]))
	_speed_picker.item_selected.connect(func(index: int) -> void: set_training_speed(TRAINING_SPEEDS[index]))
	_target_button.toggled.connect(func(enabled: bool) -> void:
		set_training_target(&"opponent" if enabled else &"straw"))
	(%MainAttack as Button).button_down.connect(func() -> void:
		if guard.held_item(&"near") == Guns.RAILGUN:
			motion.set_trigger(&"near", true))
	(%MainAttack as Button).button_up.connect(func() -> void:
		if guard.held_item(&"near") == Guns.RAILGUN:
			_release_trigger(&"near"))
	(%MainAttack as Button).pressed.connect(func() -> void:
		if guard.held_item(&"near") != Guns.RAILGUN:
			request_selected_attack(&"near"))
	(%FarAttack as Button).pressed.connect(func() -> void: request_selected_attack(&"far"))
	(%OpponentHit as Button).pressed.connect(func() -> void: apply_training_hit(&"opponent"))
	(%PlayerHit as Button).pressed.connect(func() -> void: apply_training_hit(&"player"))
	(%Heal as Button).pressed.connect(func() -> void: heal_training())
	(%ResetTraining as Button).pressed.connect(func() -> void: reset_training())
	_get_up_button.pressed.connect(_recover_grounded)
	_impulse_button.pressed.connect(_flip_impulse)
	_effects_toggle.toggled.connect(set_combat_effects)
	_hitboxes_toggle.toggled.connect(set_hitboxes_visible)
	_skeleton_toggle.toggled.connect(set_skeleton_visible)
	set_debug_panel_visible(false)
	set_attack_selection(&"")
	_refresh_mana()
	set_training_target(&"straw")
	set_reaction_preset(&"hit_reaction")
	set_training_speed(1.0)
	set_combat_effects(effects_enabled)


func _training_input(event: InputEvent) -> bool:
	if event.is_action_pressed(&"yard_reload") and not _menu_navigation and motion.request_reload():
		var side: StringName = motion.snapshot().reload_side
		if SpellBook.is_shotgun(guard.held_item(side)):
			_play_spell(guard.held_item(side), 0, guard.pistol_origin(side))
		return true
	if _in_crypt:
		if event.is_action_pressed(&"yard_reset_training") \
				or (event is InputEventJoypadButton and event.is_action_pressed(&"yard_debug")):
			return restart_encounter()
		if event.is_action_pressed(&"yard_get_up"):
			return motion.request_get_up()
		if event.is_action_pressed(&"yard_stance"):
			return motion.toggle_stance()
		return false
	for action: StringName in REACTION_KEYS:
		if event.is_action_pressed(action):
			return set_reaction_preset(REACTION_KEYS[action])
	if event.is_action_pressed(&"yard_target"):
		set_training_target(&"straw" if _training_target == &"opponent" else &"opponent")
	elif event.is_action_pressed(&"yard_hit_opponent"):
		apply_training_hit(&"opponent")
	elif event.is_action_pressed(&"yard_hit_player"):
		apply_training_hit(&"player")
	elif event.is_action_pressed(&"yard_impulse"):
		_flip_impulse()
	elif event.is_action_pressed(&"yard_get_up"):
		_recover_grounded()
	elif event.is_action_pressed(&"yard_stance"):
		if not _menu_navigation:
			motion.toggle_stance()
	elif event.is_action_pressed(&"yard_reset_training"):
		reset_training()
	elif event.is_action_pressed(&"yard_heal"):
		heal_training()
	elif event.is_action_pressed(&"yard_debug_hitboxes"):
		set_hitboxes_visible(not _diagnostics.show_hitboxes)
	elif event.is_action_pressed(&"yard_debug_skeleton"):
		set_skeleton_visible(not _diagnostics.show_skeleton)
	elif event.is_action_pressed(&"yard_debug_effects"):
		set_combat_effects(not effects_enabled)
	elif event.is_action_pressed(&"yard_debug_speed"):
		var next := (TRAINING_SPEEDS.find(_training_speed) + 1) % TRAINING_SPEEDS.size()
		set_training_speed(TRAINING_SPEEDS[next])
	else:
		return false
	return true


func _recover_grounded() -> void:
	request_training_get_up(&"player" if motion.snapshot().state == &"grounded" else &"opponent")


func _flip_impulse() -> void:
	_debug_direction *= -1.0
	_impulse_button.text = "Right" if _debug_direction.x > 0.0 else "Left"


func _set_controls_hint(gamepad: bool) -> void:
	if _last_input_was_gamepad == gamepad:
		return
	_last_input_was_gamepad = gamepad
	if gamepad:
		motion.clear_aim()
	_refresh_action_hint()
	_debug_toggle.text = "Training tools · Menu" if gamepad else "Training tools · V"
	_shortcuts.text = ("D-pad Navigate    A Select    Menu Close"
		if gamepad else "E Weapon set    7–0, [, ] Damage    T Target    U Impulse")


func _firearm_hint(side: StringName) -> String:
	if guard.held_item(side) == Guns.RAILGUN:
		return "Hold then release"
	if guard.held_item(side) == Guns.TESLA:
		return "Hold for arc"
	if guard.is_automatic(side):
		return "Hold to fire"
	return "Shoot" if guard.is_firearm(side) else "Slash"


func _refresh_action_hint() -> void:
	var actions := ("Stick Move   LT Dash   RB Pace   L3 ×2 Jump   A Combo   R3 Main   X Off   Y Thrust   Back Stance"
		if _last_input_was_gamepad else "WASD   Shift Dash   Space ×2 Jump   LMB Combo   RMB Off / Heavy   MMB Thrust   J Recipes   C Stance")
	if _heavy_only():
		actions = actions.replace("LMB Combo   RMB Off / Heavy   MMB Thrust", "LMB / RMB Heavy")
		actions = actions.replace("A Combo   R3 Main   X Off   Y Thrust", "A / X Heavy")
	elif guard.has_firearm() or guard.has_shield() or not guard.staff_hand().is_empty():
		var main := _firearm_hint(guard.primary_weapon_hand())
		var off := _firearm_hint(&"far")
		var buttons := "A %s" % main if _last_input_was_gamepad else "LMB %s" % main
		if guard.held_profile(guard.primary_weapon_hand()) == &"none":
			buttons = ""
		if not guard.staff_hand().is_empty():
			if guard.has_shield():
				buttons = "Hold A Block" if _last_input_was_gamepad else "Hold LMB Block"
			var name: String = STAFF_ACTIONS[guard.staff_spell()]
			buttons += ("   X " if _last_input_was_gamepad else "   RMB ") + name + " (2s)"
		elif guard.has_shield():
			buttons += "   Hold X Block" if _last_input_was_gamepad else "   Hold RMB Block"
		elif guard.held_profile(&"far") != &"none":
			buttons += ("   X " if _last_input_was_gamepad else "   RMB ") + off
		if motion.attack_available(&"thrust"):
			buttons += "   Y Thrust" if _last_input_was_gamepad else "   MMB Thrust"
		actions = actions.replace("LMB Combo   RMB Off / Heavy   MMB Thrust", buttons)
		actions = actions.replace("A Combo   R3 Main   X Off   Y Thrust", buttons)
	if not _last_input_was_gamepad:
		actions = actions.replace("   C Stance", "   C Stance   Tab Inventory")
		if _in_crypt:
			actions = actions.replace("Space ×2 Jump", "Space ×2 Jump   Q Lift / Throw")
	_actions.text = actions


func _refresh_controls() -> void:
	_refresh_action_hint()
	var near := _item_label(guard.held_item(&"near"))
	var preset := "I" if inventory.pack.active_preset == 0 else "II"
	var far := _item_label(guard.held_item(&"far")) if guard.two_handed_item().is_empty() else "Two-handed grip"
	if _auto_button != null:
		_equipment.text = "Set %s · " % preset + (near if guard.held_item(&"far").is_empty() else "%s · %s" % [near, far])
		return
	var set_hint := "Set %s     " % preset if _last_input_was_gamepad else "[E] Set %s     " % preset
	var legs: Dictionary = guard.leg_set_info(guard.equipped_leg_set())
	if _in_crypt:
		var armor: Dictionary = guard.armor_info(guard.armor_id())
		_equipment.text = set_hint + "Main  %s     Off  %s     Armor  %s" % [near, far, armor.get(&"label", "Ember Guard")]
		return
	_equipment.text = set_hint + "Main  %s     Off  %s     Legs  %s     Hits  %d" % [
		near, far, legs.get(&"label", "Ember Guard"), practice_target.hits + _opponent_hits,
	]


func _item_label(id: StringName) -> String:
	if id.is_empty():
		return "Empty"
	var title := str(guard.held_item_info(id).get(&"label", str(id).capitalize()))
	if id in EmberGuard.STAFFS:
		return "[color=#%s]%s[/color]" % [Inventory.Grid.STAFF_GREEN.to_html(false), title]
	return title


func ammo_label(state: Dictionary, unlimited: bool, reload_hint := "") -> String:
	var charge: float = state.get(&"rail_charge", 0.0)
	if charge > 0.0:
		return "Railgun  ·  Ready! Release" if charge >= 1.0 else "Railgun  ·  Charging %d%%" % floori(charge * 100)
	if unlimited:
		return "" if state.ammo.near.is_empty() and state.ammo.far.is_empty() else "Unlimited ammo"
	var labels := PackedStringArray()
	var can_reload := false
	var shared: bool = not state.ammo.near.is_empty() and state.ammo.near.type == state.ammo.far.get(&"type")
	for side in EmberGuard.SIDES:
		var rounds: Dictionary = state.ammo[side]
		if rounds.is_empty():
			continue
		can_reload = can_reload or (rounds.loaded < rounds.capacity and rounds.reserve >= Guns.shot_cost(rounds.weapon))
		var name := "Main" if side == &"near" else "Off"
		if rounds.weapon == Guns.RAILGUN:
			labels.append("Railgun  %d/1  ·  %d cells (%d/shot)" % [rounds.loaded, rounds.reserve, Guns.RAIL_CELLS])
			continue
		var unit := " cells" if rounds.weapon == Guns.TESLA else ""
		if rounds.loaded + rounds.reserve == 0:
			labels.append("%s  Empty" % name)
		else:
			var label := "%s  %d/%d%s" % [name, rounds.loaded, rounds.capacity, unit]
			if not shared:
				label += "  ·  %d reserve" % rounds.reserve
			labels.append(label)
	if shared:
		labels.append("%d shared" % state.ammo.near.reserve)
	if labels.is_empty():
		return ""
	if state.state == &"reload":
		labels.append("Reloading %s  %d%%" % ["main" if state.reload_side == &"near" else "off", roundi(state.reload_progress * 100)])
	elif can_reload and not reload_hint.is_empty():
		labels.append(reload_hint)
	return "      ".join(labels)


func _refresh_training_state(state: Dictionary) -> void:
	var reload_hint := "B Reload" if _last_input_was_gamepad else "R Reload"
	_ammo.text = ammo_label(state, motion.cheats_enabled, "" if _auto_button != null else reload_hint)
	_ammo.visible = not _ammo.text.is_empty()
	_health_meter.display(_health.player, MAX_HEALTH, _auto_button != null)
	var action := str(state.state).replace("_", " ").capitalize()
	if state.sprinting and state.state == &"run":
		action = "Sprint"
	var status := "Player  %s · %s" % [action, str(motion.get_stance()).capitalize()]
	if state.get(&"airborne_attack", false):
		status = "%s air attack · %s" % ["Main" if state.attack_side == &"near" else "Off", status]
	if not _last_input_was_gamepad:
		status += "    Caps Lock · Run %s" % ("ON" if _run_locked else "OFF")
	if _in_crypt:
		status += "    Dash " + ("ready" if state.dash_cooldown <= 0.001 else "%.1fs" % state.dash_cooldown)
	var guard_grounded := false
	if not _in_crypt and _training_target == &"opponent":
		var opponent_state: StringName = opponent_motion.combat_state()
		guard_grounded = opponent_state == &"grounded"
		status += "    Guard  %d HP · %s" % [_health[&"opponent"], str(opponent_state).replace("_", " ")]
	_get_up_button.disabled = state.state != &"grounded" and not guard_grounded
	if _auto_button != null:
		status = action
	if state.lightning_sprint_left > 0.0:
		status += "    3× Speed %.1fs" % (ceilf(state.lightning_sprint_left * 10.0) / 10.0)
	if state.titan_left > 0.0:
		status += "    Titan %.1fs" % state.titan_left
	if motion.cheats_enabled:
		status = "L · Cheats ON    " + status
	if _training_state.text != status:
		_training_state.text = status


func _refresh_diagnostics(state: Dictionary) -> void:
	var active_side: StringName = state.attack_side if state.active else &""
	_diagnostics.refresh(active_side, _health[&"opponent"] > 0)


func _update_effects(delta: float, state: Dictionary) -> void:
	for target: StringName in COMBATANTS:
		if _flash_time[target] <= 0.0:
			continue
		_flash_time[target] = maxf(0.0, _flash_time[target] - delta)
		var flash := _flash_time[target] / HIT_FLASH_LENGTH if effects_enabled else 0.0
		_combatant(target).modulate = Color(1.0 + flash * 0.36, 1.0 + flash * 0.21, 1.0 + flash * 0.12)
	if not effects_enabled:
		_effects.visible = false
		_camera.offset = Vector2.ZERO
		_trail.clear()
		return
	_effects.visible = true
	_impact_age += delta
	_ground_age += delta
	_feedback.advance(delta, guard, motion.is_dashing())
	_sprint_trail.advance(delta, guard, state)
	_shake_age += delta
	if _shake_age < shake_duration:
		var decay := 1.0 - _shake_age / shake_duration
		_camera.offset = Vector2(sin(_shake_age * 110.0), cos(_shake_age * 93.0) * 0.5) * shake_intensity * _shake_weight * decay
	elif _camera.offset != Vector2.ZERO:
		_camera.offset = Vector2.ZERO
	var has_trail := _advance_trail(delta, guard, state, _trail)
	if party:
		for hero in party.guests.values():
			var pose: Dictionary = hero.motion.snapshot()
			hero.sprint.advance(delta, hero.rig, pose)
			hero.feedback.advance(delta, hero.rig, hero.motion.is_dashing())
			if _advance_trail(delta, hero.rig, pose, hero.trail):
				has_trail = true
	# Redraw once after expiry or an interrupted attack to clear the canvas.
	if _effects_drawn or has_trail or _impact_age < IMPACT_LENGTH or _ground_age < GROUND_EFFECT_LENGTH:
		_effects.queue_redraw()


func _advance_trail(delta: float, actor: EmberGuard, state: Dictionary, trail: Array) -> bool:
	# A turn mirrors the blade instantly. Never bridge the two sides with
	# a stripe across the player, even if the attack serial is unchanged.
	if not state.reaction.is_empty() or (not trail.is_empty() and trail.back().facing != state.facing):
		trail.clear()
	while not trail.is_empty() and trail[0].age >= TRAIL_LENGTH:
		trail.pop_front()
	for sample: Dictionary in trail:
		sample.age += delta
	if state.trail:
		var segment := actor.weapon_segment(state.attack_side, state.attack)
		if segment.size() == 2:
			if not trail.is_empty() and trail.back().attack_id != state.attack_id:
				trail.clear()
			if trail.is_empty() or (trail.back().tip as Vector2).distance_squared_to(segment[1]) > 0.04:
				trail.append({&"root": segment[0], &"tip": segment[1], &"age": 0.0,
					&"attack_id": state.attack_id, &"facing": state.facing})
	return not trail.is_empty()


func _draw_trail(trail: Array) -> void:
	for index in range(1, trail.size()):
		var earlier: Dictionary = trail[index - 1]
		var later: Dictionary = trail[index]
		var fade := clampf(1.0 - float(earlier.age) / TRAIL_LENGTH, 0.0, 1.0)
		var a := _effects.to_local(earlier.tip)
		var b := _effects.to_local(later.tip)
		var c := b.lerp(_effects.to_local(later.root), 0.72)
		var d := a.lerp(_effects.to_local(earlier.root), 0.72)
		var rim := Color(1.0, 0.8, 0.52, 0.30 * fade)
		var inner := Color(rim, 0.0)
		# Two triangles stay valid even during reversals of a thrust.
		if absf((b - a).cross(c - a)) > 0.05:
			_effects.draw_polygon(PackedVector2Array([a, b, c]), PackedColorArray([rim, rim, inner]))
		if absf((c - a).cross(d - a)) > 0.05:
			_effects.draw_polygon(PackedVector2Array([a, c, d]), PackedColorArray([rim, inner, inner]))
		_effects.draw_line(_effects.to_local(earlier.tip), _effects.to_local(later.tip),
			Color(0.92, 0.81, 0.65, 0.30 * fade), 0.8 + 2.5 * fade, true)


func _draw_effects() -> void:
	_effects_drawn = not _trail.is_empty() or _impact_age < IMPACT_LENGTH or _ground_age < GROUND_EFFECT_LENGTH
	_draw_trail(_trail)
	if party:
		for hero in party.guests.values():
			if not hero.trail.is_empty():
				_effects_drawn = true
				_draw_trail(hero.trail)
	if _impact_age < IMPACT_LENGTH:
		var progress := _impact_age / IMPACT_LENGTH
		var center := _effects.to_local(_impact_position)
		for index in range(5):
			var direction := Vector2.from_angle(float(index) * TAU / 5.0 + 0.3)
			var start := center + direction * (3.0 + progress * 12.0)
			_effects.draw_line(start, start + direction * (6.5 * (1.0 - progress)),
				Color(1.0, 0.74, 0.38, 0.93 * (1.0 - progress)), 1.5, true)
	if _ground_age < GROUND_EFFECT_LENGTH:
		var progress := _ground_age / GROUND_EFFECT_LENGTH
		var center := _effects.to_local(_ground_position)
		for index in range(4):
			var spread := float(index) - 1.5
			var drift := Vector2(spread * (9.0 + progress * 19.0), -2.5 - 4.0 * sin(progress * PI))
			_effects.draw_circle(center + drift, 1.5 + 1.8 * progress,
				Color(0.75, 0.65, 0.57, 0.46 * (1.0 - progress)), true, -1.0, true)


func _strike_pause(attack: StringName) -> float:
	if attack == &"kick":
		return kick_pause
	if not guard.two_handed_item().is_empty():
		return two_hand_pause
	return heavy_pause if attack in [&"overhead", &"heavy", &"air_cut"] else light_pause


func _strike_feedback(attack: StringName, point: Vector2) -> void:
	var hard := attack in [&"kick", &"heavy", &"overhead", &"air_cut"]
	var direction := Vector2(motion.facing(), 0)
	_feedback_event(&"heavy" if hard else &"light", point, direction)
	if hard:
		_feedback_event(&"dust", guard.global_position, -direction)


func _on_prop_broken(material: StringName, at: Vector2, direction: Vector2) -> void:
	_encounter.set_obstacles(_room_obstacles())
	_feedback_event(material, at, direction)


func _feedback_event(kind: StringName, point: Vector2, direction: Vector2) -> void:
	if not effects_enabled:
		return
	_feedback.burst(kind, point, direction)
	var weight := 0.0
	match kind:
		&"explosion": weight = 2.8
		&"execution": weight = 3.2
		&"heavy", &"fire", &"lightning": weight = 1.8
		&"wall", &"collision", &"wood", &"ceramic", &"stone": weight = 1.15
		&"light", &"blood": weight = 0.85
		&"bullet": weight = 0.55
	if weight <= 0:
		return
	# Upgrade a simultaneous impact without stretching the same shake
	# indefinitely. Leave a quiet interval even under automatic fire.
	if _shake_age >= shake_duration + 0.07 or kind == &"execution":
		_shake_age = 0.0
		_shake_weight = weight
	elif _shake_age < shake_duration:
		_shake_weight = maxf(_shake_weight, weight)
