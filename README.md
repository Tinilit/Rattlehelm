# Rattlehelm

Rattlehelm is a Godot 4.7.2 project. The Web playtest opens directly in the Training Yard. From source, open `project.godot` in Godot and press **F5**. The Ember Guard starts with a lowered falchion in the right hand. Move across the floor to line up with the practice target or approach the Workshop on the left. [Play in the browser](https://tinilit.github.io/Rattlehelm/)

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move across the floor | WASD or arrow keys | Left stick or D-pad |
| Run | Hold Shift | Hold RB |
| Start or continue the combo | J or Space | A |
| Attack using the main hand | U | R3 |
| Attack using the off hand | K | X |
| Thrust with a compatible weapon | L | Y |
| Open or close the nearby Workshop | I | LB |
| Toggle Relaxed and Combat stance | C | Back / View |
| Start getting up while grounded | E | B |
| Open or close training tools | V | Menu/Start |
| Navigate a menu and confirm | Arrows or Tab, Enter | D-pad, A |

The Training Tools button also opens the panel with the mouse. The panel selects an attack, equipped weapons, a target and incoming hit severity. It also displays shortcuts and shares the current player and opponent states with the yard HUD.

The Workshop offers three heads, the bald option and six hairstyles, hair palettes, and complete pants-and-boots sets. Choose a falchion, dagger or empty slot independently for each hand. The preview selector shows both idle modes, Walk, Run and either attack without moving the live actor. Each weapon stays fixed in the same grip as the arm lowers or raises between stances. Close the panel with **I**, **Esc**, **LB** or **B**.

The guard can walk and run with weapons lowered in Relaxed. An accepted attack takes the guard into Combat and starts anticipation immediately. An accepted hit also readies the guard for combat. With two weapons, repeated combo input links a main-hand slash to an off-hand reverse slash and a main-hand overhead slash.

| Training shortcut | Action |
| --- | --- |
| 1 / 2 / 3 / 4 / 5 / 6 | Main falchion / off-hand falchion / two falchions / main dagger / two daggers / falchion and dagger |
| 7 / 8 / 9 / 0 / [ / ] | Light hit / stagger / ground knockback / airborne knockback / knockdown / fatal hit |
| T | Switch between straw and the sparring guard |
| F / G | Apply the selected hit to the sparring guard / the player |
| Q | Reverse the direction of direct hits |
| H / R | Heal living combatants in place / reset the training session and revive |
| B / N / M | Toggle hitboxes / skeleton / combat effects and sound |
| P | Cycle simulation speed between 100%, 50% and 25% |

Open `actors/ember_guard/review/EmberGuardReview.tscn` and run the scene with **F6** to inspect seven grip checks, three anatomical fittings, three knee studies, ten diagnostic poses and the five original stances. [Design and art registration](actors/ember_guard/DESIGN.md)

The latest review covers the two stances, heads and hair, complete clothing, combat layers and the revised Run. [Customization and motion](docs/reviews/ember-guard/animation-pass-06/README.md) · [Full Ember Guard visual review](docs/reviews/ember-guard/README.md)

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
godot --headless --path . --script tests/verify_guard_stances.gd
godot --headless --path . --script tests/verify_ember_guard_appearance.gd
```
