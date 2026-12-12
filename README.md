# Rattlehelm

Rattlehelm is a Godot 4.7.2 project. The Web playtest opens directly in the Training Yard. From source, open `project.godot` in Godot and press **F5**. The Ember Guard starts with a falchion in the right hand. Move across the floor to line up with the practice target or approach the equipment stand on the left. [Play in the browser](https://tinilit.github.io/Rattlehelm/)

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move across the floor | WASD or arrow keys | Left stick or D-pad |
| Run | Hold Shift | Hold RB |
| Start or continue the combo | J or Space | A |
| Attack using the main hand | U | R3 |
| Attack using the off hand | K | X |
| Thrust with a compatible weapon | L | Y |
| Open or close nearby equipment stand | I | LB |
| Start getting up while grounded | E | B |
| Open or close training tools | V | Menu/Start |
| Navigate a menu and confirm | Arrows or Tab, Enter | D-pad, A |

The Training Tools button also opens the panel with the mouse. The panel selects an attack, equipped weapons, a target and incoming hit severity. It also displays shortcuts and shares the current player and opponent states with the yard HUD.

At the equipment stand, choose weapons independently for each hand and equip any pants-and-boots set. The empty slot is available for both hands. Equip while standing or moving, then close the panel with **I**, **Esc**, **LB** or **B**. With two compatible weapons, repeated combo input links a main-hand slash to an off-hand reverse slash and a main-hand overhead slash. Explicit main- and off-hand controls let you choose each strike's hand.

| Training shortcut | Action |
| --- | --- |
| 1 / 2 / 3 / 4 / 5 / 6 | Near sword / far sword / two swords / dagger / axe / sword and torch |
| 7 / 8 / 9 / 0 / [ / ] | Light hit / stagger / ground knockback / airborne knockback / knockdown / fatal hit |
| T | Switch between straw and the sparring guard |
| F / G | Apply the selected hit to the sparring guard / the player |
| Q | Reverse the direction of direct hits |
| H / R | Heal living combatants in place / reset the training session and revive |
| B / N / M | Toggle hitboxes / skeleton / combat effects and sound |
| P | Cycle simulation speed between 100%, 50% and 25% |

Open `actors/ember_guard/review/EmberGuardReview.tscn` and run the scene with **F6** to inspect seven grip checks, three anatomical fittings, three knee studies, ten diagnostic poses and the five original stances. [Design and art registration](actors/ember_guard/DESIGN.md)

The latest review shows the revised run, lower-leg kits, equipment stand and live dual-wield combat. [Locomotion and equipment](docs/reviews/ember-guard/animation-pass-05/README.md) · [Full Ember Guard visual review](docs/reviews/ember-guard/README.md)

## Verification

```sh
godot --headless --path . --import
godot --headless --path . --quit-after 60
godot --headless --path . --script tests/verify_ember_guard.gd
godot --headless --path . --script tests/verify_ember_guard_motion.gd
godot --headless --path . --script tests/verify_ember_guard_reactions.gd
godot --headless --path . --script tests/verify_ember_guard_polish.gd
godot --headless --path . --script tests/verify_guard_plane.gd
godot --headless --path . --script tests/verify_ember_guard_equipment.gd
```
