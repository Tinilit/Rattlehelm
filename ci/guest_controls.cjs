// Run with node --test ci/guest_controls.cjs. Exercise the browser handlers
// against a deterministic clock without an encoder, network or game loop.
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const { test } = require('node:test');
const vm = require('node:vm');

const source = readFileSync(join(__dirname, '../web/guest.js'), 'utf8');

function guest() {
  let now = 0, tick;
  const timers = new Map();
  const handlers = {};
  const elements = {};
  const packets = [], pads = [];
  const pad = elements.pad = {
    firstChild: { style: {} }, hasPointerCapture: () => true, setPointerCapture() {},
    getBoundingClientRect: () => ({ x: 0, y: 0, width: 100, height: 100 }),
  };
  const video = elements.game = { classList: { toggle() {} }, setPointerCapture() {} };
  const swap = elements.swap = { dataset: { op: 'preset' } };
  const grab = elements.grab = { dataset: { op: 'grab' } };
  const attack = elements.attack = { dataset: { key: 'Attack' }, setPointerCapture() {} };
  const net = {
    writable: true,
    send(packet) {
      if (this.writable) packets.push(structuredClone(packet));
      return this.writable;
    },
  };
  const context = {
    RattleNet: net, innerWidth: 1280, innerHeight: 720,
    document: {
      getElementById: id => elements[id] ??= { close() {} },
      querySelectorAll: selector => selector === '[data-op]' ? [swap, grab] : [attack], addEventListener() {},
    },
    navigator: { getGamepads: () => pads },
    performance: { now: () => now },
    addEventListener: (type, fn) => { handlers[type] = fn; },
    matchMedia: () => ({ matches: true }),
    setInterval: fn => { tick = fn; },
    setTimeout(fn, delay) {
      timers.set(fn, now + delay);
      return fn;
    },
    clearTimeout: fn => timers.delete(fn),
  };
  context.window = context;
  vm.runInNewContext(source, context);
  const { start, mode } = context.RattleGuest;
  start();
  mode(0, 2);
  packets.length = 0;
  return {
    tick, net, packets, mode, video, pad, pads, handlers, elements, valid: context.RattleGuest.valid,
    key(code, type = 'keydown') { handlers[type]({ code, type, preventDefault() {} }); },
    advance(ms) {
      now += ms;
      for (const [fn, at] of timers) if (at <= now) {
        timers.delete(fn);
        fn();
      }
    },
  };
}

test('P3 joining or leaving preserves P2 controls, but an actual menu pause clears them', () => {
  const g = guest();
  g.key('KeyD');
  g.video.onpointerdown({ button: 0, clientX: 320, clientY: 180, preventDefault() {} });
  g.mode(0, 2);
  g.advance(100);
  g.tick();
  assert.equal(g.packets.length, 3);
  assert.deepEqual(g.packets.at(-1).input, [1, 0, .25, .25, 1]);
  g.mode(3, 2, true);
  assert.equal(g.elements.touch.hidden, true);
  g.mode(2, 2, true);
  assert.equal(g.elements.assist.hidden, true);
  g.mode(0, 2);
  assert.equal(g.elements.touch.hidden, false);
  assert.deepEqual(g.packets.at(-1).input, [0, 0, .25, .25, 0]);
});

test('a guest can drag while P1 sorts, with no combat input or ownership of other menus', () => {
  const g = guest();
  const press = { pointerId: 2, clientX: 640, clientY: 360, button: 0, timeStamp: 22, preventDefault() {} };
  g.mode(1, 2, true);
  g.key('KeyE');
  g.key('KeyQ');
  g.key('Digit1');
  g.video.onpointerdown({...press, button: 2});
  g.video.onpointerdown(press);
  g.video.onpointermove({...press, pointerId: 3, clientX: 100});
  g.video.onpointermove({...press, clientX: 960, timeStamp: 50});
  g.mode(1, 2, true); // Roster update must preserve the drag.
  g.video.onpointerup({...press, clientX: 960, type: 'pointerup'});
  g.video.onlostpointercapture(press);
  g.tick();
  assert.deepEqual(g.packets.map(p => p.action), [
    ['pointer', .5, .5, 1, true, false], ['pointer', .75, .5, 0, false, false],
    ['pointer', .75, .5, 1, false, false],
  ]);
  g.video.onpointerdown(press);
  g.handlers.blur();
  assert.ok(g.valid(['cancel_drag']));
  assert.deepEqual(g.packets.at(-1), {action: ['cancel_drag']});
  g.mode(1, 2, false);
  g.video.onpointerdown(press);
  g.video.onpointerup({...press, type: 'pointerup'});
  assert.equal(g.packets.length, 5);
});

