# Ember Guard stance review

Open `EmberGuardReview.tscn` in Godot or launch it from the project directory.

```sh
godot --path . res://actors/ember_guard/review/EmberGuardReview.tscn
```

Choose one of five stances. The cards show game scale and twice that detail. Tabs switch between artwork, silhouette, skeleton, pivots and sockets, layer inspection, and module textures. Select a layer to identify its sprite in both cards. The skeleton marks the near limbs in red, far limbs in blue, the weight estimate in purple, and the floor contacts in green.

**Save review PNGs** writes the stance comparison, diagnostic board, and module atlas under `user://ember-guard-review`. With a graphical display, the same capture can write to a chosen absolute directory.

```sh
godot --path . res://actors/ember_guard/review/EmberGuardReview.tscn -- --capture /absolute/output/directory
```
