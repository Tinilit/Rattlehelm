# Ember Guard run and combat review

The clips use the live Godot rig sampled at 60 Hz and encoded at 30 fps. Contact sheets trace the emitted strike samples, including those produced by the motion controller's finer substeps. Use half-speed playback to inspect foot contact, sword spacing and the first frames of each recovery.

## Run

| Preview | What to inspect |
| --- | --- |
| [Run in place](run-in-place.mp4) | Both foot contacts and flight phases in a steady camera |
| [Run with travel](run-travel.mp4) | Stride length and planted boots as the character crosses the screen |
| [Training Yard run](run-training-yard.mp4) | The moving character at game scale in the live scene |

## Attacks

Each contact sheet shows four phase poses with painted art, skeleton, enlarged grip, weapon trajectory and active hit window.

| Attack | Preview | Frames and diagnostics |
| --- | --- | --- |
| Horizontal Slash | [Animation](horizontal-slash.mp4) | [Contact sheet](horizontal-slash-contact.png) |
| Reverse Slash | [Animation](reverse-slash.mp4) | [Contact sheet](reverse-slash-contact.png) |
| Overhead Slash | [Animation](overhead-slash.mp4) | [Contact sheet](overhead-slash-contact.png) |
| Thrust | [Animation](thrust.mp4) | [Contact sheet](thrust-contact.png) |

The practice target registers the blade during the active window and shows the impact burst on contact. [Training Yard strike contact](training-yard-impact.png)

## Combos and transitions

| Preview | Sequence |
| --- | --- |
| [Three-hit combo](three-hit-combo.mp4) | Horizontal Slash → Reverse Slash → Overhead Slash |
| [Near-hand attack](near-hand-attack.mp4) | The camera-near right hand carries and swings the blade |
| [Far-hand attack](far-hand-attack.mp4) | The camera-far left hand carries and swings the blade |
| [Alternating dual wield](alternating-dual-wield.mp4) | Two armed hands alternate on successive strikes |
| [Run, attack and move](run-attack-movement.mp4) | An attack interrupts the run, then movement resumes |

## Capture

Run the capture from the repository root in a graphical session with Godot and FFmpeg available.

```sh
bash actors/ember_guard/review/render_guard_motion.sh docs/reviews/ember-guard/animation-pass-02
```

[Ember Guard design](../DESIGN.md) · [Static and grip reviews](../README.md)