test('E and the Swap button send one preset change each, with no wheel, number or X weapon commands', () => {
  const g = guest();
  const wheel = { clientX: 640, clientY: 360, deltaY: 100, preventDefault() {} };
  for (const code of ['Digit0', 'KeyG', 'Digit9', 'KeyX']) g.key(code);
  g.video.onwheel(wheel);
  assert.deepEqual(g.packets, []);
  assert.ok(!g.valid(['hotbar', 1]) && !g.valid(['cycle', -1]));
  g.key('KeyE');
  g.handlers.keydown({ code: 'KeyE', type: 'keydown', repeat: true, preventDefault() {} });
  g.key('KeyE', 'keyup');
  g.elements.swap.onclick();
  assert.ok(g.valid(['preset']) && !g.valid(['preset', 1]));
  assert.deepEqual(g.packets, [{action: ['preset']}, {action: ['preset']}]);
  g.mode(1, 2, false);
  g.key('KeyE');
  assert.equal(g.packets.length, 2);
  g.mode(2, 2, false);
  g.key('KeyE');
  g.video.onwheel(wheel);
  assert.deepEqual(g.packets.slice(2), [
    {action: ['key', 'KeyE']}, {action: ['pointer', .5, .5, 5, true, false]},
  ]);
});

test('Q and Lift / throw send the guest aim before each grab or throw', () => {
  const g = guest();
  assert.ok(g.valid(['grab']));
  g.key('KeyQ');
  g.handlers.keydown({ code: 'KeyQ', type: 'keydown', repeat: true, preventDefault() {} });
  g.key('KeyQ', 'keyup');
  g.video.onpointermove({ clientX: 480, clientY: 540 });
  g.key('KeyQ');
  assert.equal(g.packets.filter(packet => packet.action?.[0] === 'grab').length, 2);
  assert.deepEqual(g.packets.slice(-2), [
    {input: [0, 0, .375, .75, 0], force: true}, {action: ['grab']},
  ]);
  g.elements.grab.onclick();
  assert.deepEqual(g.packets.slice(-2), g.packets.slice(-4, -2));
});

test('guest quick items send aim, use one slot per press, and assign in the opener’s inventory', () => {
  const g = guest();
  for (const bad of [['quick'], ['quick', -1], ['quick', 1.5], ['quick', 4], ['quick', '2'], ['potion']]) {
    assert.equal(g.valid(bad), false);
  }
  for (let i = 0; i < 4; i++) {
    const code = 'Digit' + (i + 1);
    assert.equal(g.valid(['quick', i]), true);
    g.key(code);
    g.handlers.keydown({ code, type: 'keydown', repeat: true, preventDefault() {} });
    g.key(code, 'keyup');
    assert.deepEqual(g.packets.slice(i * 2), [
      {input: [0, 0, .8, .55, 0], force: true}, {action: ['quick', i]},
    ]);
  }
  g.mode(2, 2, true);
  g.key('Digit4');
  g.key('KeyG');
  g.mode(1, 2, true);
  g.key('Digit1');
  assert.deepEqual(g.packets.slice(8), [{action: ['key', 'Digit4']}]);
});

test('F interacts and R sends reload state', () => {
  const g = guest();
  g.key('KeyF');
  g.key('KeyR');
  g.key('KeyR', 'keyup');
  assert.deepEqual(g.packets, [
    {action: ['interact']}, {input: [0, 0, .8, .55, 16]}, {input: [0, 0, .8, .55, 0]},
  ]);
});

test('Z is unbound and Attack uses the same contextual action as left click', () => {
  const g = guest();
  assert.ok(g.valid(['kick']) && g.valid(['kick_stop']));
  g.key('KeyZ');
  g.key('KeyZ', 'keyup');
  assert.deepEqual(g.packets, []);
  g.key('KeyW');
  const press = { pointerId: 1, button: 0, clientX: 320, clientY: 90, preventDefault() {} };
  for (const target of [g.video, g.elements.attack]) {
    target.onpointerdown(press);
    target.onpointerup(press);
    assert.deepEqual(g.packets.slice(-2), [
      {input: [0, -1, .25, .125, 1]}, {input: [0, -1, .25, .125, 0]},
    ]);
  }
});

