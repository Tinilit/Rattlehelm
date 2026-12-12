# Gameplay Pass 07

Equip the Ember Guard in the Training Yard, then use the east passage to enter Watch Crypt. Three skeleton swordsmen use the same articulated movement, blade sweeps and damage reactions as the player. The west passage returns to the Yard with your health and outfit. Press **R** in the Crypt to restore the fighters and replay the encounter. [Play on GitHub Pages](https://tinilit.github.io/Rattlehelm/)

| Review | Evidence |
| --- | --- |
| Walk | [Matched contact poses in eight directions](locomotion-walk-contact.png) |
| Run | [Synchronized before and after animation](locomotion-run-eight-way.webp) · [Eight-direction contact poses](locomotion-run-contact.png) |
| Attack depth | [Matched windup and cut frames](attack-depth-before-after.jpg) · [New helmets in attacks](attack-depth-helmets.jpg) |
| Jump | [Preparation through landing](jump-contact-sheet.png) · [Gameplay preview](jump-gameplay-preview.png) |
| Customization | [Workshop](workshop.png) · [Three helmets](helmets.png) · [Armor kits](armor-comparison.png) · [Armor during attacks and jump](armor-motion.png) |
| Skeleton swordsmen | [Painted modules](skeleton-modules.png) · [Shared gait, sword and damage poses](skeleton-motion.png) |
| Watch Crypt | [Arena and three enemies](watch-crypt.png) · [Full encounter](watch-crypt-fight.mp4) · [Room clear](watch-crypt-cleared.png) |

## Checks

- A native trace identified the Run jolt at stance release. The old release used the first lifted swing target to reconstruct the preceding contact, flattening its initial lift. Carrying the actual final contact offset into swing reduced the peak lateral knee velocity change from 8.58 to 3.84 units per tick in the measured sequence. Both stances, six lower equipment kits, two gaits and eight headings were sampled. [Plane suite](../../../../tests/verify_guard_plane.gd)
- Frame-by-frame combat checks cover the four attacks, both hands, both facing directions, falchion, dagger, dual-wield transitions and interruption. In the old near-hand Overhead sample, the blade changed sides while most of its silhouette overlapped the head. The new cut changes its grouped depth at the clear part of the arc. [Attack depth suite](../../../../tests/verify_ember_guard_attack_depth.gd)
- The jump checks exercise travel and bounds in eight directions, separate height and floor sorting, landing contacts and an airborne hit. The equipment suites cover the shared sockets, armor articulation and the helmet policies for heads and hairstyles. [Jump suite](../../../../tests/verify_guard_jump.gd) · [Armor suite](../../../../tests/verify_guard_armor.gd) · [Helmet suite](../../../../tests/verify_guard_helmets.gd)
- The encounter scenario equips the player at the Workshop, changes rooms while retaining health and appearance, takes a real enemy hit, fights with both hands, wins, returns, revives and replays the encounter. The first combat has three independent enemies and a two-attack limit. [Encounter suite](../../../../tests/verify_watch_crypt.gd) · [Skeleton suite](../../../../tests/verify_skeleton_swordsman.gd)

The before-and-after material uses the same fitted actor and camera at matched phases. The full fight recording runs the normal encounter and submits ordinary movement and attack requests. [Recording script](../../../../tests/review/capture_crypt_pass_07.gd)
