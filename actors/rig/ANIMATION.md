# Pass Warden animation

The hero, title portrait, Gatekeeper and goblins use the [Ironpass rig](../ironpass/IronpassRig.tscn). The torso owns the head, both whole arms and both whole boot sprites. Each boot pair uses the alternate silhouette on two separate pivots. The primary weapon arm, held item and finger overlay move as one group behind the legs and torso. The second sword follows the off-hand grip in front of the head and behind the glove. The round shield follows that same grip on the foreground layer.

The March profile supplies walking and running. Its running pose brings the rear hip two actor units forward before solving for foot contact. The Cautious profile is reserved for sneaking and the Low Dash profile for a future charge variant. The currently playable charge is a directional burst with the existing evasion window. The ground projections and support calculations use the opaque contours of the boot sprites.

| Action | Pose and game driver |
| --- | --- |
| `idle` | Small torso and arm movement over planted boots. |
| `walk` | Alternating support and lift with cadence matched to floor speed. |
| `run` | Forward lean, longer steps and short flight intervals. |
| `charge` | Low braced approach driven by the fixed-tick directional burst. |
| `jump` | Anticipation, air pose and recovery driven by the jump state and physical height. |
| `attack` | Whole-arm swings sampled against fixed-tick phases. Shoulders stay seated on their torso pivots with a fixed draw order. Every third strike uses the visible off-hand blade when a second sword is equipped. Grounded strikes plant the rear boot through the combo. |
| `hurt` | Recoil and return matching the reaction window. |
| `die` | Forward fall onto the floor and hold on the final pose. |

The simulation owns attack events, hitstop and traversal. Blade-driven attacks sample the weapon markers from the same pose used for rendering. The portcullis and training target animations remain property-driven room effects.

The outfitter replaces the art on existing pivots for armor, boots and heads. Hair, beards, mustaches and helmets mount on the same head pivot. Helmet coverage toggles the grooming layers while preserving the player's selections. The [wardrobe catalog](../ironpass/wardrobe/parts.gd) records source regions and fitted draw rectangles. The rig caches opaque equipment contours for floor contact and fall poses.

The locomotion uses [Godot's cutout hierarchy](https://docs.godotengine.org/en/stable/tutorials/animation/cutout_animation.html) and the [WalkUnpack stance contact method](https://github.com/nerk987/WalkUnpack#prevent-slip).
