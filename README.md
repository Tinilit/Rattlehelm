# Rattlehelm

Rattlehelm is a Godot 4.7.2 project. Open `project.godot` and press **F5** to see the original Ember Guard standing at game scale in the Training Yard. The first character iteration is a static design review.

Open `actors/ember_guard/review/EmberGuardReview.tscn` and run the scene with **F6** to compare five stances and inspect the silhouette, skeleton, pivots, layers and parts. [Design and art registration](actors/ember_guard/DESIGN.md)

To check a fresh checkout:

```sh
godot --headless --path . --import
godot --headless --path . --quit-after 60
godot --headless --path . --script tests/verify_ember_guard.gd
```
