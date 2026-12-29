// Isolated browser sessions. Read guest state sent back from the
// simulation so a connected stream alone cannot pass the input check.
import assert from 'node:assert/strict';
import { chromium } from 'playwright';

const site = new URL(process.argv[2]);
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_BIN || undefined,
  args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader',
    '--disable-background-timer-throttling', '--disable-renderer-backgrounding',
    '--disable-backgrounding-occluded-windows'],
});
const errors = [];
async function tab() {
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 } });
  await context.grantPermissions(['clipboard-read', 'clipboard-write'], { origin: site.origin });
  const page = await context.newPage();
  page.on('pageerror', err => errors.push(err.message));
  page.on('console', msg => {
    if (/^(?:SCRIPT )?ERROR:/m.test(msg.text())) errors.push(msg.text().slice(0, 250));
  });
  if (process.env.RATTLEHELM_PEER_OPTIONS && ['localhost', '127.0.0.1'].includes(site.hostname)) {
    await page.addInitScript(options => { window.RattlePeerOptions = options; },
      JSON.parse(process.env.RATTLEHELM_PEER_OPTIONS));
  }
  return page;
}

async function connect(page, button) {
  await page.click(button);
  await page.waitForFunction(() => !document.querySelector('#status') ||
    !document.querySelector('#options').hidden, null, { timeout: 90000 });
  const notice = page.locator('#notice');
  if (await notice.count()) throw new Error(await notice.innerText());
}

