# Ember Guard locomotion and equipment review

The comparison pairs the native rig at `e72f0c7` with the updated Training Yard. Both use the same camera, forward input, floor and 30 fps playback. The run uses a 0.52-second cycle at 180 game units per second.

## Run

| Preview | What to inspect |
| --- | --- |
| [Before and after](run-before-after.mp4) | Several consecutive run cycles with actual travel |
| [Before and after at quarter speed](run-before-after-slow.mp4) | Touchdown, liftoff, knee direction and pelvis easing |
| [Run transitions](run-transitions.mp4) | Idle → Run → Walk → Run → Idle |
| [Sixteen phases](run-contact-sheet.png) | Matched artwork and skeleton at 6.25% intervals, with contact markers |
| [Knee and foot trajectories](run-trajectories.png) | Fitted knee, ankle and lowest outsole samples, planted intervals and pelvis height against cycle phase |

The earlier run changed ankle velocity abruptly around contact and steepened the pelvis motion after flight. The updated run uses continuous periodic curves and matching swing and support velocities at their boundaries. Across 624 native pose samples, peak pelvis speed fell from 310.0 to 176.8 units per second. Near and far knee speed peaks fell from 559.6 and 594.1 to 416.1 and 356.0 units per second. Both videos show roughly 352 units of actual travel over nearly four cycles. [Run pose and interpolation code](../../../../actors/ember_guard/guard_locomotion.gd)

## Equipment

These captures document the wardrobe from this animation pass. The current Workshop uses the four families in the [equipment catalog](../../../../README.md#controls).

| Preview | What to inspect |
| --- | --- |
| [Six fitted sets](leg-equipment.png) | The wardrobe at the time of the recording in guard and run |
| [Run in all six sets](equipment-run.mp4) | Matched phases, cuffs, knee joins and floor contacts |
| [Equipment stand](equipment-stand.png) | Interaction prompt beside the actual yard rack |
| [Equipment interface](equipment-interface.png) | The live main hand, off hand and combined leg options with the current items applied |

The six recorded fits use the same skeleton and animation keys. Each lower leg carries a single painted form from knee to sole and registers its own landmarks. The archived diagnostic footage colors the near leg red and the far leg blue. [Current leg equipment registrations](../../../../actors/ember_guard/guard_leg_equipment.gd) · [Equipment stand](../../../../game/EquipmentStand.tscn)

## Combat and Training Yard

| Preview | What to inspect |
| --- | --- |
| [Main hand, off hand and mixed combo](combat-hands.mp4) | Falchion horizontal slash, dagger reverse slash and the near → far → near automatic chain |
| [Overhead layer fix](overhead-layer-fix.png) | Matched frames for each hand facing both directions. The whole grip comes forward as the attack begins. |
| [Training Yard gameplay](training-yard-gameplay.mp4) | Depth and diagonal movement, a legwear change, independent hands and a mixed combo, then knockdown, recovery and a second legwear change |
| [Training Yard at game scale](training-yard.png) | Equipped guard, active sparring target and room layout |

The main and off hands use their own item geometry and grip layers. Overhead has an early rear windup and a deliberate foreground change for the forearm, hand, weapon and fingers. The whole actor sorts from its ground point as it walks deeper into the yard or toward the camera. The recorded sparring sequence registered five hits and lowered the target from 100 to 46 HP. The yard's training hit then initiated the player knockdown and get-up sequence. [Attack poses](../../../../actors/ember_guard/guard_attack_poses.gd) · [Controls and equipment](../../../../README.md)

## Capture

The capture tools use the live Godot rig and current Training Yard wardrobe. The graphical capture script emits native frames and numeric position and contact traces. It accepts `baseline` or `current` followed by a scratch output directory. Run the compositor with the before and after directories.

```sh
godot --path . --audio-driver Dummy --script res://actors/ember_guard/review/capture_belt_review.gd -- current /tmp/rattlehelm-pass05-after
python3 actors/ember_guard/review/render_belt_review.py /tmp/rattlehelm-pass05-before /tmp/rattlehelm-pass05-after /tmp/rattlehelm-pass05-review
```

Use the same capture script with `baseline` in an isolated `e72f0c7` checkout for the before frames. The compositor uses Pillow, NumPy, Matplotlib and FFmpeg.
