# Ember Guard design

The anatomical polish starts from the approved Ember Guard art and Balanced Guard pose. The movement reference informs the compact stance, forward gaze and relationship between the weapon hand and the free hand. The lower-leg repaint follows the approved Compact proportions, cloth folds and heavy leather boot shape. The archived first-phase render comes directly from the native scene at `bd272af`.

## Proportions and stance

The original measures 73.35 game units from the waist to the near floor rail. All comparisons use the same room or review camera, scale, light and floor projection. Variant C uses a separately painted side-view near lower leg with a foreshortened cuff and comparable sole proportions.

| Variant | Waist to floor | Adjustment |
| --- | ---: | --- |
| A · Conservative | 75.19 | Original leg link lengths. Straightening the rear knee brings the waist slightly higher. |
| B · Compact | 69.68 | Five percent shorter than the original. Both boots remain readable, the knees bend about 20° and 28°, and the chest maintains its slight forward lean. |
| C · Closer to profile | 66.01 | Ten percent shorter than the original. Redrawn chest, pelvis, belt and near lower leg show a more side-turned orientation. The head keeps its original proportions. |

B · Compact is the default fitting. The knee study compares 10°, 20° and 30° in the same stance. The final standing knees are kept between those ends of the study. The lower trousers use broad folds that taper into the integrated cuffs. The shorter pelvis overlaps the top of the thigh, and the low belt covers the jacket seam. The head socket is 1.35 units closer to the collar and the scarf remains just under the jaw.

The default Compact guard holds the falchion in the near right hand, with a bent elbow and the blade rising clear of the face. The empty far left hand keeps a higher closed guard, with room between the fist and blade. The seven grip checks reuse the Compact lower body and vary the hand targets and equipment. [Grip poses](../../../actors/ember_guard/guard_grip_poses.gd)

## Module registration

A module defines its proximal pivot, distal point, reference scale and default texture axis in source pixels. The chest and pelvis define structural sockets. A compatible texture can be swapped at the same registration. Compare variations against the same palm, shoulder or sole landmark before fitting them to the rig.

The head, neck scarf, chest and pelvis are separate. Each arm has upper arm, forearm and hand paint, and each leg has thigh and integrated lower-leg paint. The belt, scarf tail, near pauldron and bracers are detachable layers. The scarf tail owns a separate bone for small rotations. Helmet, front and back sockets accept textures registered with a pivot and scale.

[Center modules](../../../actors/ember_guard/art/center/parts.json) · [Side-view modules](../../../actors/ember_guard/art/center/side/parts.json) · [Arms and falchion](../../../actors/ember_guard/art/arms/parts.json) · [Leg paint and contact registration](../../../actors/ember_guard/art/legs/parts.json)

## Integrated lower legs

The `near_lower_leg` and `far_lower_leg` paint slots each draw one `Polygon2D` with its own knee-to-outsole texture. The painted taper, cuff, ankle, instep and sole share a mesh. The thigh meets the upper edge at the knee. The rig uses the Shin and Foot bones as knee and ankle references, fits the calf to them and eases the deformation toward the rigid sole. The near profile texture for Variant C uses the same slot and has its own source landmarks. [Art registration](../../../actors/ember_guard/art/legs/parts.json) · [Lower-leg mesh](../../../actors/ember_guard/guard_lower_leg.gd)

Each registration carries the knee pivot (`pivot_px`), ankle (`end_px`), heel, toe, sole reference and sampled outsole in source pixels. The scale is `units_per_px`, and the floor pose uses `contact_outline_px` to sample the outer silhouette. The ankle solver places the lowest painted part of a planted sole on its floor rail. Diagnostics project heel, toe and the lowest support point through the same triangles as the paint. The gait controller holds each planted sole in world space and releases it at liftoff. A planted pose can rock up to 18° in either direction, while the travelling gaits use flat contact and articulate the boot during swing. [Rig and contact solver](../../../actors/ember_guard/ember_guard.gd) · [Gait controller](../../../actors/ember_guard/guard_motion.gd)

Future boot designs can use a complete replacement lower-leg texture from knee to outsole. A compatible paint can reuse the mesh registration. A different profile or an extreme pose can supply matching source landmarks and a complete integrated redraw when the regular deformation needs additional clearance. [Integrated lower legs review](integrated-lower-legs/README.md)

## Handedness and grip registration

