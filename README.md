# Rattlehelm

Rattlehelm is a Godot 4.7.2 project. The Web playtest opens directly in the Training Yard. From source, open `project.godot` in Godot and press **F5**. The Ember Guard starts with a lowered falchion in the right hand. Move across the floor to line up with the practice target or approach the Workshop on the left. [Play in the browser](https://tinilit.github.io/Rattlehelm/)

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move across the floor | WASD or arrow keys | Left stick or D-pad |
| Run | Toggle Caps Lock or hold Shift | Hold RB |
| Jump | Space | L3 |
| Backstep | Opposite horizontal direction + Space | Opposite horizontal direction + L3 |
| Start or continue the combo | Left click | A |
| Fire the main hand or off hand | Left click or right click, respectively | A or X, respectively |
| Direct main-hand attack | Left click opens with the main hand when equipped | R3 |
| Off-hand attack or two-handed melee heavy attack | Right click | X |
| Thrust with a compatible weapon | Middle click | Y |
| Craft | J | — |
| Open or close the nearby Workshop | I | LB |
| Toggle Relaxed and Combat stance | C | Back / View |
| Cast selected spell | E | — |
| Start getting up while grounded | K | B |
| Open or close training tools | V | Menu/Start |
| Open the nearby training chest or use a passage | Enter | RT |
| Restart the Watch Crypt encounter | R | Menu/Start |
| Navigate a menu and confirm | Arrows or Tab, Enter | D-pad, A |

The Training Tools button also opens the panel with the mouse. The panel selects an attack, equipped weapons, a target and incoming hit severity. It also displays shortcuts and shares the current player and opponent states with the yard HUD.

Choose **Вогонь**, **Блискавка** or **Лід** in Training Tools and press **E** to cast. Fire is selected when the game starts.

**Caps Lock** switches between walking and running. The HUD shows the toggle state. Hold **Shift** or **RB** to run temporarily while the toggle is off.

Hold **LMB** (A) to fire the two-handed **Ember Rifle** or a main-hand **Ember SMG**. Hold **RMB** (X) for an off-hand SMG. Both SMGs can fire together. The **Ember Pistol** fires once per press. Each hand has its own cooldown. If the main hand is empty, **LMB** also uses the off hand. The front kick is temporarily disabled. Moving down keeps your normal attack. Casting briefly frees the off hand, then restores its grip. Use the cursor to aim firearms and spells, including diagonally across the arena. Bullets, fire and ice travel at their release height until they hit a target, an obstacle or the edge of the arena. Lightning resolves the same path immediately.

**Tesla Gun** fires a lightning arc from the emitter on the equipped hand. Hold its attack button to repeat every 0.40 s. The arc stops at the first target or obstruction. Pick the gun from **V → Loadout** or equip it in either hand in the Workshop. Your **E** spell stays selected.

Press **J** to play a short crafting action. The guard stows both weapons, works a small object between the palms with matching rubbing sounds and takes the weapons back. Each set of ten crafts shows all ten objects in random order, with no consecutive repeats. Damage interrupts the action. This is a reusable animation and has no inventory cost or reward.

With mouse input the guard faces the cursor and backpedals when moving away from it, including with melee weapons. Pistol, SMG and spell aiming keep the arm extended. Moving the cursor over the guard holds the last aim direction. Bullets start at the muzzle and follow the aim direction.

The Workshop offers three heads, six hairstyles and a bald option, and independent beard, moustache and hair color choices. The four armor families are Ember Guard, Leather, Chainmail and Plate. Body Armor equips the upper armor and its one-piece belt and lower guard, and selects the matching helmet. Use Helmet to choose any of the four helmets or go without one. Lower Body independently selects trousers and integrated boots from the same four families. Choose a falchion, dagger, pistol, SMG, Tesla Gun or empty slot independently for each hand. The Greatsword, Battle Axe, Halberd and Ember Rifle equip from the main hand and reserve the off hand. Each has a Training Tools loadout. The Workshop can preview poses, locomotion, both attack inputs, thrusts, air attacks, crafting and backsteps. Close the panel with **I**, **Esc**, **LB** or **B**.

Find the closed chest by the back wall to the left of the Workshop. Press **Enter** or **RT** nearby to kneel and take the Ember Rifle. The guard grips the rifle with both hands, replacing the previous loadout. The chest closes and refills as soon as you walk away.

Use the east passage in the Training Yard to enter Watch Crypt and fight three skeleton swordsmen in leather, chainmail and plate. Each defeated skeleton vanishes in a flash of smoke after falling. The west passage leads back to the Yard with your current health and outfit. Press **R** in the Crypt to replay the encounter and revive with the same outfit.

The guard returns to Relaxed after **3 seconds out of combat**, even while walking, running or moving the cursor. Attacking or taking a hit readies the guard immediately. Holding a trigger keeps the weapon raised. You can still switch stances with **C** or **Back / View**.

With two blades, repeated combo input links a main-hand slash to an off-hand reverse slash and a main-hand overhead slash. Both hands can attack during a jump with their usual inputs. The guard keeps moving and can land while the swing finishes.

The Greatsword, Battle Axe and Halberd share the same two-handed grip and Greatsword animations. The default combo chains a diagonal slash, a reverse slash and an overhead cut. **RMB** winds up the heavy cut, **MMB** thrusts, and attacking midair plays the aerial cut. The axe uses its opposing bit on the reverse cut. The halberd's spike supplies its thrust contact.

The rifle, SMGs and Tesla Gun can begin or continue firing during a jump. The guard keeps a focused expression until the last held trigger is released. The backstep preserves facing, stops at walls and remains vulnerable to damage. Press the directional chord within 110 milliseconds of a turn to step back from the previous facing. Training simulation speed does not affect this window.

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

The gameplay review shows eight-way movement, attack depth, jump, equipment and the full Watch Crypt encounter. [Gameplay Pass 07](docs/reviews/ember-guard/gameplay-pass-07/README.md) · [Full Ember Guard visual review](docs/reviews/ember-guard/README.md)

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
godot --headless --path . --script tests/verify_ember_guard_attack_depth.gd
godot --headless --path . --script tests/verify_guard_armor.gd
godot --headless --path . --script tests/verify_guard_helmets.gd
godot --headless --path . --script tests/verify_guard_jump.gd
godot --headless --path . --script tests/verify_guard_air_attacks.gd
godot --headless --path . --script tests/verify_guard_close_combat.gd
godot --headless --path . --script tests/verify_guard_spellcasting.gd
godot --headless --path . --script tests/verify_guard_ranged.gd
godot --headless --path . --script tests/verify_skeleton_swordsman.gd
godot --headless --path . --script tests/verify_watch_crypt.gd
```
