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
function room(unsupported, tracks, shared = false, stalled = false) {
  let now = 0;
  const received = [], samples = [];
  const call = new EventEmitter();
  const status = [], joined = [], sent = [];
  class MediaStream {
    constructor(tracks) { this.tracks = tracks; }
    getTracks() { return this.tracks; }
    getVideoTracks() { return this.tracks.filter(t => t.kind === 'video'); }
  }
  const canvas = new MediaStream(['video', 'audio'].map(kind => ({kind, stop() {}, muted: false})));
  function browser(role) {
    const side = {signals: []};
    const data = side.data = Object.assign(new EventEmitter(), {
      open: true, connectionId: 'controls', dataChannel: { id: 0, bufferedAmount: 0 },
      handleMessage(message) { side.signals.push(message); },
      close() { this.open = false; },
      send(packet) { (role === 'host' ? guest : host).data.emit('data', packet); },
      peerConnection: Object.assign(new EventTarget(), {
        createDataChannel(name, options) {
          if (role === unsupported) throw new Error('No negotiated channels');
          side.motion = {
            name, ...options, readyState: 'open', bufferedAmount: 0,
            send(packet) { samples.push(packet); },
          };
          return side.motion;
        },
      }),
    });
    if (shared) Object.assign(data.peerConnection, {
      addTransceiver(track, options) { sent.push({track, ...options}); },
      createOffer: async () => ({type: 'offer', sdp: 'original offer'}),
      createAnswer: async () => ({type: 'answer', sdp: 'original answer'}),
      setLocalDescription: async desc => { side.local = desc; },
      setRemoteDescription: async desc => { side.remote = structuredClone(desc); },
      getReceivers: () => sent.map(({track}) => ({track})),
    });
    class Peer extends EventEmitter {
      constructor(id) { super(); this.id = id; this.open = true; side.peer = this; }
      destroy() { this.destroyed = true; }
      disconnect() { this.disconnected = true; this.open = false; this.emit('disconnected'); }
      reconnect() { this.disconnected = false; side.reconnects++; }
      connect(target, options) {
        side.options = options;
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
      MediaStream, RTCPeerConnection: true, peerjs: { Peer }, RattlePeerOptions: {},
      location: { hostname: 'localhost' }, crypto: { getRandomValues: a => a.fill(1) },
      performance: { now: () => now }, addEventListener() {},
      setTimeout(fn) { return side.deadline = fn; },
      clearTimeout(fn) { if (fn === side.deadline) side.deadline = null; },
    };
    context.window = context;
    vm.runInNewContext(source, context);
    side.net = context.RattleNet;
    side.reconnects = 0;
    side.registered = [];
    side.sessions = [];
    side.net.onStatus = (stage, id) => { if (stage === 'hosting') side.sessions.push(id); };
    side.net.onSignaling = online => side.registered.push(online);
    return side;
  }
  const host = browser('host'), guest = browser('guest');
  const playback = [];
  guest.net.onStream = stream => {
    playback.push(stream);
    if (shared) return new Promise(resolve => { guest.firstFrame = resolve; });
  };
  guest.net.onStatus = (stage, text) => status.push([stage, text]);
  host.net.onJoin = id => joined.push(id);
  host.net.onData = (_, packet) => received.push(structuredClone(packet));
  host.net.host({ captureStream: () => canvas });
  host.peer.emit('open');
  guest.net.join(host.peer.id.slice('rh-host-'.length));
  guest.peer.emit('open');
  host.peer.emit('connection', host.data);
  if (!stalled) {
    host.data.emit('open');
    guest.data.emit('open');
  }
  if (!shared) guest.peer.emit('call', call);
  return {
    host, guest, samples, received, playback, call, sent, joined, status,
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
    assert.equal(r.call.sdpTransform, undefined, 'compatibility calls leave local SDP untouched');
  }
});

const tick = () => new Promise(resolve => setImmediate(resolve));

