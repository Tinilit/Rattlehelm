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
      querySelectorAll: selector => selector === '[data-op]' ? [swap] : [], addEventListener() {},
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
  mode(0, 2, false);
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
  g.mode(0, 2, false);
  g.advance(100);
  g.tick();
  assert.equal(g.packets.length, 3);
  assert.deepEqual(g.packets.at(-1).input, [1, 0, .25, .25, 1]);
  g.mode(3, 2, false);
  assert.equal(g.elements.bag.hidden, true);
  g.mode(2, 2, false);
  assert.equal(g.elements.bag.textContent, 'Close');
  g.mode(0, 2, true);
  assert.equal(g.elements.bag.hidden, true);
  g.mode(0, 2, false);
  assert.deepEqual(g.packets.at(-1).input, [0, 0, .25, .25, 0]);
});

test('E and the Swap button send one preset change each, with no wheel, number or X weapon commands', () => {
  const g = guest();
  const wheel = { clientX: 640, clientY: 360, deltaY: 100, preventDefault() {} };
  for (const code of ['Digit0', 'Digit1', 'Digit9', 'KeyX']) g.key(code);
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
    canvas: {style: {}, focus() {}},
    'direct-room': {showModal() { this.open = true; }, close() {this.open = false;}},
  };
  const handlers = {}, attempts = [];
  const net = {
    broadcast() {},
    join(code) { attempts.push(code); },
    joinDirect(room, code) { attempts.push([room, code]); this.onStatus('connecting', 'Preparing reply'); },
    disconnect() { attempts.push('disconnect'); },
  };
  const context = {
    RattleNet: net, RattleGuest: {valid: () => true, start() {}}, RattleExchange: {setup() {}, active: () => false},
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

test('the co-op trade shortcut captures X and leaves E for personal presets', () => {
  const {net, handlers} = lobby('#join=' + 'a'.repeat(32));
  const commands = [];
  net.send = packet => commands.push(packet.command[0]);
  net.onStatus('joined', 'guest');
  let prevented = false;
  const press = (code, repeat = false) => handlers.keydown({
    code, repeat, stopImmediatePropagation() {}, preventDefault() { prevented = true; },
  });
  press('KeyE');
  assert.equal(prevented, false);
  press('KeyX');
  press('KeyX', true);
  assert.equal(prevented, true);
  assert.deepEqual(commands, ['open']);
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
  assert.ok(!nodes.trade.hidden, 'a pre-game connection failure should not disable trade on retry');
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
