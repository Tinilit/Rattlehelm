# Ember Guard static design

## Reference study

The supplied movement sheet shows compact fighters with prominent heads, strong forearms and short, wide foot support. During the approach the weapon stays close to the chest and the silhouette settles before the hit reaction. The recovery and fall are held long enough to read. The first static study uses the proportions, compact guard and weight cues from that sheet. The character, clothing, blade and poses are original.

The working art direction is a fortress guard with a warm rust scarf, slate-blue quilting, one brass shoulder cap, charcoal trousers and a short clipped-point falchion. The pale hair streak, asymmetrical shoulder and fabric palette keep the character legible against the Training Yard. A separate Rattlehelm character image was not included with the new brief, so this study uses the original Ember Guard concept as the color and costume reference.

## Proportions and registration

| Region | Scale in the game view | Reason |
| --- | --- | --- |
| Head | 57 px tall in an approximately 165 px figure | The hair, brow and nose still read at game scale. |
| Neck | 5 px between collar and skull base | The scarf takes the overlap and hides the short joint. |
| Chest | 39 px from waist to collar | A compact jacket leaves room between the elbow and torso. |
| Pelvis | 10 px to the waist, separate hip sockets | The belt covers the jacket hem and the visible trousers cover the tops of both legs. |
| Arms | 23 px upper, 22 px forearm, 8 px wrist to grip | The art around the bracers and hands stays broad without changing link length between poses. |
| Legs | 26 px thigh and 25 px shin | The short broad legs can bend with both boots grounded. |
| Boots | Approx. 12 px ankle to sole | There is a separate opaque outsole for each boot and a clear difference in perspective. |
| Falchion | 61.25 px grip to tip | The clipped blade stays legible while leaving space around the face. |

The 18 painted modules include head, scarf, torso, pelvis, separate paired upper arms, forearms, hands, thighs, shins and boots, the falchion and an overlay for the near fingers. Each module defines a pixel-space pivot and facing axis. The pelvis and jacket also supply hip, shoulder and collar sockets. The two boots record outsole contours so the floor check uses the visible leather. Near and far modules have independently drawn shapes. [Center registration](art/center/parts.json) · [Arm and weapon registration](art/arms/parts.json) · [Leg registration](art/legs/parts.json)

## Skeleton and rendering

`Root` and `Body` carry the figure and eventual locomotion. `Pelvis` carries both leg chains and the torso. `Torso` carries the neck, head and independent arm chains. The near hand carries the weapon socket. Front and back torso sockets reserve stable positions for equipment. The scene stores the Balanced guard as its native Bone2D rest pose.

For each static stance, two-bone solves seat the limbs against the authored wrist and boot targets. With the camera's shallow depth offset, the far sole touches its own floor point 2.2 px behind the near sole. The wrist-to-grip transform is fixed across all five falchion poses and matches the painted angle of the handle in the glove. Remote transforms keep each sprite attached to its bone without changing the order of the painted siblings.

The far arm starts behind both legs and the torso. The visible belt and hips cover the lower jacket hem and the tops of the thighs. The collar and head sit above the torso. The near arm draws in front. The falchion sits above the palm and below the near fingers. Compact high guard raises the far forearm and fist in front of the body while the far upper arm stays under the jacket. The overall character uses one canvas depth for sorting against the room. [Native rig](EmberGuard.tscn)

## Static comparison

| Pose | Main difference | Readability |
| --- | --- | --- |
| 01 Balanced guard | Offset boots, level gaze and a diagonal blade | Best base. Both boots, the fist and the blade are visible with breathing room. |
| 02 Wide low guard | Lower pelvis, wider footprint and a lowered blade | A compressed torso over a broad base. Raising the free fist keeps it clear of the blade. |
| 03 Forward pressure | The chest advances over the front of the stance | An assertive option with less room between the face and the sword. |
| 04 Rear-weighted guard | Pelvis shifts back and the defender keeps the sword close | A readable defensive alternate with weight behind the hands. |
| 05 Compact high guard | Narrower feet and a lifted blade | The tall silhouette is clear. The rear forearm comes forward to keep the outer arm readable. |

## Review and approval

Run the review scene to select any of the five stances. It shows the figure at game scale and at 2×, with silhouette, skeleton, pivots and draw order modes. It can capture still comparison boards and show the modular parts. The floor and support marks stay available beside the diagnostics, and the grip view shows the contact between the socket and the palm. [Static review scene](review/EmberGuardReview.tscn)

The first motion pass needs a new check of elbow and knee overlaps at the extremes of each approved clip, real foot locking through a stride, and the fit against any weapon with a larger handle. The static review ends with approval of the base stance before any animation work.