async function checkDirect(host, guest) {
  const friend = await tab();
  let sockets = 0;
  friend.on('websocket', () => sockets++);
  await host.click('#direct');
  await host.waitForFunction(() => !document.querySelector('#direct-copy').disabled);
  const link = new URL(await host.inputValue('#direct-link'));
  assert.equal(link.origin, site.origin);
  assert.ok(/^#join=[a-f0-9]{32}&direct=RH1/.test(link.hash));
  await friend.goto(link.href);
  await friend.click('#join');
  await friend.waitForSelector('#reply-code:visible');
  const reply = await friend.inputValue('#reply-code');
  assert.ok(reply.startsWith('RH1'));
  await host.fill('#direct-answer', 'wrong-reply');
  await host.click('#direct-connect');
  await host.waitForFunction(() => document.querySelector('#direct-status').textContent.includes('does not match'));
  await host.fill('#direct-answer', reply);
  await host.click('#direct-connect');
  await friend.waitForFunction(() => document.querySelector('#game').videoWidth &&
    document.querySelector('#hero-slot').textContent === 'P3');
  await guest.waitForFunction(() => document.querySelector('#players').textContent.includes('3/4'));
  assert.equal(sockets, 0, 'Direct guest must not contact a signaling service');
  assert.ok(!await host.isVisible('#direct-room'));
  await friend.click('#assist');
  await friend.waitForSelector('#assist[aria-pressed=true]');
  await friend.click('#leave');
  await host.waitForFunction(() => document.querySelector('#players').textContent.includes('2/4'));
  await friend.close();
  console.log('P3 joined without signaling, controlled Auto and left while P2 remained connected.');
}

try {
  const host = await tab();
  await host.goto(site.href);
  await connect(host, '#host');
  assert.deepEqual(await host.locator('#canvas').evaluate(c => [c.width, c.height]), [1280, 720],
    'A 720p host should not render a supersampled 1080p stream');
  const fire = host.locator('#friendly-fire');
  await fire.waitFor();
  assert.equal(await fire.getAttribute('aria-pressed'), 'true');
  await fire.click();
  await host.locator('#friendly-fire[aria-pressed=false]').waitFor();
  await host.click('#copy');
  const link = new URL(await host.evaluate(() => navigator.clipboard.readText()));
  assert.equal(link.origin, site.origin);
  assert.match(link.hash, /^#join=[a-f0-9]{32}$/);
  console.log('Created a room and copied its invite.');
  const guest = await tab();
  const guestAssets = new Set();
  guest.on('request', request => guestAssets.add(new URL(request.url()).pathname.split('/').pop()));
  await guest.goto(link.href);
  // Observe the actual controls connection. A healthy join should carry
  // media over it, without needing a second PeerJS call back to the guest.
  await guest.evaluate(() => {
    const connect = window.peerjs.Peer.prototype.connect;
    window.peerjs.Peer.prototype.connect = function (...args) {
      const data = connect.apply(this, args);
      window.controlsConnection = data.peerConnection;
      return data;
    };
  });
  await connect(guest, '#join');
  await guest.waitForFunction(() => document.querySelector('#game').videoWidth &&
    document.querySelector('#mp').textContent === '90/90');
  const initialFrames = await guest.locator('#game').evaluate(v => v.getVideoPlaybackQuality().totalVideoFrames);
  assert.ok(await guest.evaluate(() => {
    const pc = window.controlsConnection;
    const video = document.querySelector('#game').srcObject.getVideoTracks()[0];
    return pc.sctp?.state === 'connected' && pc.getReceivers().some(r => r.track === video);
  }), 'Guest video should reuse the connection that carries player controls');
  assert.ok(guestAssets.has('company-join.webp'), 'An invite uses the smaller lobby image');
  for (const file of ['index.js', 'index.wasm', 'index.pck', 'company.webp']) {
    assert.ok(!guestAssets.has(file), 'Joining should skip ' + file);
  }
  await guest.click('#sound');
  await guest.waitForFunction(() => {
    const video = document.querySelector('#game');
    return !video.muted && !video.paused &&
      video.srcObject.getAudioTracks().some(t => t.readyState === 'live' && !t.muted);
  });
  assert.match(await guest.locator('#players').innerText(), /P2 · 2\/4/);
  await guest.locator('#friendly-fire[aria-pressed=false]').waitFor();
  assert.ok(await guest.locator('#friendly-fire').isDisabled(), 'Only P1 can change friendly fire');
  console.log('P2 received the game stream and stats.');
  async function owner(n) {
    try {
      await guest.waitForFunction(expected => document.querySelector('#game').dataset.menuOwner === String(expected), n);
    } catch (error) {
      const current = await guest.locator('#game').getAttribute('data-menu-owner');
      throw new Error('Expected menu owner ' + n + ', received ' + current + '. ' + error.message);
    }
  }
  assert.match(await guest.locator('#vitals').innerText(), /Q ×0/);
  for (const [client, slot] of [[host, 'P1'], [guest, 'P2']]) {
    assert.equal(await client.locator('#hero-slot').innerText(), slot);
    const box = await client.locator('#vitals').boundingBox();
    assert.ok(box && box.y < 48 && box.x < 48, slot + ' has a personal upper-left HUD');
  }
  // The new kit contains just the equipped dagger. Take it off for trade
  // and get a gun and staff from the Yard's training tools explicitly.
  await host.keyboard.press('Tab');
  await owner(1);
  assert.ok(await guest.locator('#vitals').isHidden(), 'HUD clears the shared inventory');
  await fire.click();
  await guest.locator('#friendly-fire[aria-pressed=true]').waitFor();
  console.log('Guest inherited friendly fire off and saw the host re-enable it during inventory pause.');
  await host.mouse.click(237, 542, {button: 'right'});
  await host.keyboard.press('Tab');
  await owner(0);
  await guest.keyboard.press('KeyV');
  const loadout = guest.locator('#settings select').first();
  await loadout.selectOption({label: 'Ember Pistol'});
  assert.doesNotMatch(await loadout.innerText(), /Staff|Rifle|Launcher|Flamethrower/);
  await guest.waitForFunction(() => document.querySelector('#ammo').textContent.includes('6/6'));
  await guest.keyboard.press('Escape');
  await guest.mouse.click(960, 270, {delay: 90});
  await guest.waitForFunction(() => document.querySelector('#ammo').textContent.includes('5/6'));
  assert.match(await guest.locator('#ammo').innerText(), /112 reserve/);
  assert.equal(await host.locator('#ammo').innerText(), '');
  // P2's second set starts empty. Switch back while editing the guest's own pack.
  const hostGear = await host.locator('#gear').innerText();
  await guest.keyboard.press('KeyE');
  await guest.waitForFunction(() => !document.querySelector('#ammo').textContent);
  assert.match(await guest.locator('#gear').innerText(), /Set II.*Unarmed/);
  assert.equal(await host.locator('#gear').innerText(), hostGear);
  await guest.keyboard.press('Tab');
  await owner(2);
  await guest.keyboard.press('KeyE');
  await guest.keyboard.press('Tab');
  await owner(0);
  await guest.waitForFunction(() => document.querySelector('#ammo').textContent.includes('5/6'));
  assert.match(await guest.locator('#gear').innerText(), /Set I .*Pistol/);
  assert.equal(await host.locator('#gear').innerText(), hostGear);
  // Preview an advanced kit in training with cheats, then test a paid cast.
  await guest.keyboard.press('KeyL');
  await guest.waitForFunction(() => document.querySelector('#ammo').textContent.includes('Unlimited'));
  await guest.keyboard.press('KeyV');
  await guest.locator('#training[open]').waitFor();
  await loadout.selectOption({label: 'Falchion and Emerald Staff'});
  await guest.waitForFunction(() => !document.querySelector('#ammo').textContent);
  await guest.keyboard.press('Escape');
  await guest.keyboard.press('KeyL');
  await guest.waitForFunction(() => document.querySelector('#cost').textContent.includes('15 / cast'));
  await guest.mouse.click(450, 440, { button: 'right', delay: 90 });
  await guest.waitForFunction(() => document.querySelector('#mp').textContent === '75/90');
  assert.equal(await host.locator('#mp').innerText(), '90/90');
  // A training hit locks out casts briefly. Test that reaction last.
  await guest.keyboard.press('KeyV');
  await guest.getByRole('button', {name: 'Hit me'}).click();
  await guest.waitForFunction(() => parseInt(document.querySelector('#hp').textContent) < 100);
  assert.equal(await host.locator('#hp').innerText(), '100/100');
  await guest.getByRole('button', {name: 'Restore'}).click();
  await guest.waitForFunction(() => document.querySelector('#hp').textContent === '100/100');
  await guest.keyboard.press('Escape');
  console.log('Verified separate P1 and P2 health, mana and ammunition after damage, a shot and Renewal.');
  // Both browsers must agree on the same offer. Observe real pack counts
  // after reopening, rather than inferring success from the dialog closing.
  await guest.keyboard.press("KeyX");
  await guest.click('#exchange [data-action=invite][data-index="1"]');
  await host.click('#exchange [data-action=accept]');
  function item(client, side, file, incoming = false) {
    return client.locator('#exchange-' + side + ' .item' + (incoming ? '.incoming' : ':not(.incoming)'),
      { has: client.locator('img[src$="' + file + '.png"]') });
  }
  async function dragAcross(client, tile, side) {
    await tile.dragTo(client.locator('#exchange-' + side + ' .grid'));
  }
  const dagger = item(host, 'mine', 'weapon-dagger');
  const received = item(guest, 'mine', 'weapon-dagger', true);
  await dragAcross(host, dagger, 'theirs');
  await item(host, 'theirs', 'weapon-dagger', true).waitFor();
  await dragAcross(guest, received, 'theirs');
  await item(guest, 'theirs', 'weapon-dagger').waitFor();
  await dragAcross(host, dagger, 'theirs');
  await received.waitFor();
  const rounds = item(guest, 'mine', 'ammo-light');
  // P1 can propose taking a whole stack from P2. P2 can undo that
  // proposal from the other bag before offering a single round.
  await dragAcross(host, item(host, 'theirs', 'ammo-light'), 'mine');
  const whole = item(host, 'mine', 'ammo-light', true);
  await whole.waitFor();
  assert.equal(await whole.getAttribute('data-count'), '112');
  await dragAcross(guest, item(guest, 'theirs', 'ammo-light', true), 'mine');
  await item(host, 'theirs', 'ammo-light').waitFor();
  await rounds.click();
  await guest.click('#exchange [data-step=one]');
  await item(host, 'mine', 'ammo-light', true).waitFor();
  await guest.locator('#exchange-mine .item[data-count="111"]:has(img[src$="ammo-light.png"])').waitFor();
  await host.waitForFunction(() => [...document.querySelectorAll("#exchange img")].every(i => i.naturalWidth));
  if (process.env.RATTLEHELM_TRADE_SCREEN) await host.screenshot({ path: process.env.RATTLEHELM_TRADE_SCREEN });
  await host.click('#exchange [data-action=confirm]');
  await guest.locator('#exchange .ready').waitFor();
  await guest.click('#exchange [data-action=confirm]');
  await host.locator('#exchange').waitFor({ state: 'hidden' });
  await guest.locator('#exchange').waitFor({ state: 'hidden' });
  await guest.click('#trade');
  await guest.locator('#exchange-mine img[src$="weapon-dagger.png"]').nth(1).waitFor();
  await guest.locator('#exchange-mine .item[data-count="111"]:has(img[src$="ammo-light.png"])').waitFor();
  await guest.keyboard.press('Escape');
  await guest.locator('#exchange').waitFor({ state: 'hidden' });
  assert.equal(await guest.locator('#bag').evaluate(b => b.hidden), false,
    'Guest controls must be available as soon as the exchange closes');
  console.log("Exchanged a dagger for one round and verified guest inventory.");
  const resolution = () => guest.locator('#game').evaluate(v => v.videoWidth + '×' + v.videoHeight);
  const afterTrade = await resolution();
  try {
    await guest.waitForFunction(() => {
      const video = document.querySelector('#game');
      return video.videoWidth >= 1280 && video.videoHeight >= 720;
    });
  } catch (error) {
    throw new Error('Guest stream after trade was ' + afterTrade + ', now ' + await resolution() +
      '. Expected at least 1280×720. ' + error.message);
  }
  console.log('Received HD gameplay at', await guest.locator('#game').evaluate(v => [v.videoWidth, v.videoHeight]));
  await guest.keyboard.press('Tab');
  await owner(2);
  if (process.env.RATTLEHELM_BAG_SCREEN) {
    await guest.waitForTimeout(1100);
    await guest.screenshot({path: process.env.RATTLEHELM_BAG_SCREEN});
  }
  await host.keyboard.press('Escape');
  await guest.mouse.click(1109, 91);
  await owner(0);
  await guest.keyboard.press('KeyJ');
  await owner(2);
  await guest.keyboard.press('Escape');
  await owner(0);
  console.log("Opened the guest backpack, used its close button, opened recipes and resumed play.");
  await guest.click('#assist');
  await guest.waitForFunction(() => document.querySelector('#assist').getAttribute('aria-pressed') === 'true');
  await guest.keyboard.press('KeyD', { delay: 100 });
  await guest.waitForFunction(() => document.querySelector('#assist').getAttribute('aria-pressed') === 'false');
  assert.ok(await guest.locator('#game').evaluate((v, first) => {
    const quality = v.getVideoPlaybackQuality();
    return quality.totalVideoFrames - quality.droppedVideoFrames > first;
  }, initialFrames), 'The guest continues to receive playable frames during interactions');
  console.log('Guest enabled Auto and took back manual control while video was playing.');
  await checkDirect(host, guest);
  await guest.click('#leave');
  await host.waitForFunction(() => document.querySelector('#players').textContent.includes('1/4'));
  assert.deepEqual([...new Set(errors)].slice(0, 3), []);
  console.log('Guest disconnected and the host regained the slot.');
} catch (error) {
  if (process.env.GITHUB_ACTIONS) {
    const line = error.stack?.match(/browser_coop\.mjs:(\d+)/)?.[1] || 1;
    const message = [error.message, ...errors].join(' ').replace(/[\r\n]+/g, ' ').slice(0, 380);
    console.error(`::error file=ci/browser_coop.mjs,line=${line}::${message}`);
  }
  throw error;
} finally {
  await browser.close();
}
