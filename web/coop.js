// The host owns the simulation. Guests send controls and receive the same
// rendered viewport, so they never simulate (or download) a second world.
(() => {
    "use strict";

    // Both peers need the paired backpack format and reversible requests.
    const PROTOCOL = "rattlehelm-3";
    const MAX_GUESTS = 3;
    const MAX_PACKET = 8192;
    const MAX_INPUTS_PER_SECOND = 240;
    const REFRESH_MS = 100;
    const MOTION_ID = 42;
    const TIMEOUT = 20000;
    const RETURN_AFTER = 2500;
    const PLAY_TIMEOUT = 30000;
    const DIRECT_TIMEOUT = 180000;
    const MEDIA_SDP = "media:";
    const MAX_SDP = 32768;
    let current = null;

    const net = window.RattleNet = {
        onStatus() {}, onJoin() {}, onLeave() {}, onStream() {}, onData() {},
        onSignaling() {}, onDirectStatus() {}, onReply() {},
        createDirectInvite, acceptDirectReply, joinDirect,
        cancelDirectInvite() { if (current?.host) cancelInvite(current); },
        refreshSignaling() {
            const s = current;
            if (s?.host && s.opened && !s.signaling && s.peer.disconnected) reconnect(s, 0);
        },
        host(canvas) { start(canvas, null); },
        join(room) { start(null, room); },
        disconnect() {
            if (current) end(current, "disconnected", "");
        },
        menuMode(open) {
            const s = current;
            if (!s?.host || s.menuOpen === open) return;
            s.menuOpen = open;
            const track = s.stream?.getVideoTracks()[0];
            if (track) track.contentHint = open ? "detail" : "motion";
            for (const guest of s.guests.values()) {
                guest.anchor = null;
                if (guest.ready) updateVideo(s, guest);
            }
        },
        send(data) {
            const s = current;
            if (!s?.online || s.host) return false;
            if (data.input) return sendInput(s, data.input, data.force);
            s.anchor = null;
            return send(s.data, data);
        },
        sendTo(id, data) {
            const guest = current?.host && current.guests.get(id);
            if (guest?.ready) return send(guest.data, data);
        },
        // Inventory snapshots are private. Large inventories may span
        // multiple reliable packets, unlike lossy movement updates.
        exchange(id, state) {
            const guest = current?.host && current.guests.get(id);
            if (!guest?.ready || !guest.data.open) return;
            const size = 4000;
            for (let i = 0; i < state.length; i += size) {
                guest.data.send(JSON.stringify({ exchange: state.slice(i, i + size),
                    start: !i, end: i + size >= state.length }));
            }
        },
        broadcast(data) {
            if (!current?.host) return;
            for (const guest of current.guests.values()) {
                if (guest.ready) send(guest.data, data);
            }
        }
    };

    // Godot creates its mixer after hosting starts. Tap only final speaker
    // connections in this page, leaving its playback graph intact.
    function tapGameAudio(s) {
        if (!window.AudioNode || !window.AudioContext) return;
        const original = AudioNode.prototype.connect;
        s.outputs = new Set();
        function connect(destination, ...args) {
            const result = original.call(this, destination, ...args);
            if (current === s && destination === this.context.destination &&
                    this.context instanceof AudioContext && this.context.createMediaStreamDestination &&
                    !s.outputs.has(this)) {
                if (!s.audio) s.audio = this.context.createMediaStreamDestination();
                if (s.audio.context === this.context) {
                    original.call(this, s.audio);
                    s.outputs.add(this);
                }
            }
            return result;
        }
        AudioNode.prototype.connect = connect;
        s.untap = () => {
            if (AudioNode.prototype.connect === connect) AudioNode.prototype.connect = original;
            for (const node of s.outputs) {
                try { node.disconnect(s.audio); } catch { /* disconnected by mixer */ }
            }
            s.audio?.stream.getTracks().forEach(track => track.stop());
        };
    }

    function code() {
        return Array.from(crypto.getRandomValues(new Uint8Array(16)),
            byte => byte.toString(16).padStart(2, "0")).join("");
    }

    function send(channel, data, limit = 32768) {
        if (!channel?.open || channel.dataChannel.bufferedAmount > limit) return false;
        const packet = JSON.stringify(data);
        if (!packet || packet.length > MAX_PACKET) return false;
        channel.send(packet);
        return true;
    }

    // Negotiate a separate SCTP stream on the existing control connection.
    // In-band channels would be mistaken for PeerJS's own reliable channel.
    function motionChannel(data) {
        if (data.dataChannel?.id === MOTION_ID) return null;
        try {
            return data.peerConnection.createDataChannel("motion", {
                negotiated: true, id: MOTION_ID, ordered: false, maxRetransmits: 0
            });
        } catch {
            return null; // The ordered channel carries all controls as before.
        }
    }

    function sameDirection(a, b) {
        return Math.sign(a[0]) === Math.sign(b[0]) && Math.sign(a[1]) === Math.sign(b[1]);
    }

    // A reliable state anchors every press, release, direction change and
    // periodic refresh. Only replaceable samples may skip retransmission.
    function sendInput(s, input, force) {
        const now = performance.now();
        const previous = s.anchor;
        const edge = force || !previous || previous[4] !== input[4] || !sameDirection(previous, input);
        const seq = ++s.sequence;
        if (!edge && now - s.reliableAt < REFRESH_MS && s.motion?.readyState === "open") {
            if (s.motion.bufferedAmount > 0) return false;
            try {
                s.motion.send(JSON.stringify([s.epoch, seq, ...input.slice(0, 4)]));
                return true;
            } catch {
                s.motion = null;
            }
        }
        if (!send(s.data, { input, seq }, edge ? 65536 : 4096)) return false;
        s.epoch = seq;
        s.reliableAt = now;
        s.anchor = input;
        return true;
    }

    function withinBudget(guest) {
        const now = performance.now();
        if (now - guest.since >= 1000) {
            guest.inputs = 0;
            guest.since = now;
        }
        return ++guest.inputs <= MAX_INPUTS_PER_SECOND;
    }

    function receiveMotion(s, guest, packet) {
        const base = guest.anchor;
        // Never revive a held button after the host has timed out the input.
        if (current !== s || s.guests.get(guest.id) !== guest || s.menuOpen || !base ||
                performance.now() - guest.anchorAt > 3 * REFRESH_MS ||
                !withinBudget(guest) || typeof packet !== "string" || packet.length > 160) return;
        let sample;
        try { sample = JSON.parse(packet); } catch { return; }
        if (!Array.isArray(sample) || sample.length !== 6 || sample[0] !== base.seq ||
                !Number.isSafeInteger(sample[1]) || sample[1] <= guest.lastSequence) return;
        const input = sample.slice(2);
        if (!input.every(Number.isFinite) || !sameDirection(input, base.input)) return;
        guest.lastSequence = sample[1];
        input.push(base.input[4]);
        net.onData(guest.id, { input });
    }

    function receive(id, packet) {
        if (typeof packet !== "string" || packet.length > MAX_PACKET) return;
        let data;
        try { data = JSON.parse(packet); } catch { return; }
        if (!data || typeof data !== "object" || Array.isArray(data)) return;
        if (id === "host" && (data.menu !== undefined || data.trading)) current.anchor = null;
        const guest = current.guests.get(id);
        if (guest) {
            guest.anchor = null;
            if (!current.menuOpen && !data.action && !data.command &&
                    Array.isArray(data.input) && data.input.length === 5 &&
                    data.input.every(Number.isFinite) && Number.isSafeInteger(data.seq)) {
                guest.anchor = data;
                guest.anchorAt = performance.now();
                guest.lastSequence = data.seq;
            }
        }
        net.onData(id, data);
    }

    function capture(s) {
        if (s.stream) return s.stream;
        s.stream = s.canvas.captureStream(60);
        const video = s.stream.getVideoTracks()[0];
        if (!video) throw new Error("Game canvas unavailable");
        video.contentHint = s.menuOpen ? "detail" : "motion";
        if (s.audio) s.stream.addTrack(s.audio.stream.getAudioTracks()[0]);
        return s.stream;
    }

    // Reuse the working ICE route. A second call in the reverse direction
    // can stall even after controls connect. Exchange one offer/answer on
    // the reliable channel, before it starts carrying gameplay messages.
    function mediaPacket(packet) {
        return typeof packet === "string" && packet.length <= MAX_SDP && packet.startsWith(MEDIA_SDP);
    }

    async function offerMedia(data, stream) {
        const pc = data.peerConnection;
        // Separate stream IDs avoid delaying video for audio playout.
        // Let the browser generate the offer without editing its SDP.
        for (const track of stream.getTracks()) {
            pc.addTransceiver(track, { direction: "sendonly", streams: [new MediaStream([track])] });
        }
        const offer = await pc.createOffer();
        await pc.setLocalDescription(offer);
        if (data.open) data.send(MEDIA_SDP + offer.sdp);
    }

    async function answerMedia(s, packet) {
        const data = s.data;
        const pc = data.peerConnection;
        await pc.setRemoteDescription({ type: "offer", sdp: packet.slice(MEDIA_SDP.length) });
        if (current !== s) return;
        preferRealtimeVideo(data);
        tunePlayback(data);
        const answer = await pc.createAnswer();
        await pc.setLocalDescription(answer);
        if (current !== s) return;
        data.send(MEDIA_SDP + answer.sdp);
        const tracks = pc.getReceivers().map(receiver => receiver.track);
        receiveStream(s, data, new MediaStream(tracks));
    }

    // Serialize parameter updates. Rapid open/close must leave a sender
    // in the current mode even if the previous update is still pending.
    function updateVideo(s, guest) {
        guest.tuning = (guest.tuning || Promise.resolve()).then(() => {
            if (current === s && s.guests.get(guest.id) === guest) return tuneVideo(guest.call || guest.data, s.menuOpen);
        });
    }

    // Keep grid cells and prices legible while play is paused. In combat
    // let each browser balance sharpness and frame rate again.
    async function tuneVideo(call, menuOpen) {
        const pc = call?.peerConnection;
        const sender = pc?.getSenders?.().find(item => item.track?.kind === "video");
        if (!sender?.getParameters || !sender.setParameters) return;
        const params = sender.getParameters();
        if (!params.encodings?.length) return;
        const encoding = params.encodings[0];
        encoding.maxBitrate = sender.track.getSettings().height > 720 ? 12000000 : 7500000;
        encoding.maxFramerate = 60;
        encoding.scaleResolutionDownBy = 1;
        params.degradationPreference = menuOpen ? "maintain-resolution" : "balanced";
        try {
            await sender.setParameters(params);
        } catch {
            // Some mobile browsers support bitrate but not degradationPreference.
            if (pc.connectionState === "closed") return;
            const fallback = sender.getParameters();
            if (!fallback.encodings?.length) return;
            fallback.encodings[0].maxBitrate = encoding.maxBitrate;
            await sender.setParameters(fallback).catch(() => {});
        }
    }

    function preferRealtimeVideo(call) {
        // Before creating the WebRTC answer, keep every offered
        // fallback, including retransmission codecs, for browsers without H.264.
        try {
            const codecs = window.RTCRtpReceiver?.getCapabilities?.("video")?.codecs;
            const h264 = codec => codec.mimeType.toLowerCase() === "video/h264";
            if (!codecs?.some(h264)) return;
            const order = codecs.slice().sort((a, b) => h264(b) - h264(a));
            for (const tr of call.peerConnection.getTransceivers()) {
                if (tr.receiver.track.kind === "video") tr.setCodecPreferences?.(order);
            }
        } catch { /* Codec preference support varies. Keep the browser default. */ }
    }

    function tunePlayback(call) {
        // Request interactive playout on both tracks. A buffered audio track
        // can otherwise hold back video for A/V sync even when muted.
        for (const receiver of call.peerConnection?.getReceivers?.() || []) {
            try {
                if ("jitterBufferTarget" in receiver) receiver.jitterBufferTarget = 0;
                if ("playoutDelayHint" in receiver) receiver.playoutDelayHint = 0;
            } catch { /* The browser controls its minimum buffer. */ }
        }
    }

    function stopCapture(s) {
        // The host retains the mixer track so a later party can reuse it.
        s.stream?.getTracks().forEach(track => {
            if (!s.host || track.kind === "video") track.stop();
        });
        s.stream = null;
    }

    function end(s, state, message) {
        if (s !== current) return;
        current = null;
        clearTimeout(s.timer);
        clearTimeout(s.retry);
        clearTimeout(s.watchdog);
        cancelInvite(s);
        for (const guest of s.guests.values()) {
            clearTimeout(guest.timer);
            guest.call?.close();
            guest.data.close();
            if (guest.ready) net.onLeave(guest.id);
        }
        s.data?.close();
        s.call?.close();
        s.peer?.destroy();
        stopCapture(s);
        s.untap?.();
        if (state) net.onStatus(state, message);
    }

    function fail(s, reason) {
        end(s, "error", reason);
    }

    // A network retry must not consume the separate video fallback. Never
    // silently replace a player who has already entered the simulation.
    function retryJoin(s, reason) {
        if (s !== current) return;
        if (s.direct || s.online || s.confirming || s.compatibility || (s.attempt && !s.media)) return fail(s, reason);
        start(null, s.room, true, !!s.media);
    }

    function joining(s, text, timeout, failure) {
        clearTimeout(s.timer);
        net.onStatus("connecting", (s.attempt ? "Retrying · " : "") + text);
        s.timer = setTimeout(() => retryJoin(s, failure), timeout);
    }

    function watch(connection, lost) {
        connection.on("close", lost);
        connection.on("error", lost);
    }

    // PeerJS forwards trickled candidates immediately, even when the
    // browser has not finished setting the remote description. In that
    // interval addIceCandidate rejects them with InvalidStateError.
    function waitForDescription(data) {
        const pc = data.peerConnection;
        if (!pc?.addEventListener || pc.remoteDescription || !data.handleMessage) return;
        const handle = data.handleMessage;
        const early = [];
        data.handleMessage = function (message) {
            if (message.type !== "CANDIDATE" || pc.remoteDescription) return handle.call(data, message);
            if (early.length < 64) early.push(message);
        };
        function flush() {
            if (!pc.remoteDescription && pc.signalingState !== "closed") return;
            pc.removeEventListener("signalingstatechange", flush);
            data.handleMessage = handle;
            if (pc.signalingState !== "closed") {
                for (const message of early) handle.call(data, message);
            }
            early.length = 0;
        }
        pc.addEventListener("signalingstatechange", flush);
    }

    function full(s) {
        let players = 0;
        for (const guest of s.guests.values()) if (guest.ready) players++;
        return players >= MAX_GUESTS;
    }

    function cancelInvite(s, error) {
        const data = s.invite;
        if (!data) return;
        s.invite = null;
        clearTimeout(s.expiry);
        data.close();
        if (error) net.onDirectStatus("error", error);
    }

    async function createDirectInvite() {
        const s = current;
        if (!s?.host || !s.opened || !window.RattleDirect) throw new Error("Direct invites unavailable.");
        if (full(s)) throw new Error("Room full. Wait for a seat to open.");
        cancelInvite(s);
        // A one-use link must not disclose the room's reusable PeerServer ID.
        const data = s.invite = new window.RattleDirect(peerOptions().config, PROTOCOL, code());
        data.on("close", () => {
            if (s.invite === data) cancelInvite(s, "Could not connect. Try another network and a new link.");
        });
        try {
            const offer = await data.local();
            if (s.invite !== data) throw new Error();
            s.expiry = setTimeout(() => cancelInvite(s, "Invite expired. Create a new link."), DIRECT_TIMEOUT);
            return {id: data.id, offer};
        } catch {
            if (s.invite === data) cancelInvite(s);
            throw new Error("Could not prepare a direct link. Check your network.");
        }
    }

    async function acceptDirectReply(reply) {
        const s = current;
        const data = s?.invite;
        if (!data || data.accepting) throw new Error("Create a new link for this friend.");
        data.accepting = true;
        try {
            await data.remote(reply, "answer");
        } catch {
            data.accepting = false;
            throw new Error("Reply does not match. Paste the full code from this link.");
        }
        if (data !== s.invite) return;
        clearTimeout(s.expiry);
        hostChannel(s, data, data.id);
    }

    async function joinDirect(id, offer) {
        if (current) end(current);
        const s = current = { host: false, direct: true, id, guests: new Map(), sequence: 0 };
        if (!window.RattleDirect || !/^[0-9a-f]{32}$/.test(id)) return fail(s, "Invalid direct link.");
        joining(s, "Preparing your reply…", 12000, "Cannot prepare a reply. Check your network.");
        try {
            const data = s.data = new window.RattleDirect(peerOptions().config, PROTOCOL, id);
            guestChannel(s, data);
            await data.remote(offer, "offer");
            if (s !== current) return;
            const reply = await data.local();
            if (s !== current || s.media) return;
            joining(s, "Waiting for the host…", DIRECT_TIMEOUT, "Direct link timed out. Ask for a new link.");
            net.onReply(reply);
        } catch {
            fail(s, "Could not read the direct link or find a network route. Ask for a new link.");
        }
    }

    function incoming(s, data) {
        if (s !== current || data.label !== PROTOCOL || data.serialization !== "raw" ||
                !data.reliable) return data.close();
        if (!s.host) {
            // Only the invited host can answer our current connection request.
            if (s.media || s.back || !s.data || data.peer !== s.target ||
                    data.metadata?.replyTo !== s.data.connectionId) return data.close();
            s.back = data;
            net.onStatus("connecting", "Host replied. Trying a second connection…");
            return guestChannel(s, data);
        }
        const match = /^rh-guest-([0-9a-f]{32})$/.exec(data.peer);
        if (!match) return data.close();
        // A resumed PeerServer socket may deliver offers without another OPEN.
        if (!s.peer.disconnected) registered(s);
        const id = match[1];
        hostChannel(s, data, id);
        if (!data.metadata?.returnPath) return;
        // Signaling reached us, but the guest's ICE negotiation can stall.
        // Try a fresh candidate pair in the opposite direction without
        // dropping the first connection or competing for two player slots.
        const back = setTimeout(() => {
            if (current !== s || s.guests.has(id) || s.peer.disconnected || s.peer.destroyed) return;
            const outgoing = s.peer.connect(data.peer, {
                label: PROTOCOL, reliable: true, serialization: "raw",
                metadata: { sharedMedia: data.metadata.sharedMedia, replyTo: data.connectionId }
            });
            if (outgoing) hostChannel(s, outgoing, id);
        }, RETURN_AFTER);
        data.on("open", () => clearTimeout(back));
    }

    function hostChannel(s, data, id) {
        waitForDescription(data);
        const guest = { id, data, inputs: 0, since: performance.now() };
        const select = data.metadata?.returnPath || data.metadata?.replyTo;
        const shared = data.metadata?.sharedMedia && !!data.peerConnection?.addTransceiver;
        function drop() {
            if (current !== s || s.guests.get(id) !== guest) return;
            s.guests.delete(id);
            clearTimeout(guest.timer);
            guest.call?.close();
            data.close();
            if (!s.guests.size) stopCapture(s);
            if (guest.ready) net.onLeave(id);
        }
        watch(data, drop);
        const pending = setTimeout(() => data.close(), TIMEOUT);
        data.on("close", () => clearTimeout(pending));
        data.on("open", () => {
            // A peer can choose only one of two open routes. Legacy guests
            // have a single route and expect media immediately.
            if (select) data.once("data", packet => packet === "join" ? attach() : data.close());
            else attach();
        });
        function decline(reason) {
            data.send(reason);
            setTimeout(() => {
                guest.call?.close();
                data.close();
            }, 300);
        }
        function attach() {
            clearTimeout(pending);
            if (current !== s || s.guests.has(id)) return data.close();
            if (full(s)) return decline("full");
            // Allow a spare handshake while another browser waits for video.
            // Only a decoded frame can claim a real seat.
            if (s.guests.size >= MAX_GUESTS + 1) return decline("busy");
            s.guests.set(id, guest);
            guest.timer = setTimeout(drop, TIMEOUT + PLAY_TIMEOUT);
            if (select) data.send("pending");
            data.on("data", packet => {
                if (s !== current || s.guests.get(id) !== guest) return;
                if (guest.ready) {
                    if (withinBudget(guest)) receive(id, packet);
                    return;
                }
                if (shared && !guest.answer && mediaPacket(packet)) {
                    guest.answer = true;
                    data.peerConnection.setRemoteDescription({
                        type: "answer", sdp: packet.slice(MEDIA_SDP.length)
                    }).catch(drop);
                    return;
                }
                if (packet !== "ready" || (shared && !guest.answer)) return;
                clearTimeout(guest.timer);
                if (full(s)) {
                    s.guests.delete(id);
                    return decline("full");
                }
                guest.ready = true;
                if (select) data.send("admitted");
                const motion = motionChannel(data);
                if (motion) {
                    motion.onmessage = e => receiveMotion(s, guest, e.data);
                    data.send("motion");
                }
                updateVideo(s, guest);
                net.onJoin(id);
                if (s.invite === data) {
                    s.invite = null;
                    net.onDirectStatus("joined");
                }
            });
            try {
                const stream = capture(s);
                if (shared) {
                    offerMedia(data, stream).catch(drop);
                    return;
                }
                guest.call = s.peer.call(data.peer, stream, { metadata: data.connectionId });
                watch(guest.call, drop);
            } catch {
                drop();
            }
        }
    }

    function connect(s) {
        s.sequence = 0;
        joining(s, "Connecting to the host…", s.attempt ? TIMEOUT : 12000,
            "No direct connection to the host. Try switching Wi-Fi or mobile data on either device.");
        const data = s.data = s.peer.connect(s.target, {
            label: PROTOCOL, reliable: true, serialization: "raw",
            metadata: { sharedMedia: !s.compatibility, returnPath: true }
        });
        if (!data) return retryJoin(s, "Cannot reach the co-op service.");
        guestChannel(s, data);
    }

    function guestChannel(s, data) {
        waitForDescription(data);
        watch(data, () => {
            // The returning route may still be opening even if the first
            // failed. Keep the peer alive until the connection deadline.
            if (s.data === data && (s.media || s.direct)) retryJoin(s, "Lost connection to the host.");
        });
        data.on("open", () => {
            if (current !== s || s.media) return data.close();
            s.media = true;
            const other = data === s.data ? s.back : s.data;
            s.data = data;
            other?.close();
            joining(s, s.compatibility ? "Starting video in compatibility mode…" :
                "Waiting for video. Keep the host’s game tab visible.",
                s.attempt ? 16000 : 8000, "No game video. Ask the host to bring the game tab to the front.");
            data.send("join");
        });
        data.on("data", packet => {
            if (s !== current || data !== s.data) return;
            if (packet === "full") return fail(s, "Room full. Four players are already connected.");
            if (packet === "busy") return fail(s, "Several players are connecting. Try joining again in a moment.");
            if (packet === "pending") {
                s.needsAck = true;
                return;
            }
            if (packet === "admitted" && s.confirming) return joined(s);
            if (!s.compatibility && !s.call && !s.shared && !s.online && mediaPacket(packet)) {
                s.shared = true;
                answerMedia(s, packet).catch(() => retryJoin(s, "Could not start game video."));
                return;
            }
            if (packet === "motion" && !s.motion) {
                s.motion = motionChannel(data);
                s.anchor = null;
                return;
            }
            if (s.online) receive("host", packet);
        });
    }

    function joined(s) {
        clearTimeout(s.timer);
        s.confirming = false;
        s.online = true;
        net.onStatus("joined", s.id);
    }

    function receiveStream(s, connection, stream) {
        if (current !== s) return;
        if (!s.stream) s.stream = stream;
        else if (s.stream !== stream) {
            for (const track of stream.getTracks()) s.stream.addTrack(track);
        }
        if (s.online || s.waiting) return;
        const video = s.stream.getVideoTracks()[0];
        if (!video) return;
        s.waiting = true;
        function ready() {
            if (current !== s || s.online) return;
            clearTimeout(s.timer);
            tunePlayback(connection);
            s.confirming = true;
            if (s.needsAck) s.timer = setTimeout(() => fail(s, "Host did not confirm your slot."), 8000);
            s.data.send("ready");
            if (current === s && !s.needsAck) joined(s);
        }
        function play() {
            if (current !== s) return;
            // A remote track can be unmuted at SDP time. Only spawn the
            // player once the browser has actually decoded a frame.
            const frame = net.onStream(s.stream, () => {
                if (current !== s || s.online) return;
                clearTimeout(s.timer);
                s.timer = setTimeout(() => fail(s, "Playback timed out. Join again and choose Play game."), PLAY_TIMEOUT);
            });
            if (frame?.then) frame.then(ready, () => retryJoin(s, "Could not play game video."));
            else ready();
        }
        // Attach even a muted track so the decoder can start immediately.
        if (s.data.open) play();
        else s.data.once("open", play);
    }

    function answer(s, call) {
        if (s !== current || s.host || !s.data || s.call || s.shared ||
                call.peer !== s.target || call.metadata !== s.data.connectionId) {
            call.close();
            return;
        }
        s.call = call;
        watch(call, () => retryJoin(s, "The game stream ended."));
        call.on("stream", stream => {
            tunePlayback(call);
            receiveStream(s, call, stream);
        });
        call.answer(); // receive only
    }

    function peerOptions() {
        // Local browser tests use private signaling and relay services.
        if (["localhost", "127.0.0.1", "[::1]"].includes(location.hostname) &&
                window.RattlePeerOptions) return window.RattlePeerOptions;
        // PeerJS's bundled TURN service has been retired. Gather direct
        // candidates using independent STUN networks on different ports.
        return { config: { bundlePolicy: "max-bundle", iceServers: [
            { urls: "stun:stun.cloudflare.com:3478" },
            { urls: "stun:stun.l.google.com:19302" }
        ] } };
    }

    function hostGame(s, online) {
        if (!s.opened) {
            clearTimeout(s.timer);
            s.opened = true;
            net.onStatus("hosting", s.id);
        }
        if (s.signaling !== online) {
            s.signaling = online;
            net.onSignaling(online);
        }
    }

    function registered(s) {
        clearTimeout(s.watchdog);
        clearTimeout(s.retry);
        s.retries = 0;
        if (s.host) hostGame(s, true);
        else if (!s.opened) {
            s.opened = true;
            connect(s);
        }
    }

    // A WebSocket can reopen without registering the room. Reuse this peer
    // and its ID, keeping the game and established WebRTC connections alive.
    function reconnect(s, delay) {
        clearTimeout(s.retry);
        clearTimeout(s.watchdog);
        if (s.host) hostGame(s, false);
        s.retry = setTimeout(() => {
            if (s !== current || s.peer.destroyed || !s.peer.disconnected) return;
            s.retries++;
            s.watchdog = setTimeout(() => {
                if (s === current && !s.peer.disconnected) s.peer.disconnect();
            }, 5500);
            s.peer.reconnect();
        }, delay);
    }

    function start(canvas, room, attempt = false, compatibility = false) {
        if (current) end(current);
        const s = current = { host: room === null && !!canvas, canvas, room, attempt, compatibility,
            guests: new Map(), menuOpen: false, retries: 0 };
        if (!s.host && (typeof room !== "string" || !/^[0-9a-f]{32}$/.test(room))) {
            return fail(s, "Invalid room link.");
        }
        if (!window.peerjs?.Peer || !window.RTCPeerConnection || (s.host && !canvas.captureStream)) {
            return fail(s, "This browser does not support co-op.");
        }
        if (s.host) {
            net.onStatus("connecting", "");
            s.timer = setTimeout(() => {
                if (s !== current || s.opened) return;
                hostGame(s, false);
                s.peer.disconnect();
            }, 10000);
        } else {
            joining(s, "Contacting the co-op service…", 10000, "Room service unreachable. Ask the host for a Direct invite.");
        }
        try {
            if (s.host) tapGameAudio(s);
            s.id = code();
            s.target = "rh-host-" + room;
            s.peer = new window.peerjs.Peer((s.host ? "rh-host-" : "rh-guest-") + s.id, peerOptions());
        } catch {
            return fail(s, "Could not start co-op in this browser.");
        }
        const peer = s.peer;
        peer.on("open", () => { if (s === current) registered(s); });
        peer.on("connection", data => incoming(s, data));
        peer.on("call", call => answer(s, call));
        peer.on("close", () => fail(s, "Room closed."));
        peer.on("error", error => {
            if (s !== current) return;
            // PeerJS also reports a single failed candidate or offer here.
            // Keep the room and other players alive. Link errors/timeouts
            // are handled by watch() and the per-guest handshake deadline.
            if (s.opened && error.type === "webrtc") return;
            if (s.opened && error.type === "peer-unavailable") {
                // Several queued candidates can expire for the same offer.
                // Give the host one grace period. Never extend it per packet.
                if (s.host || s.media || s.back || s.missing || s.data?.peerConnection?.remoteDescription) return;
                s.missing = true;
                return joining(s, s.attempt ? "Waiting for the host to reconnect…" : "Room offline. Checking again…",
                    s.attempt ? 4500 : 1500, "Room not found. Ask the host for a fresh link or a Direct invite.");
            }
            if (error.type === "network" || error.type === "socket-error" || error.type === "socket-closed") {
                if (s.host) return hostGame(s, false);
                if (s.opened) return;
                return retryJoin(s, "Room service unreachable. Ask the host for a Direct invite.");
            }
            if (s.host && s.opened && ["server-error", "disconnected", "unavailable-id"].includes(error.type)) return;
            fail(s, error.type === "peer-unavailable"
                ? "Room not found. Check that the host is still playing."
                : "Could not reach the co-op service. Please try again.");
        });
        peer.on("disconnected", () => {
            if (s !== current || !s.opened) return;
            reconnect(s, Math.min(1000 * 2 ** s.retries, 15000));
        });
    }

    window.addEventListener("offline", () => {
        // In particular, a suspended mobile socket can still appear open.
        if (current?.host && current.signaling) current.peer.disconnect();
    });
    window.addEventListener("online", net.refreshSignaling);
    window.document?.addEventListener("visibilitychange", () => {
        if (!document.hidden) net.refreshSignaling();
    });
    window.addEventListener("pagehide", () => net.disconnect());
})();