In the authored right-facing view, the camera-near arm grows from the brass-pauldron shoulder on screen left and carries the anatomical right hand. The camera-far arm grows from the receding shoulder on screen right and carries the anatomical left hand. The right glove shows the back of the hand in three-quarter view, with the thumb toward the upper far edge. The left glove shows the palm in three-quarter view, with the thumb toward the upper near edge. Each uses independently drawn hand art. [Hand registration](../../../actors/ember_guard/art/hands/parts.json)

Each hand bone has a `WeaponSocket/GripPoint` eight game units from its wrist along the wrist-to-palm axis. The grip axis is −81.8° relative to that line for the included hand styles. Each hand registration specifies the texture, wrist pivot, distal grip point, palm center, anatomical side, thumb side, grip axis and reference scale. The palm, front fingers and separate thumb share the canvas and anatomical registration and follow the hand bone. The held item follows its own hand's `GripPoint`. An optional `thumb_tip_px` landmark supports checking the painted tip. [Rig scene](../../../actors/ember_guard/EmberGuard.tscn) · [Runtime grip registrations](../../../actors/ember_guard/guard_grip_art.gd)

Both hands include a `closed` fist, a relaxed `support` hand and a `weapon_grip` with separate fingers and thumb sprites. A separate thumb displays only while the hand holds an item. A grip style may also include the thumb in its fingers art. Either hand can hold any registered item. An item's grip, reference axis, scale, combat profile and contact segment describe how it attaches and strikes. [Falchion registration](../../../actors/ember_guard/guard_art.gd) · [Dagger, axe and torch registrations](../../../actors/ember_guard/guard_grip_art.gd)

| Rig method | Purpose |
| --- | --- |
| `register_hand_pose(side, id, palm, fingers = {}, thumb = {}, thumb_order = &"")` | Register an open, neutral or alternate hand style. Supply aligned palm and fingers for a style that carries an item. A separate thumb also requires an explicit `thumb_order`. |
| `register_held_item(id, texture, grip, tip, reference_scale, profile, hit_from, hit_to)` | Register an item for either hand. Optional combat arguments choose `sword`, `short`, `heavy` or `none` and locate the contact segment in texture pixels. |
| `equip_hand(side, item_id, grip_style)` | Equip either hand with a registered item and selected grip style. An empty item ID restores that hand's selected unarmed style. |
| `set_hand_pose(side, style)` | Choose a hand's unarmed style. |
| `set_grip_depth(side, depth)` | Move the entire grip group, including its separate thumb, to a different drawing depth. |

A grip style with a separate thumb uses `behind_item` or `in_front_of_item` to set the thumb's depth. A grip check can select styles independently with `near_grip_style` and `far_grip_style`. `equip_hand` can select a style at the active pose's current wrist transform. The live motion controller uses the same arm chains while the loadout resolves the styles for one or both hands. [Rig implementation](../../../actors/ember_guard/ember_guard.gd) · [Grip poses](../../../actors/ember_guard/guard_grip_poses.gd)

## Skeleton, floor and drawing

`Root` and `Body` carry the actor and local figure respectively. The ground shadow follows the actor origin independently of the pose. The pelvis carries both independent hip chains and the torso. The torso carries the neck and arms. The skull and scarf tail each turn about their own attachment. [Ember Guard scene](../../../actors/ember_guard/EmberGuard.tscn)

The rig poses the body, head, hand targets and blade direction in actor space. It uses fixed two-link lengths for each fitting, gives the knee and elbow explicit bend directions, and caps flexion at 135° and 150° respectively. The planted near and far rails are at 0 and −2.2 game units, and the outlined outsole is brought to its rail without rescaling the boot. Heel, toe, lowest painted support point and rail remain separate diagnostic values. The floor pose uses an opaque silhouette outline to set the body down.

Paint remains in sibling order at one room canvas depth. The far shoulder is behind the torso, the hips cover the tops of the thighs, the belt passes above the jacket hem, and the scarf tail is behind the collar. The far forearm can come forward independently. The near shoulder cap and bracers draw above their base sprites. Grip depth follows the authored view of the hand. [Draw order and overrides](../../../actors/ember_guard/ember_guard.gd)

| Default grip | Back-to-front paint order | Depths |
| --- | --- | --- |
| Near right, dorsal view | Back palm → thumb → item → front fingers | 110–113 |
| Far left, palmar view | Back palm → item → front fingers → thumb | 82–85 |

