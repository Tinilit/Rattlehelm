(() => {
    "use strict";
    const $ = id => document.getElementById(id);
    const net = window.RattleNet;
    const video = $("game");
    const canvas = $("canvas");
    const slots = new Map();
    const events = [];
    const keys = new Set();
    const invite = new URLSearchParams(location.hash.slice(1)).get("join");
    let myId, link, playing = false, timer, slot = 1;
    let aim = [0.8, 0.55], stick = [0, 0];

    // One bounded batch per physics tick. Only the host assigns slots.
    window.RattleParty = {
        hosting: false,
        vitals(stats) {
            net.broadcast({ stats: JSON.parse(stats) });
        },
        drain() {
            return events.length ? JSON.stringify(events.splice(0)) : "";
        }
    };
    const party = window.RattleParty;
    const menu = message => {
        $("options").hidden = false;
        $("loading").hidden = true;
        $("notice").textContent = message;
        $("solo").hidden = $("host").hidden = !!invite;
        $("join").hidden = $("back").hidden = !invite;
    };
    menu(invite ? "Shared screen · Up to four players" : "");
    function leave() {
        net.disconnect();
        if (invite) {
            history.replaceState(null, "", location.href.split("#")[0]);
        }
        location.reload();
    }
    $("cancel").onclick = $("leave").onclick = $("back").onclick = leave;
    $("help").onclick = () => {
        const show = $("instructions").hidden;
        $("instructions").hidden = !show;
        $("help").setAttribute("aria-expanded", String(show));
        if (party.hosting) canvas.focus();
    };
    $("sound").onclick = async () => {
        video.muted = !video.muted;
        await video.play();
        $("sound").textContent = video.muted ? "Enable sound" : "Mute";
    };
    $("copy").onclick = async () => {
        try {
            await navigator.clipboard.writeText(link);
            $("copy").textContent = "Link copied";
            setTimeout(() => $("copy").textContent = "Copy invite", 2000);
        } catch {
            window.prompt("Copy this room link", link);
        }
        canvas.focus();
    };
    function roster() {
        $("players").textContent = "P1 · " + (slots.size + 1) + "/4";
        net.broadcast({ slots: Object.fromEntries(slots) });
    }
    net.onJoin = id => {
        const free = [2, 3, 4].find(n => ![...slots.values()].includes(n));
        if (!free || slots.has(id)) return;
        slots.set(id, free);
        events.push([free, "join"]);
        roster();
    };
    net.onLeave = id => {
        if (!slots.has(id)) return;
        events.push([slots.get(id), "leave"]);
        slots.delete(id);
        roster();
    };
    net.onData = (id, packet) => {
        if (!party.hosting) {
            const values = packet.stats?.[slot];
            if (Array.isArray(values) && values.length === 4 && values.every(Number.isInteger)) {
                const [hp, mana, loaded, reserve] = values;
                $("vitals").hidden = false;
                $("vitals").textContent = hp > 0 ? hp + " HP · " + mana + " MP" +
                    (loaded < 0 ? "" : " · " + loaded + "/" + reserve) : "Down";
            }
            const assigned = packet.slots?.[myId];
            if (![2, 3, 4].includes(assigned)) return;
            slot = assigned;
            $("players").textContent = "P" + slot + " · " + (1 + Object.keys(packet.slots).length) + "/4";
            $("players").style.color = ["", "", "#66ebce", "#98c5ff", "#f79ac4"][slot];
            return;
        }
        const input = packet.input;
        if (events.length >= 64 || !slots.has(id) || !Array.isArray(input) || input.length !== 5 ||
            !input.every(Number.isFinite) || input.some(v => Math.abs(v) > 63)) return;
        events.push([slots.get(id), "input", ...input]);
    };
    function enter() {
        playing = true;
        $("status").remove();
        $("party").hidden = !(party.hosting || myId);
        $("copy").hidden = $("hostKeys").hidden = !party.hosting;
        $("sound").hidden = $("guestKeys").hidden = !myId;
    }
    async function start() {
        $("options").hidden = true;
        $("loading").hidden = false;
        $("notice").textContent = "Entering Market Square…";
        try {
            const engine = new Engine(window.gameConfig);
            await engine.startGame({ canvas, onProgress(current, total) {
                if (total > 0 && $("progress")) $("progress").value = current / total;
            }});
            enter();
            if (party.hosting) $("party").classList.add("leader");
            canvas.focus();
        } catch (error) {
            net.disconnect();
            $("notice").textContent = "Game failed to load. " + error.message;
            $("cancel").textContent = "Retry";
        }
    }
    net.onStatus = (state, info) => {
        if (state === "connecting") {
            $("options").hidden = true;
            $("loading").hidden = false;
            $("notice").textContent = invite ? "Connecting to your party…" : "Opening a room…";
        } else if (state === "hosting") {
            const url = new URL(location.href);
            url.hash = "join=" + info;
            link = url.href;
            party.hosting = true;
            start();
        } else if (state === "joined") {
            myId = info;
            enter();
            setupInput();
        } else if (state === "error") {
            clearInterval(timer);
            if (!playing && !party.hosting) menu(info);
            else {
                $("instructions").textContent = info;
                $("instructions").hidden = false;
                $("help").hidden = $("copy").hidden = true;
            }
        }
    };
    net.onStream = stream => {
        video.hidden = false;
        video.srcObject = stream;
        video.play().catch(() => $("sound").textContent = "Play");
    };
    $("solo").onclick = start;
    $("host").onclick = () => net.host(canvas);
    $("join").onclick = () => net.join(invite);

    function send() {
        const down = code => +keys.has(code);
        const dx = down("KeyD") - down("KeyA") + stick[0];
        const dy = down("KeyS") - down("KeyW") + stick[1];
        const buttons = down("Attack") | down("Heal") << 1 | down("Space") << 2 |
            (down("ShiftLeft") || down("ShiftRight")) << 3 | down("KeyR") << 4 | down("KeyX") << 5;
        net.send({ input: [dx, dy, ...aim, buttons] });
    }
    function point(e) {
        // Undo the video letterbox and the host's Godot aspect=keep bars.
        const w = video.videoWidth || 1280, h = video.videoHeight || 720;
        const scale = Math.min(innerWidth / w, innerHeight / h) * Math.min(w / 1280, h / 720);
        aim = [(e.clientX - innerWidth / 2) / (1280 * scale) + .5,
               (e.clientY - innerHeight / 2) / (720 * scale) + .5];
    }
    function setupInput() {
        const pad = $("pad");
        $("touch").hidden = !matchMedia("(any-pointer:coarse)").matches;
        timer = setInterval(send, 40);
        const bind = (el, action) => {
            const active = new Map();
            el.onpointerdown = e => {
                e.preventDefault();
                el.setPointerCapture(e.pointerId);
                const key = action || (e.button === 2 ? "Heal" : "Attack");
                if (!action) point(e);
                active.set(e.pointerId, key);
                keys.add(key);
                send();
            };
            el.onlostpointercapture = el.onpointerup = el.onpointercancel = e => {
                keys.delete(active.get(e.pointerId));
                active.delete(e.pointerId);
                send();
            };
        };
        video.oncontextmenu = e => e.preventDefault();
        video.onpointermove = point;

        bind(video);
        document.querySelectorAll("[data-key]").forEach(el => bind(el, el.dataset.key));
        function keyboard(e) {
            if (!["KeyW","KeyA","KeyS","KeyD","KeyR","KeyX","Space","ShiftLeft","ShiftRight"].includes(e.code)) return;
            e.preventDefault();
            if (e.repeat) return;
            if (e.type === "keydown") keys.add(e.code);
            else keys.delete(e.code);
            send();
        }
        addEventListener("keydown", keyboard);
        addEventListener("keyup", keyboard);
        pad.onpointerdown = e => {
            pad.setPointerCapture(e.pointerId);
            pad.onpointermove(e);
        };
        pad.onpointermove = e => {
            if (!pad.hasPointerCapture(e.pointerId)) return;
            const box = pad.getBoundingClientRect();
            const dx = e.clientX - box.x - box.width / 2, dy = e.clientY - box.y - box.height / 2;
            const size = Math.max(box.width / 3, Math.hypot(dx, dy));
            stick = [dx/size, dy/size];
            if (Math.abs(stick[0]) > .2) aim = [stick[0] > 0 ? 1 : 0, .58];
            pad.firstChild.style.transform = "translate(" + stick[0]*60 + "%," + stick[1]*60 + "%)";
        };
        pad.onlostpointercapture = () => {
            stick = [0, 0];
            pad.firstChild.style.transform = "";
            send();
        };
        function release() {
            keys.clear();
            pad.onlostpointercapture();
        }
        addEventListener("blur", release);
        document.addEventListener("visibilitychange", release);
    }
})();
