# Rattlehelm

Rattlehelm is a Godot 4.7.2 project. The Windows and Web playtests open directly in the Training Yard. From source, open `project.godot` in Godot and press **F5**. The Ember Guard starts with a falchion in the right hand and faces a practice target that registers hits from the moving blade.

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move | A/D or Left/Right | Left stick or D-pad |
| Run | Hold Shift | Hold RB |
| Attack or continue the selected combo | J or Space | A |
| Attack with the far hand | K | X |
| Thrust with a compatible weapon | L | Y |
| Start getting up while grounded | E | B |
| Open or close training tools | V | Menu/Start |
| Navigate the tools and confirm | Arrows, Enter | D-pad, A |

The Training Tools button also opens the panel with the mouse. The panel selects an attack, equipped weapons, a target and incoming hit severity. It also displays shortcuts and shares the current player and opponent states with the yard HUD.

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

The combat review compares the four attacks and the get-up sequence. The final pose, complete combat cycle and playable yard are available in normal and slow footage. [Final combat polish](docs/reviews/ember-guard/animation-pass-04/README.md) · [Full Ember Guard visual review](docs/reviews/ember-guard/README.md)

## Verification

```sh
godot --headless --path . --import
godot --headless --path . --quit-after 60
godot --headless --path . --script tests/verify_ember_guard.gd
godot --headless --path . --script tests/verify_ember_guard_motion.gd
godot --headless --path . --script tests/verify_ember_guard_reactions.gd
godot --headless --path . --script tests/verify_ember_guard_polish.gd
```
