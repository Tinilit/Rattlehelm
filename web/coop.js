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
    let current = null;

    const net = window.RattleNet = {
        onStatus() {}, onJoin() {}, onLeave() {}, onStream() {}, onData() {},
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

    // PeerJS groups the canvas and mixer into one MediaStream. Give the
    // mixer its own stream ID so WebRTC doesn't hold game frames for audio
    // sync. Only the audio stream label changes, never the track or codecs.
    function independentAudio(sdp) {
        return sdp.split(/(?=^m=)/m).map(section => {
            if (!section.startsWith("m=audio ")) return section;
            return section.replace(/^(a=(?:ssrc:\d+ )?msid:)[^\s]+ /gm, "$1rattle-audio ");
        }).join("");
    }

    // Serialize parameter updates. Rapid open/close must leave a sender
    // in the current mode even if the previous update is still pending.
    function updateVideo(s, guest) {
        guest.tuning = (guest.tuning || Promise.resolve()).then(() => {
            if (current === s && s.guests.get(guest.id) === guest) return tuneVideo(guest.call, s.menuOpen);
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
        // The track event fires before the WebRTC answer. Keep every offered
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

    function watch(connection, lost) {
        connection.on("close", lost);
        connection.on("error", lost);
    }

    function accept(s, data) {
        const match = /^rh-guest-([0-9a-f]{32})$/.exec(data.peer);
        if (s !== current || !s.host || !match || data.label !== PROTOCOL ||
                data.serialization !== "raw" || !data.reliable) {
            data.close();
            return;
        }
        const id = match[1];
        const guest = { id, data, inputs: 0, since: performance.now() };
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
        data.on("open", () => {
            if (current !== s || s.guests.has(id)) return data.close();
            if (s.guests.size >= MAX_GUESTS) {
                data.send("full");
                setTimeout(() => data.close(), 300);
                return;
            }
            s.guests.set(id, guest);
            guest.timer = setTimeout(drop, TIMEOUT);
            data.on("data", packet => {
                if (s !== current || s.guests.get(id) !== guest) return;
                if (guest.ready) {
                    if (withinBudget(guest)) receive(id, packet);
                    return;
                }
                if (packet !== "ready") return;
                clearTimeout(guest.timer);
                guest.ready = true;
                const motion = motionChannel(data);
                if (motion) {
                    motion.onmessage = e => receiveMotion(s, guest, e.data);
                    data.send("motion");
                }
                updateVideo(s, guest);
                net.onJoin(id);
            });
            try {
                // Only send video to a guest with an accepted data channel.
                const options = { metadata: data.connectionId };
                if (data.metadata?.independentAudio) options.sdpTransform = independentAudio;
                guest.call = s.peer.call(data.peer, capture(s), options);
                watch(guest.call, drop);
            } catch {
                drop();
            }
        });
    }

    function connect(s) {
        s.sequence = 0;
        const data = s.data = s.peer.connect(s.target, {
            label: PROTOCOL, reliable: true, serialization: "raw",
            metadata: { independentAudio: true }
        });
        watch(data, () => fail(s, "Lost connection to the host."));
        data.on("data", packet => {
            if (s !== current) return;
            if (packet === "full") return fail(s, "Room full. Four players are already connected.");
            if (packet === "motion" && !s.motion) {
                s.motion = motionChannel(data);
                s.anchor = null;
                return;
            }
            if (s.online) receive("host", packet);
        });
    }

    function answer(s, call) {
        if (s !== current || s.host || !s.data || s.call ||
                call.peer !== s.target || call.metadata !== s.data.connectionId) {
            call.close();
            return;
        }
        s.call = call;
        watch(call, () => fail(s, "The game stream ended."));
        call.on("stream", stream => {
            if (current !== s) return;
            // Either track can arrive first. Present both in the same player
            // and keep its mute toggle, including when audio arrives later.
            if (!s.stream) s.stream = stream;
            else if (s.stream !== stream) {
                for (const track of stream.getTracks()) s.stream.addTrack(track);
            }
            if (s.online) return;
            preferRealtimeVideo(call);
            tunePlayback(call);
            function ready() {
                if (current !== s || s.online) return;
                clearTimeout(s.timer);
                tunePlayback(call);
                s.online = true;
                s.data.send("ready");
                net.onStream(s.stream);
                net.onStatus("joined", s.id);
            }
            // PeerJS emits "stream" when SDP is parsed, before a single
            // frame has arrived. Don't spawn a guest on a failed media path.
            const video = stream.getVideoTracks()[0];
            if (!video) return;
            function videoReady() {
                if (s.data.open) ready();
                else s.data.once("open", ready);
            }
            if (video.muted) video.addEventListener("unmute", videoReady, { once: true });
            else videoReady();
        });
        call.answer(); // receive only
    }

    function peerOptions() {
        // Local browser tests use private signaling and relay services.
        if (["localhost", "127.0.0.1", "[::1]"].includes(location.hostname) &&
                window.RattlePeerOptions) return window.RattlePeerOptions;
        // Also offer TCP on the same PeerJS relays for networks without UDP.
        const config = window.peerjs.util.defaultConfig;
        const iceServers = config.iceServers.map(server => {
            const urls = [server.urls].flat();
            const tcp = urls.filter(url => url.startsWith("turn:") && !url.includes("?"))
                .map(url => url + "?transport=tcp");
            return { ...server, urls: urls.concat(tcp) };
        });
        return { config: { ...config, iceServers } };
    }

    function start(canvas, room) {
        if (current) end(current);
        const s = current = { host: room === null && !!canvas, canvas, guests: new Map(), menuOpen: false };
        if (!s.host && (typeof room !== "string" || !/^[0-9a-f]{32}$/.test(room))) {
            return fail(s, "Invalid room link.");
        }
        if (!window.peerjs?.Peer || !window.RTCPeerConnection || (s.host && !canvas.captureStream)) {
            return fail(s, "This browser does not support co-op.");
        }
        net.onStatus("connecting", "");
        s.timer = setTimeout(() => fail(s, "Connection timed out. Check the room link or network."), TIMEOUT);
        try {
            if (s.host) tapGameAudio(s);
            s.id = code();
            s.target = "rh-host-" + room;
            s.peer = new window.peerjs.Peer((s.host ? "rh-host-" : "rh-guest-") + s.id, peerOptions());
        } catch {
            return fail(s, "Could not start co-op in this browser.");
        }
        const peer = s.peer;
        peer.on("open", () => {
            if (s !== current || s.opened) return;
            s.opened = true;
            if (!s.host) return connect(s);
            clearTimeout(s.timer);
            net.onStatus("hosting", s.id);
        });
        peer.on("connection", data => accept(s, data));
        peer.on("call", call => answer(s, call));
        peer.on("close", () => fail(s, "Room closed."));
        peer.on("error", error => {
            if (s.host && s.opened && error.type === "peer-unavailable") return;
            if (s.opened && (error.type === "network" || error.type === "socket-error")) return;
            fail(s, error.type === "peer-unavailable"
                ? "Room not found. Check that the host is still playing."
                : "Could not reach the co-op service. Please try again.");
        });
        peer.on("disconnected", () => {
            if (s !== current || !s.opened) return;
            // WebRTC sessions survive loss of signaling. Reconnect the
            // existing PeerServer ID so new guests can still join.
            s.retry = setTimeout(() => {
                if (current === s && peer.disconnected && !peer.destroyed) peer.reconnect();
            }, 2000);
        });
    }

    window.addEventListener("pagehide", () => net.disconnect());
})();
