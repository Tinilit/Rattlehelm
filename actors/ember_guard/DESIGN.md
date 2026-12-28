# Ember Guard design

The anatomical polish starts from the approved Ember Guard art and Balanced Guard pose. The movement reference informs the compact stance, forward gaze and relationship between the weapon hand and the free hand. The lower-leg repaint follows the approved Compact proportions, cloth folds and heavy leather boot shape. The archived first-phase render comes directly from the native scene at `bd272af`.

## Grimy Comic

The nine weapon sprites are original SVGs. The revised falchion and greatsword share the Battle Axe's chipped steel, dark hatching and layered leather wraps. They retain their registered grips and contact segments. The shotgun has its own painted stock, trigger grip, loading gate, fore-end and muzzle. Mipmaps keep the thin edges readable in motion.

The ink pass follows the painted silhouette and uses a continuous tonal curve to keep the flesh, cloth and armor midtones smooth. Texture filtering and mipmaps keep the contour readable as the camera scales the character. Hair dye, demon tints, the off-hand mask and the leg meshes share the same shading. Actor modulation applies to the finished shading. The widened leather gorget sits under the jaw and covers the former scarf attachment across poses. [Ink pass](art/ink.gdshaderinc)

## Proportions and stance

The original measures 73.35 game units from the waist to the near floor rail. All comparisons use the same room or review camera, scale, light and floor projection. Variant C uses a separately painted side-view near lower leg with a foreshortened cuff and comparable sole proportions.

| Variant | Waist to floor | Adjustment |
| --- | ---: | --- |
| A · Conservative | 75.19 | Original leg link lengths. Straightening the rear knee brings the waist slightly higher. |
| B · Compact | 69.68 | Five percent shorter than the original. Both boots remain readable, the knees bend about 20° and 28°, and the chest maintains its slight forward lean. |
| C · Closer to profile | 66.01 | Ten percent shorter than the original. Redrawn chest, pelvis, belt and near lower leg show a more side-turned orientation. The head keeps its original proportions. |

B · Compact is the default fitting. The knee study compares 10°, 20° and 30° in the same stance. The final standing knees are kept between those ends of the study. The trousers use broad folds and heavy integrated boots. The belt and lower armor form a single pelvis-mounted sprite that covers the hip attachments. The head socket is 1.35 units closer to the collar and the scarf remains just under the jaw.

The Compact combat pose holds the falchion in the near right hand, with a bent elbow and the blade rising clear of the face. The empty far left hand keeps a higher closed guard, with room between the fist and blade. The seven grip checks reuse the Compact lower body and vary the hand targets and equipment. [Grip poses](guard_grip_poses.gd)

## Module registration

A module defines its proximal pivot, distal point, reference scale and default texture axis in source pixels. The chest and pelvis define structural sockets. A compatible texture can be swapped at the same registration. Compare variations against the same palm, shoulder or sole landmark before fitting them to the rig.

The head, optional neck scarf, chest and pelvis are separate. The player and Workshop preview use a [low padded collar](art/center/gorget.svg) at the existing neck registration with the scarf tail hidden. The neck bone continues to drive the head. Each arm has upper arm, forearm and hand paint, and each leg has thigh and integrated lower-leg paint. The belt, scarf tail, near pauldron and bracers are detachable layers. The scarf tail owns a separate bone for small rotations. Helmet, front and back sockets accept textures registered with a pivot and scale.

[Center modules](art/center/parts.json) · [Side-view modules](art/center/side/parts.json) · [Arms and falchion](art/arms/parts.json) · [Leg paint and contact registration](art/legs/parts.json)

## Integrated lower legs

The `near_lower_leg` and `far_lower_leg` paint slots each draw one `MeshInstance2D` with its own knee-to-outsole texture. The calf and boot share one continuous mesh. The stock Ember Guard thighs, calves and boots retain their original wide silhouettes. The paint follows the shin above the transition and follows the foot rigidly through the boot. The transition uses more fabric above the cuff at larger bend angles and recovers some of the width lost when blending the two rotations. The near profile texture for Variant C uses the same slot and has its own source landmarks. [Art registration](art/legs/parts.json) · [Lower-leg mesh](guard_lower_leg.gd)

Each view has a shared grid. The four kits have the same painted boundaries. The equipment test reads all twelve textures to verify the triangle ranges in `PAINTED_ROWS`. When changing a silhouette, check its reported ranges and keep every painted texel inside the mesh. Each leg retains its own dynamic `ArrayMesh`. Only the vertex positions change as the character moves. UVs and triangle indices are uploaded once per view and reused in dash afterimages.

