// node --test ci/coop_motion.cjs
const assert = require('node:assert/strict');
const { EventEmitter } = require('node:events');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const { test } = require('node:test');
const vm = require('node:vm');
const source = readFileSync(join(__dirname, '../web/coop.js'), 'utf8');

// Run the real host and guest handshakes in two isolated windows. Ordered
// traffic arrives immediately. A test can drop or reorder the motion packets.
function room(unsupported, tracks) {
  let now = 0;
  const received = [], samples = [];
  const call = new EventEmitter();
  function browser(role) {
    const side = {};
    const data = side.data = Object.assign(new EventEmitter(), {
      open: true, connectionId: 'controls', dataChannel: { id: 0, bufferedAmount: 0 },
      send(packet) { (role === 'host' ? guest : host).data.emit('data', packet); },
      peerConnection: {
        createDataChannel(name, options) {
          if (role === unsupported) throw new Error('No negotiated channels');
          side.motion = {
            name, ...options, readyState: 'open', bufferedAmount: 0,
            send(packet) { samples.push(packet); },
          };
          return side.motion;
        },
      },
    });
    class Peer extends EventEmitter {
      constructor(id) { super(); this.id = id; side.peer = this; }
      connect(target, options) {
        Object.assign(host.data, options, { peer: this.id });
        return data;
      }
      call(id, stream, options) {
        Object.assign(call, options, { peer: this.id, answer() {
          if (!tracks) return call.emit('stream', stream);
          for (const kind of tracks) {
            const bundle = [{ kind, muted: false }];
            call.emit('stream', {
              getTracks: () => bundle,
              getVideoTracks: () => bundle.filter(t => t.kind === 'video'),
              addTrack: t => bundle.push(t),
            });
          }
        } });
        return new EventEmitter();
      }
    }
    const context = {
      RTCPeerConnection: true, peerjs: { Peer }, RattlePeerOptions: {},
      location: { hostname: 'localhost' }, crypto: { getRandomValues: a => a.fill(1) },
      performance: { now: () => now }, setTimeout() {}, clearTimeout() {}, addEventListener() {},
    };
    context.window = context;
    vm.runInNewContext(source, context);
    side.net = context.RattleNet;
    return side;
  }
  const host = browser('host'), guest = browser('guest');
  const playback = [];
  guest.net.onStream = stream => playback.push(stream);
  host.net.onData = (_, packet) => received.push(structuredClone(packet));
  host.net.host({ captureStream: () => ({ getVideoTracks: () => [{ muted: false }] }) });
  host.peer.emit('open');
  guest.net.join(host.peer.id.slice('rh-host-'.length));
  guest.peer.emit('open');
  host.peer.emit('connection', host.data);
  host.data.emit('open');
  guest.peer.emit('call', call);
  return {
    host, guest, samples, received, playback, call,
    advance(ms) { now += ms; },
    aim(x, dx = 1, buttons = 0) { return guest.net.send({ input: [dx, 0, x, .5, buttons] }); },
    deliver(i) { host.motion.onmessage({ data: samples[i] }); },
  };
}

test('audio and video arrive independently and attach to one guest player in either order', () => {
  for (const kinds of [['video', 'audio'], ['audio', 'video']]) {
    const r = room(null, kinds);
    assert.equal(r.playback.length, 1);
    assert.deepEqual(r.playback[0].getTracks().map(t => t.kind), kinds);
    const offer = ['v=0', 'm=audio 9 RTP/AVP 0', 'a=msid:shared mix', 'a=ssrc:17 msid:shared mix',
      'm=video 9 RTP/AVP 96', 'a=msid:shared canvas', ''].join('\r\n');
    assert.equal(r.call.sdpTransform(offer), offer.replaceAll('shared mix', 'rattle-audio mix'));
  }
});

test('only replaceable samples use the negotiated unordered channel', () => {
  const r = room();
  for (const side of [r.host, r.guest]) {
    assert.equal(side.motion.negotiated, true);
    assert.equal(side.motion.ordered, false);
    assert.equal(side.motion.maxRetransmits, 0);
  }
  assert.equal(r.host.motion.id, r.guest.motion.id);
  assert.notEqual(r.host.motion.id, r.host.data.dataChannel.id);
  r.aim(.1);
  r.aim(.2, .8);
  r.aim(.3, 1, 1);
  r.aim(.4, 1, 1);
  r.aim(.5, -1, 1);
  r.aim(.6, -1);
  r.aim(.7, 0);
  r.guest.net.send({ input: [0, 0, .8, .5, 0], force: true });
  assert.deepEqual(r.received.map(p => p.input[2]), [.1, .3, .5, .6, .7, .8]);
  assert.equal(r.samples.length, 2);
  r.deliver(1);
  r.deliver(0);
  assert.equal(r.received.length, 6, 'delayed motion cannot restart a stopped player');
});

test('out-of-order samples and duplicates never rewind the aim or alter held buttons', () => {
  const r = room();
  r.aim(.1, 1, 2);
  r.aim(.2, 1, 2);
  r.aim(.3, .6, 2);
  r.deliver(1);
  r.deliver(0);
  r.deliver(1);
  assert.deepEqual(r.received.map(p => p.input), [[1, 0, .1, .5, 2], [.6, 0, .3, .5, 2]]);
});

test('a late sample cannot restart a held attack after an input timeout', () => {
  const r = room();
  r.aim(.1, 1, 1);
  r.aim(.2, 1, 1);
  r.advance(500);
  r.deliver(0);
  assert.equal(r.received.length, 1);
  r.aim(.3, 1, 0);
  assert.deepEqual(r.received.at(-1).input, [1, 0, .3, .5, 0]);
});

test('ordered actions, menus and trades invalidate older motion', () => {
  const r = room();
  r.aim(.1);
  r.aim(.2);
  r.guest.net.send({ action: ['auto'] });
  r.deliver(0);
  assert.deepEqual(r.received.at(-1), { action: ['auto'] });
  r.aim(.3);
  for (const [open, close] of [[{menu: 2}, {menu: 0}], [{trading: [1,2]}, {trading: [0,0]}]]) {
    r.aim(.4);
    const i = r.samples.length - 1;
    r.host.net.menuMode(true);
    r.host.net.broadcast(open);
    r.deliver(i);
    r.host.net.menuMode(false);
    r.host.net.broadcast(close);
    r.deliver(i);
    r.aim(.5);
  }
  assert.deepEqual(r.received.filter(p => p.input).map(p => p.input[2]), [.1, .3, .5, .5]);
});

test('a congested motion channel cannot block a reliable refresh or a release', () => {
  const r = room();
  r.aim(.1);
  r.advance(99);
  r.aim(.2);
  r.guest.motion.bufferedAmount = 1024;
  assert.equal(r.aim(.3), false);
  r.advance(1);
  assert.equal(r.aim(.4), true);
  assert.equal(r.aim(.5, 0), true);
  r.deliver(0);
  assert.deepEqual(r.received.map(p => p.input[2]), [.1, .4, .5]);
});

test('ordered fallback works with unsupported, closed or failing motion channels', () => {
  for (const failure of ['host', 'guest', 'closed', 'throw']) {
    const r = room(failure);
    r.aim(.1);
    if (failure === 'closed') r.guest.motion.readyState = 'closed';
    if (failure === 'throw') r.guest.motion.send = () => { throw new Error('channel lost'); };
    r.aim(.2);
    r.aim(.3);
    assert.deepEqual(r.received.map(p => p.input[2]), [.1, .2, .3], failure);
    assert.equal(r.samples.length, 0);
  }
});