In the near grip, the thumb root stays attached to the palm and the item occludes the thumb where it crosses the handle. In the far grip, the palmar thumb wraps across the front of the handle. A style with the thumb painted into the fingers uses the three-layer palm, item and fingers order. Move the whole stack with `set_grip_depth` to preserve each overlap as the hand passes in front of or behind the torso. Bone orientations have no effect on draw order. [Thumb layer study](grips/ember-guard-thumb-order.png)

## Walk and run

The walk covers two steps in 0.82 seconds at full speed, 70 game units per second. The run covers two steps in 0.52 seconds at 180 units per second, with higher boot clearance, two short flight phases and a chest that leans forward by roughly 10–15°. Authored keys drive the pelvis, upper body, scarf and distinct armed and free-hand tracks on the same `Skeleton2D`. A second equipped item tightens and separates the two hand paths. [Gait keys](../../../actors/ember_guard/guard_locomotion.gd)

The moving actor advances gait phase by the distance it actually travels within the room bounds. The controller anchors planted soles in world space and releases each anchor at liftoff. A blocked actor settles to guard, and checked floor contacts use the live painted sole. Movement transitions blend from the current pose. The in-place review uses the same run poses with virtual travel. [Motion controller](../../../actors/ember_guard/guard_motion.gd)

## Attacks and contact

Horizontal Slash, Reverse Slash, Overhead Slash and Thrust each have distinct full-body keys for anticipation, strike, follow-through and recovery. The near and far arms have separately authored keys and timings. The attack poses plant both feet while the pelvis and torso transfer weight. Overhead Slash draws the grip behind the head during windup and brings it forward for the strike. The layer switch preserves each hand's palm, item, fingers and thumb order. [Attack keys and profiles](../../../actors/ember_guard/guard_attack_poses.gd)

| Near-hand falchion attack | Active window | Full duration |
| --- | --- | --- |
| Horizontal Slash | 146–226 ms | 460 ms |
| Reverse Slash | 106–182 ms | 400 ms |
| Overhead Slash | 203–287 ms | 540 ms |
| Thrust | 104–163 ms | 350 ms |

An attack can play on its own or buffer one input to chain Horizontal Slash → Reverse Slash → Overhead Slash from the outgoing pose. Two weapons alternate hands by default. A targeted request can select the hand independently. Attack data defines the damage, trail, input and movement release windows. The controller resumes held movement at release, after the active window. The dagger has a shorter contact segment and quicker attack timing. The axe uses a heavier arc and its painted edge, with Thrust reserved for suitable blades. The torch shares the grip system as a prop. [Motion controller](../../../actors/ember_guard/guard_motion.gd) · [Attack keys and profiles](../../../actors/ember_guard/guard_attack_poses.gd)

The active window sweeps the selected hand's painted blade or axe edge through world space. The Training Yard practice target accepts one contact per swing and applies 45 ms of hitstop on confirmation. Swing and impact sounds are separate events. The live scene draws a short trail in the authored window and uses a small impact burst and camera shake on contact. [Training Yard controller](../../../game/training_yard.gd) · [Practice target](../../../game/practice_target.gd)

## Animation review

The motion review includes run previews, all four attacks, both hand paths, dual-wield alternation, the three-hit chain and the run-to-attack transition. Attack contact sheets show the skeleton, enlarged grip, blade path and active window. The headless motion checks use the same controller and verify world-space support, bilateral grips, timing, combat contact and loadouts. [Animation review](animation-pass-02/README.md) · [Motion tests](../../../tests/verify_ember_guard_motion.gd)

## Static review

The review scene shows the three fittings, the knee study and ten diagnostic poses with art, flat silhouettes, skeleton, pivots, contacts and color-coded layers. The static range covers both heel contacts, the passing leg, sword raise, windup, forward reach, lean back, airborne tuck and a pose on the back. The Training Yard displays the Compact one-handed guard. The leg checks validate the actual mesh triangles, knee and ankle registration, and heel, toe and outsole projection across static poses, gait and thrust. [Ember Guard review scene](../../../actors/ember_guard/review/EmberGuardReview.tscn) · [Lower-leg checks](../../../tests/ember_guard_lower_leg_checks.gd)

The seven grip checks show a falchion in each hand, a torch in each hand, dual falchions, an empty support hand and a closed-fist guard. The close-ups show thumb placement, wrist alignment and the grip layers. The test suite checks separate grip markers, item swaps, overlay alignment and draw order. [Grip review](grips/README.md) · [Grip tests](../../../tests/ember_guard_grip_checks.gd)