Each registration carries the knee pivot (`pivot_px`), ankle (`end_px`), heel, toe, sole reference and sampled outsole in source pixels. The scale is `units_per_px`, and the floor pose uses `contact_outline_px` to sample the outer silhouette. The ankle solver places the lowest painted part of a planted sole on its floor rail. Diagnostics project heel, toe and the lowest support point through the same triangles as the paint. The gait controller holds each planted sole in world space and releases it at liftoff. A planted pose can rock up to 18° in either direction, while the travelling gaits use flat contact and articulate the boot during swing. [Rig and contact solver](ember_guard.gd) · [Gait controller](guard_motion.gd)

Future boot designs can use a complete replacement lower-leg texture from knee to outsole. A compatible paint can reuse the mesh registration. A different profile or an extreme pose can supply matching source landmarks and a complete integrated redraw when the regular deformation needs additional clearance. [Integrated lower legs review](../../docs/reviews/ember-guard/integrated-lower-legs/README.md)

## Handedness and grip registration

In the authored right-facing view, the camera-near arm grows from the brass-pauldron shoulder on screen left and carries the anatomical right hand. The camera-far arm grows from the receding shoulder on screen right and carries the anatomical left hand. The right glove shows the back of the hand in three-quarter view, with the thumb toward the upper far edge. The left glove shows the palm in three-quarter view, with the thumb toward the upper near edge. Each uses independently drawn hand art. [Hand registration](art/hands/parts.json)

Each hand bone has a `WeaponSocket/GripPoint` eight game units from its wrist along the wrist-to-palm axis. The grip axis is −81.8° relative to that line for the included hand styles. Each hand registration specifies the texture, wrist pivot, distal grip point, palm center, anatomical side, thumb side, grip axis and reference scale. The palm, front fingers and separate thumb share the canvas and anatomical registration and follow the hand bone. A one-handed item follows its own hand's `GripPoint`. An optional `thumb_tip_px` landmark supports checking the painted tip. [Rig scene](EmberGuard.tscn) · [Runtime grip registrations](guard_grip_art.gd)

Both hands include a `closed` fist, a relaxed `support` hand and a `weapon_grip` with separate fingers and thumb sprites. A separate thumb displays only while the hand holds an item. A grip style may also include the thumb in its fingers art. The Workshop equips the falchion, dagger, Ember Pistol, Ember SMG and Tesla Gun independently in either hand. Both hands also support an empty slot. An item's grip, reference axis, scale, combat profile and contact segment describe how it attaches and strikes. [Falchion registration](guard_art.gd) · [Dagger registration and hand art](guard_grip_art.gd)

Aiming rotates each extended arm around its own shoulder. The controller keeps the last local heading while the pointer crosses the body. A pistol fires once per press. The SMG uses the same extended arm and repeats every 0.10 s while held. Each trigger has its own muzzle, recoil and cooldown. The off-hand attack triggers a single chain cast when a Ruby Staff is equipped. Autoplay can channel learned palm lightning alongside a one-handed melee attack or shot. The weapon continues on its own release and recovery clock while the casting hand stows its item as needed and restores its grip after the spell. [Motion](guard_motion.gd) · [Pistol registration](guard_pistol.gd)

The Ember Rifle reserves the off hand and uses a single rigid sprite. Its trigger grip and fore-end map to the near and far palms. The far hand uses a dedicated palm-up glove across the wooden fore-end. Its four fingertips are part of the same sprite, with the thumb hidden behind the stock. Aiming and recoil move both sockets together. The first round waits for the weapon to rise, then the trigger repeats every 0.125 s of simulation time. A focus loss, hit or equipment change cancels the burst. [Firearm registrations and poses](guard_firearms.gd)

The Ember Shotgun uses the same long-gun fitting. The trigger hand maintains its grip while the support hand rides the fore-end during the pump cycle. One press launches seven swept pellets from the painted muzzle and spends one of five loaded shells. Each pellet deals up to seven damage and travels at most 275 units after leaving the muzzle. The shared gun clock allows another blast after 0.70 seconds. A volley has one muzzle flash and discharge sound. [Firearm registration](guard_firearms.gd) · [Projectile profiles](../../game/spell_book.gd) · [Pellet and impact flight](../../game/spell_effects.gd)

