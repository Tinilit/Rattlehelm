# Ember Guard visual review

The gameplay pass covers eight-way locomotion, jump, attack depth, new equipment and the first complete encounter. [Gameplay Pass 07](gameplay-pass-07/README.md)

## Customization and relaxed stance

The Relaxed motion review compares far-hand readability, weighted arm movement, and stance transitions across Idle, Walk and Run. [Relaxed motion polish](relaxed-motion-polish/README.md)

The Relaxed grip revision shows the new lowered arm positions and the shared Combat grip at gameplay scale and close up. [Relaxed grip and arm position](relaxed-grip-correction/README.md)

Animation Pass 06 records the Workshop customization, all head and hair pairings, the complete clothing sets, Relaxed and Combat motion, and the Falchion and Dagger grip audit. [Customization and motion](animation-pass-06/README.md)

## Locomotion, equipment and dual wield

Animation Pass 05 records the revised run and belt-scrolling movement, the equipment stand, the six leg kits and alternating weapons during live attacks. [Run, equipment and combat review](animation-pass-05/README.md)

## Final combat polish and playable build

Animation Pass 04 compares the four attacks and get-up animation with Animation Pass 03. It also covers the final death pose, the full damage and recovery cycle, and the playable Training Yard with keyboard and gamepad controls. [Final combat polish](animation-pass-04/README.md)

## Combat and damage reactions

Animation Pass 03 introduced the shared damage cycle and compared the first revised attacks. It includes light hits, stagger, knockback, knockdown, getting up and death in the live Training Yard. [Combat and damage reaction review](animation-pass-03/README.md)

## Integrated lower legs

The near and far lower legs use continuous paint from the knee to the outsole. The new review compares the same poses before and after and includes 4× details, skeleton and ground contacts in motion, and the Training Yard view. [Integrated lower legs review](integrated-lower-legs/README.md)

## Run and combat

The earlier run and combat pass covers the run in place and in the Training Yard, four attacks, a three-hit chain, near and far hand strikes, alternating dual wield and the return to movement after an attack. The contact sheets show the skeleton, grip and active weapon path. [Run and combat previews](animation-pass-02/README.md)

## Grip and starting stance

The archived grip review uses B · Compact with the falchion held in the near right hand and the far left hand raised in a closed guard. It shows the original stance and silhouette, and zoomed wrist and thumb details. [Grip review](grips/README.md) · [Design specification](DESIGN.md)

The thumb layer study shows the near right thumb passing behind the handle and the far left thumb wrapping over it. [Thumb layer study](grips/ember-guard-thumb-order.png)

![Compact one-handed guard at game scale and enlarged, with its silhouette](grips/ember-guard-one-hand-stance.png)

## Anatomical polish

The prior static review compares the original Balanced Guard against A · Conservative, B · Compact and C · Closer to profile at the same scale. The original comes from the first-phase scene at `bd272af`. The polished rig is from `cabc771`.

![Original Balanced Guard and variants A, B and C on light and dark backgrounds, with silhouettes](ember-guard-polish-comparison.png)

| Material | Contents |
| --- | --- |
| [Variant comparison](ember-guard-polish-comparison.png) | Original and A/B/C on light and dark backgrounds, with flat silhouettes |
| [Joint and grip close-ups](ember-guard-polish-joints.png) | Neck, shoulders, wrist, waist, knees and boot overlaps at 3.5× |
| [Skeleton, pivots and layers](ember-guard-polish-rig.png) | Bone placement, equipment sockets, ground contacts and color-coded draw order |
| [Diagnostic poses](ember-guard-diagnostic-poses.png) | Ten static poses for B · Compact, from guard through foot contact, weapon reach, air and fall |
| [Knee bend study](ember-guard-knee-study.png) | Standing knee bends at 10°, 20° and 30° |
| [Training Yard](ember-guard-training-yard.png) | B · Compact in the game scene at 1280×720 |

## First-phase baseline

The four images below record the earlier static review, before the anatomical polish and equipment-layer changes.

- [Five original stances](baseline/ember-guard-stances.png)
- [Original silhouette, skeleton, pivots and draw order](baseline/ember-guard-diagnostics.png)
- [Original module sheet](baseline/ember-guard-modules.png)
- [Original Balanced Guard in the Training Yard](baseline/ember-guard-in-game.png)
