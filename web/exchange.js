// Trade is a preview of both backpacks. Only the host can commit the swap.
(() => {
    "use strict";
    const cols = 10, rows = 6;
    const grades = ["", "I", "II", "III", "IV"];
    const dialog = document.createElement("dialog");
    dialog.id = "exchange";
    dialog.setAttribute("aria-labelledby", "exchange-title");
    dialog.oncancel = event => event.preventDefault(); // Party controls handle Escape.
    const toast = node("div");
    toast.id = "exchange-toast";
    toast.setAttribute("role", "status");
    toast.hidden = true;
    document.body.append(dialog, toast);
    let send, timer, state, drag;
    const pages = { mine: 0, theirs: 0 };

    function node(tag, text, cls) {
        const el = document.createElement(tag);
        if (text) el.textContent = text;
        if (cls) el.className = cls;
        return el;
    }

    function button(label, action, index = 0) {
        const el = node("button", label);
        el.dataset.action = action;
        el.dataset.index = index;
        el.onclick = () => send(action, index);
        return el;
    }

    function items(side) {
        return state[side].map(([index, label, stock, offered, icon, grade, x, y, w, h, detail, quick]) =>
            ({ side, index, label, stock, offered, icon, grade, x, y, w, h, detail, quick }))
            .filter(({ w, h }) => Number.isInteger(w) && w > 0 && w <= cols &&
                Number.isInteger(h) && h > 0 && h <= rows);
    }

    // Respect the actual cell positions of remaining items. Reserve free
    // cells for proposed transfers, keeping each incoming stack reversible.
    function layout(side) {
        const cells = new Set();
        const tiles = [];
        function place(item, count, incoming) {
            if (!count) return;
            const { w, h } = item;
            function fits(x, y) {
                if (!Number.isInteger(x) || !Number.isInteger(y) ||
                    x < 0 || y < 0 || x + w > cols || y % rows + h > rows) return false;
                for (let i = 0; i < h; i++) for (let j = 0; j < w; j++)
                    if (cells.has((y + i) * cols + x + j)) return false;
                return true;
            }
            let { x, y } = item;
            if (incoming || !fits(x, y)) {
                let n = 0;
                while (!fits(n % cols, Math.floor(n / cols))) n++;
                x = n % cols;
                y = Math.floor(n / cols);
            }
            for (let i = 0; i < h; i++) for (let j = 0; j < w; j++)
                cells.add((y + i) * cols + x + j);
            tiles.push({ ...item, x, y, count, incoming, page: Math.floor(y / rows) });
        }
        for (const item of items(side)) place(item, item.stock - item.offered, false);
        if (state.phase === "open") {
            for (const item of items(side === "mine" ? "theirs" : "mine")) place(item, item.offered, true);
        }
        return tiles;
    }

    function move(item, amount) {
        // A return edits the original owner's offer even on the opposite grid.
        send(item.side === "mine" ? "change" : "request", item.index, item.incoming ? -amount : amount);
    }

    function select(tile, item) {
        dialog.querySelector(".selected")?.classList.remove("selected");
        tile.classList.add("selected");
        const details = dialog.querySelector(".details");
        const name = node("strong", item.label + (item.count > 1 ? "  ×" + item.count : ""));
        if (item.label.endsWith(" Staff")) name.className = "staff";
        const desc = node("div");
        desc.append(name, node("small", item.detail));
        details.replaceChildren(desc);
        if (state.phase !== "open") return;
        const to = tile.closest("#exchange-mine") ? state.other : state.me;
        const one = node("button", (item.incoming ? "Return" : "Move") + " 1 → P" + to);
        one.dataset.step = "one";
        one.onclick = () => move(item, 1);
        details.append(one);
        if (item.count > 1) {
            const all = node("button", "All ×" + item.count);
            all.dataset.step = "all";
            all.onclick = () => move(item, item.count);
            details.append(all);
        }
    }

    function dropTarget(event) {
        const target = document.elementFromPoint(event.clientX, event.clientY)?.closest(".pack");
        return target && target !== drag.source ? target : null;
    }

    function stopDrag() {
        if (!drag) return;
        drag.ghost?.remove();
        drag.tile.classList.remove("dragging");
        dialog.querySelector(".target")?.classList.remove("target");
        drag = null;
    }

    function bindTransfer(tile, item) {
        tile.onpointerdown = event => {
            if (drag || !event.isPrimary || event.button !== 0) return;
            tile.setPointerCapture(event.pointerId);
            drag = { tile, id: event.pointerId, source: tile.closest(".pack"), x: event.clientX, y: event.clientY };
        };
        tile.onpointermove = event => {
            if (drag?.id !== event.pointerId || drag.tile !== tile) return;
            if (!drag.ghost) {
                if (Math.hypot(event.clientX - drag.x, event.clientY - drag.y) < 5) return;
                const rect = tile.getBoundingClientRect();
                const ghost = tile.cloneNode(true);
                ghost.classList.add("ghost");
                ghost.style.width = rect.width + "px";
                ghost.style.height = rect.height + "px";
                ghost.setAttribute("aria-hidden", "true");
                ghost.tabIndex = -1;
                dialog.append(ghost);
                drag.ghost = ghost;
                tile.classList.add("dragging");
            }
            drag.ghost.style.left = event.clientX + "px";
            drag.ghost.style.top = event.clientY + "px";
            const target = dropTarget(event);
            for (const pack of dialog.querySelectorAll(".pack")) pack.classList.toggle("target", pack === target);
        };
        tile.onpointerup = event => {
            if (drag?.id !== event.pointerId || drag.tile !== tile) return;
            const drop = drag.ghost && dropTarget(event);
            stopDrag();
            if (drop) move(item, item.count);
        };
        tile.onlostpointercapture = tile.onpointercancel = event => {
            if (drag?.id === event.pointerId && drag.tile === tile) stopDrag();
        };
        tile.ondblclick = () => move(item, item.count);
    }

    function itemTile(item) {
        const tile = node("button", "", "item");
        const { label, count, icon, index, grade, x, y, w, h } = item;
        tile.dataset.item = index;
        tile.dataset.count = count;
        tile.dataset.origin = item.side;
        tile.style.gridArea = (y % rows + 1) + " / " + (x + 1) + " / span " + h + " / span " + w;
        tile.title = label + " ×" + count + (item.detail ? "\n" + item.detail : "");
        tile.setAttribute("aria-label", (item.incoming ? "Incoming " : "") + label + " ×" + count);
        if (icon && /^trade-icons\/[\w.-]+\.png$/i.test(icon)) {
            const img = node("img");
            img.alt = "";
            img.draggable = false;
            img.onerror = () => img.replaceWith(label[0]);
            img.src = icon;
            tile.append(img);
        }
        if (icon?.startsWith("trade-icons/weapon-")) tile.classList.add("weapon");
        if (grade) tile.append(node("span", grades[grade], "grade g" + grade));
        if (item.quick && !item.incoming) tile.append(node("span", "Q", "quick"));
        if (count > 1 || icon?.startsWith("trade-icons/ammo-")) tile.append(node("span", String(count), "count"));
        if (item.incoming) {
            tile.classList.add("incoming");
            tile.append(node("span", "+", "added"));
        }
        tile.onclick = () => select(tile, item);
        if (state.phase === "open") bindTransfer(tile, item);
        return tile;
    }

    function panel(side) {
        const mine = side === "mine";
        const who = mine ? state.me : state.other;
        const box = node("div", "", "pack");
        box.id = "exchange-" + side;
        const tiles = layout(side);
        const incoming = tiles.filter(t => t.incoming);
        const pageCount = Math.max(0, ...tiles.map(t => t.page)) + 1;
        pages[side] = Math.min(pages[side], pageCount - 1);
        const heading = node("h3");
        heading.append(node("span", "P" + who, "number"), node("span", mine ? "Your backpack" : "Backpack"));
        const grid = node("div", "", "grid");
        if (pageCount > 1) {
            const pager = node("div", "", "pager");
            for (const delta of [-1, 1]) {
                const arrow = node("button", delta < 0 ? "‹" : "›");
                arrow.setAttribute("aria-label", delta < 0 ? "Previous page" : "Next page");
                arrow.onclick = () => {
                    pages[side] = (pages[side] + pageCount + delta) % pageCount;
                    contents();
                };
                pager.append(arrow);
                if (delta < 0) pager.append(node("span", (pages[side] + 1) + "/" + pageCount));
            }
            heading.append(pager);
        }
        if (state.phase === "open") {
            const ready = mine ? state.ready : state.accepted;
            heading.append(node("small", ready ? "✓ Ready" : "Editing", ready ? "ready" : ""));
        }
        for (const tile of tiles) if (tile.page === pages[side]) grid.append(itemTile(tile));
        box.append(heading, grid);
        if (state.phase === "open") {
            const summary = node("div", "", "offer");
            summary.append(node("strong", mine ? "You receive" : "You give"));
            if (!incoming.length) summary.append(node("span", "—"));
            for (const item of incoming) {
                const chip = node("button", item.label + (item.count > 1 ? " ×" + item.count : ""));
                chip.onclick = () => {
                    pages[side] = item.page;
                    contents();
                    dialog.querySelector("#exchange-" + side + ' .incoming[data-item="' + item.index + '"]').click();
                };
                summary.append(chip);
            }
            box.append(summary);
        }
        return box;
    }

    function contents() {
        stopDrag();
        const { phase, other, players = [] } = state;
        const heading = node("h2", phase === "open" ? "Trade" : "Party trade");
        heading.id = "exchange-title";
        const main = node("div", "", "exchange-body");
        const footer = node("footer");
        footer.append(button(phase === "choose" ? "Close" : phase === "invite" ? "Decline" : "Cancel", "cancel"));
        const hint = node("p", state.message);
        hint.setAttribute("role", "status");
        if (phase === "choose") {
            const partners = node("div", "", "partners");
            partners.append(node("span", players.length ? "Trade with" : "Waiting for a teammate"));
            for (const player of players) partners.append(button("P" + player, "invite", player));
            main.append(partners, panel("mine"));
        } else if (phase === "invite") {
            main.append(node("p", "P" + other + " wants to trade with you."));
            footer.append(button("Accept", "accept"));
        } else if (phase === "waiting") {
            main.append(node("p", "Waiting for P" + other + " to accept…"));
        } else {
            main.append(panel("theirs"), panel("mine"));
            if (!state.message) hint.textContent = state.ready ? "Waiting for P" + other :
                "Both players must confirm.";
            const confirm = button(state.ready ? "Confirmed" : "Confirm trade", "confirm");
            confirm.disabled = !!state.ready || ![...state.mine, ...state.theirs].some(row => row[3] > 0);
            footer.append(confirm);
        }
        if (hint.textContent) footer.firstChild.after(hint);
        const details = node("div", phase === "open" ? "Drag between backpacks. Select a stack to move one." :
            "Select an item to inspect it.", "details");
        dialog.replaceChildren(heading, main);
        if (phase === "open" || phase === "choose") dialog.append(details);
        dialog.append(footer);
    }

    function render(next) {
        clearTimeout(timer);
        toast.hidden = true;
        stopDrag();
        if (next.phase === "closed") {
            dialog.close();
            dialog.replaceChildren();
            state = null;
            if (next.message) {
                toast.textContent = next.message;
                toast.hidden = false;
                timer = setTimeout(() => { toast.hidden = true; }, 2800);
            }
            return;
        }
        if (next.session !== state?.session || next.phase !== state?.phase) pages.mine = pages.theirs = 0;
        state = next;
        dialog.dataset.phase = state.phase;
        contents();
        if (!dialog.open) dialog.showModal();
    }

    addEventListener("blur", stopDrag);
    window.RattleExchange = { setup(fn) { send = fn; }, render, active: () => dialog.open };
})();
