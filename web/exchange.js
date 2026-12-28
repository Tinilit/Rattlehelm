// The host owns both offers. Render only the inventory snapshot sent to this player.
(() => {
    "use strict";
    const dialog = document.createElement("dialog");
    dialog.id = "exchange";
    dialog.setAttribute("aria-labelledby", "exchange-title");
    dialog.oncancel = event => event.preventDefault(); // Party controls handle Escape.
    const toast = document.createElement("div");
    toast.id = "exchange-toast";
    toast.setAttribute("role", "status");
    toast.hidden = true;
    document.body.append(dialog, toast);
    let send, timer;

    function node(tag, text, cls) {
        const el = document.createElement(tag);
        if (text) el.textContent = text;
        if (cls) el.className = cls;
        return el;
    }

    function button(label, action, index = 0, delta = 0) {
        const el = node("button", label);
        el.dataset.action = action;
        el.dataset.index = index;
        el.onclick = () => send(action, index, delta);
        return el;
    }

    function quantity(row, [index, label, stock, offered]) {
        const controls = node("div", "", "quantity");
        function step(text, name, delta, title) {
            const el = button(text, "change", index, delta);
            el.dataset.step = name;
            el.disabled = !delta;
            el.setAttribute("aria-label", title + " " + label);
            return el;
        }
        controls.append(step("−", "subtract", offered > 0 ? -1 : 0, "Remove one"),
            node("strong", String(offered)), step("+", "add", offered < stock ? 1 : 0, "Add one"));
        if (stock > 1) {
            const full = offered === stock;
            controls.append(step(full ? "Clear" : "All", "all", full ? -offered : stock - offered,
                full ? "Remove all" : "Offer all"));
        }
        row.append(controls);
    }

    function itemRow(item, mode) {
        const [index, label, stock, offered, icon] = item;
        const row = node("div", "", "item");
        row.dataset.item = index;
        const tile = node("span", label[0], "tile");
        if (icon && /^trade-icons\/[\w.-]+\.(svg|png|webp)$/i.test(icon)) {
            const img = node("img");
            img.alt = "";
            img.onerror = () => { tile.textContent = label[0]; };
            img.src = icon;
            tile.replaceChildren(img);
        }
        const name = node("div", label, "item-name");
        if (label.endsWith(" Staff")) name.classList.add("staff");
        if (mode === "open" && offered) row.classList.add("selected");
        row.append(tile, name);
        if (mode === "offer") {
            row.append(node("strong", "×" + offered));
        } else {
            name.append(node("small", "In bag ×" + stock));
            if (mode === "open") quantity(row, item);
        }
        return row;
    }

    function panel(id, title, items, mode, empty, ready) {
        const box = node("div", "", "panel");
        const heading = node("h3", title);
        if (ready !== undefined) {
            heading.append(node("small", ready ? "Ready" : "Editing", ready ? "ready" : ""));
        }
        const list = node("div", "", "items");
        list.id = "exchange-" + id;
        if (!items.length) list.append(node("p", empty));
        for (const item of items) list.append(itemRow(item, mode));
        box.append(heading, list);
        return box;
    }

    function contents(state) {
        const { phase, me, other, players = [], mine = [], theirs = [] } = state;
        const heading = node("h2", phase === "choose" ? "Party trade" : "P" + me + "  ⇄  P" + other);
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
            main.append(partners, panel("mine", "Available to trade", mine, "choose", "No tradeable items"));
        } else if (phase === "invite") {
            main.append(node("p", "P" + other + " wants to trade with you."));
            footer.append(button("Accept", "accept"));
        } else if (phase === "waiting") {
            main.append(node("p", "Waiting for P" + other + " to accept…"));
        } else {
            const give = mine.filter(item => item[3] > 0);
            const receive = theirs.filter(item => item[3] > 0);
            main.append(panel("mine", "Your backpack", mine, "open", "Backpack empty"),
                panel("give", "You give", give, "offer", "Nothing offered", !!state.ready),
                panel("receive", "You receive", receive, "offer", "Nothing offered", !!state.accepted));
            if (!state.message) hint.textContent = state.ready ? "Waiting for P" + other :
                "Both players must confirm. Changes reset both confirmations.";
            const confirm = button(state.ready ? "Confirmed" : "Confirm trade", "confirm");
            confirm.disabled = !!state.ready || !(give.length || receive.length);
            footer.append(confirm);
        }
        if (hint.textContent) footer.firstChild.after(hint);
        dialog.replaceChildren(heading, main, footer);
    }

    function render(state) {
        clearTimeout(timer);
        toast.hidden = true;
        if (state.phase === "closed") {
            dialog.close();
            dialog.replaceChildren();
            if (state.message) {
                toast.textContent = state.message;
                toast.hidden = false;
                timer = setTimeout(() => { toast.hidden = true; }, 2800);
            }
            return;
        }
        const scroll = new Map();
        const focused = document.activeElement;
        if (dialog.dataset.phase === state.phase) {
            for (const el of dialog.querySelectorAll(".items")) scroll.set(el.id, el.scrollTop);
        }
        dialog.dataset.phase = state.phase;
        contents(state);
        if (!dialog.open) dialog.showModal();
        for (const el of dialog.querySelectorAll(".items")) el.scrollTop = scroll.get(el.id) || 0;
        if (focused.dataset.action) {
            const { action, index, step } = focused.dataset;
            const selector = '[data-action="' + action + '"][data-index="' + index + '"]' +
                (step ? '[data-step="' + step + '"]' : "");
            dialog.querySelector(selector)?.focus({ preventScroll: true });
        }
    }

    window.RattleExchange = { setup(fn) { send = fn; }, render, active: () => dialog.open };
})();
