# Ember Guard anatomical polish

The approved Ember Guard art and Balanced Guard pose define this pass. The face, hair, weapon and original boot textures still use the approved source files. The movement reference informs the compact stance, forward gaze and relationship between the leading hand and the supporting fist. The archived first-phase render comes directly from the native scene at `bd272af`.

## Proportions and stance

The original measures 73.35 game units from the waist to the near floor rail. All comparisons use the same room or review camera, scale, light and floor projection. The blade and boots keep their calibrated dimensions. Variant C uses a side-view near boot with the same projected width and ankle-to-sole depth, and a slightly foreshortened cuff.

| Variant | Waist to floor | Adjustment |
| --- | ---: | --- |
| A · Conservative | 75.19 | Original leg link lengths. Straightening the rear knee brings the waist slightly higher. |
| B · Compact | 69.68 | Five percent shorter than the original. Both boots remain readable, the knees bend about 20° and 28°, and the chest maintains its slight forward lean. |
| C · Closer to profile | 66.01 | Ten percent shorter than the original. Redrawn chest, pelvis, belt and near boot show a more side-turned orientation. The head keeps its original proportions. |

B is the proposed default. The knee study compares 10°, 20° and 30° in the same stance. The final standing knees are kept between those ends of the study. The new trousers use broad folds, softer inner overlaps and aligned taper into the two original boots. The shorter pelvis overlaps the top of the thigh, and the low belt covers the jacket seam. The head socket is 1.35 units closer to the collar and the scarf remains just under the jaw.

## Module registration

A module defines its proximal pivot, distal point, reference scale and default texture axis in source pixels. The chest and pelvis define structural sockets. The two boot registrations also include their heel and toe landmarks and sampled outsole contour. A compatible texture can be swapped at the same registration. Compare variations against the same palm, shoulder or heel pivot before fitting them to the rig.

The head, neck scarf, chest and pelvis are separate. Both arms and legs keep independent upper and lower segments, hands and boots. The belt, scarf tail, near pauldron and bracers are detachable layers. The scarf tail owns a separate bone for small rotations. Blade art sits between the palm and finger overlay. Helmet, front and back sockets accept textures registered with a pivot and scale. Alternate hand poses can use the current hand registration, with the finger overlay matched to the chosen grip.

[Center modules](../../../actors/ember_guard/art/center/parts.json) · [Side-view modules](../../../actors/ember_guard/art/center/side/parts.json) · [Arms and grip](../../../actors/ember_guard/art/arms/parts.json) · [Boot and leg contacts](../../../actors/ember_guard/art/legs/parts.json)

## Skeleton, floor and drawing

`Root` and `Body` carry the actor and local figure respectively. The ground shadow follows the actor origin independently of the pose. The pelvis carries both independent hip chains and the torso. The torso carries the neck and arms. The skull and scarf tail each turn about their own attachment. The near hand's `WeaponSocket/GripPoint` holds the falchion with the grip axis at −81.8° relative to the wrist-to-palm line. The weapon pose follows the hand, with no independent grip compensation. [Ember Guard scene](../../../actors/ember_guard/EmberGuard.tscn)

The static studies author the body, head, hand targets and blade direction in actor space. The rig uses fixed two-link lengths for each fitting, gives the knee and elbow explicit bend directions, and caps flexion at 135° and 150° respectively. The planted near and far rails are at 0 and −2.2 game units, and the outlined outsole is brought to its rail without rescaling the boot. Heel, toe, lowest painted support point and rail remain separate diagnostic values. The floor pose uses an opaque silhouette outline to set the body down. The skeleton can drive the paint through FK while a later motion pass locks the foot targets during the support phases.

Paint remains in sibling order at one room canvas depth. The far shoulder is behind the torso, the hips cover the tops of the thighs, the belt passes above the jacket hem, and the scarf tail is behind the collar. The far forearm can come forward independently. The near shoulder cap and bracers draw above their base sprites, and the fingertips draw above the blade's handle. Each diagnostic can set an explicit ordered override on any part. Bone orientations have no effect on draw order.

## Static review

The review scene shows the three fittings, the knee study and ten diagnostic poses with art, flat silhouettes, skeleton, pivots, contacts and color-coded layers. The static range covers both heel contacts, the passing leg, sword raise, windup, forward reach, lean back, airborne tuck and a pose on the back. The recommended Compact fitting is the static display in the Training Yard. [Ember Guard review scene](../../../actors/ember_guard/review/EmberGuardReview.tscn)

A forthcoming motion pass should check continuity between diagnostics, lock the visible heel or toe during support and verify alternative grips against different weapon handles. The renderer also needs the chosen fitting to be confirmed before building production clips.
