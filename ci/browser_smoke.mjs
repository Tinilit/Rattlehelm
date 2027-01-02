import assert from 'node:assert/strict';
import { mkdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { chromium } from 'playwright';

const [address, output = 'build/browser-smoke'] = process.argv.slice(2);
if (!address) {
  throw new Error('Usage: node ci/browser_smoke.mjs <URL> [output directory]');
}

const url = new URL(address);
const expectedAssets = new Set(['index.js', 'index.wasm', 'index.pck']);
const loadedAssets = new Set();
const messages = [];
const errors = [];
await mkdir(output, { recursive: true });

const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_BIN || undefined,
  args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'],
});

try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  page.on('console', message => {
    messages.push(`${message.type()} ${message.text()}`);
    // Chromium reports invalid WebGL buffer bindings as warnings, even
    // when an animated mesh triggers one on every frame.
    if (message.type() === 'error' || /^(?:ERROR:|SCRIPT ERROR:)/m.test(message.text())
        || message.text().includes('WebGL: INVALID_OPERATION: bindBuffer:')) {
      errors.push(message.text());
    }
  });
  page.on('pageerror', error => errors.push(error.message));
  page.on('requestfailed', request => errors.push(`${request.url()} ${request.failure()?.errorText}`));
  page.on('response', response => {
    const path = new URL(response.url()).pathname;
    if (!response.ok()) {
      errors.push(`HTTP ${response.status()} ${path}`);
      return;
    }
    const file = path.split('/').at(-1);
    if (expectedAssets.has(file)) loadedAssets.add(file);
  });

  try {
    await page.goto(url.href);
    if (await page.locator('#solo').count()) await page.locator('#solo').click();
    await page.waitForFunction(() => {
      const canvas = document.getElementById('canvas');
      return canvas?.width > 0 && canvas.height > 0 && !document.getElementById('status');
    }, null, { timeout: 30_000 });
    assert.deepEqual(loadedAssets, expectedAssets);
    const expectedCommit = process.env.RATTLEHELM_BUILD_SHA;
    if (expectedCommit) {
      const stamp = await page.request.get(new URL('build-id.json', url).href);
      assert.ok(stamp.ok(), 'The build revision is available');
      assert.equal((await stamp.json()).commit, expectedCommit);
    }
    if (process.env.RATTLEHELM_EXERCISE_YARD === '1') await exerciseYard(page, output);
    assert.deepEqual(errors, []);
    console.log('Rattlehelm loaded the Godot canvas and all required web assets.');
  } catch (error) {
    if (process.env.GITHUB_ACTIONS) {
      const summary = [error.message, ...errors].join(' ').replaceAll('%', '%25').replace(/[\r\n]+/g, ' ');
      console.error(`::error title=Web playtest::${summary.slice(0, 1000)}`);
    }
    await page.screenshot({ path: join(output, 'failure.png') });
    throw error;
  }
} finally {
  await writeFile(join(output, 'browser.log'), [...messages, ...errors].join('\n'));
  await browser.close();
}

