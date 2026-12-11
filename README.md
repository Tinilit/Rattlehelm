# Rattlehelm

Rattlehelm is a Godot 4.7.2 project. Open `project.godot` and press **F5** to play the Training Yard. The Ember Guard starts with a falchion in the right hand and faces a practice target that registers hits from the moving blade.

Walk with **A/D** or the arrow keys and hold **Shift** to run. Use **J** or **Space** for the three-hit sequence, **K** for an attack with a weapon in the far hand and **L** for a thrust with a compatible weapon. Press **1–6** to switch between the near sword, far sword, two swords, dagger, axe and sword with torch.

Open `actors/ember_guard/review/EmberGuardReview.tscn` and run the scene with **F6** to inspect seven grip checks, three anatomical fittings, three knee studies, ten diagnostic poses and the five original stances. [Design and art registration](actors/ember_guard/DESIGN.md)

The lower-leg review compares the integrated artwork and outlines with the original rig in guard, walk, run and attack poses. The animation review shows the run loops, four strikes and combo. [Integrated lower-leg review](docs/reviews/ember-guard/integrated-lower-legs/README.md) · [Run and combat review](docs/reviews/ember-guard/animation-pass-02/README.md) · [Full Ember Guard visual review](docs/reviews/ember-guard/README.md)

## Verification

```sh
godot --headless --path . --import
godot --headless --path . --quit-after 60
godot --headless --path . --script tests/verify_ember_guard.gd
godot --headless --path . --script tests/verify_ember_guard_motion.gd
```
