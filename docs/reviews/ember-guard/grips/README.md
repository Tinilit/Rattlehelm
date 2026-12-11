# Ember Guard grip review

The default one-handed guard places the falchion in the near right hand and keeps the far left hand free. Both hands use distinct artwork and share the same equipment registration rules.

![Default one-handed guard at game scale and enlarged, with its silhouette](ember-guard-one-hand-stance.png)

| Material | Contents |
| --- | --- |
| [Default stance](ember-guard-one-hand-stance.png) | One-handed guard at 1× and 2× with a flat silhouette |
| [Seven grip checks](ember-guard-grip-checks.png) | Sword and torch in either hand, dual swords, open support and closed guard |
| [Wrist and thumb details](ember-guard-grip-closeups.png) | Both hands at 4.35× with native wrist and GripPoint markers and color-coded palm, item and fingers |
| [Training Yard](ember-guard-one-hand-in-game.png) | The default stance in the running game scene at 1280 × 720 |

## Verification

Run the Ember Guard suite from the repository root after importing the project. The grip checks cover independent item swaps, wrist and GripPoint alignment, and the back-palm, item and front-fingers draw order for both hands.

```sh
godot --headless --path . --script tests/verify_ember_guard.gd
```

Capture the three review boards with a graphical Godot session. The Training Yard image is a separate capture of the main scene at its game resolution.

```sh
godot --path . res://actors/ember_guard/review/EmberGuardReview.tscn -- --capture-grips /absolute/output/directory
```
