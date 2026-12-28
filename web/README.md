# Browser co-op

Use `ci/stage_web.sh build/web` after the Godot Web export. It copies the browser scripts, styles, fonts and PeerJS bundle and renders the item icons used by party trade. Set `GODOT_BIN` if the editor is outside your path. The custom [shell](shell.html) loads PeerJS before [the WebRTC transport](coop.js), then [trade](exchange.js), [guest controls](guest.js) and [the room interface](party.js).

The host creates a random 128-bit room ID. Anyone with the link can join one of three guest slots, so share it privately. Keep the host tab active. The room closes when the host leaves. Inventory and character state last for the session. [Joining, controls and trading](../README.md#browser-co-op)

## Shared view and controls

Only the host runs Godot. The camera follows the group. For every co-op room change, all connected players must confirm at the same door using **F**, **RT** or the touch prompt. Confirmations can arrive in any order. Moving out of reach clears that player’s confirmation. Auto still requires manual confirmation. The host streams the game canvas and the Web Audio mix to guests over WebRTC. The browser never requests microphone, camera or desktop access. Guests select **Enable sound** to unmute.

| Host | Reference canvas | Requested video limit per guest |
| --- | --- | --- |
| Desktop | 1920 × 1080 | 12 Mbps |
| Mobile with a coarse primary pointer | 1280 × 720 | 7.5 Mbps |

Capture targets up to 60 fps. Where supported, the encoder favors keeping text legible by lowering frame rate before resolution. The actual frame rate and resolution depend on device performance, browser support and network conditions. All guests share the host’s upload bandwidth.

Ordered, reliable data channels carry input and status. The host assigns each connection a player slot. Keyboard, mouse, touch and standard gamepad controls drive that guard. **Auto** delegates movement and combat to the [guest follower](../game/party_autoplay.gd). **V** requests training controls in Market Square.

**Tab**, **J**, **I** and **F** at the merchant open the same Godot menus used in Solo. The screen pauses for everyone. The [menu owner](../game/party_menus.gd) alone can interact with the open panel. Guest pointer coordinates travel relative to the visible playfield, including on letterboxed screens. The host maps them to the 1280 × 720 logical viewport and applies actions to the owner’s backpack. Closing the panel or losing its owner releases the pause.

**E** opens a two-player exchange between any living pair. The [host](../game/party_exchange.gd) checks the sender, item availability and offer revision. Each edit invalidates both confirmations. Both parties must confirm the same offer before the host transfers items. Cancellation, timeout or either participant leaving discards the pending offer.

## Connectivity

GitHub Pages serves the static game. Co-op uses the public PeerJS signaling service, Google STUN, and PeerJS TURN for relaying connections when necessary. A connection requires WebRTC support and access to these services. Network policies or service outages can prevent joining. The loopback-only `RattlePeerOptions` override allows local browser tests to use isolated signaling and relay services.

## Third-party software

`vendor/peerjs.min.js` is the browser bundle from [peerjs 1.5.5](https://www.npmjs.com/package/peerjs/v/1.5.5), with the source map reference removed. [Licenses](vendor/peerjs-LICENSE.txt) cover PeerJS and its bundled peerjs-js-binarypack, webrtc-adapter, sdp and eventemitter3 dependencies.