async function exerciseYard(page, output) {
  await page.locator('#canvas').focus();
  const clip = { x: 120, y: 230, width: 1040, height: 330 };
  const capture = (file) => page.screenshot({ clip, path: join(output, `${file}.png`) });
  const gear = { x: 28, y: 27, width: 390, height: 25 };
  const readGear = () => page.screenshot({ clip: gear });
  const startingGear = await readGear();
  await page.keyboard.press('KeyG', { delay: 90 });
  await page.waitForTimeout(130);
  assert.ok((await readGear()).equals(startingGear), 'G no longer switches sets');
  await page.keyboard.press('Digit3', { delay: 90 });
  await page.waitForTimeout(130);
  assert.ok((await readGear()).equals(startingGear), 'Number keys leave the starting weapon set alone');
  // Combat auto-relaxes after one second. Capture only the HUD directly
  // from Chromium so screenshot preparation on software WebGL cannot
  // consume most of that window before the second C press.
  const cdp = await page.context().newCDPSession(page);
  const stanceStatus = { x: 24, y: 75, width: 420, height: 25, scale: 1 };
  const readStance = async () => (await cdp.send('Page.captureScreenshot', { clip: stanceStatus })).data;
  const relaxed = await readStance();
  const title = { x: 143, y: 65, width: 172, height: 44 };
  const beforeBag = await page.screenshot({ clip: title });
  await page.keyboard.press('Tab', { delay: 85 });
  await page.waitForTimeout(280);
  assert.ok(!(await page.screenshot({ clip: title })).equals(beforeBag), 'Tab opens Inventory on the Web canvas');
  await page.screenshot({ path: join(output, 'yard-inventory.png') });
  const backpack = { x: 565, y: 126, width: 570, height: 490 };
  const left = { x: 134, y: 128, width: 406, height: 488 };
  const bagPixels = await page.screenshot({ clip: backpack });
  const gearPanel = await page.screenshot({ clip: left });
  await page.mouse.click(734, 88); // Set II
  await page.waitForTimeout(220);
  assert.ok((await page.screenshot({ clip: backpack })).equals(bagPixels), 'The inactive first set still reserves its dagger');
  assert.ok(!(await page.screenshot({ clip: left })).equals(gearPanel), 'The empty second set removes the dagger from the hand');
  await page.keyboard.press('KeyE', { delay: 85 });
  await page.waitForTimeout(220);
  assert.ok((await page.screenshot({ clip: backpack })).equals(bagPixels), 'Both sets keep the dagger out of the backpack');
  await page.mouse.click(482, 88);
  await page.waitForTimeout(250);
  const potion = await page.screenshot({ clip: left });
  assert.ok(!potion.equals(gearPanel), 'Recipes replace the paper doll');
  assert.ok((await page.screenshot({ clip: backpack })).equals(bagPixels), 'Recipes keep the exact inventory grid and detail panel');
  await page.mouse.click(241, 220);
  await page.waitForTimeout(240);
  assert.ok(!(await page.screenshot({ clip: left })).equals(potion), 'The recipe book changes from healing to mana potions');
  await page.screenshot({ path: join(output, 'yard-recipes.png') });
  await page.keyboard.press('KeyJ', { delay: 85 });
  await page.waitForTimeout(220);
  assert.ok((await page.screenshot({ clip: backpack })).equals(bagPixels), 'Returning to equipment keeps the backpack in place');
  await page.keyboard.press('Tab', { delay: 85 });
  await page.waitForTimeout(190);
  assert.ok((await page.screenshot({ clip: title })).equals(beforeBag), 'Tab closes Inventory and restores the HUD');
  await page.keyboard.press('KeyJ', { delay: 85 });
  await page.waitForTimeout(270);
  assert.ok((await page.screenshot({ clip: backpack })).equals(bagPixels), 'J opens the same backpack from the Yard');
  await page.keyboard.press('KeyJ', { delay: 85 });
  await page.waitForTimeout(220);
  assert.ok((await page.screenshot({ clip: title })).equals(beforeBag), 'J closes the direct book shortcut and restores the HUD');
  await page.keyboard.press('KeyC', { delay: 85 });
  await page.evaluate(() => new Promise(requestAnimationFrame));
  assert.ok((await readStance()) !== relaxed, 'C switches the displayed stance');
  await page.keyboard.press('KeyC', { delay: 85 });
  await page.waitForTimeout(230);
  assert.ok((await readStance()) === relaxed, 'C returns to the initial stance');
  await cdp.detach();
  const initial = await capture('yard-start');
  const hitCounter = { x: 24, y: 25, width: 630, height: 30 };
  const fresh = await page.screenshot({ clip: hitCounter });
  await page.mouse.move(751, 474);
  await page.keyboard.press('KeyE', { delay: 90 });
  await page.waitForTimeout(200);
  assert.ok(!(await readGear()).equals(startingGear), 'E switches to the empty second set in the Yard');
  await page.keyboard.press('KeyE', { delay: 90 });
  await page.waitForTimeout(200);
  assert.ok(fresh.equals(await page.screenshot({ clip: hitCounter })), 'E restores the original gear without attacking');
  await page.keyboard.press('Space', { delay: 60 });
  await page.waitForTimeout(210);
  const jumping = await capture('yard-jump');
  assert.ok(!jumping.equals(initial), 'Space starts a visibly airborne jump');
  // A screenshot can take longer than the jump on software WebGL. Send
  // the two presses without waiting for a screenshot between them.
  await page.waitForTimeout(660);
  await page.keyboard.press('Space', { delay: 60 });
  await page.waitForTimeout(235);
  await page.keyboard.press('Space', { delay: 50 });
  await page.waitForTimeout(95);
  const secondJump = await capture('yard-double-jump');
  assert.ok(!secondJump.equals(initial), 'Space again changes the airborne pose');
  await page.waitForTimeout(830);
  // Start in run mode. Walk the depth routes and toggle back to run for the long crossings.
  await page.keyboard.press('CapsLock', { delay: 70 });
  await hold(page, ['KeyW'], 600);
  const inland = await capture('yard-depth-inland');
  await hold(page, ['KeyS'], 840);
  const forward = await capture('yard-depth-forward');
  assert.ok(!inland.equals(initial) && !forward.equals(inland), 'W and S move the visible guard across the floor');

  await page.keyboard.press('Backspace');
  await page.keyboard.press('CapsLock', { delay: 70 });
  await hold(page, ['KeyA', 'KeyW'], 380);
  await hold(page, ['KeyA'], 560);
  await page.keyboard.press('CapsLock', { delay: 70 });
  const rack = await capture('yard-rack');
  assert.ok(!rack.equals(initial), 'A diagonal run reaches the equipment rack');
  const menu = { x: 875, y: 62, width: 382, height: 644 };
  const beforeMenu = await page.screenshot({ clip: menu });
  await page.keyboard.press('KeyI', { delay: 95 });
  await page.waitForTimeout(130);
  const openMenu = await page.screenshot({ clip: menu, path: join(output, 'yard-equipment.png') });
  assert.ok(!openMenu.equals(beforeMenu), 'I opens the equipment panel near the rack');
  const row = index => 129 + index * 35;
  const option = index => ({ x: 1025, y: row(index) - 9, width: 180, height: 18 });
  const choose = (index, item, label) => changeEquipment(page, row(index), item, label, option(index));
  await choose(0, 1, 'main-hand falchion');
  await choose(0, 2, 'main-hand dagger');
  await choose(1, 1, 'off-hand weapon');
  await choose(4, 1, 'leg equipment');
  const previousHelmet = await page.screenshot({ clip: option(3) });
  const previousLegs = await page.screenshot({ clip: option(4) });
  await choose(2, 2, 'body armor');
  assert.ok(!(await page.screenshot({ clip: option(3) })).equals(previousHelmet), 'Body armor fits a matching helmet');
  assert.ok((await page.screenshot({ clip: option(4) })).equals(previousLegs), 'Body armor preserves the selected trousers');
  await choose(3, 2, 'helmet override');
  await choose(5, 2, 'head');
  await choose(6, 1, 'hairstyle');
  await choose(7, 1, 'beard');
  await choose(8, 1, 'moustache');
  await choose(9, 1, 'hair color');
  await choose(10, 3, 'animation preview');
  const preview = { x: 905, y: 525, width: 324, height: 122 };
  const firstPreviewPose = await page.screenshot({ clip: preview });
  await page.waitForTimeout(165);
  assert.ok(!(await page.screenshot({ clip: preview })).equals(firstPreviewPose), 'The workshop animates the fitted preview');
  await page.screenshot({ clip: menu, path: join(output, 'yard-customized.png') });
  await page.keyboard.press('KeyI', { delay: 95 });
  await page.waitForTimeout(120);
  assert.ok((await page.screenshot({ clip: menu })).equals(beforeMenu), 'I closes the equipment panel');
  await capture('yard-new-equipment');

  await page.keyboard.press('Backspace', { delay: 80 });
  await page.keyboard.press('KeyP', { delay: 80 });
  const airStatus = { x: 27, y: 75, width: 78, height: 20 };
  const inactive = await page.screenshot({ clip: airStatus });
  const airborneAttacks = [];
  for (const [button, hand] of [['left', 'main'], ['right', 'off']]) {
    await page.keyboard.press('Space', { delay: 180 });
    await page.waitForTimeout(110);
    await attackClick(page, button, 85);
    const active = await page.screenshot({ clip: airStatus });
    assert.ok(!active.equals(inactive), `${button} click starts an attack in the air`);
    airborneAttacks.push(active);
    await capture(`yard-air-${hand}-attack`);
    await page.waitForTimeout(1450);
    assert.ok((await page.screenshot({ clip: airStatus })).equals(inactive), 'The air attack clears after landing');
  }
  assert.ok(!airborneAttacks[0].equals(airborneAttacks[1]), 'Both equipped hands attack in the air');
  await page.keyboard.press('KeyP', { delay: 80 });
  await page.keyboard.press('KeyP', { delay: 80 });

  await page.keyboard.press('Backspace');
  await hold(page, ['KeyD'], 720);
  await checkSwing(page, hitCounter, 'left', 'yard-main-hit', output);
  await checkSwing(page, hitCounter, 'right', 'yard-off-hit', output);
  const beforeCombo = await page.screenshot({ clip: hitCounter });
  await attackClick(page, 'left', 60);
  await page.waitForTimeout(100);
  await attackClick(page, 'left', 60);
  await page.waitForTimeout(230);
  await attackClick(page, 'left', 60);
  await page.waitForTimeout(750);
  const afterCombo = await page.screenshot({ clip: hitCounter, path: join(output, 'yard-combo-hits.png') });
  assert.ok(!afterCombo.equals(beforeCombo), 'The equipped combo scores hits on the practice target');

  await page.keyboard.press('Backspace');
  await page.keyboard.press('KeyT', { delay: 90 });
  await page.keyboard.press('BracketLeft', { delay: 90 });
  await page.waitForTimeout(180);
  const standing = await capture('yard-opponent');
  await page.keyboard.press('KeyY', { delay: 90 });
  await page.waitForTimeout(900);
  const fallen = await capture('yard-knockdown');
  assert.ok(!fallen.equals(standing), 'A knockdown changes the painted opponent');
  await page.keyboard.press('KeyK', { delay: 90 });
  await page.waitForTimeout(940);
  const recovered = await capture('yard-get-up');
  assert.ok(!recovered.equals(fallen), 'The fallen opponent recovers');
  // Keep both hands as fitted in the Workshop, even across a long keypress.
  const locked = await page.screenshot({ clip: hitCounter });
  await hold(page, ['KeyE'], 630);
  assert.ok(!(await page.screenshot({ clip: hitCounter })).equals(locked), 'Holding E switches to the other set');
  await page.keyboard.press('KeyE', { delay: 90 });
  await page.waitForTimeout(200);
  assert.ok((await page.screenshot({ clip: hitCounter })).equals(locked), 'Both Workshop weapons return together');
  await page.mouse.move(1050, 400);
  await hold(page, ['KeyA'], 320);
  await page.waitForTimeout(450);
  // Explicitly unlock late-game training kits for the preset check.
  // Otherwise the picker skips locked entries when moving with the arrows.
  await page.keyboard.press('KeyL', { delay: 90 });
  const beforePanel = await page.screenshot();
  await page.keyboard.press('KeyV', { delay: 90 });
  await page.waitForTimeout(120);
  const panel = await page.screenshot({ path: join(output, 'yard-debug.png') });
  assert.ok(!panel.equals(beforePanel), 'The exported game opens its debug controls');
  // Prepare a shotgun in set I and a rifle in set II. Keep a spare axe
  // in the bag so a legacy shortcut would visibly change the equipment.
  const loadoutRow = 116;
  const loadoutLabel = { x: 965, y: loadoutRow - 9, width: 235, height: 18 };
  await changeEquipment(page, loadoutRow, 7, 'battle axe loadout', loadoutLabel);
  await changeEquipment(page, loadoutRow, 8, 'shotgun loadout', loadoutLabel);
  await page.keyboard.press('KeyV', { delay: 90 });
  await page.keyboard.press('KeyE', { delay: 90 });
  await page.keyboard.press('KeyV', { delay: 90 });
  await page.waitForTimeout(120);
  await changeEquipment(page, loadoutRow, 14, 'rifle loadout', loadoutLabel);
  await page.keyboard.press('KeyV', { delay: 90 });
  await page.keyboard.press('KeyL', { delay: 90 });
  await page.keyboard.press('Backspace', { delay: 90 });
  await page.waitForTimeout(160);
  // Reset puts the player at the guild spawn, within reach of the board.
  const banner = { x: 457, y: 42, width: 366, height: 49 };
  const hall = await page.screenshot({ clip: banner });
  await page.keyboard.press('KeyF', { delay: 90 });
  await page.waitForTimeout(260);
  const contracts = await page.screenshot({ clip: banner });
  assert.ok(!contracts.equals(hall), 'F opens the guild contract map at spawn');
  await page.screenshot({ path: join(output, 'guild-contracts.png') });
  await page.keyboard.press('Enter', { delay: 90 });
  await page.waitForTimeout(260);
  const crypt = await capture('watch-crypt');
  assert.ok(!(await page.screenshot({ clip: banner })).equals(contracts), 'Enter accepts the village contract');
  // Restart preserves both sets and keeps the gear visible on slow software renderers.
  const restart = () => page.keyboard.press('Backspace', { delay: 90 });
  async function checkSwitch(previous, weapon) {
    await restart();
    await page.keyboard.press('KeyE', { delay: 90 });
    for (let attempt = 0; attempt < 3; attempt++) {
      await page.waitForTimeout(150);
      const current = await readGear();
      if (!current.equals(previous)) return current;
    }
    assert.fail(`The arena preset switch did not equip the ${weapon}`);
  }
  await restart();
  const rifle = await readGear();
  await page.keyboard.press('Digit2', { delay: 90 });
  await page.waitForTimeout(150);
  assert.ok((await readGear()).equals(rifle), 'Digit2 leaves the spare axe in the bag');
  await page.mouse.move(750, 475);
  await page.mouse.wheel(0, 100);
  await page.waitForTimeout(150);
  assert.ok((await readGear()).equals(rifle), 'The wheel leaves the rifle equipped');
  const shotgun = await checkSwitch(rifle, 'shotgun');
  await page.mouse.move(920, 435);
  await page.mouse.click(920, 435, { delay: 70 });
  await capture('arena-shotgun');
  assert.ok((await checkSwitch(shotgun, 'rifle')).equals(rifle), 'Two E presses restore the rifle');
  await page.keyboard.press('Backspace', { delay: 90 });
  await page.mouse.move(920, 435);
  await page.mouse.down();
  await page.waitForTimeout(275);
  await page.mouse.up();
  await page.keyboard.down('KeyD');
  await page.waitForTimeout(100);
  await page.keyboard.press('KeyR', { delay: 65 });
  await page.waitForTimeout(335);
  await capture('arena-reload');
  await page.keyboard.up('KeyD');
  await page.keyboard.press('Backspace', { delay: 90 });
  await page.mouse.down();
  await page.waitForTimeout(275);
  await page.keyboard.press('Shift', { delay: 65 });
  await page.mouse.up();
  await capture('arena-dash');
  await page.waitForTimeout(290);
  await page.mouse.down();
  await hold(page, ['KeyD'], 400);
  await page.mouse.move(685, 433);
  await page.waitForTimeout(470);
  await page.screenshot({ path: join(output, 'arena-combat.png') });
  await page.mouse.up();
  await page.keyboard.press('Backspace', { delay: 90 });
  await page.waitForTimeout(160);
  await page.keyboard.press('KeyF', { delay: 90 });
  await page.waitForTimeout(130);
  const returned = await capture('yard-return');
  assert.ok(!returned.equals(crypt), 'The west passage returns to the guild');
  await page.keyboard.press('KeyF', { delay: 90 });
  await page.waitForTimeout(260);
  assert.ok((await page.screenshot({ clip: banner })).equals(contracts), 'The board is in reach after returning');
  await page.keyboard.press('Escape', { delay: 90 });
  console.log('The Web game responded to stance, jump, both hands on the ground and in the air, the Workshop, recovery, the contract board and the west passage.');
}

