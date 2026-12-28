// Guest controls and personal HUD. Only the host chooses a sender's slot,
// resolves ownership and runs item operations in Godot.
(() => {
    "use strict";
    const $ = id => document.getElementById(id);
    const net = window.RattleNet;
    const video = $("game");
    const panel = $("training");
    const touch = matchMedia("(any-pointer:coarse)").matches;
    const actions = {
        Tab: "inventory", KeyJ: "recipes", KeyI: "workshop", KeyF: "interact", KeyQ: "potion",
        CapsLock: "pace", KeyC: "stance", KeyK: "getup", KeyL: "cheat", Backspace: "restart", KeyV: "tools"
    };
    const aliases = { ArrowUp: "KeyW", ArrowDown: "KeyS", ArrowLeft: "KeyA", ArrowRight: "KeyD" };
    const simple = new Set([...Object.values(actions), "auto", "thrust", "close", "main", "cancel"]);
    const valid = a => {
        if (!Array.isArray(a)) return false;
        const [op, arg, n, button, pressed, double] = a;
        if (a.length === 1) return simple.has(op);
        if (a.length === 2 && op === "key") return typeof arg === "string" && arg.length < 16;
        if (a.length === 2 && (op === "hotbar" || op === "cycle")) return Number.isInteger(arg) && Math.abs(arg) <= 10;
        if (a.length === 3 && op === "training") return typeof arg === "string" && arg.length < 16 &&
            Number.isInteger(n) && Math.abs(n) <= 64;
        return a.length === 6 && op === "pointer" && [arg,n].every(v => Number.isFinite(v) && v >= 0 && v <= 1) &&
            Number.isInteger(button) && button >= 0 && button <= 5 && typeof pressed === "boolean" && typeof double === "boolean";
    };
    const action = (...fields) => net.send({ action: fields });
    const keys = new Set(), padKeys = new Set();
    let aim = [.8, .55], stick = [0,0], gamepad = [0,0];
    let editing = false, blocked = false, hint = "", lastClick, lastMove = 0;
    let menuOwner, playerSlot, trading;
    let lastInput = [], sentAt = -Infinity, sampledAt = -Infinity, pending;
    const point = e => {
        const scale = Math.min(innerWidth / 1280, innerHeight / 720);
        const norm = n => Math.max(0, Math.min(1, n + .5));
        aim = [norm((e.clientX - innerWidth/2) / (1280*scale)), norm((e.clientY - innerHeight/2) / (720*scale))];
    };
    function send(force = false) {
        if (blocked || panel.open) return;
        const down = code => +(keys.has(code) || padKeys.has(code));
        const dx = down("KeyD") - down("KeyA") + stick[0] + gamepad[0];
        const dy = down("KeyS") - down("KeyW") + stick[1] + gamepad[1];
        const buttons = down("Attack") | down("Heal") << 1 | down("Space") << 2 |
            (down("ShiftLeft") || down("ShiftRight")) << 3 | down("KeyR") << 4 | down("KeyX") << 5;
        const input = [dx, dy, ...aim, buttons];
        const now = performance.now();
        const changed = input.some((v, i) => v !== lastInput[i]);
        if (!force && !changed && now - sentAt < 100) return;
        // Send the first aim update right away and keep only the latest
        // position within each 16 ms window. Never defer a press or a stop.
        const edge = buttons !== lastInput[4] || Math.sign(dx) !== Math.sign(lastInput[0]) ||
            Math.sign(dy) !== Math.sign(lastInput[1]);
        if (!force && !edge && now - sampledAt < 16) {
            if (pending === undefined) pending = setTimeout(() => {
                pending = undefined;
                send();
            }, Math.ceil(16 - (now - sampledAt)));
            return;
        }
        clearTimeout(pending);
        pending = undefined;
        // Thrust is a separate action. Put its aim on the same ordered
        // channel first, even if an earlier motion sample had that aim.
        if (!net.send(force ? { input, force } : { input })) return;
        if (!edge && changed) sampledAt = now;
        lastInput = input;
        sentAt = now;
    }
    function centerStick() {
        stick = [0,0];
        $("pad").firstChild.style.transform = "";
    }
    function release() {
        // Losing focus or opening a panel is not a charged trigger release.
        if (lastInput[4] & 1) action("cancel");
        keys.clear();
        padKeys.clear();
        gamepad = [0,0];
        centerStick();
        send();
    }
    function mode(owner, slot, paused) {
        // A roster refresh repeats the current mode when someone else joins.
        if (owner === menuOwner && slot === playerSlot && paused === trading) return;
        menuOwner = owner;
        playerSlot = slot;
        trading = paused;
        editing = !!owner && owner === slot;
        blocked = paused || !!owner;
        if (blocked) panel.close();
        release();
        lastClick = null;
        video.classList.toggle("editing", editing);
        $("bag").hidden = blocked && !editing;
        $("bag").textContent = editing ? "Close" : "Bag";
        $("touch").hidden = !touch || blocked;
        $("assist").hidden = blocked;
        $("interaction").hidden = blocked || !hint;
    }
    function stats({ hint: label, auto }) {
        $("assist").setAttribute("aria-pressed", String(auto));
        hint = label;
        $("interaction").textContent = hint + (touch ? "" : " · F");
        $("interaction").hidden = !hint || blocked;
    }
    function keyboard(e) {
        if (panel.open) {
            if (e.code === "KeyV" && e.type === "keydown") panel.close();
            return;
        }
        if (editing) {
            e.preventDefault();
            if (!e.repeat && e.type === "keydown") {
                if (e.code === "Escape") action("close");
                else action("key", e.code);
            }
            return;
        }
        if (blocked) return;
        const code = aliases[e.code] || e.code;
        const digit = /^Digit[0-9]$/.test(code);
        if (actions[code] || digit) {
            e.preventDefault();
            if (!e.repeat && e.type === "keydown") {
                if (digit) action("hotbar", (+code.at(-1) + 9) % 10);
                else action(actions[code]);
            }
            return;
        }
        if (!["KeyW","KeyA","KeyS","KeyD","KeyR","KeyX","Space","ShiftLeft","ShiftRight"].includes(code)) return;
        e.preventDefault();
        if (e.repeat) return;
        if (e.type === "keydown") keys.add(code);
        else keys.delete(code);
        send();
    }
    function bind(el, key) {
        const active = new Map();
        el.onpointerdown = e => {
            e.preventDefault();
            if (blocked && !editing) return;
            el.setPointerCapture(e.pointerId);
            if (!key) point(e);
            if (editing) {
                const index = e.button === 2 ? 2 : 1;
                const double = index === 1 && !!lastClick && e.timeStamp - lastClick.time < 420 &&
                    Math.hypot(e.clientX - lastClick.x, e.clientY - lastClick.y) < 12;
                lastClick = index === 1 && !double ? { time: e.timeStamp, x: e.clientX, y: e.clientY } : null;
                active.set(e.pointerId, index);
                action("pointer", ...aim, index, true, double);
                return;
            }
            if (e.button === 1) {
                send(true);
                return action("thrust");
            }
            const name = key || (e.button === 2 ? "Heal" : "Attack");
            active.set(e.pointerId, name);
            keys.add(name);
            send();
        };
        el.onlostpointercapture = el.onpointerup = el.onpointercancel = e => {
            const name = active.get(e.pointerId);
            if (!name) return;
            active.delete(e.pointerId);
            if (typeof name === "number") {
                point(e);
                if (editing) action("pointer", ...aim, name, false, false);
            } else {
                keys.delete(name);
                send();
            }
        };
    }
    function training([loadouts, attacks, reactions]) {
        if (blocked) return;
        release();
        const settings = $("settings");
        settings.replaceChildren();
        for (const [op, options] of Object.entries({loadout: loadouts, attack: attacks, reaction: reactions, speed: ["100%", "50%", "25%"]})) {
            const select = document.createElement("select");
            select.add(new Option("Choose " + op, ""));
            options.forEach((text, i) => {
                if (text) select.add(new Option(text, String(i)));
            });
            select.onchange = () => {
                if (select.value) action("training", op, +select.value);
            };
            settings.append(select);
        }
        for (const [op, text] of Object.entries({target:"Switch target", heal:"Restore", player:"Hit me", opponent:"Hit opponent",
                impulse:"Reverse impulse", effects:"Effects", bones:"Skeleton", hitboxes:"Hitboxes"})) {
            const button = document.createElement("button");
            button.textContent = text;
            button.onclick = () => action("training", op, 0);
            settings.append(button);
        }
        panel.showModal();
    }
    let previous = [], padIndex;
    function resetPad() {
        previous = [];
        padIndex = undefined;
        gamepad = [0,0];
        padKeys.clear();
    }
    function pollPad() {
        const pad = navigator.getGamepads?.().find(p => p?.mapping === "standard");
        if (pad?.index !== padIndex) {
            resetPad();
            padIndex = pad?.index;
        }
        if (!pad || document.hidden || panel.open) return;
        const buttons = pad.buttons.map(b => b.pressed);
        const edge = i => buttons[i] && !previous[i];
        if (editing) {
            for (const [i, key] of [[0,"Enter"],[12,"ArrowUp"],[13,"ArrowDown"],[14,"ArrowLeft"],[15,"ArrowRight"]]) {
                if (edge(i)) action("key",key);
            }
            if (edge(1) || edge(4)) action("close");
        } else if (!blocked) {
            const axis = i => Math.abs(pad.axes[i]) > .2 ? pad.axes[i] : 0;
            gamepad = [axis(0) + +buttons[15] - +buttons[14], axis(1) + +buttons[13] - +buttons[12]];
            if (axis(2) || axis(3)) aim = [.5 + .5*axis(2), .5 + .5*axis(3)];
            for (const [i,key] of [[0,"Attack"],[1,"KeyR"],[2,"Heal"],[6,"ShiftLeft"],[10,"Space"]]) {
                if (buttons[i] !== previous[i]) buttons[i] ? padKeys.add(key) : padKeys.delete(key);
            }
            if (edge(3) || edge(11)) send(true);
            for (const [i,op] of [[3,"thrust"],[4,"workshop"],[7,"interact"],[8,"stance"],[9,"tools"],[11,"main"]]) {
                if (edge(i)) action(op);
            }
            if (!!buttons[5] !== !!previous[5]) action("pace");
        }
        previous = buttons;
    }
    function start() {
        mode(0, 0, false);
        $("bag").onclick = () => action(editing ? "close" : "inventory");
        $("interaction").onclick = () => action("interact");
        $("assist").onclick = () => action("auto");
        video.oncontextmenu = e => e.preventDefault();
        video.onpointermove = e => {
            point(e);
            if (editing && e.timeStamp - lastMove > 16) {
                lastMove = e.timeStamp;
                action("pointer", ...aim, 0, false, false);
            } else if (!blocked) send();
        };
        video.onwheel = e => {
            e.preventDefault();
            if (editing) {
                point(e);
                action("pointer", ...aim, e.deltaY < 0 ? 4 : 5, true, false);
            } else if (!blocked) action("cycle", Math.sign(e.deltaY));
        };
        bind(video);
        document.querySelectorAll("[data-key]").forEach(el => bind(el, el.dataset.key));
        document.querySelectorAll("[data-op]").forEach(el => el.onclick = () => action(el.dataset.op));
        addEventListener("keydown", keyboard);
        addEventListener("keyup", keyboard);
        const pad = $("pad");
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
            send();
        };
        pad.onlostpointercapture = () => {
            centerStick();
            send();
        };
        addEventListener("blur", release);
        addEventListener("gamepaddisconnected", e => {
            if (e.gamepad.index !== padIndex) return;
            resetPad();
            send();
        });
        document.addEventListener("visibilitychange", release);
        return setInterval(() => { pollPad(); send(); }, 16);
    }
    window.RattleGuest = { start, mode, stats, valid, training };
})();
