# Ember Guard Relaxed grip correction

The main hand rests low beside the near hip, with the forearm close to vertical and the falchion pointing forward across the waist. The off hand sits farther forward and higher. The captures compare commit `b7098fc` with the corrected rig at matching pose times and camera settings.

| Capture | What to inspect |
| --- | --- |
| [Relaxed carry before and after](relaxed-stance-comparison.png) | The main falchion and both mixed weapon arrangements, facing left and right |
| [Both grips at close range](relaxed-grip-closeups.png) | The painted hand and hilt, with measured forearm, wrist, blade direction and socket overlays |
| [Far arm layer correction](relaxed-far-arm-order.png) | Matched Idle and Run poses show how the thigh covers the far hand and hilt |
| [Relaxed Walk and Run](relaxed-movement-comparison.png) | Both hands and weapons during matched movement poses, facing left and right |
| [Training Yard](training-yard.png) | The normal player view with the default falchion in Relaxed |

Relaxed and Combat use the same hand and weapon registrations. The wrist-to-grip axis follows the fitted forearm in Relaxed. The near thumb stays behind its hilt and the curled fingers cover it. The far thumb follows the existing palmar grip order. Left and right facings preserve the same anatomical hands and equipment slots. [Relaxed pose source](../../../../actors/ember_guard/guard_relaxed_poses.gd) · [Grip registrations](../../../../actors/ember_guard/guard_grip_art.gd)

In Relaxed, the far shoulder, forearm, bracer and complete grip stack draw behind both thighs, the torso and the belt. The far blade stays visible where it extends beyond the body silhouette. The near arm draws in the foreground. The layer comparison isolates the thigh occlusion at matching joint and weapon positions.

The native capture records 42 matching poses, including all nine equipment combinations in both facings. The remaining samples cover Walk and Run for the default and mixed loadouts. In the left-facing mixed idle, the main wrist bend drops from 25.6° to below 0.01°, and the falchion points 8.2° below horizontal toward the front. The green diamond marks the live grip socket and the outlined spot marks the painted item origin. The two retain the same position within 0.001 screenshot pixel across the captured poses.

## Reproduce the captures

Run the capture with a graphical Godot display in both checkouts. Copy only the capture script into the isolated `b7098fc` checkout to keep its game code and art intact.

```sh
# Baseline checkout
godot --path . --audio-driver Dummy --script res://tests/review/capture_relaxed_grip_review.gd -- /tmp/rattlehelm-relaxed-before

# Current checkout
godot --path . --audio-driver Dummy --script res://tests/review/capture_relaxed_grip_review.gd -- /tmp/rattlehelm-relaxed-after
python3 tests/review/render_relaxed_grip_review.py /tmp/rattlehelm-relaxed-before /tmp/rattlehelm-relaxed-after docs/reviews/ember-guard/relaxed-grip-correction
```

Pass `--before-layers /tmp/rattlehelm-relaxed-layer-before` to include the isolated thigh comparison with a capture from the earlier torso-layer pass.
