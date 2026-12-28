# Browser co-op

Load `vendor/peerjs.min.js` before `coop.js`. The host creates a random 128-bit room ID. Anyone with the link can join an open slot, so share it privately. There are three guest slots. The room closes when the host leaves.

Only the host runs the simulation. Guests receive the host's game canvas at up to 30 fps and the game's Web Audio mix over WebRTC. Ordered, reliable data channels carry controls to the host and status to guests. The game does not request access to a microphone, camera, or desktop. Host upload bandwidth is shared between all guests.

GitHub Pages serves the static game. Co-op uses the public PeerJS signaling service, Google STUN, and PeerJS TURN for relaying connections when necessary. A connection requires WebRTC support and access to these services. Network policies or service outages can prevent joining. The loopback-only `RattlePeerOptions` override allows local browser tests to use isolated signaling and relay services.

## Third-party software

`vendor/peerjs.min.js` is the browser bundle from [peerjs 1.5.5](https://www.npmjs.com/package/peerjs/v/1.5.5), with the source map reference removed. [Licenses](vendor/peerjs-LICENSE.txt) cover PeerJS and its bundled peerjs-js-binarypack, webrtc-adapter, sdp and eventemitter3 dependencies.