The player starts with a falchion and no learned magic. The Ruby Staff grants chain lightning while equipped in the off hand. Taking the first house or street reward teaches the palm spell alongside the gear. Opening the lid alone grants nothing. Right click or gamepad X casts with the off-hand staff. Autoplay can also use learned palm magic. Tesla guns consume cells independently.

The Ruby Staff emits lightning from its raised ruby. One release spends 30 of 90 mana, starts a two-second cooldown and deals 160 base damage to each of up to three different victims. At release, the staff selects the nearest living target by projected ground distance from the guard. Each jump searches from the previous target’s feet and skips earlier targets. The arc connects the actual torsos, with one thunderclap on first contact. A spell ward protects its owner while the chain continues. The staff has no strike profile. The Workshop and backpack both use `item_fits_hand()` to enforce off-hand placement.

Held lightning keeps the casting pose at the palm extension. Movement and facing continue independently. The reticle selects the frontmost visible body at the cursor. The arc checks obstacles on the floor path to that body and otherwise uses the regular aiming ray. The first strike deals 16 damage. Subsequent pulses deal 8 every 0.25 seconds without pausing the player. Retargeting does not restart this timer. A tap still fires one bolt.

The Tesla Gun uses the single-hand trigger path. In the near hand the back of the glove and fingers cover the broad handle while the thumb stays behind it. In the far hand the thumb wraps over the handle. Each held trigger sustains its own arc from the live electrode to the hovered target or first unobstructed contact. The room shares targeting with the palm spell. The gun clock applies 8 damage every 0.20 seconds regardless of frame rate or target changes. The rifle, SMGs and Tesla Gun keep the effort face while any automatic trigger is held. Jumping retains the trigger state and samples the lifted muzzle before each release.

Each player hand retains loaded ammunition and reserves per ballistic weapon. A shot spends one round on emission. A manual reload plants the front foot, drops the rear knee and works each weapon in sequence. The rifle support hand moves from the fore-end to the magazine and breech. The shotgun support hand uses the loading gate and pump contacts with a dedicated sound. The trigger hand stays on the grip. The controller commits ammunition transfers together when the reload completes. Movement input cancels the kneel even against a wall. Room changes and swaps keep the counts. A player reset or current-room restart restores them. [Ammunition model](guard_ammo.gd) · [Reload poses](guard_reload.gd)

The reusable craft action temporarily frees the hands while preserving the equipment slots. Each accepted action draws one of ten [workpieces](guard_workpieces.gd) at random without replacement. A fresh set excludes the previous piece on the first draw. The selection stays fixed through polishing, inspection and the final blend back to the equipped grips. The synchronized sound follows training speed and stops on interruption. [Craft pose](guard_craft.gd)

The [drinking pose](guard_drink.gd) uses the same hand and equipment transitions as crafting. `request_drink(item)` starts a one-second action from idle, walking or running with the shield down. The near fingers close around the selected [healing flask](art/props/healing-potion.svg) or [mana flask](art/props/mana-potion.svg) and the bottle tips around the moving mouth. At 0.50 s, `potion_drunk` tells the game to check the active bottle against the quick slot. If the selected type still matches and a dose is needed, the game spends one bottle to restore up to 40 HP or 30 mana. Damage or reset before the sip cancels the event. [Rig checks](../../tests/verify_drinking.gd)

The guard walks to the closer side of the Training Yard or first arena reward chest using the floor collision solver. The loot pose temporarily frees both hands and braces the near hand on the raised knee. The far hand opens the lid at 0.44 s. The chest and both hands share the selected weapon’s grip registration for a seamless handoff at 0.74 s. The shuffled reward pool contains the Greatsword, Battle Axe, Ember Rifle and Ember Shotgun. Interruptions before pickup leave the item available. Walking out of reach closes and refills a claimed training chest. A claimed arena chest stays empty until restart. [Kneeling pose](guard_loot.gd) · [Shared chest](../../game/loot_chest.gd)

| Rig method | Purpose |
| --- | --- |
| `register_hand_pose(side, id, palm, fingers = {}, thumb = {}, thumb_order = &"")` | Register an open, neutral or alternate hand style. Supply aligned palm and fingers for a style that carries an item. A separate thumb also requires an explicit `thumb_order`. |
| `register_held_item(id, texture, grip, tip, reference_scale, profile, hit_from, hit_to)` | Register an item for either hand. Optional combat arguments choose `sword`, `short`, `heavy` or `none` and locate the contact segment in texture pixels. |
| `equip_hand(side, item_id, grip_style)` | Equip either hand with a registered item and selected grip style. An empty item ID restores that hand's selected unarmed style. |
| `set_hand_pose(side, style)` | Choose a hand's unarmed style. |
| `set_grip_depth(side, depth)` | Move the entire grip group, including its separate thumb, to a different drawing depth. |

