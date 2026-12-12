# Ember Guard final combat polish

Animation Pass 04 refines the four attacks, ground recovery and the death pose. The before footage uses the actual Animation Pass 03 revision, `e01e011`, with the same Compact rig, equipment and camera. The independent hand grips, integrated lower legs and four expression textures are shared across the live game and these captures.

## Motion previews

| Sequence | Normal | Quarter speed |
| --- | --- | --- |
| Four attack comparisons | [MP4](attack-comparisons.mp4) | [MP4](attack-comparisons-slow.mp4) |
| Get up comparison and death | [MP4](recovery-and-death.mp4) | [MP4](recovery-and-death-slow.mp4) |
| Full combat cycle and Training Yard | [MP4](training-yard-gameplay.mp4) | [MP4](training-yard-gameplay-slow.mp4) |

## Contact sheets

| Review | What to inspect |
| --- | --- |
| [Overhead Slash](overhead-slash-contact.png) | Elevated windup, downward weapon path and front-leg support |
| [Thrust](thrust-contact.png) | Retracted guard, lead step and the extended arm |
| [Horizontal Slash](horizontal-slash-contact.png) | Rearward windup, hip transfer and follow-through |
| [Reverse Slash](reverse-slash-contact.png) | Opposite cut, free-arm balance and combo entry |
| [Get up](get-up-comparison.png) | Floor contact, foot loading and the return to guard |
| [Death](dead-final-pose.png) | Final head, shoulders, arms, legs and resting weapon placement |
| [Complete combat cycle](combat-cycle.png) | Confirmed strike, fall, ground contact, recovery and fatal outcome |
| [Training Yard gameplay](training-yard-gameplay.png) | Movement, loadout changes, reactions and debug overlays |

## Input and contact

A fresh attack uses the movement direction held when it is requested, including a turn before the next physics tick. The active sequence and its buffered follow-up keep their facing. Held movement resumes after the attack's active and release windows. The live hit and trail still use the actual painted edge attached to the selected hand.

For an unloaded hand, a recovery pose can select the existing open support artwork for the floor brace. A transient pose override keeps the configured stance, equipment and grip registration available when the guard returns to standing. Both hands remain attached to their own grip points during a two-weapon rise. [Rig and combat design](../DESIGN.md)

## Running the playtest

The game opens in the Training Yard. On Windows x64, extract the ZIP and open `Rattlehelm.exe` with `Rattlehelm.pck` beside it. For the Web export, open the HTTPS playtest link in a WebGL 2 browser and click the game canvas before using keyboard or gamepad controls. [Controls](../../../../README.md)

The playtest workflow packages `Rattlehelm-Windows-x64` and `Rattlehelm-Web`. The Web package can be served over HTTP if the Pages preview is pending. For example, extract it into one directory and run `python -m http.server 8000 --directory /path/to/extracted-web`. Open `http://localhost:8000/` in a browser. The work preview route is `/Rattlehelm/playtest/` and requires `work` to be permitted by the repository's `github-pages` deployment environment. [Playtest workflow](../../../../.github/workflows/playtest.yml)

## Verification

Godot 4.7.2 passed 38 static rig, 55 locomotion and attack, 30 damage reaction and 25 final combat checks. The final suite exercises immediate facing, rapid combo inputs, hitstop, swept blade sampling, planted soles, a painted support hand, two-weapon recovery, final death and the yard's input routes. Keyboard and mouse were also exercised in the running Godot scene and the browser export. Gamepad checks route simulated native events, including movement, direct attacks and menu navigation.

The sparring guard waits for an actual strike or a training command. The two weapons can overlap briefly in screen projection during the dual-wield recovery, with both grips on their designated hand. The effects, hitbox and skeleton controls can be used independently when reviewing contact.