test('immediate aim, one trailing sample and immediate thrust at its own position', () => {
  const g = guest();
  const aim = clientX => g.video.onpointermove({ clientX, clientY: 360 });
  aim(640);
  assert.deepEqual(g.packets[0].input, [0, 0, .5, .5, 0]);
  g.advance(1);
  for (let i = 641; i <= 960; i++) aim(i);
  g.advance(14);
  g.tick();
  assert.equal(g.packets.length, 1);
  g.advance(1);
  assert.deepEqual(g.packets[1].input, [0, 0, .75, .5, 0]);
  aim(100);
  g.video.onpointerdown({ button: 1, clientX: 320, clientY: 90, preventDefault() {} });
  assert.deepEqual(g.packets.slice(2), [{input: [0, 0, .25, .125, 0], force: true}, {action: ['thrust']}]);
  g.advance(20);
  assert.equal(g.packets.length, 4);
  g.video.onpointerdown({ button: 1, clientX: 320, clientY: 90, preventDefault() {} });
  assert.deepEqual(g.packets.slice(4), g.packets.slice(2, 4));
});

test('lifting the joystick stops movement immediately without releasing the firing finger', () => {
  const g = guest();
  g.video.onpointerdown({ pointerId: 2, button: 0, clientX: 640, clientY: 360, preventDefault() {} });
  g.pad.onpointerdown({ pointerId: 3, clientX: 95, clientY: 50 });
  g.pad.onpointermove({ pointerId: 3, clientX: 5, clientY: 50 });
  g.pad.onlostpointercapture({ pointerId: 3 });
  assert.deepEqual(g.packets.map(({input}) => [input[0], input[4]]), [[0,1], [1,1], [-1,1], [0,1]]);
  g.video.onpointerup({ pointerId: 2 });
  assert.equal(g.packets.at(-1).input[4], 0);
});

test('gamepad disconnect only clears its own inputs, including a missed disconnect event', () => {
  const g = guest();
  const pad = { index: 1, mapping: 'standard', axes: [1, 0, 0, 0],
    buttons: Array.from({length: 17}, (_, i) => ({pressed: i === 0})) };
  g.key('KeyW');
  g.pads.push(pad);
  g.tick();
  assert.deepEqual(g.packets.at(-1).input, [1, -1, .8, .55, 1]);
  g.pads.pop();
  g.handlers.gamepaddisconnected({ gamepad: pad });
  assert.deepEqual(g.packets.at(-1).input, [0, -1, .8, .55, 0]);
  g.pads.push(pad);
  g.tick();
  assert.equal(g.packets.at(-1).input[4], 1);
  g.pads.pop();
  g.tick();
  assert.deepEqual(g.packets.at(-1).input, [0, -1, .8, .55, 0]);
});

test('blur cancels a held shot before releasing the attack button', () => {
  const g = guest();
  g.video.onpointerdown({ button: 0, clientX: 320, clientY: 180, preventDefault() {} });
  g.handlers.blur();
  assert.deepEqual(g.packets.at(-2).action, ['cancel']);
  assert.equal(g.packets.at(-1).input[4], 0);
});

test('retry rejected input on the next tick and release on blur', () => {
  const g = guest();
  g.net.writable = false;
  g.key('KeyD');
  g.net.writable = true;
  g.advance(16);
  g.tick();
  assert.deepEqual(g.packets[0].input, [1, 0, .8, .55, 0]);
  g.handlers.blur();
  assert.deepEqual(g.packets[1].input, [0, 0, .8, .55, 0]);
});

