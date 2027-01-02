(() => {
    "use strict";
    const $ = id => document.getElementById(id);
    const net = window.RattleNet;
    const video = $("game");
    const canvas = $("canvas");
    const fire = $("friendly-fire");
    const direct = $("direct-room");
    const slots = new Map();
    const lastVitals = new Map();
    const colours = ["", "#ffcd71", "#66ebce", "#98c5ff", "#f79ac4"];
    const hud = $("vitals");
    const quickButtons = [1, 2, 3, 4].map(n => $("quick-" + n));
    const events = [];
    const samples = new Map();
    function queue(event) {
        // Keep the latest point per player between button events. Even a
        // burst of mouse motion must leave queue space for the releases.
        if (event[1] === "action" && event[2] === "pointer" && event[5] === 0) {
            const key = "pointer" + event[0];
            const last = samples.get(key);
            if (last) {
                last[3] = event[3];
                last[4] = event[4];
                return;
            }
            samples.set(key, event);
        } else {
            // An action or roster change must see the input that preceded it.
            samples.clear();
        }
        events.push(event);
    }
    function queueInput(slot, input) {
        if (!slot || menuOwner || !Array.isArray(input) || input.length !== 5 ||
                !input.every(Number.isFinite) || input.some(v => Math.abs(v) > 31) ||
                !Number.isInteger(input[4]) || input[4] < 0) return;
        const last = samples.get(slot);
        if (last && last[6] === input[4] && Math.sign(last[2]) === Math.sign(input[0]) &&
                Math.sign(last[3]) === Math.sign(input[1])) {
            // Catch up to the latest aim/analog position in one simulation
            // tick. Preserve short taps, including press+release in one tick.
            for (let i = 0; i < 4; i++) last[i + 2] = input[i];
        } else if (events.length < 64) {
            const event = [slot, "input", ...input];
            samples.set(slot, event);
            events.push(event);
        }
    }
    let menuOwner = 0, sharedBag = false, hostDrag = null;
    const readInvite = () => new URLSearchParams(location.hash.slice(1));
    let params = readInvite();
    let invite = params.get("join");
    let myId, link, playing = false, timer, slot = 1;

    // Keep the shared camera at 16:9 and both dimensions even for the video
    // encoder. One unit is 32 × 18 pixels, from 720p to 1080p.
    const HD = 40, FULL_HD = 60;
    let budget = FULL_HD, monitor = 0;
    function fitCanvas() {
        const physical = Math.min(innerWidth / 32, innerHeight / 18) * devicePixelRatio;
        const ceiling = matchMedia("(pointer: coarse)").matches ? HD :
            Math.max(HD, Math.min(FULL_HD, Math.round(physical)));
        const units = Math.min(ceiling, budget);
        if (canvas.width !== 32 * units || canvas.height !== 18 * units) {
            canvas.width = 32 * units;
            canvas.height = 18 * units;
        }
    }

    // The capture track follows canvas resizes. Reduce rendering work only
    // for sustained slow frames, then require a longer recovery to scale up.
    function watchFrames() {
        if (monitor) return;
        let since = performance.now(), frames = 0, stable = 0;
        function sample(now) {
            if (!slots.size) {
                monitor = 0;
                budget = FULL_HD;
                fitCanvas();
                return;
            }
            monitor = requestAnimationFrame(sample);
            if (document.hidden || now - since > 5000) {
                since = now;
                stable = frames = 0;
                return;
            }
            frames++;
            if (now - since < 2500) return;
            const fps = frames * 1000 / (now - since);
            since = now;
            frames = 0;
            stable = fps >= 55 ? stable + 1 : 0;
            if (fps < 40 && canvas.width > 32 * HD) {
                budget = fps < 25 ? HD : Math.max(HD, canvas.width / 32 - 10);
                fitCanvas();
            } else if (stable >= 6 && budget < FULL_HD) {
                stable = 0;
                budget = Math.min(FULL_HD, budget + 10);
                fitCanvas();
            }
        }
        monitor = requestAnimationFrame(sample);
    }

    function showHud() {
        hud.hidden = !playing || !hud.dataset.slot || (!!menuOwner && !sharedBag);
    }
    function line(id, text = "") {
        const item = $(id);
        if (item.textContent !== text) item.textContent = text;
    }
    function meter(id, value, maximum) {
        line(id, value + "/" + maximum);
        $(id).parentNode.style.setProperty("--fill", Math.max(0, Math.min(100, 100 * value / maximum)) + "%");
    }
    function showQuickSlots(stats) {
        quickButtons.forEach((button, index) => {
            const item = stats.quickSlots?.[index];
            const id = /^[a-z_]+$/.test(item?.id || "") ? item.id : "";
            const count = id ? String(item.count) : "";
            button.disabled = !id || !(item.count > 0 && stats.hp > 0);
            if (button.dataset.item === id && button.dataset.count === count) return;
            button.dataset.item = id;
            button.dataset.count = count;
            button.style.backgroundImage = id ? 'url("consumables/' + id.replaceAll("_", "-") + '.svg")' : "";
            const label = id ? item.name + " ×" + count : "Choose an item in the bag";
            button.title = (index + 1) + " · " + label;
            button.setAttribute("aria-label", button.title);
        });
    }
    function drawHud(stats) {
        if (typeof stats.friendlyFire === "boolean") {
            fire.hidden = false;
            fire.setAttribute("aria-pressed", String(stats.friendlyFire));
            line("fire-state", stats.friendlyFire ? "On" : "Off");
        }
        hud.dataset.slot = String(stats.slot);
        $("hero-slot").style.color = colours[stats.slot];
        line("hero-slot", "P" + stats.slot);
        line("gear", stats.gear.replace(/ {4,}/g, " · "));
        line("supplies", stats.gold + " gold");
        showQuickSlots(stats);
        meter("hp", stats.hp, stats.maxHp);
        meter("mp", stats.mana, stats.maxMana);
        line("cost", stats.cost);
        line("ammo", stats.ammo.replace(/ {4,}/g, "  ·  "));
        line("hints", stats.actions);
        line("activity", stats.hp <= 0 ? "Down" : stats.status || (stats.running === false ? "Walk" : ""));
        line("pickup", stats.loot);
        showHud();
    }

    // Only the host assigns slots. Never bake one player's HUD into the video.
    window.RattleParty = {
        hosting: false,
        vitals(target, json) {
            if (lastVitals.get(target) === json) return;
            const stats = JSON.parse(json);
            if (target === 1) {
                drawHud(stats);
                lastVitals.set(target, json);
            } else for (const [id, assigned] of slots) {
                if (assigned === target && net.sendTo(id, { stats })) lastVitals.set(target, json);
            }
        },
        menu(owner, shared) {
            setMenu(owner, shared);
            net.menuMode(!!menuOwner);
            net.broadcast({ menu: owner, sharedBag });
        },
        tools(target, json) {
            net.broadcast({ tools: [target, JSON.parse(json)] });
        },
        drain() {
            if (!events.length) return "";
            const batch = JSON.stringify(events);
            events.length = 0;
            samples.clear();
            return batch;
        }
    };
    const party = window.RattleParty;
    quickButtons.forEach((button, index) => {
        button.onclick = () => {
            if (button.disabled || menuOwner) return;
            if (party.hosting) {
                queue([1, "action", "quick", index]);
                canvas.focus();
            } else if (myId) RattleGuest.quick(index);
        };
    });
    function setMenu(owner, shared) {
        if (owner !== menuOwner || !shared) hostDrag = null;
        menuOwner = owner;
        sharedBag = !!owner && shared === true;
        for (const button of quickButtons) button.tabIndex = sharedBag ? -1 : 0;
        showHud();
        video.dataset.menuOwner = String(owner);
        video.dataset.sharedBag = String(sharedBag);
        const watching = !!owner && owner !== slot;
        $("bag").hidden = watching;
        $("bag").textContent = owner ? "Close" : "Shared bag · X";
        $("waiting").hidden = !watching;
        $("waiting").textContent = "P" + owner + (sharedBag ? " · Drag to sort" : " · Menu");
        if (myId) RattleGuest.mode(owner, slot, sharedBag);
    }

    // When a guest opens the bag, route P1's drag through the same slot-
    // checked path as remote players. Native mouse events would move the
    // guest's paper doll or take over the guest's current drag.
    function cancelHostDrag() {
        if (hostDrag === null) return;
        hostDrag = null;
        queue([1, "action", "cancel_drag"]);
    }
    function hostPointer(e) {
        if (e.type === "pointerdown") {
            if (hostDrag !== null || e.button !== 0) return;
            hostDrag = e.pointerId;
            canvas.setPointerCapture(hostDrag);
        } else if (hostDrag !== e.pointerId) return;
        if (e.type === "pointercancel" || e.type === "lostpointercapture") return cancelHostDrag();
        const rect = canvas.getBoundingClientRect();
        const norm = n => Math.max(0, Math.min(1, n));
        const x = norm((e.clientX - rect.left) / rect.width);
        const y = norm((e.clientY - rect.top) / rect.height);
        const move = e.type === "pointermove";
        queue([1, "action", "pointer", x, y, move ? 0 : 1, e.type === "pointerdown", false]);
        if (e.type === "pointerup") hostDrag = null;
    }
    addEventListener("blur", () => {
        if (party.hosting && menuOwner === 1 && sharedBag) queue([1, "action", "cancel_drag"]);
        else cancelHostDrag();
    });
    for (const type of ["keydown","mousedown","mouseup","mousemove","wheel","pointerdown","pointermove",
        "pointerup","pointercancel","lostpointercapture","touchstart","touchmove","touchend","touchcancel"]) {
        addEventListener(type, e => {
            if (type === "keydown" && direct.open) {
                // Preserve native paste and dialog keys without firing game shortcuts.
                e.stopImmediatePropagation();
                return;
            }
            if (!party.hosting || menuOwner < 2 || (e.target !== canvas && type !== "keydown")) return;
            e.stopImmediatePropagation();
            e.preventDefault();
            if (sharedBag && type.includes("pointer")) hostPointer(e);
        }, { capture: true, passive: false });
    }
    function toggleBag() {
        if (menuOwner && menuOwner !== slot) return;
        const op = menuOwner ? "close" : "inventory";
        if (party.hosting) {
            queue([1, "action", op]);
            canvas.focus();
        } else if (myId) net.send({ action: [op] });
    }
    $("bag").onclick = toggleBag;
    addEventListener("keydown", e => {
        if (!playing || e.code !== "KeyX" || $("training").open || direct.open || !(party.hosting || myId)) return;
        e.stopImmediatePropagation();
        e.preventDefault();
        if (!e.repeat) toggleBag();
    }, true);
    const menu = message => {
        $("options").hidden = false;
        $("loading").hidden = true;
        $("notice").textContent = message;
        $("solo").hidden = $("host").hidden = !!invite;
        $("join").hidden = $("back").hidden = !invite;
    };
    let finishFrame;
    function discardStream() {
        $("reply").hidden = true;
        $("reply-code").value = "";
        finishFrame?.(new Error("Game stream cancelled."));
        video.srcObject = null;
        video.hidden = true;
    }
    const lobby = () => menu(!invite ? "" : params.has("direct")
        ? "Direct invite · Join to get a private reply code for your host."
        : "Shared screen · Up to four players");
    lobby();
    function leave() {
        net.disconnect();
        if (invite) {
            history.replaceState(null, "", location.href.split("#")[0]);
        }
        location.reload();
    }
    $("leave").onclick = $("back").onclick = leave;
    fire.onclick = () => {
        if (!party.hosting) return;
        queue([1, "friendly_fire", fire.getAttribute("aria-pressed") !== "true"]);
        canvas.focus();
    };
    $("cancel").onclick = () => {
        if (!invite) return leave();
        net.disconnect();
        discardStream();
        lobby();
    };
    // A second invite opened in this tab can change only the URL fragment.
    // Stop any pending join, but never interrupt a game already in progress.
    addEventListener("hashchange", () => {
        const incoming = readInvite();
        const next = incoming.get("join");
        if (playing || party.hosting || (!invite && $("options").hidden)) return;
        if (next === invite && incoming.get("direct") === params.get("direct")) return;
        if (!next) return leave(); // The lightweight invite page needs the game runtime.
        net.disconnect();
        discardStream();
        params = incoming;
        invite = next;
        document.documentElement.classList.add("invite");
        lobby();
    });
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
    let signaling = true;
    net.onSignaling = online => {
        signaling = online;
        $("copy").textContent = online ? "Copy invite" : "Reconnecting…";
        $("copy").title = online ? "" : "Room service offline. Click for a direct invite.";
    };
    $("copy").onclick = async () => {
        if (!signaling) {
            net.refreshSignaling?.();
            return openDirect();
        }
        try {
            await navigator.clipboard.writeText(link);
            if (signaling) $("copy").textContent = "Link copied";
            setTimeout(() => { if (signaling) $("copy").textContent = "Copy invite"; }, 2000);
        } catch {
            window.prompt("Copy this room link", link);
        }
        canvas.focus();
    };

    // Only the two participants exchange these codes, outside the room service.
    async function copyPrivate(input, button) {
        const text = input.value;
        if (!text) return;
        try {
            await navigator.clipboard.writeText(text);
            if (input.value === text) button.textContent = "Copied";
        } catch {
            if (input.value !== text) return;
            input.focus();
            input.select();
            button.textContent = "Copy manually";
        }
    }
    $("reply-copy").onclick = () => copyPrivate($("reply-code"), $("reply-copy"));
    $("direct-copy").onclick = () => copyPrivate($("direct-link"), $("direct-copy"));
    net.onReply = code => {
        if (playing || !params.has("direct") || $("loading").hidden) return;
        $("reply-code").value = code;
        $("reply-copy").textContent = "Copy reply";
        $("reply").hidden = false;
        $("notice").textContent = "Stay here. You’ll join when the host enters your code.";
    };

    let generation = 0;
    function clearDirect() {
        generation++;
        $("direct-link").value = $("direct-answer").value = "";
        $("direct-copy").textContent = "Copy link";
        $("direct-copy").disabled = $("direct-answer").disabled = $("direct-connect").disabled = true;
    }
    function closeDirect(joined) {
        clearDirect();
        direct.close();
        if (!joined) net.cancelDirectInvite();
        canvas.focus();
    }
    net.onDirectStatus = (state, message) => {
        if (!direct.open) return;
        if (state === "joined") return closeDirect(true);
        clearDirect();
        $("direct-status").textContent = message;
        $("direct-connect").hidden = true;
        $("direct-new").hidden = false;
    };
    async function openDirect() {
        if (!direct.open) direct.showModal();
        clearDirect();
        const current = generation;
        $("direct-new").hidden = true;
        $("direct-connect").hidden = false;
        $("direct-status").textContent = "Preparing a private link…";
        try {
            const {id, offer} = await net.createDirectInvite();
            if (generation !== current) return;
            const url = new URL(location.href);
            url.hash = "join=" + id + "&direct=" + offer;
            $("direct-link").value = url.href;
            $("direct-copy").disabled = $("direct-answer").disabled = $("direct-connect").disabled = false;
            $("direct-status").textContent = "Your friend has 3 minutes to reply.";
        } catch (error) {
            if (generation === current) net.onDirectStatus("error", error.message);
        }
    }
    $("direct").onclick = $("direct-new").onclick = openDirect;
    $("direct-close").onclick = () => closeDirect(false);
    direct.oncancel = e => {
        e.preventDefault();
        closeDirect(false);
    };
    $("direct-connect").onclick = async () => {
        const answer = $("direct-answer").value.trim();
        if (!answer) {
            $("direct-status").textContent = "Paste your friend’s reply code first.";
            return $("direct-answer").focus();
        }
        const current = generation;
        $("direct-connect").disabled = $("direct-answer").disabled = true;
        $("direct-status").textContent = "Connecting your friend…";
        try {
            await net.acceptDirectReply(answer);
        } catch (error) {
            if (generation !== current) return;
            $("direct-status").textContent = error.message;
            $("direct-connect").disabled = $("direct-answer").disabled = false;
            $("direct-answer").select();
        }
    };
    function roster() {
        $("players").textContent = "P1 · " + (slots.size + 1) + "/4";
        net.broadcast({ slots: Object.fromEntries(slots), menu: menuOwner, sharedBag });
    }
    net.onJoin = id => {
        const free = [2, 3, 4].find(n => ![...slots.values()].includes(n));
        if (!free || slots.has(id)) return;
        slots.set(id, free);
        if (slots.size === 1) watchFrames();
        queue([free, "join"]);
        roster();
    };
    net.onLeave = id => {
        if (!slots.has(id)) return;
        lastVitals.delete(slots.get(id));
        queue([slots.get(id), "leave"]);
        slots.delete(id);
        roster();
    };
    net.onData = (id, packet) => {
        if (!party.hosting) {
            const assigned = packet.slots?.[myId];
            if ([2, 3, 4].includes(assigned)) slot = assigned;
            if (Number.isInteger(packet.menu)) setMenu(packet.menu, packet.sharedBag);
            if (packet.tools?.[0] === slot) RattleGuest.training(packet.tools[1]);
            if (slot !== 1 && packet.stats?.slot === slot) {
                drawHud(packet.stats);
                RattleGuest.stats(packet.stats);
            }
            if (slot === 1 || !assigned) return;
            $("players").textContent = "P" + slot + " · " + (1 + Object.keys(packet.slots).length) + "/4";
            $("players").style.color = colours[slot];
            return;
        }
        if (packet.action && events.length < 64 && slots.has(id) && RattleGuest.valid(packet.action)) {
            queue([slots.get(id), "action", ...packet.action]);
            return;
        }
        queueInput(slots.get(id), packet.input);
    };
    function enter() {
        playing = true;
        $("status").remove();
        showHud();
        $("party").hidden = !(party.hosting || myId);
        fire.disabled = !party.hosting;
        fire.title = party.hosting ? "Toggle friendly fire for everyone" : "The host controls friendly fire";
        $("copy").hidden = $("direct").hidden = $("hostKeys").hidden = !party.hosting;
        $("sound").hidden = $("guestKeys").hidden = !myId;
    }
    async function start() {
        $("options").hidden = true;
        $("loading").hidden = false;
        $("notice").textContent = "Entering the Adventurers’ Guild…";
        try {
            const config = { ...window.gameConfig };
            if (party.hosting) {
                // Render the whole playfield independent of the host's window.
                // Keep the CSS box exactly on the image for Godot pointer input.
                fitCanvas();
                window.addEventListener("resize", fitCanvas);
                canvas.style.width = "min(100vw, 177.777778vh)";
                canvas.style.height = "min(100vh, 56.25vw)";
                canvas.style.margin = "auto";
                config.canvasResizePolicy = 0;
            }
            const engine = new Engine(config);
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
            if (invite) discardStream();
            $("options").hidden = true;
            $("loading").hidden = false;
            $("notice").textContent = info || (invite ? "Connecting to your party…" : "Opening a room…");
        } else if (state === "hosting") {
            const url = new URL(location.href);
            url.hash = "join=" + info;
            link = url.href;
            party.hosting = true;
            start();
        } else if (state === "joined") {
            myId = info;
            enter();
            timer = RattleGuest.start();
            setMenu(menuOwner, sharedBag);
        } else if (state === "error") {
            if (!playing && !party.hosting) {
                discardStream();
                return menu(info);
            }
            clearInterval(timer);
            $("bag").hidden = true;
            $("instructions").textContent = info;
            $("instructions").hidden = false;
            if (direct.open) closeDirect(false);
            $("help").hidden = $("copy").hidden = $("direct").hidden = true;
        }
    };
    // A paused stream can already have a decoded frame. Wait for both the
    // browser's permission to play and actual video before joining the game.
    net.onStream = (stream, onBlocked) => new Promise((resolve, reject) => {
        discardStream();
        const play = $("play");
        const notice = $("notice").textContent;
        let started = false;
        const finish = finishFrame = error => {
            if (finishFrame !== finish) return;
            play.hidden = true;
            play.onclick = null;
            video.onloadeddata = video.onplaying = video.onerror = finishFrame = null;
            if (error) reject(error);
            else resolve();
        };
        function checkFrame() {
            if (started && !video.paused && video.readyState >= 2 && video.videoWidth) finish();
        }
        async function playMuted() {
            if (finishFrame !== finish) return;
            play.hidden = true;
            $("notice").textContent = notice;
            video.muted = true;
            try {
                await video.play();
            } catch (error) {
                if (finishFrame !== finish) return;
                if (error.name !== "NotAllowedError") return finish(error);
                // The party bar (including sound controls) is still hidden.
                $("notice").textContent = "Your browser paused the game stream. Choose Play game to join.";
                play.hidden = false;
                onBlocked?.();
                onBlocked = null;
                return;
            }
            started = true;
            checkFrame();
        }
        play.onclick = playMuted;
        video.onloadeddata = video.onplaying = checkFrame;
        video.onerror = () => finish(new Error("Could not decode the game stream."));
        video.hidden = false;
        video.srcObject = stream;
        playMuted();
    });
    $("solo").onclick = start;
    $("host").onclick = () => net.host(canvas);
    $("join").onclick = () => params.has("direct")
        ? net.joinDirect(invite, params.get("direct")) : net.join(invite);

})();
