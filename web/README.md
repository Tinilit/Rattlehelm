# Browser co-op

Use `ci/stage_web.sh build/web` after the Godot Web export. It copies the browser scripts, styles, fonts and PeerJS bundle. An invite skips the Godot runtime and uses the lighter lobby artwork. Both paths use WOFF2 copies of the game fonts. Returning to Solo or hosting reloads the normal shell. The custom [shell](shell.html) loads PeerJS before [the WebRTC transport](coop.js), then [guest controls](guest.js) and [the room interface](party.js).

The host creates a random 128-bit room ID. Anyone with the link can join one of three guest slots, so share it privately. Keep the host tab active. The room closes when the host leaves. Inventory and character state last for the session. [Joining, controls and the shared bag](../README.md#browser-co-op)

## Shared view and controls

Press **Q** or tap **Lift / throw** to lift an enemy or barrel, then use the same control or attack to throw. Attack near a fallen zombie at zero HP to stake it.

Each player has two weapon sets. Press **E** or tap **Swap** to change sets. Guests send each change as a single ordered action. In the inventory, **E** goes to the menu owner’s equipment panel. Open the shared inventory with **Tab**, **X** or the **Shared bag** button.

Every browser draws its own upper-left HUD outside the shared video. The host sends each guest only their own health, mana, equipment, ammunition and supplies. Two guns show separate magazines and a single reserve if they use the same ammunition. When the shared bag opens, your four quick slots move to the left margin so you can see your assignments. The shop hides the HUD.

Only the host runs Godot. The camera follows the group. P1 and guests under manual control confirm the same door using **F**, **RT** or the touch prompt. After P1 confirms, guests on **Auto** approach that entrance and confirm as soon as they can use it. Walking away releases the player’s confirmation. If P1 leaves the doorway, followers withdraw their confirmations too. The host streams the game canvas and the Web Audio mix to guests over WebRTC. The browser never requests microphone, camera or desktop access. Guests select **Enable sound** to unmute.

| Host | Reference canvas | Requested video limit per guest |
| --- | --- | --- |
| Desktop | 1280 × 720 to 1920 × 1080 | 7.5 Mbps at 720p, 12 Mbps above 720p |
| Mobile with a coarse primary pointer | 1280 × 720 | 7.5 Mbps |

Capture targets up to 60 fps. The host fits its 16:9 canvas to the displayed area in physical pixels. With guests connected, the game checks frame cadence over 2.5-second intervals. Below 40 fps it lowers the render resolution. It can increase resolution after 15 seconds at 55 fps or higher. The logical viewport and input coordinates stay at 1280 × 720. When supported by both browsers, the guest prefers H.264 for faster encoding and decoding. Other offered codecs remain available. WebRTC can balance frame rate and resolution separately for each guest. During inventory and shop pauses the sender requests full resolution for legible item details. Closing the menu restores the motion settings. Both tracks request the minimum supported playout delay. Guests that support separate stream IDs can play video without waiting for the audio buffer to catch up. Both tracks use the same player and sound toggle. The actual frame rate and resolution depend on device performance, browser support and network conditions. All guests share the host’s upload bandwidth.

Key and button transitions, changes of direction, menus and inventory gestures travel on an ordered, reliable channel. The guest sends the first aim change immediately and combines further updates within 16 ms. The gamepad is polled every 16 ms. Held controls refresh about every 100 ms.

When supported, the two endpoints negotiate an unordered channel on the existing control connection. It carries only replaceable aim and analog samples, with retransmissions disabled. Each sample refers to a reliable input snapshot. Only newer samples for that snapshot can change aim or analog position. Buttons always come from the reliable snapshot. The host discards late samples across actions and menu changes, then combines redundant samples before each simulation tick. If the extra channel is unavailable the entire input stays on the reliable channel.

The host assigns each connection a player slot. Keyboard, mouse, touch and standard gamepad controls drive that guard. **Auto** delegates movement and combat to the [guest follower](../game/party_autoplay.gd). **V** requests training controls in the Adventurers’ Guild.

## Shared inventory

The party shares loose equipment, gold, ingredients, consumables and ammunition reserves. Both weapon presets reserve their items for the wearer. Remove a weapon or armor piece to make it available to a teammate.

Select a consumable in your inventory and press **1–4** to assign a personal shortcut. Use the number or tap its icon during play. The count comes from the shared bag. **F** interacts and **R** reloads.

The inventory, recipe book (**J**), workshop (**I**) and merchant (**F**) pause the game for everyone. The [menu owner](../game/party_menus.gd) can equip items, change presets, craft or trade with the merchant. While the bag or recipe book is open, everyone can drag items in the same grid at once. Each pointer is associated with a player slot. Every browser sees the resulting arrangement on the shared stream. The workshop and shop only accept the owner’s controls.

Guest pointer coordinates are relative to the visible playfield, including on letterboxed screens. The host maps them to the 1280 × 720 logical viewport. Closing the panel or losing its owner releases the pause.

## Connectivity

The join screen shows service, host and video progress separately. Keep the host game visible until the guest sees the first frame. Tap **Play game** if the browser blocks playback. Cancel returns to the same invite. Opening a different invite in the same lobby tab replaces the pending room.

If the guest's connection is still opening after 2.5 seconds, the host also tries to connect back. The guest accepts a return offer only from the invited host for this attempt and selects the first working channel. A failed connection gets one fresh network attempt.

If signaling drops, the host keeps the current players and registers the same room ID again. A socket that reopens without a registration confirmation or an incoming offer gets a 5.5-second deadline and increasing delays between attempts. Repeated expiry notices for one guest request share a single timeout.

**Direct** lets one guest join without PeerServer. [Manual signaling](direct.js) puts a one-time ID and the browser's initial data-channel offer in the URL fragment. The guest sends back a reply code for that invitation. The host has three minutes to accept it. Treat both as private network information. A direct invite never contains the regular room ID. The same controls, stream, capacity checks and player-slot confirmation apply to both methods. Both still need a working WebRTC route.

Compatible browsers add the canvas and mixer as send-only tracks on that same WebRTC connection. The host and guest exchange a browser-generated media offer and answer over the reliable channel. If video fails, a separate fallback uses a PeerJS call with default codecs. The guest waits for a decoded frame before requesting a slot. The host confirms capacity then, so a guest waiting for playback cannot occupy the last seat. Failed joins leave other players connected.

GitHub Pages serves the static game. PeerJS handles signaling. Google and Cloudflare STUN help browsers discover direct WebRTC routes. There is no TURN relay in production. If neither direction works, try switching between Wi-Fi and mobile data on either device, then reopen the invite. The loopback-only `RattlePeerOptions` override allows local browser tests to use isolated signaling and relay services.

## Third-party software

`vendor/peerjs.min.js` is the browser bundle from [peerjs 1.5.5](https://www.npmjs.com/package/peerjs/v/1.5.5), with the source map reference removed. [Licenses](vendor/peerjs-LICENSE.txt) cover PeerJS and its bundled peerjs-js-binarypack, webrtc-adapter, sdp and eventemitter3 dependencies.