async function hold(page, keys, duration) {
  for (const key of keys) await page.keyboard.down(key);
  await page.waitForTimeout(duration);
  for (const key of keys.toReversed()) await page.keyboard.up(key);
  await page.waitForTimeout(130);
}

async function changeEquipment(page, y, item, label, proof) {
  await page.mouse.move(867, y);
  await page.waitForTimeout(45);
  const previous = await page.screenshot({ clip: proof });
  await page.mouse.click(1117, y);
  for (let index = 0; index <= item; index++) await page.keyboard.press('ArrowDown', { delay: 75 });
  await page.keyboard.press('Enter', { delay: 75 });
  await page.mouse.move(867, y);
  await page.waitForTimeout(120);
  assert.ok(!(await page.screenshot({ clip: proof })).equals(previous), `The equipment panel updates the ${label}`);
}

async function attackClick(page, button, delay) {
  await page.mouse.click(750, 475, { button, delay });
}

async function checkSwing(page, hitCounter, button, file, output) {
  const previous = await page.screenshot({ clip: hitCounter });
  await attackClick(page, button, 110);
  await page.waitForTimeout(730);
  const current = await page.screenshot({ clip: hitCounter, path: join(output, `${file}.png`) });
  assert.ok(!current.equals(previous), `${button} click scores a hit with the equipped hand`);
}