A grip style with a separate thumb uses `behind_item` or `in_front_of_item` to set the thumb's depth. A grip check can select styles independently with `near_grip_style` and `far_grip_style`. `equip_hand` can select a style at the active pose's current wrist transform. The live motion controller uses the same arm chains while the loadout resolves the styles for one or both hands. [Rig implementation](ember_guard.gd) · [Grip poses](guard_grip_poses.gd)

## Two-handed weapons and close actions

The Greatsword stays in the near equipment slot and uses a single sprite mounted to the rig. The far left hand grips beside the guard at (370, 150) and the near right hand grips closer to the pommel at (179, 150). These weapon-local sockets share the blade transform. The rig fits the hilt within reach of both wrists and solves each arm from its own shoulder with a consistent elbow bend. The sword paints over every head layer. Both palms and the near thumb sit behind the handle. The far arm and palm also sit behind the torso. A torso mask lets the exposed far fingers and thumb wrap in front of the shared shaft.

Either attack button starts the same player heavy cut. The chest turns through the contact while the hilt travels out and then down towards the ribs. Both wrists follow the shared weapon transform. The swing lasts 1.08 seconds on the ground and 0.74 seconds in the air. Contact spans 50–64% of each action. The Ash Sovereign keeps its original keys and timings. [Weapon profiles and authored poses](guard_two_handed.gd)

The Battle Axe uses the Greatsword's palm spacing and animation set, including guard, movement, defensive actions, reactions and the heavy attack. Each prop registers its own contact segment relative to that grip. The player's heavy cut uses the axe bit. Alternate axe contact segments remain available for the boss's authored encounter patterns. [Shared animations and weapon registration](guard_two_handed.gd)

The configured player rolls once for a front kick when committing the third hit of a default one-handed grounded combo. The chance is 5%. The first two links must use the same loadout. S + LMB retains the normal primary attack. The kick locks the leading boot and facing from the painted entry pose. A preparation step plants the rear heel in world space before the pelvis drives forward through the room collision solver. The fitted leading sole supplies the active sweep and applies five damage with strong pushback. Taking damage can interrupt the kick. [Front kick](guard_front_kick.gd) · [Motion controller](guard_motion.gd)

## Heads and hairstyles

Adventurer, Veteran and Rogue share the same skull socket, neck pivot and helmet mount. Each hairstyle has its own scale and alignment around the shared head. Independently selectable beards and moustaches use each face and expression’s landmarks and share the hair palette. Helmet shells fit the skull mount with matching contact outlines. A closed visor hides facial hair while preserving the selection. Each head supplies neutral, effort, pain and closed-eye artwork on its registered canvas. The Workshop combines those heads with Original Ember Guard, Short Crop, Swept Back, Messy Adventurer, Mohawk, Long Hair or the bald option. Hair layers follow the head bone. Front paint draws over the scalp. Locks by the ear draw behind the head, and long rear hair also draws behind the torso. Hair colors remap a tonal palette on the hair sprites. [Head and hair catalog](guard_head_equipment.gd)

## Waist armor and legwear

The equipment catalog contains Ember Guard, Leather, Chainmail and Plate. Body Armor equips the chest and arm protection and one rigid sprite containing the belt, buckle and lower armor. The waist continues the material of each chest with quilted fabric, stitched hide, linked mail or overlapping steel. Each kit has one complete waist texture per view. The module stays anchored to the pelvis and draws over both thighs. [Waist armor catalog](guard_waist_armor.gd)

Lower Body independently equips the pelvis fabric, thighs and integrated knee-to-outsole boot modules. The profile view uses its own registered pelvis and near lower leg. The Workshop applies both selections to the guard and preview. Body Armor also fits a matching helmet, which the Helmet selector can replace or remove. The four families share the same knee, ankle, heel, toe and contact registrations. The arena uses Leather for imps, Chainmail for fiends and Plate for brutes. [Leg equipment catalog](guard_leg_equipment.gd) · [Training Yard stand](../../game/equipment_stand.gd)

## Skeleton, floor and drawing