test('early ICE candidates wait for the remote description on both ends', () => {
  const r = room(null, null, true, true);
  for (const {data, signals} of [r.host, r.guest]) {
    const pc = data.peerConnection;
    data.handleMessage({type: 'CANDIDATE', id: 1});
    data.handleMessage({type: 'ANSWER'});
    data.handleMessage({type: 'CANDIDATE', id: 2});
    assert.deepEqual(signals, [{type: 'ANSWER'}]);
    pc.remoteDescription = {type: 'answer'};
    pc.dispatchEvent(new Event('signalingstatechange'));
    data.handleMessage({type: 'CANDIDATE', id: 3});
    pc.dispatchEvent(new Event('signalingstatechange'));
    assert.deepEqual(signals.slice(1).map(s => s.id), [1, 2, 3]);
  }
});

test('a stalled initial route can be replaced only by a matching return from the host', async () => {
  const r = room(null, null, true, true);
  const {host, guest} = r;
  const old = guest.data;
  const route = (side, peer, options) => Object.assign(new EventEmitter(), options, {
    peer, connectionId: 'return', open: true, peerConnection: side.data.peerConnection,
    dataChannel: side.data.dataChannel, close: old.close, send: side.data.send,
  });
  for (const [peer, replyTo] of [['other-room', old.connectionId], [host.peer.id, 'stale']]) {
    const invalid = route(guest, peer, {...guest.options, metadata: {replyTo}});
    guest.peer.emit('connection', invalid);
    assert.equal(invalid.open, false);
  }
  host.peer.connect = (target, opts) => {
    assert.equal(target, guest.peer.id);
    assert.equal(opts.metadata.replyTo, old.connectionId);
    guest.data = route(guest, host.peer.id, opts);
    guest.peer.emit('connection', guest.data);
    host.data = route(host, target, opts);
    return host.data;
  };
  host.deadline();
  host.data.emit('open');
  guest.data.emit('open');
  assert.equal(old.open, false);
  old.emit('close');
  await tick();
  r.guest.firstFrame();
  await tick();
  assert.equal(r.joined.length, 1);
  assert.equal(r.status.at(-1)[0], 'joined');
  r.aim(.3);
  assert.equal(r.received[0].input[2], .3);
});

test('unreachable hosts get one network retry and a useful error even without a video stream', () => {
  const r = room(null, null, true, true);
  const original = r.guest.peer;
  r.guest.deadline();
  assert.ok(original.destroyed);
  const retry = r.guest.peer;
  retry.emit('open');
  assert.equal(r.guest.options.metadata.sharedMedia, true);
  assert.match(r.status.at(-1)[1], /Retrying/);
  r.guest.deadline();
  assert.ok(retry.destroyed);
  assert.equal(r.guest.peer, retry);
  assert.equal(r.status.at(-1)[0], 'error');
  assert.match(r.status.at(-1)[1], /Wi-Fi or mobile data/);
  assert.equal(r.joined.length, 0);
});

test('a stalled signaling reconnect recovers the same room without interrupting gameplay', () => {
  const r = room();
  const h = r.host;
  const id = h.peer.id;
  h.peer.disconnect();
  h.deadline(); // socket connects but PeerServer never sends OPEN
  assert.equal(h.reconnects, 1);
  r.aim(.3);
  assert.equal(r.received[0].input[2], .3);
  h.deadline(); // watchdog disconnects just the signaling socket
  h.deadline();
  assert.equal(h.reconnects, 2);
  h.peer.emit('open');
  assert.equal(h.deadline, null);
  assert.deepEqual(h.registered, [true, false, true]);
  assert.deepEqual(h.sessions, [id.slice('rh-host-'.length)]);
  r.aim(-.2, -1);
  assert.equal(r.received.at(-1).input[2], -.2);
  assert.equal(r.joined.length, 1);
});

