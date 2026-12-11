# Ember Guard combat and damage reactions

This review covers the revised attacks and the complete damage cycle in the Compact rig. The reaction clips show the same character and equipment through recoil, fall, ground contact and recovery. Each video has labeled chapters. The slow previews play at quarter speed.

## Motion previews

| Sequence | Normal speed | Slow preview |
| --- | --- | --- |
| Attack comparisons | [Before and after](attack-comparisons.mp4) | [Slow](attack-comparisons-slow.mp4) |
| Combo and independent hand attacks | [Normal](combo-and-handedness.mp4) | [Slow](combo-and-handedness-slow.mp4) |
| Damage reactions and recovery | [Normal](damage-reactions.mp4) | [Slow](damage-reactions-slow.mp4) |
| Training Yard scenarios | [Normal](training-yard-scenarios.mp4) | [Slow](training-yard-scenarios-slow.mp4) |

## Contact sheets

| Sheet | What to inspect |
| --- | --- |
| [Horizontal Slash](horizontal-slash-contact.png) | Weight shift through the windup, active blade arc and follow-through |
| [Reverse Slash](reverse-slash-contact.png) | Opposite cut and continuity from the outgoing horizontal slash |
| [Overhead Slash](overhead-slash-contact.png) | Windup beside the head and the downward strike |
| [Thrust](thrust-contact.png) | Preparation, reach, lead-foot support and active tip trajectory |
| [Combo and hand choice](combo-and-handedness.png) | Three-hit chain, independent hand paths and dual-wield alternation |
| [Impact reactions](impact-reactions.png) | Light hit, stagger and ground knockback |
| [Fall and grounded](fall-and-grounded.png) | Airborne recoil, floor impact and the settled pose |
| [Get up and death](get-up-and-death.png) | Support during recovery and final fatal settle |
| [Training Yard scenarios](training-yard-scenarios.png) | Confirmed contact, heavy fall, interruption and fatal outcomes |
| [Facial expressions](facial-expressions.png) | Neutral, effort, pain and closed eyes at the same head registration |

## Timing and physics

Each cut and thrust uses authored body poses and the active world-space segment of the equipped blade. The damage state machine runs in the same controller as attacks and gait. A hit can interrupt weapon contact and clear the combo queue. A profile sets the horizontal and vertical impulses, stun, ground wait and rise. The world-side force is separate from the guard's facing. Both legs keep their integrated paint and both weapons keep their registered hand throughout the reaction. [Rig and damage design](../DESIGN.md)

| Near-hand sword | Total | Active blade |
| --- | ---: | ---: |
| Horizontal Slash | 460 ms | 146–226 ms |
| Reverse Slash | 400 ms | 106–182 ms |
| Overhead Slash | 540 ms | 203–287 ms |
| Thrust | 350 ms | 104–163 ms |

| Damage preset | Hitstop | Timing after hitstop |
| --- | ---: | --- |
| Light hit | 35 ms | 260 ms to guard |
| Stagger | 52 ms | 430 ms to guard |
| Ground knockback | 58 ms | 380 ms to guard |
| Airborne knockback | 70 ms | 528 ms to floor, 170 ms settle, 180 ms down, 550 ms to rise |
| Knockdown | 80 ms | 569 ms to floor, 205 ms settle, 400 ms down, 670 ms to rise |
| Fatal hit preset | 80 ms | About 789 ms to dead from standing |

These are the default profile timings. The flight figures include the 44 ms takeoff delay. Fatal damage inherits the ongoing fall if the guard is already airborne and can settle in place when grounded. Timings are rounded to the nearest millisecond. [Damage profiles](../../../../actors/ember_guard/guard_damage_profile.gd) · [Hit and transition logic](../../../../actors/ember_guard/guard_motion.gd)

## Training Yard

Press **T** to switch between the straw stand and the second guard. **7**, **8**, **9**, **0**, **[** and **]** select the six damage presets in table order. Use **F** to apply the selected hit to the opponent, **G** to test it on the player, **Q** to reverse the world impulse, **E** to start an early rise from grounded and **R** to reset. To trigger real weapon contact, approach the second guard and attack normally.

In the full Training Yard chapter, the heavy hit arrives at 0.47 seconds. The opponent lands at 1.10 seconds, settles at 1.33 seconds, starts getting up at 1.73 seconds and returns to guard at 2.40 seconds. The fatal chapter reaches the dead state at 1.20 seconds. The interruption chapter applies a debug hit during startup and emits zero live strike samples.

The second guard waits for testing input and sword contact. The practice room uses fixed horizontal bounds, a flat ground projection and preset damage so that the same scenario can be repeated. With two swords equipped, the blades can overlap briefly on screen during recoil and get up. Both swords follow their registered grips and hand layers.

## Verification

Godot 4.7.2 passed 38 static rig checks, 55 motion checks and 30 damage-reaction checks. The Training Yard tests use the live 60 Hz route for real blade contact, health, hitstop and ground impact. Run the checks from the repository root.

```sh
godot --headless --path . --script tests/verify_ember_guard.gd
godot --headless --path . --script tests/verify_ember_guard_motion.gd
godot --headless --path . --script tests/verify_ember_guard_reactions.gd
```

[Ember Guard design](../DESIGN.md) · [Full visual review](../README.md)