`Root` and `Body` carry the actor and local figure respectively. The ground shadow follows the actor origin independently of the pose. The pelvis carries both independent hip chains and the torso. The torso carries the neck and arms. The skull and scarf tail each turn about their own attachment. [Ember Guard scene](EmberGuard.tscn)

The rig poses the body, head, hand targets and blade direction in actor space. It uses fixed two-link lengths for each fitting, gives the knee and elbow explicit bend directions, and caps flexion at 135° and 150° respectively. The planted near and far rails are at 0 and −2.2 game units, and the outlined outsole is brought to its rail without rescaling the boot. Heel, toe, lowest painted support point and rail remain separate diagnostic values. The floor pose uses an opaque silhouette outline to set the body down.

Paint remains in sibling order within each character. The room sorts the stand, straw target and both characters by the world Y of their ground origins. The far shoulder is behind the torso, the trousers and the complete belt module cover the hip joints, and the scarf tail is behind the collar. When the off hand attacks, its forearm, bracer and grip stack can move together to the foreground. The near shoulder cap and bracers draw above their base sprites. Grip depth follows the authored view of the hand. [Draw order and overrides](ember_guard.gd)

| Default grip | Back-to-front paint order | Depths |
| --- | --- | --- |
| Near right, dorsal view | Back palm → thumb → item → front fingers | 110–113 |
| Far left, palmar view | Back palm → item → front fingers → thumb | 82–85 |

In the near grip, the thumb root stays attached to the palm and the item occludes the thumb where it crosses the handle. In the far grip, the palmar thumb wraps across the front of the handle. A style with the thumb painted into the fingers uses the three-layer palm, item and fingers order. Move the whole stack with `set_grip_depth` to preserve each overlap as the hand passes in front of or behind the torso. Bone orientations have no effect on draw order. [Thumb layer study](../../docs/reviews/ember-guard/grips/ember-guard-thumb-order.png)

## Relaxed and Combat

The player starts in Relaxed. In Combat, a single one-handed weapon leaves the other arm free to use the same relaxed carry at rest and during movement, measured from the combat shoulder. Two-handed grips and dual wielding keep their own poses. Breathing and weight shifts offset the shoulders, elbows and head. The far shoulder, forearm, bracer, hand and held item draw behind both thighs in idle, walk, run and jump. The relaxed elbow and forearm aim past the front of the leg silhouette, exposing the hand and hilt together. The near arm carries low in the foreground. The palm, thumb, fingers and weapon have the same local mounting in both stances.

Relaxed Walk and Run share the gait leg tracks and foot contacts. Arm motion offsets the step cycle, with a stronger compact swing in Run. Falchion and dagger carriage use different amounts of swing and phase delay through the arm, so weapon motion follows the fitted wrist. During Run the near forearm lifts slightly as the far boot swings through. Manual switching blends for 180 ms. An accepted attack starts anticipation immediately and selects Combat. An accepted hit also selects Combat. Attack, hitstop and recovery phases lock manual switching. The Workshop preview runs both stances on the same rig and motion controller used in play. [Relaxed poses](guard_relaxed_poses.gd) · [Motion controller](guard_motion.gd)

## Walk and run

The walk covers two steps in 0.82 seconds at full speed, 70 game units per second. The run covers two steps in 0.52 seconds at 180 units per second, with higher boot clearance, two short flight phases and a chest that leans forward by roughly 10–15°. Authored keys drive the pelvis, upper body, scarf and distinct armed and free-hand tracks on the same `Skeleton2D`. A second equipped item tightens and separates the two hand paths. [Gait keys](guard_locomotion.gd)

Run swing curves meet the stance speed at lift-off and touchdown. The pelvis rises and falls once per step along a continuous curve. The chest keeps its forward lean, and the neck compensates for part of its rotation to steady the gaze. Arm and scarf motion and both short flight phases remain part of the stride. The moving actor advances gait phase by actual ground-plane travel. Input is normalized before the 0.58 depth projection. Pure depth motion keeps the last horizontal facing. Lateral steps lock the painted sole to the floor. Depth travel spends part of its stride along the side-profile axis to retain the foot stroke and to keep the knee within its supported reach. Foot release carries the outgoing stance offset into the swing, leaving the authored lift intact over the boundary. A blocked actor settles to guard, and the in-place review uses the same run poses with virtual travel. [Motion controller](guard_motion.gd)