test('repeated room lookup failures cannot prolong the retry screen', () => {
  const r = room(null, null, true, true);
  for (let i = 0; i < 2; i++) {
    const peer = r.guest.peer;
    if (i) peer.emit('open');
    const expire = () => peer.emit('error', {type: 'peer-unavailable'});
    expire();
    const deadline = r.guest.deadline;
    expire();
    assert.equal(r.guest.deadline, deadline);
    deadline();
  }
  assert.equal(r.status.at(-1)[0], 'error');
  assert.match(r.status.at(-1)[1], /Direct invite/);
});

test('a pending video does not reserve a slot and a late ready cannot overfill the party', async () => {
  const r = room(null, null, true);
  await tick();
  for (const prefix of ['b', 'c', 'd']) {
    const data = Object.assign(new EventEmitter(), r.guest.options, {
      peer: 'rh-guest-' + prefix.repeat(32), open: true,
      peerConnection: r.host.data.peerConnection, send() {}, close() {},
    });
    r.host.peer.emit('connection', data);
    data.emit('open');
    data.emit('data', 'join');
    await tick();
    data.emit('data', 'media:answer');
    data.emit('data', 'ready');
  }
  assert.equal(r.joined.length, 3);
  r.guest.firstFrame();
  await tick();
  assert.equal(r.status.at(-1)[0], 'error');
  assert.match(r.status.at(-1)[1], /Room full/);
  assert.equal(r.joined.length, 3);
});

test('one connection carries video, audio and controls without editing either browser description', async () => {
  const r = room(null, null, true);
  await tick();
  assert.equal(r.guest.options.metadata.sharedMedia, true);
  assert.deepEqual(r.host.local, r.guest.remote);
  assert.deepEqual(r.guest.local, r.host.remote);
  assert.equal(r.host.remote.sdp, 'original answer');
  assert.equal(r.guest.remote.sdp, 'original offer');
  assert.equal(r.call.peer, undefined);
  assert.deepEqual(r.sent.map(t => t.direction), ['sendonly','sendonly']);
  assert.notEqual(r.sent[0].streams[0], r.sent[1].streams[0]);
  assert.deepEqual(r.playback[0].getTracks().map(t => t.kind), ['video', 'audio']);
  assert.equal(r.joined.length, 0, 'receiving a track is not a decoded frame');
  r.guest.firstFrame();
  await tick();
  assert.equal(r.joined.length, 1);
  assert.equal(r.status.at(-1)[0], 'joined');
  assert.equal(r.guest.deadline, null);
  r.host.peer.emit('error', {type: 'webrtc'});
  r.aim(.25);
  assert.equal(r.received[0].input[2], .25, 'a failed candidate must not shut down the room');
});

test('stalled video retries once using plain PeerJS and ignores the expired attempt', async () => {
  const r = room(null, null, true);
  await tick();
  const old = r.guest.peer;
  r.guest.deadline();
  assert.ok(old.destroyed);
  r.guest.firstFrame();
  await tick();
  assert.equal(r.joined.length, 0);
  const fallback = r.guest.peer;
  fallback.emit('open');
  assert.equal(r.guest.options.metadata.sharedMedia, false);
  assert.equal(r.guest.options.metadata.returnPath, true);
  assert.match(r.status.at(-1)[1], /Retrying/);
  r.guest.deadline();
  assert.ok(fallback.destroyed);
  assert.equal(r.status.at(-1)[0], 'error');
  assert.equal(r.guest.peer, fallback, 'no retry loop');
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

test('ordered actions, menus and the shared inventory invalidate older motion', () => {
  const r = room();
  r.aim(.1);
  r.aim(.2);
  r.guest.net.send({ action: ['auto'] });
  r.deliver(0);
  assert.deepEqual(r.received.at(-1), { action: ['auto'] });
  r.aim(.3);
  for (const [open, close] of [[{menu: 2}, {menu: 0}], [{menu: 1, sharedBag: true}, {menu: 0}]]) {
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