function lobby(hash = '') {
  const nodes = {
    status: { remove() {} }, vitals: { dataset: {} }, party: {classList: new Set()},
    canvas: {style: {}, focus() {}, setPointerCapture() {},
      getBoundingClientRect: () => ({ left: 0, top: 90, width: 1280, height: 720 })},
    game: {dataset: {}}, players: {style: {}},
    'hero-slot': {style: {}},
    hp: {parentNode: {style: {setProperty() {}}}},
    mp: {parentNode: {style: {setProperty() {}}}},
    'direct-room': {showModal() { this.open = true; }, close() {this.open = false;}},
  };
  for (let i = 1; i <= 4; i++) nodes['quick-' + i] = {style: {}, dataset: {}, setAttribute() {}};
  const handlers = {}, attempts = [];
  const net = {
    broadcast() {}, menuMode() {},
    join(code) { attempts.push(code); },
    joinDirect(room, code) { attempts.push([room, code]); this.onStatus('connecting', 'Preparing reply'); },
    disconnect() { attempts.push('disconnect'); },
  };
  const context = {
    RattleNet: net, RattleGuest: {valid: () => true, start() {}, mode() {}},
    document: {
      getElementById: id => nodes[id] ??= {},
      documentElement: {classList: new Set()},
    },
    addEventListener(type, fn) { handlers[type] = fn; }, requestAnimationFrame: () => 1,
    location: {hash, href: 'https://example.org/Rattlehelm/' + hash}, URL, URLSearchParams, performance,
    Engine: class { async startGame() {} }, matchMedia: () => ({matches: true}),
    innerWidth: 1280, innerHeight: 720, devicePixelRatio: 1,
  };
  context.window = context;
  vm.runInNewContext(readFileSync(join(__dirname, '../web/party.js'), 'utf8'), context);
  return {context, net, nodes, attempts, handlers, navigate(next) {
    context.location.hash = next;
    handlers.hashchange();
  }};
}

test('the HTML quick bar mirrors personal assignments, including empty stacks and touch activation', async () => {
  const {net, nodes, context} = lobby();
  net.onStatus('hosting', 'a'.repeat(32));
  await new Promise(resolve => setImmediate(resolve));
  const party = context.RattleParty;
  const stats = {slot: 1, hp: 70, maxHp: 100, mana: 70, maxMana: 90, gear: 'Dagger', ammo: '',
    quickSlots: [{id: 'mana_potion', name: 'Mana potion', count: 0}, {}, {id: 'bomb', name: 'Bomb', count: 2}, {}]};
  party.vitals(1, JSON.stringify(stats));
  assert.equal(nodes['quick-1'].disabled, true);
  assert.match(nodes['quick-1'].style.backgroundImage, /mana-potion\.svg/);
  assert.equal(nodes['quick-2'].disabled, true);
  assert.equal(nodes['quick-3'].dataset.count, '2');
  net.onJoin('friend');
  net.onJoin('spectator');
  party.drain();
  const recipients = [];
  net.sendTo = (id, packet) => recipients.push([id, packet.stats.quickSlots[0].id]);
  net.broadcast = packet => assert.equal(packet.stats, undefined);
  party.vitals(2, JSON.stringify({...stats, slot: 2, quickSlots: [{id: 'holy_water', name: 'Holy water', count: 3}]}));
  assert.deepEqual(recipients, [['friend', 'holy_water']]);
  assert.equal(nodes['quick-1'].dataset.item, 'mana_potion');
  nodes['quick-1'].onclick();
  nodes['quick-3'].onclick();
  assert.deepEqual(JSON.parse(party.drain()), [[1, 'action', 'quick', 2]]);
  party.menu(2, true);
  nodes['quick-3'].onclick();
  assert.equal(party.drain(), '');
  assert.equal(nodes.vitals.hidden, false);
  assert.equal(nodes['quick-3'].tabIndex, -1);
  party.menu(2, false);
  assert.equal(nodes.vitals.hidden, true);
  party.menu(0, false);
  stats.quickSlots[2].count = 0;
  party.vitals(1, JSON.stringify(stats));
  assert.equal(nodes['quick-3'].disabled, true);
});

test('the shared bag shortcut captures X and leaves E, Q and numbers for guest controls', () => {
  const {net, handlers, nodes} = lobby('#join=' + 'a'.repeat(32));
  const actions = [];
  net.send = packet => actions.push(packet.action[0]);
  net.onStatus('joined', 'guest');
  net.onData('host', {slots: {guest: 2}, menu: 0});
  let prevented = false;
  const press = (code, repeat = false) => handlers.keydown({
    code, repeat, stopImmediatePropagation() {}, preventDefault() { prevented = true; },
  });
  press('KeyE');
  press('KeyQ');
  press('Digit3');
  assert.equal(prevented, false);
  press('KeyX');
  press('KeyX', true);
  assert.equal(prevented, true);
  assert.deepEqual(actions, ['inventory']);
  net.onData('host', {menu: 2, sharedBag: true});
  assert.equal(nodes.bag.textContent, 'Close');
  nodes.bag.onclick();
  net.onData('host', {menu: 1, sharedBag: true});
  assert.equal(nodes.bag.hidden, true);
  assert.match(nodes.waiting.textContent, /sort/);
  press('KeyX');
  assert.deepEqual(actions, ['inventory', 'close']);
});

