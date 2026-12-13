# Ember Guard customization and motion review

Rattlehelm now has Relaxed and Combat stances, a Workshop for mixing heads, hair, clothing and both hands, and two current weapons. The review uses the live Godot rig. The reference captures use commit `6aa07723` and matching camera, equipment and pose inputs. [Play on GitHub Pages](https://tinilit.github.io/Rattlehelm/)

## Stances and run

The guard starts in Relaxed in the Training Yard. Walk and Run share the same leg timing in both stances. Relaxed gives the arms their own lower stance and movement profile, with different reaches and blade angles for each equipment arrangement. The manual stance transition takes 180 ms. An accepted attack starts anticipation immediately and brings the guard into Combat.

| Capture | What to inspect |
| --- | --- |
| [Combat and Relaxed loadouts](stance-loadouts.png) | All nine combinations of an empty hand, falchion or dagger, plus the original Combat reference |
| [Stances and transitions](stance-transition.mp4) | Relaxed Idle, Walk and Run, the two manual transitions and an attack from Relaxed |
| [Stances at quarter speed](stance-transition-slow.mp4) | Wrist motion and recovery during the same sequence |
| [Run before and after](run-before-after.mp4) | Actual Run toward the camera, with camera tracking and red and blue diagnostic legs |
| [Run at quarter speed](run-before-after-slow.mp4) | Every fitted frame from the 120 Hz capture shown at 30 fps |
| [Five late-swing frames](run-depth-contacts.png) | Matched diagnostic poses and per-frame far-knee travel around the earlier snap |
| [Sixteen lateral Run phases](run-contact-sheet.png) | Both support legs, both flight intervals and the fitted skeleton |
| [Knee, heel and toe trajectories](run-trajectories.png) | The lateral gait and its sole contacts at matched phases |

Running toward the camera compressed the projected hip-to-ankle distance enough to reverse the far knee's fit late in swing. The projection now reduces swing lift and boot pitch together as the run turns toward the camera. In the matched 120 Hz capture, the largest far-knee step fell from 36.56 to 4.46 model units, and the largest far-ankle step fell from 26.74 to 3.09. Both runs travelled 206.65 depth units with the same planted sample counts. [Motion controller](../../../../actors/ember_guard/guard_motion.gd) · [Relaxed poses](../../../../actors/ember_guard/guard_relaxed_poses.gd)

## Heads, hair and complete clothing

The lower-body images document the wardrobe from this pass. See the [current equipment catalog](../../../../README.md#controls).

Adventurer, Veteran and Rogue register to the shared skull and neck pivot. Each head has Neutral, Effort, Pain and Closed Eyes artwork with aligned ears, skull and hair attachment points. Hairstyles attach to the same head transform, with rear and front paint where the hairstyle needs both. Hair palettes preserve painted creases and highlights. [Head and hairstyle registration](../../../../actors/ember_guard/guard_head_equipment.gd)

| Capture | What to inspect |
| --- | --- |
| [Heads and hairstyles](heads-and-hairstyles.png) | All 21 combinations, with the three bald heads in the first column |
| [Expressions](expressions.png) | Four expressions on all three heads with the same Long Hair attachment |
| [Hair colors](hair-colors.png) | Seven palettes on one head and hairstyle |
| [Lower-body fit before and after](lower-body-comparison.png) | Waist, thighs and integrated boots in guard and Run, across the six sets recorded at the time |
| [Lower-body fit through movement](lower-body-motion.png) | Walk, wide stance, thrust, knockdown, get-up and the waist under the removable belt |
| [Workshop](workshop.png) | The current head, hairstyle and lower-body kit applied live alongside the weapon slots |
| [Workshop off-hand preview](workshop-offhand.png) | The selected appearance during the dagger's attack in the preview pane |

Each lower-body set changes five registered modules together. Its waist cloth covers the hip joints and continues into its own two thighs and two integrated lower legs. The belt stays in its own visual slot over the waistband. The recorded sets share the same lower-body skeleton and contacts. [Lower-body equipment registration](../../../../actors/ember_guard/guard_leg_equipment.gd) · [Workshop controls](../../../../README.md)

## Weapon grips and layer audit

The current catalog contains the falchion and dagger. Either may equip in either hand with its own blade segment, grip and attack reach. The near and far hands retain their anatomical identity under the camera reflection. Each visible grip carries its corresponding palm, thumb, hilt and finger layers through a change in body depth. [Weapon grip registration](../../../../actors/ember_guard/guard_grip_art.gd) · [Attack poses](../../../../actors/ember_guard/guard_attack_poses.gd)

| Capture | What to inspect |
| --- | --- |
| [Falchion, dagger and mixed chains](weapon-attacks.mp4) | Ten single-weapon clips and both mixed equipment arrangements, with near → far → near chains |
| [Combat at quarter speed](weapon-attacks-slow.mp4) | Windup, active swing, follow-through and grip orientation |
| [Overhead before and after](overhead-grip-comparison.png) | Both hands, both weapons and both facings at matched phase times, including the foreground crossing |
| [Grip close-ups](grip-closeups.png) | The active wrist, thumb and curled fingers in Horizontal, Reverse, Overhead and Thrust |
| [Mixed combos before and after](dual-wield-comparison.png) | Three matched phases per chain, with both weapon arrangements and facings |

The native audit samples nine intermediate phases per attack for each hand, item and facing. Overhead preserves the rear windup and brings the forearm and its full grip stack in front at the crossing. In the mixed chains, the reserve arm makes room for the striking blade without losing its own grip. Both recorded chains produced Horizontal, Reverse and Overhead in near → far → near order. The comparisons match normalized phase so each weapon keeps its authored tempo.

## Capture notes

Hair follows the registered head transform as layered 2D artwork. Workshop selections live in the current Training Yard session. The short videos use a fixed 30 fps presentation, with the quarter-speed combat and stance clips repeating source frames. The slow depth Run instead shows each original 120 Hz pose once.

In the isolated baseline checkout and in the current checkout, run the capture scripts with a graphical Godot display. Copy the two capture scripts into the isolated baseline checkout while leaving its game assets and code at `6aa07723`.

```sh
# Baseline checkout
godot --path . --audio-driver Dummy --script res://tests/review/capture_customization_review.gd -- baseline /tmp/rattlehelm-pass06-before
godot --path . --audio-driver Dummy --script res://tests/review/capture_pelvis_review.gd -- before /tmp/rattlehelm-pass06-waist

# Current checkout
godot --path . --audio-driver Dummy --script res://tests/review/capture_customization_review.gd -- current /tmp/rattlehelm-pass06-after
godot --path . --audio-driver Dummy --script res://tests/review/capture_pelvis_review.gd -- after /tmp/rattlehelm-pass06-waist
python3 tests/review/render_customization_review.py /tmp/rattlehelm-pass06-before /tmp/rattlehelm-pass06-after /tmp/rattlehelm-pass06-waist docs/reviews/ember-guard/animation-pass-06
```

The compositor uses Pillow, NumPy, Matplotlib and FFmpeg.
