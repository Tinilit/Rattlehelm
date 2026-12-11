# Ember Guard stance review

Open `EmberGuardReview.tscn` in Godot or launch it from the project directory.

```sh
godot --path . res://actors/ember_guard/review/EmberGuardReview.tscn
```

Choose a grip check, Balanced Guard refinement, knee study, diagnostic pose, or original stance. The cards show game scale and twice that detail. Tabs switch between artwork, silhouette, skeleton, pivots and sockets, color-coded layers, and module textures. Select a layer to identify its sprite in both cards. The skeleton marks the near limbs in red, far limbs in blue, the weight estimate in purple, and the floor contacts in green.

**Save review PNGs** writes the stance comparison, diagnostic board, and module atlas under `user://ember-guard-review`. With a graphical display, the same capture can write to a chosen absolute directory.

```sh
godot --path . res://actors/ember_guard/review/EmberGuardReview.tscn -- --capture /absolute/output/directory
```

With a grip check selected, **Save review PNGs** writes the default one-handed stance, seven-check contact sheet, and close-ups under `user://ember-guard-review/grips`. Close-ups show each hand's native paint order and wrist and GripPoint registration. The thumb board and the grip checks' **Render order** view color the palm, thumb, item, and fingers separately.

```sh
godot --path . res://actors/ember_guard/review/EmberGuardReview.tscn -- --capture-grips /absolute/output/directory
```

The polish comparison takes a native `before.png` and `before.json` from the archived `bd272af` project. The baseline camera uses a transparent 1024 × 924 viewport with actor origin `(436, 852)` and a 4× sampling scale. An optional `before-layers.png` from the same camera supplies the baseline layer colors. The final argument selects the variant for the diagnostic range by zero-based index.

```sh
godot --path . res://actors/ember_guard/review/EmberGuardReview.tscn -- --capture-polish /absolute/output/directory /absolute/baseline/directory 1
```

## Integrated lower-leg review

Copy `capture_integrated_legs.gd` to the same path in an isolated checkout of `ee7a2d0` and import that project. Run the same sampler in both projects with a graphical display. Add `yard` to the current capture to include the Training Yard at 1280 × 720.

```sh
godot --path /absolute/ee7a2d0-checkout --script res://actors/ember_guard/review/capture_integrated_legs.gd -- sample /absolute/before
godot --path . --script res://actors/ember_guard/review/capture_integrated_legs.gd -- sample /absolute/after yard
godot --path . --script res://actors/ember_guard/review/capture_integrated_legs.gd -- compose /absolute/before /absolute/after /absolute/output
```