test('host controls use P1 for the shared bag and intercept P1 drags while a guest owns it', async () => {
  const {net, nodes, context, handlers} = lobby();
  net.onStatus('hosting', 'a'.repeat(32));
  await Promise.resolve();
  const party = context.RattleParty;
  nodes.bag.onclick();
  party.menu(1, true);
  handlers.blur();
  nodes.bag.onclick();
  assert.deepEqual(JSON.parse(party.drain()), [[1, 'action', 'inventory'], [1, 'action', 'cancel_drag'], [1, 'action', 'close']]);
  const pointer = (type, x = 640) => {
    let stopped = false;
    handlers[type]({type, target: nodes.canvas, pointerId: 1, clientX: x, clientY: 450, button: 0,
      preventDefault() {}, stopImmediatePropagation() { stopped = true; }});
    assert.equal(stopped, true);
  };
  party.menu(2, true);
  pointer('pointerdown');
  pointer('pointermove', 960);
  pointer('pointerup', 960);
  pointer('lostpointercapture');
  pointer('pointerdown');
  handlers.blur();
  assert.deepEqual(JSON.parse(party.drain()), [
    [1,'action','pointer',.5,.5,1,true,false],
    [1,'action','pointer',.75,.5,0,false,false],
    [1,'action','pointer',.75,.5,1,false,false],
    [1,'action','pointer',.5,.5,1,true,false],
    [1,'action','cancel_drag'],
  ]);
  party.menu(2, false);
  pointer('pointerdown');
  pointer('pointerup');
  assert.equal(party.drain(), '');
});

test('join progress changes with the network stage and cancelling keeps the invite for retry', () => {
  const code = 'a'.repeat(32);
  const {net, nodes, attempts} = lobby('#join=' + code);
  nodes.join.onclick();
  net.onStatus('connecting', '');
  assert.equal(nodes.notice.textContent, 'Connecting to your party…');
  net.onStatus('connecting', 'Waiting for video…');
  assert.equal(nodes.notice.textContent, 'Waiting for video…');
  assert.equal(nodes.loading.hidden, false);
  nodes.cancel.onclick();
  assert.equal(nodes.loading.hidden, true);
  assert.equal(nodes.join.hidden, false);
  nodes.join.onclick();
  net.onStatus('error', 'Room not found');
  assert.equal(nodes.notice.textContent, 'Room not found');
  assert.ok(!nodes.bag.hidden, 'a pre-game connection failure should not disable the shared bag on retry');
  assert.deepEqual(attempts, [code, 'disconnect', code]);
});

test('same-tab invites replace pending joins without interrupting an active game', () => {
  const first = 'a'.repeat(32), next = 'b'.repeat(32);
  const {context, net, nodes, attempts, navigate} = lobby();
  navigate('#join=' + first);
  assert.ok(context.document.documentElement.classList.has('invite'));
  assert.equal(nodes.join.hidden, false);
  nodes.join.onclick();
  net.onStatus('connecting', 'Waiting for video…');
  navigate('#join=' + next);
  assert.equal(nodes.options.hidden, false);
  nodes.join.onclick();
  net.onStatus('joined', 'guest');
  navigate('#join=' + first);
  assert.deepEqual(attempts, ['disconnect', first, 'disconnect', next]);
  const host = lobby();
  host.context.RattleParty.hosting = true;
  host.navigate('#join=' + next);
  assert.deepEqual(host.attempts, []);
});

test('direct guest can copy a reply, cancel and open a new link to the same host', async () => {
  const id = 'a'.repeat(32);
  const {context, net, nodes, attempts, navigate} = lobby('#join=' + id + '&direct=first');
  const copied = [];
  context.navigator = {clipboard: {writeText: async text => copied.push(text)}};
  nodes.join.onclick();
  net.onReply('first-code');
  assert.equal(nodes.reply.hidden, false);
  await nodes['reply-copy'].onclick();
  assert.deepEqual(copied, ['first-code']);
  nodes.cancel.onclick();
  assert.equal(nodes.reply.hidden, true);
  assert.equal(nodes['reply-code'].value, '');
  net.onReply('stale-code');
  assert.equal(nodes.reply.hidden, true);
  navigate('#join=' + id + '&direct=next');
  nodes.join.onclick();
  net.onReply('next-code');
  assert.equal(nodes['reply-code'].value, 'next-code');
  net.onStatus('connecting', 'Waiting for video');
  assert.equal(nodes.reply.hidden, true);
  navigate('#join=' + id);
  nodes.join.onclick();
  assert.deepEqual(attempts, [[id, 'first'], 'disconnect', 'disconnect', [id, 'next'], 'disconnect', id]);
});

