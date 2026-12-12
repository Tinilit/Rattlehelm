# Ember Guard Relaxed motion polish

The updated carry brings the far forearm and wrist past the front contour of the body. The far shoulder stays behind the torso, and the forearm, bracer and grip draw as a group behind the torso and in front of the hips. The near hand carries the falchion low beside the hip. Both hands use the shared grip geometry. [Play on GitHub Pages](https://tinilit.github.io/Rattlehelm/)

The comparisons pair the actual Godot rig at `cf1b33e` and the updated rig. The camera, floor, loadouts and motion inputs match. The lab clips play the gait in place to make the upper body easy to inspect. The Training Yard clip shows actual travel across the floor with the mixed loadout equipped through the Workshop.

| Preview | What to inspect |
| --- | --- |
| [Relaxed Stance before and after](relaxed-stance-comparison.png) | Main and off-hand carry, both facings and a mixed loadout |
| [Far forearm and hilt](far-arm-closeups.png) | Idle and Walk arm placement, with the hand, wrap and blade visible together |
| [Idle, Walk and Run before and after](idle-walk-run.mp4) | Three chapters at normal speed |
| [Idle, Walk and Run at quarter speed](idle-walk-run-slow.mp4) | Weight transfer, arm rhythm and weapon movement with the wrists |
| [Full Run cycle](run-contact-sheet.png) | Sixteen matched phases spanning support and flight |
| [Dual-wield movement](dual-wield-relaxed.mp4) | Walk and Run with two falchions and both arrangements of the falchion and dagger |
| [All equipment combinations](relaxed-loadouts.png) | All 54 Idle, Walk and Run combinations of both weapon slots and both directions |
| [State and stance transitions](stance-transitions.mp4) | Idle → Walk → Run → Idle, Relaxed → Combat → Relaxed, and Run → Attack |
| [Transitions at quarter speed](stance-transitions-slow.mp4) | Wrist, forearm and blade motion through the same changes |
| [Live Training Yard](training-yard.mp4) · [Still](training-yard.png) | The default character with the off-hand dagger equipped through the Workshop |

Idle breathes over a 2.3-second cycle. The shoulders, forearms, head and scarf have different timing. Walk and Run share the established leg timing, while arm swing responds to the feet and the weapon carried. The falchion has a tighter swing than the dagger, and each weapon follows its hand through the shared grip. [Relaxed poses](../../../../actors/ember_guard/guard_relaxed_poses.gd) · [Motion controller](../../../../actors/ember_guard/guard_motion.gd)

The matched Idle sample puts the main falchion at 16.7° below horizontal. Across the 16 Run phases, the near upper arm's total swing grows from 9.3° to 19.9°, and the far arm's from 8.2° to 23.5°. The captured Run phases and support states match between revisions.

## Reproduce the captures

Copy `capture_relaxed_motion_review.gd` into `tests/review/` in an isolated `cf1b33e` checkout. Leave the baseline rig and movement source at that revision. Run with a graphical Godot display.

```sh
# Baseline checkout
godot --path . --audio-driver Dummy --script res://tests/review/capture_relaxed_motion_review.gd -- baseline /tmp/rattlehelm-motion-before

# Current checkout
godot --path . --audio-driver Dummy --script res://tests/review/capture_relaxed_motion_review.gd -- current /tmp/rattlehelm-motion-after
python3 tests/review/render_relaxed_motion_review.py /tmp/rattlehelm-motion-before /tmp/rattlehelm-motion-after docs/reviews/ember-guard/relaxed-motion-polish
```

The compositor uses Pillow, NumPy, Matplotlib and FFmpeg. The comparison and transition sources sample the controller at 120 Hz and capture at 60 fps. The clips play at 30 fps in both versions.
