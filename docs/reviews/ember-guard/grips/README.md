# Ember Guard grip review

The default one-handed guard places the falchion in the near right hand and keeps the far left hand free. The near thumb folds behind the handle while its other fingers wrap in front. The far grip uses its own thumb layer in front of the handle.

![Default one-handed guard at game scale and enlarged, with its silhouette](ember-guard-one-hand-stance.png)

| Material | Contents |
| --- | --- |
| [Default stance](ember-guard-one-hand-stance.png) | One-handed guard at 1× and 2× with a flat silhouette |
| [Seven grip checks](ember-guard-grip-checks.png) | Sword and torch in either hand, dual swords, open support and closed guard |
| [Thumb placement](ember-guard-thumb-order.png) | Default and far-hand sword grips at 1× and 5.5×, with the actual palm, thumb, item and fingers shown in draw order |
| [All wrist and grip close-ups](ember-guard-grip-closeups.png) | Both hands in every check at 4.35× with wrist and GripPoint markers and color-coded layers |
| [Training Yard](ember-guard-one-hand-in-game.png) | The default stance in the running game scene at 1280 × 720 |

## Verification

Run the Ember Guard suite from the repository root after importing the project. The grip checks cover independent item swaps, wrist and GripPoint alignment, and the thumb and finger draw order for both hands.

```sh
godot --headless --path . --script tests/verify_ember_guard.gd
```

Capture the four review boards with a graphical Godot session. The Training Yard image is a separate capture of the main scene at its game resolution.

```sh
godot --path . res://actors/ember_guard/review/EmberGuardReview.tscn -- --capture-grips /absolute/output/directory
```
