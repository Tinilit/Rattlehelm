# Rattlehelm

Rattlehelm is a single-player fantasy brawler. The Stage A playtest takes the Pass Warden from the training yard to the Watch Gate. Hit the straw dummy and the hanging shield, try the off-hand equipment, then cross the yard and press **E** at the gate. Goblins arrive every five seconds of active play. Defeat the first goblin to open the gate, then cross while reinforcements continue to arrive.

## Run the game

Open `project.godot` in **Godot 4.7.2 Standard** and press **F5** to start the game at its title screen. The same entry point is available from the repository root.

```sh
godot --headless --path . --import
godot --path .
```

| Action | Keyboard | Xbox layout |
| --- | --- | --- |
| Run | WASD or arrow keys | Full left-stick tilt or D-pad |
| Walk | Hold C while moving | Partial left-stick tilt |
| Melee attack, combo, kick and airborne slash | J | X |
| Throw a knife | L | RB |
| Jump | Space | A |
| Charge | K or left Shift | B |
| Pick up equipment, use the outfitter or pass through the gate | E | Y |
| Drink one 30 HP flask | U | LB |
| Pause | Esc | Menu |
| Confirm and back | Enter or Space, Esc | A, B |
| Simulation diagnostics | F4 | — |

Tap **J** for each link of the combo. A neutral tap at very close range kicks. Hold a direction as you press **K** to aim the charge. Stand near the shield or spare sword and press **E** to hold it in your off hand. The equipped item carries over into the Watch Gate encounter. Training returns to the title through its open gate. The playtest route ends when you go through the cleared gate.

The Warden starts barefoot in a loincloth with a nailed fence slat. Use the outfitter near the Training Yard entrance to switch to a gnarled branch, a broken sword or the Warden's sword, and to try armor, boots, grooming and helmets. Up and down select a row. Left and right cycle options. Press **E** again or choose **Done** to continue. The outfit and weapons carry through the gate during the same run.

With a spare sword equipped, weapon attacks repeat two main-hand strikes followed by one off-hand strike. Two matching swords share the same reach. With a shield equipped, weapon attacks use the main hand. Hold a direction and tap **L** to throw a knife in that direction. Fighters disappear in a puff of smoke after their death pose settles.

## Reproduce a combat report

Pause to get the build name. Use **F4** to show the combat tick, current action and floor coordinates. Record the room, position, direction and inputs around the event. The Stage A route and encounter are fixed, so the same build and fixed-tick input sequence reproduce the same combat state without a route seed. Profile preferences live in Godot's `user://play_preferences.cfg`.

```sh
godot --headless --path . --quit-after 120
for fps in 30 60 120; do
  godot --headless --path . --fixed-fps "$fps" --script res://tests/run_tests.gd
done
```

## Author and check content

- Create an attack `.tres` with a unique ID, fixed-tick phases, contact settings and a pose context. Assign it to a `WeaponDef` and point the weapon at a held scene with `Grip` and `Tip` markers. Blade-driven strikes also need a `BladeRoot` marker. Their reach follows the animated edge during active ticks. The sword resources show the complete path from the pack to the hand socket and attack executor. See [the animation catalog](actors/rig/ANIMATION.md).
- Create an `EnemyDef` that references a fighter scene and a registered weapon. Add the enemy to an `EncounterDef` roster and provide one spawn marker per roster entry. The current enemy policy approaches, lines up and uses the authored opener.
- Add the `RoomDef`, enemy and weapon definitions to [the Fortress pack](content/packs/fortress.tres). Add the room ID to the playtest route in [RunDirector](game/run_director.gd) when it should appear in a run. Run the headless check, then play into the room from the main menu and verify the exit condition. The catalog reports invalid definitions with their resource path and field.

## Export and test

Install the official **4.7.2.stable** export templates through the Godot editor. The build commands use the presets in the repository.

```sh
mkdir -p build/web
godot --headless --path . --export-release "Web Playtest" build/web/index.html
```

Serve the web export over HTTP or HTTPS. Keep the files and relative paths created by Godot together. For a local Chromium check at the project URL prefix, serve `build/web` as `/Rattlehelm/`, then run the smoke test.

```sh
npm ci --prefix ci
ci/node_modules/.bin/playwright install chromium
node ci/browser_smoke.mjs http://127.0.0.1:8765/Rattlehelm/ local
```

[The playtest workflow](.github/workflows/playtest.yml) runs the import, headless checks and Chromium smoke test on pull requests, pushes to `main` and manual dispatches. The build stamp in Pause comes from the workflow commit. Enable the live site in **Settings → Pages → Source → GitHub Actions**. The job serializes deployments, checks the tip of `main` and exercises the returned HTTPS URL. A live URL and workflow run become available after the first confirmed deployment.

## Playtest status

Stage A covers the practice targets and the Watch Gate goblin encounter. Stage B adds the mace, the short fortress route, more techniques and the Gate Bellringer. Branching runs, checkpoints, the full campaign, input remapping and Ukrainian localization are later work. The interface currently uses English locale keys.

The authored motion, art and audio were created for Rattlehelm. Font notices are in [the font directory](ui/fonts).

The headless suite checks the shared rig and fixed-tick combat at 30, 60 and 120 render FPS. The Chromium playthrough covers both practice targets, directional charges and counters, pause and the cleared gate. The release workflow publishes the browser version. Physical controller validation remains pending.
