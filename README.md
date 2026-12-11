# Rattlehelm

Rattlehelm is a Godot 4.7.2 project. Open `project.godot` and press **F5** to see the Compact Ember Guard's one-handed stance at game scale in the Training Yard. The right hand holds the falchion while the left stays raised in guard.

Open `actors/ember_guard/review/EmberGuardReview.tscn` and run the scene with **F6** to inspect seven grip checks, three anatomical fittings, three knee studies, ten diagnostic poses and the five original stances. [Design and art registration](actors/ember_guard/DESIGN.md)

The rendered stance, wrist close-ups, silhouettes and equipment comparisons are available in the review. [Current grip review](docs/reviews/ember-guard/grips/README.md) · [Full Ember Guard visual review](docs/reviews/ember-guard/README.md)

To check a fresh checkout:

```sh
godot --headless --path . --import
godot --headless --path . --quit-after 60
godot --headless --path . --script tests/verify_ember_guard.gd
```
