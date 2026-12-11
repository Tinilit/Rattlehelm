# Rattlehelm

Rattlehelm is a Godot 4.7.2 project. Open `project.godot` and press **F5** to see the Compact Ember Guard at game scale in the Training Yard. This character iteration is a static anatomical and visual review.

Open `actors/ember_guard/review/EmberGuardReview.tscn` and run the scene with **F6** to compare A, B and C, inspect three knee studies and review ten diagnostic poses. The scene shows the original five stance choices as well. [Design and art registration](actors/ember_guard/DESIGN.md)

The rendered comparison, diagnostics and design specification are available for review on GitHub. [Ember Guard visual review](docs/reviews/ember-guard/README.md)

To check a fresh checkout:

```sh
godot --headless --path . --import
godot --headless --path . --quit-after 60
godot --headless --path . --script tests/verify_ember_guard.gd
```