test('host can invite directly during a signaling outage and close the dialog without dropping a joined guest', async () => {
  const id = 'a'.repeat(32);
  const {context, net, nodes} = lobby();
  const answers = [];
  net.onStatus('hosting', id);
  await Promise.resolve();
  const privateId = 'b'.repeat(32);
  net.createDirectInvite = async () => ({id: privateId, offer: 'token'});
  net.acceptDirectReply = async code => answers.push(code);
  net.cancelDirectInvite = () => assert.fail('successful direct connection must stay open');
  net.onSignaling(false);
  assert.match(nodes.copy.textContent, /Reconnecting/);
  await nodes.copy.onclick();
  const field = nodes['direct-link'];
  assert.equal(nodes['direct-room'].open, true);
  assert.equal(field.value, 'https://example.org/Rattlehelm/#join=' + privateId + '&direct=token');
  let selected = false;
  field.focus = () => {};
  field.select = () => {selected = true;};
  context.navigator = {clipboard: {writeText: async () => {throw Error('blocked');}}};
  await nodes['direct-copy'].onclick();
  assert.equal(selected, true);
  nodes['direct-answer'].value = '  guest   ';
  await nodes['direct-connect'].onclick();
  assert.deepEqual(answers, ['guest']);
  net.onDirectStatus('joined');
  assert.equal(nodes['direct-room'].open, false);
  assert.equal(field.value, '');
  net.onSignaling(true);
  assert.equal(nodes.copy.textContent, 'Copy invite');
});

test('cancelled or expired direct invites cannot overwrite a new link', async () => {
  const {net, nodes} = lobby();
  net.onStatus('hosting', 'a'.repeat(32));
  let resolve, cancelled = 0;
  net.createDirectInvite = () => new Promise(done => { resolve = done; });
  net.cancelDirectInvite = () => cancelled++;
  const stale = nodes.direct.onclick();
  nodes['direct-close'].onclick();
  assert.equal(cancelled, 1);
  net.createDirectInvite = async () => ({id: 'b'.repeat(32), offer: 'second'});
  await nodes.direct.onclick();
  resolve('old');
  await stale;
  assert.match(nodes['direct-link'].value, /direct=second$/);
  net.onDirectStatus('error', 'Link expired');
  assert.equal(nodes['direct-link'].value, '');
  assert.equal(nodes['direct-new'].hidden, false);
  await nodes['direct-new'].onclick();
  assert.equal(nodes['direct-connect'].disabled, false);
});

test('a blocked guest can start muted video from the loading panel before the party bar is visible', async () => {
  const {net, nodes} = lobby('#join=' + 'a'.repeat(32));
  net.onStatus('connecting', 'Waiting for video…');
  const video = nodes.game;
  const calls = [];
  let blocked = 0, ready = false;
  video.play = async () => {
    calls.push(video.muted);
    if (calls.length < 3) throw Object.assign(new Error('Autoplay denied'), {name: 'NotAllowedError'});
  };
  const waiting = net.onStream({}, () => ++blocked).then(() => { ready = true; });
  video.readyState = 2;
  video.videoWidth = 1280;
  video.onloadeddata();
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(ready, false, 'decoding a frame is insufficient if the browser paused playback');
  assert.equal(nodes.loading.hidden, false);
  assert.equal(nodes.play.hidden, false);
  assert.match(nodes.notice.textContent, /Play game/);
  await nodes.play.onclick();
  assert.equal(nodes.play.hidden, false);
  assert.equal(blocked, 1, 'further denied clicks cannot restart the connection deadline');
  const click = nodes.play.onclick();
  assert.deepEqual(calls, [true, true, true], 'play runs inside the user gesture with sound off');
  await click;
  await waiting;
  assert.equal(nodes.play.hidden, true);
  assert.equal(nodes.play.onclick, null);
  assert.equal(ready, true);
});