The walkable area derives from the authored wall footprints, and a swept ground footprint slides at solid edges. The visible straw target and the equipment stand add their own footprints. The floor position carries sorting and knockback across the belt. Pelvis articulation and airborne height remain local to the painted rig. [Walkable area](guard_walkable_area.gd)

## Attacks and contact

Horizontal Slash, Reverse Slash, Overhead Slash and Thrust each have distinct full-body keys for anticipation, strike, follow-through and recovery. The near and far arms have separately authored keys and timings. The horizontal cuts transfer weight across planted boots in opposite directions. Overhead Slash raises the grip above the shoulder behind the head, then drives the blade down with a small lead step and a front-leg load. Thrust retracts the hand near the hip, then plants a short lead step and extends the shoulder and elbow. The layer switch preserves each hand's palm, item, fingers and thumb order. [Attack keys and profiles](guard_attack_poses.gd)

| Near-hand falchion attack | Active window | Full duration |
| --- | --- | --- |
| Horizontal Slash | 187–267 ms | 550 ms |
| Reverse Slash | 139–215 ms | 480 ms |
| Overhead Slash | 258–342 ms | 650 ms |
| Thrust | 162–233 ms | 500 ms |

The slashes retain their blade speed through contact and take more time in anticipation, follow-through and recovery. Thrust extends the blade more gradually and remains active for 71 ms. Pose sampling and the startup, active, trail, combo, chain and movement release markers use the same time remapping for both hands and in the air. [Attack timing](guard_attack_poses.gd)

An attack can play on its own or buffer one input to chain Horizontal Slash → Reverse Slash → Overhead Slash from the outgoing pose. With two compatible weapons, the default sequence uses the main hand, off hand and main hand. Explicit requests select a single equipped hand, and the default combo falls back to the sole compatible weapon. A fresh player attack adopts the movement direction held at input time. Its facing stays fixed through the active attack and buffered follow-up. Attack data defines the damage, trail, input and movement release windows. The player can keep moving during ground attacks and casts. The gait supplies foot contacts and hip translation while the upper body retains the authored attack arc. The polished cuts use a stronger weight transfer and follow-through. Thrust compresses the elbow during anticipation, then extends the shoulder, wrist and blade within the rig's fixed limb lengths. The dagger has a shorter contact segment and quicker timing than the falchion. The attacking main forearm, bracer, grip and blade stay above head paint through the entire swing. The far reserve arm draws behind the torso even when equipped. An active off-hand cut brings its forearm and grip forward when its path clears the silhouette. [Motion controller](guard_motion.gd) · [Attack keys and profiles](guard_attack_poses.gd)

The active window sweeps the selected hand's painted blade edge through world space. Each Training Yard target accepts one contact per swing. A confirmed hit requires both the swept contact and compatible floor depth. Each equipped item supplies the blade segment, available profiles, tempo, swing sound, damage scale and hitstop. The second guard uses the selected training reaction with the active weapon's impact. Swing, impact and ground contact have separate sound events. The scene also draws the authored trail, a short flash, an impact burst and a small camera shake. [Training Yard controller](../../game/training_yard.gd) · [Blade sweep](../../game/blade_sweep.gd) · [Straw target](../../game/practice_target.gd)

## Upper equipment

Leather, chainmail and plate share the torso, shoulder, elbow and wrist registration of the original kit. Selecting Body Armor in the Workshop fits its torso modules, matching trousers and a matching helmet. The Helmet and Lower Body selectors can replace or remove individual pieces where supported. Open helmets preserve visible facial hair, and the closed plate visor covers it. The selected head, hair and palette stay registered underneath the helmet visibility policy. The main-hand grip and blade stay above the helmet through windup and contact. The off-hand grip layers follow its own attack path. Both hands retain their palm, handle, finger and thumb overlap.

The session equipment stock starts with the falchion and base clothing fitted to the guard. The Ruby Staff is available from the merchant or the recipe book for two iron ingots and one ruby. The backpack starts with two healing potions. Shields must be acquired. The two built-in clothing pieces exist only while their respective slots have no replacement and never occupy backpack cells. Each weapon has its own persistent index and occupies one grid footprint. Matching hands reserve distinct indices. Each type of ammunition, material or consumable uses one stack. The merchant trades spare copies from this same collection. Workshop choices register fitted pieces, hotkeys check ownership, and chests add single copies. The modal inventory pauses room updates and uses the same rig for its equipment preview. [Inventory overlay](../../game/guard_inventory.gd) · [Backpack state](../../game/guard_backpack.gd)

## Jump and the Demon Arena

