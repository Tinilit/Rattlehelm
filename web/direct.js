// Manual signaling for one friend. Only the data channel is negotiated
// out of band. Video, audio and controls then use the usual co-op protocol.
(() => {
    "use strict";
    const LIMIT = 12288;

    async function pack(description) {
        const bytes = new TextEncoder().encode(JSON.stringify(description));
        if (bytes.length > LIMIT) throw new Error("Connection details too large.");
        const zip = !!window.CompressionStream && !!window.DecompressionStream;
        const body = zip ? new Uint8Array(await new Response(new Blob([bytes]).stream()
            .pipeThrough(new CompressionStream("deflate"))).arrayBuffer()) : bytes;
        return (zip ? "RH1Z" : "RH1U") + btoa(String.fromCharCode(...body))
            .replaceAll("+", "-").replaceAll("/", "_").replace(/=+$/, "");
    }

    async function unpack(code, type, id) {
        if (typeof code !== "string" || code.length > 2 * LIMIT || !/^RH1[UZ][\w-]+$/.test(code)) {
            throw new Error("Invalid code.");
        }
        const bytes = Uint8Array.from(atob(code.slice(4).replaceAll("-", "+").replaceAll("_", "/")),
            c => c.charCodeAt(0));
        let source = new Blob([bytes]).stream();
        if (code[3] === "Z") source = source.pipeThrough(new DecompressionStream("deflate"));
        const reader = source.getReader();
        const decoded = new Uint8Array(LIMIT);
        let length = 0;
        while (true) {
            const {value, done} = await reader.read();
            if (done) break;
            if (length + value.length > LIMIT) {
                await reader.cancel();
                throw new Error("Oversized code.");
            }
            decoded.set(value, length);
            length += value.length;
        }
        const desc = JSON.parse(new TextDecoder().decode(decoded.subarray(0, length)));
        if (desc.type !== type || desc.id !== id || typeof desc.sdp !== "string" ||
                desc.sdp.match(/^m=/gm)?.length !== 1 || !/^m=application /m.test(desc.sdp)) {
            throw new Error("Wrong invitation.");
        }
        return desc;
    }

    // Include all gathered candidates because the two codes are the only
    // signaling messages. A slow STUN endpoint must not block a LAN game.
    function gather(pc) {
        return new Promise(resolve => {
            const timer = setTimeout(done, 4500);
            function done() {
                clearTimeout(timer);
                pc.removeEventListener("icegatheringstatechange", check);
                resolve();
            }
            function check() {
                if (pc.iceGatheringState === "complete") done();
            }
            pc.addEventListener("icegatheringstatechange", check);
            check();
        });
    }

    // The small interface shared with PeerJS DataConnection keeps the
    // admission gate, rate limits and input handling identical for both.
    window.RattleDirect = class extends EventTarget {
        constructor(config, protocol, id) {
            super();
            this.id = id;
            this.metadata = { sharedMedia: true, returnPath: true };
            const pc = this.peerConnection = new RTCPeerConnection(config);
            const dc = this.dataChannel = pc.createDataChannel(protocol, {negotiated: true, id: 0});
            dc.onopen = () => this.dispatchEvent(new Event("open"));
            dc.onmessage = e => this.dispatchEvent(new CustomEvent("data", {detail: e.data}));
            dc.onerror = dc.onclose = () => this.close();
            pc.onconnectionstatechange = () => {
                if (pc.connectionState === "failed") this.close();
            };
        }

        on(type, fn) { this.addEventListener(type, e => fn(e.detail)); }
        once(type, fn) { this.addEventListener(type, e => fn(e.detail), {once: true}); }
        get open() { return !this.closed && this.dataChannel.readyState === "open"; }
        send(packet) { if (this.open) this.dataChannel.send(packet); }
        close() {
            if (this.closed) return;
            this.closed = true;
            this.dataChannel.close();
            this.peerConnection.close();
            this.dispatchEvent(new Event("close"));
        }

        async remote(code, type) {
            const desc = await unpack(code, type, this.id);
            await this.peerConnection.setRemoteDescription({type, sdp: desc.sdp});
        }

        async local() {
            const pc = this.peerConnection;
            await pc.setLocalDescription();
            await gather(pc);
            const {type, sdp} = pc.localDescription;
            if (!/^a=candidate:/m.test(sdp)) throw new Error("No network route. Try another network.");
            return pack({id: this.id, type, sdp});
        }
    };
})();