test('cancellation, retry and failure release the blocked video and ignore stale play callbacks', async () => {
  const {net, nodes} = lobby('#join=' + 'a'.repeat(32));
  const video = nodes.game;
  video.play = async () => { throw Object.assign(new Error(), {name: 'NotAllowedError'}); };
  for (const reason of ['retry', 'cancel', 'failure']) {
    const waiting = net.onStream({});
    await Promise.resolve();
    const click = nodes.play.onclick;
    if (reason === 'retry') net.onStatus('connecting', 'Retrying…');
    if (reason === 'cancel') nodes.cancel.onclick();
    if (reason === 'failure') net.onStatus('error', 'No video');
    await assert.rejects(waiting, /cancelled/);
    await click();
    assert.equal(nodes.play.hidden, true);
    assert.equal(nodes.play.onclick, null);
    assert.equal(video.srcObject, null);
    assert.equal(video.hidden, true);
    assert.equal(video.onloadeddata, null);
  }
});

test('join needs a decoded frame after playback starts and propagates media failures', async () => {
  const {net, nodes} = lobby('#join=' + 'a'.repeat(32));
  const video = nodes.game;
  video.play = async () => { throw new Error('Unsupported media'); };
  await assert.rejects(net.onStream({}), /Unsupported media/);
  assert.equal(nodes.play.hidden, true);
  video.play = async () => {};
  const broken = net.onStream({});
  video.onerror();
  await assert.rejects(broken, /decode/);
  let ready = false;
  const active = {};
  const playing = net.onStream(active).then(() => { ready = true; });
  video.readyState = 1;
  video.onloadeddata();
  await Promise.resolve();
  assert.equal(ready, false);
  video.readyState = 2;
  video.videoWidth = 1280;
  video.onloadeddata();
  await playing;
  assert.equal(video.srcObject, active);
  assert.equal(nodes.play.hidden, true);
  assert.equal(video.hidden, false);
});

test('three simultaneous pointer bursts keep each grab and release in order', () => {
  const {context, net} = lobby();
  const party = context.RattleParty;
  party.hosting = true;
  const ids = ['p2', 'p3', 'p4'];
  ids.forEach(id => net.onJoin(id));
  party.drain();
  party.menu(1, true);
  function pointer(id, x, button, down) {
    net.onData(id, {action: ['pointer', x, .5, button, down, false]});
  }
  ids.forEach(id => pointer(id, .5, 1, true));
  for (let i = 0; i < 100; i++) ids.forEach(id => pointer(id, i / 100, 0, false));
  ids.forEach(id => pointer(id, 1, 1, false));
  assert.deepEqual(JSON.parse(party.drain()), [
    ...[2,3,4].map(slot => [slot, 'action', 'pointer', .5, .5, 1, true, false]),
    ...[2,3,4].map(slot => [slot, 'action', 'pointer', .99, .5, 0, false, false]),
    ...[2,3,4].map(slot => [slot, 'action', 'pointer', 1, .5, 1, false, false])
  ]);
});

test('a burst from three guests keeps the latest aim, ordered taps and actions for each tick', () => {
  const {context, net} = lobby();
  // The native game consumes the host queue once per simulation tick.
  const drain = () => JSON.parse(context.RattleParty.drain());
  context.RattleParty.hosting = true;
  const ids = ['p2','p3','p4'];
  ids.forEach(id => net.onJoin(id));
  assert.deepEqual(drain(), [[2,'join'],[3,'join'],[4,'join']]);
  function sample(id, aim, buttons = 0, x = 1) {
    net.onData(id, { input: [x, 0, aim, .5, buttons] });
  }
  for (let i = 0; i <= 100; i++) ids.forEach(id => sample(id, i / 100));
  sample('p2', .6, 1);
  sample('p2', .55, 1);
  sample('p2', .4);
  net.onData('p2', {action: ['thrust']});
  sample('p2', .3);
  sample('p2', .2, 0, 0);
  sample('p2', .1, 0, -1);
  assert.deepEqual(drain(), [
    ...[2,3,4].map(slot => [slot, 'input', 1, 0, 1, .5, 0]),
    [2, 'input', 1, 0, .55, .5, 1], [2, 'input', 1, 0, .4, .5, 0],
    [2, 'action', 'thrust'], [2, 'input', 1, 0, .3, .5, 0],
    [2, 'input', 0, 0, .2, .5, 0], [2, 'input', -1, 0, .1, .5, 0],
  ]);
  sample('p3', .8);
  assert.deepEqual(drain(), [[3, 'input', 1, 0, .8, .5, 0]]);
});