A jump in any direction starts from planted feet, extends through takeoff, staggers the boots in flight and absorbs the landing with bent knees. Standing and running jumps share the same leg keys, with more stagger and torso lean when running. The floor origin steers and collides with room boundaries while ballistic height lifts the rig above the shadow. A second jump starts from the current airborne height and pose. It resets the vertical impulse and lets movement input redirect horizontal velocity. Landing or a damage interruption ends the sequence.

Jump and attack advance independently. Either equipped hand can swing in flight, with the attack driving the upper body and the jump driving the hips and legs. Contact uses the actual blade and target transforms at their current heights as well as the floor lane. The swing keeps its attack serial and timing through landing. An interrupt clears the swing and passes the current height and velocity to the shared damage reaction.

The east passage leads from the Training Yard into the scrolling Demon Arena. The rig, current health and equipment travel between rooms. The fifth street's portal spawns a wave of 10–15 demons with four skins and staggered approaches. Clearing the wave reuses a slot for the Ash Sovereign. The Sovereign is a 600 HP armored Brute. Both axe wielders sweep blade and haft and use the same sprint and breath poses. The charge overlays a low brace, alternating strides driven by actual ground displacement, then a braking stance. At two thirds health the boss adds a low backward leap before each breath. The jump uses the shared flight, swept footprint and landing poses. From close range the boss retreats up to 200 pixels. Distant targets need only a short hop. Landing locks the target lane for a 0.30 s warning. The same projected path drives the ground marker, flame, hit check and autoplay evasion. At one third health a missed charge can lead to a single telegraphed return pass along a new heading. His death cancels any cast and breaks the portal until the room resets. After the collapse a chest flies from the portal to the floor and bounces before it can be opened. Each shattered urn, crate or barrel creates a collectible pile at its floor origin. The gold counter lasts for the play session. [Arena AI and pooling](../../game/crypt_encounter.gd) · [Brute and Sovereign abilities](../../game/brute_ability.gd) · [Charge poses](../../game/brute_charge_pose.gd)

The Sovereign commits to the phase at the start of Whirlwind. For 0.5 seconds he coils, lowers his hips and draws back the axe. At full health he spins in place for 0.70 seconds. From phase two he charges along a fixed lane during each of two spins, with a 0.24-second pivot to re-aim even after a hit. Only the two fighters can pass through each other. World collisions still limit both runs. A single rotation drives the turn, foreshortening of the shared axe and both grip sockets, the blade trail and a swept ground contact from haft to edge. Each pass can connect once. It throws the guard down unless a frontal block mitigates the full hit. Damage and lethal interruptions always apply. Stagger becomes possible again during the 1.25-second recovery. Finishing or interrupting recovery starts a seven-second cooldown. [Whirlwind poses and sweep](../../game/sovereign_whirlwind.gd)

**F** at the east exit beyond the boss continues into the next room. The run seed and room number determine the floor plan, prop positions, hazards and placed demon patrols. Later rooms use those patrols as their encounter, and clearing them opens the east exit. Nearby fights use physics-rate swept contact even as distant pursuit updates less often. Kicks, heavy cuts and strong projectile reactions transfer momentum into demons and breakable scenery. [Seeded room plan](../../game/depth_room.gd) · [Shared contact](../../game/combat_contact.gd)

Timed spike plates deal 16 HP per raised cycle. Pits deal 24 HP and recover living guards at the last safe ground position. The stage tracks that position separately from airborne height and the fall animation. **Backspace** restarts the current room using its existing plan. The west passage returns to the Training Yard. [Camera and hazards](../../game/depth_stage.gd) · [Room integration](../../game/training_yard.gd)

Player tuning applies a 1.35 multiplier to travel. Normalized gait phase still follows the measured ground distance. The 0.18 s dash cancels pending releases, ignores enemy footprints, and retains room and prop collisions. Weapon cooldowns persist through switches. Hitstop takes the longest concurrent pause. A separate firearm clock keeps firing cadence through short impacts.

A critical hit doubles the rounded damage. Only a lethal critical initiates an execution. A grounded melee finisher reserves the target for 0.45 s of animation. The contact signal at 52% consumes the target once and awards 10 health and 30 mana. The finishing pose uses the equipped weapon without producing an additional blade sweep or projectile. The controller grants immunity until recovery and clears the reservation on reset.

## Damage reactions

