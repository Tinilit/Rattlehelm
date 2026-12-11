# Rattlehelm

Rattlehelm is a Godot 4.7.2 project. Open `project.godot` and press **F5** to play the Training Yard. The Ember Guard starts with a falchion in the right hand and faces a practice target that registers hits from the moving blade.

Walk with **A/D** or the arrow keys and hold **Shift** to run. Use **J** or **Space** for the three-hit sequence, **K** for an attack with a weapon in the far hand and **L** for a thrust with a compatible weapon. Press **1–6** to switch between the near sword, far sword, two swords, dagger, axe and sword with torch.

Press **T** to switch from straw to a sparring guard. Choose a reaction in the Training Yard panel and strike normally, or press **F** to hit the sparring guard and **G** to hit the player directly. **Q** reverses the direct hit direction. **E** starts recovery from the grounded state, and **R** resets the training session.

Open `actors/ember_guard/review/EmberGuardReview.tscn` and run the scene with **F6** to inspect seven grip checks, three anatomical fittings, three knee studies, ten diagnostic poses and the five original stances. [Design and art registration](actors/ember_guard/DESIGN.md)

The combat review compares the polished attacks and shows recoil, the full fall and get-up sequence, and a confirmed fatal hit. [Combat and damage reaction review](docs/reviews/ember-guard/animation-pass-03/README.md) · [Full Ember Guard visual review](docs/reviews/ember-guard/README.md)

## Verification

```sh
godot --headless --path . --import
godot --headless --path . --quit-after 60
godot --headless --path . --script tests/verify_ember_guard.gd
godot --headless --path . --script tests/verify_ember_guard_motion.gd
godot --headless --path . --script tests/verify_ember_guard_reactions.gd
```