The same motion controller handles locomotion, attacks and damage. A `GuardDamageProfile` defines reaction intensity, hitstop, stun, horizontal impulse, drag, lift, gravity, landing, ground wait and recovery. The profile can permit attack interruption or override light recoil through its priority. An accepted interrupt clears the active blade, trail and buffered combo together. Fatal damage takes priority over any live state and leaves the guard in `dead` until reset. [Damage profile](guard_damage_profile.gd) · [Motion controller](guard_motion.gd)

| Preset | Sequence | Authored reaction timing after hitstop |
| --- | --- | --- |
| Light | Hit reaction → guard | 260 ms |
| Stagger | Stagger → guard | 430 ms |
| Ground knockback | Horizontal recoil → guard | 380 ms |
| Airborne knockback | Launch → knockdown → grounded → get up | 528 ms to floor, 170 ms settle, 180 ms down, 550 ms to rise |
| Knockdown | Launch → knockdown → grounded → get up | 569 ms to floor, 205 ms settle, 400 ms down, 670 ms to rise |
| Fatal preset | Recoil → fall → dead | About 789 ms from standing, with a shorter settle when already down |

The ground-plane impulse flows through the same room boundaries and solid footprints as control movement. The body keys use the local direction relative to facing. Vertical flight lowers and raises the painted skeleton relative to the ground projection, while the actor root and shadow follow the floor. A ground contact event fires at landing, and the floor pose aligns to the actual body outline. Get up gathers the legs and raises the chest. It loads an open support palm when one hand is available. With both hands occupied it rolls forward using both legs. The soles take over support as the pelvis lifts into a crouch, then the guard returns to standing. A pose-local open-hand style leaves the equipped items and default hand styles intact. An optional command can start the rise once grounded. [Reaction keys](guard_reaction_poses.gd) · [Motion and grounding](guard_motion.gd)

Poses choose the face expression within the current head selection. Expression changes keep the head and hair registrations fixed. [Expression registration](guard_art.gd) · [Expression review](../../docs/reviews/ember-guard/animation-pass-03/facial-expressions.png)

## Animation review

Animation Pass 06 shows heads and hairstyles, the matching waist paint, the two stances and the motion and layer audit. [Customization and motion review](../../docs/reviews/ember-guard/animation-pass-06/README.md)

Animation Pass 05 shows the run correction and foot trajectories, the belt movement, all six equipped leg kits and the real two-weapon fight. The overhead comparison shows each grip moving together from behind the crest to the front before the strike. [Locomotion and equipment review](../../docs/reviews/ember-guard/animation-pass-05/README.md)

Animation Pass 04 compares the attack and recovery timing with the previous revision in the same camera. The final poses and the full Training Yard combat cycle are available at normal and quarter speed. The game opens directly in the yard, with optional blade and skeleton overlays, effects and speed controls. [Final combat polish](../../docs/reviews/ember-guard/animation-pass-04/README.md)

The combat review includes attack comparisons, paired hand studies, the damage cycle and the actual Training Yard scenarios at normal and slow speeds. The headless reactions suite verifies interruption, reaction selection, independent impulse direction, bounds, grounding, grip and leg continuity, recovery and terminal death. The run review and motion tests remain available for gait, attack timing and loadout checks. [Combat and damage reaction review](../../docs/reviews/ember-guard/animation-pass-03/README.md) · [Reaction tests](../../tests/verify_ember_guard_reactions.gd) · [Run review](../../docs/reviews/ember-guard/animation-pass-02/README.md) · [Motion tests](../../tests/verify_ember_guard_motion.gd)

## Static review

The review scene shows the three fittings, the knee study and ten diagnostic poses with art, flat silhouettes, skeleton, pivots, contacts and color-coded layers. The static range covers both heel contacts, the passing leg, sword raise, windup, forward reach, lean back, airborne tuck and a pose on the back. The Training Yard displays the Compact one-handed guard. The leg checks validate the actual mesh triangles, knee and ankle registration, and heel, toe and outsole projection across static poses, gait and thrust. [Ember Guard review scene](review/EmberGuardReview.tscn) · [Lower-leg checks](../../tests/ember_guard_lower_leg_checks.gd)

The live grip checks include a falchion and a dagger in each hand and representative two-hand and empty-hand poses. The archived grip review shows the original thumb placement, wrist alignment and layer composition. The test suite checks separate grip markers, item swaps, overlay alignment and draw order. [Grip review](../../docs/reviews/ember-guard/grips/README.md) · [Grip tests](../../tests/ember_guard_grip_checks.gd)
