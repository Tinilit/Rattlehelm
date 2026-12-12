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
    if (message.type() === 'error' || /^(?:ERROR:|SCRIPT ERROR:)/m.test(message.text())) errors.push(message.text());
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
    await page.screenshot({ path: join(output, 'failure.png') });
    throw error;
  }
} finally {
  await writeFile(join(output, 'browser.log'), [...messages, ...errors].join('\n'));
  await browser.close();
}

async function exerciseYard(page, output) {
  await page.locator('#canvas').click({ position: { x: 640, y: 485 } });
  const clip = { x: 120, y: 230, width: 1040, height: 330 };
  const capture = (file) => page.screenshot({ clip, path: join(output, `${file}.png`) });
  const stanceStatus = { x: 24, y: 75, width: 420, height: 25 };
  const relaxed = await page.screenshot({ clip: stanceStatus });
  await page.keyboard.press('KeyC', { delay: 85 });
  await page.waitForTimeout(230);
  assert.ok(!(await page.screenshot({ clip: stanceStatus })).equals(relaxed), 'C switches the displayed stance');
  await page.keyboard.press('KeyC', { delay: 85 });
  await page.waitForTimeout(230);
  assert.ok((await page.screenshot({ clip: stanceStatus })).equals(relaxed), 'C returns to the initial stance');
  const initial = await capture('yard-start');
  await page.keyboard.press('Space', { delay: 60 });
  await page.waitForTimeout(210);
  const jumping = await capture('yard-jump');
  assert.ok(!jumping.equals(initial), 'Space starts a visibly airborne jump');
  await page.waitForTimeout(650);
  await hold(page, ['KeyW'], 600);
  const inland = await capture('yard-depth-inland');
  await hold(page, ['KeyS'], 840);
  const forward = await capture('yard-depth-forward');
  assert.ok(!inland.equals(initial) && !forward.equals(inland), 'W and S move the visible guard across the floor');

  await page.keyboard.press('KeyR');
  await hold(page, ['Shift', 'KeyA', 'KeyW'], 490);
  await hold(page, ['Shift', 'KeyA'], 840);
  const rack = await capture('yard-rack');
  assert.ok(!rack.equals(initial), 'A diagonal run reaches the equipment rack');
  const menu = { x: 875, y: 62, width: 382, height: 620 };
  const beforeMenu = await page.screenshot({ clip: menu });
  await page.keyboard.press('KeyI', { delay: 95 });
  await page.waitForTimeout(130);
  const openMenu = await page.screenshot({ clip: menu, path: join(output, 'yard-equipment.png') });
  assert.ok(!openMenu.equals(beforeMenu), 'I opens the equipment panel near the rack');
  await changeEquipment(page, 132, 3, 'main-hand weapon');
  await changeEquipment(page, 177, 2, 'off-hand weapon');
  await changeEquipment(page, 222, 2, 'leg equipment');
  const option = (y) => ({ x: 1024, y: y - 17, width: 213, height: 34 });
  await changeEquipment(page, 266, 2, 'head', option(266));
  await changeEquipment(page, 310, 2, 'hairstyle', option(310));
  await changeEquipment(page, 354, 2, 'hair color', option(354));
  await changeEquipment(page, 398, 2, 'helmet', option(398));
  await changeEquipment(page, 442, 2, 'body armor', option(442));
  await changeEquipment(page, 486, 4, 'animation preview', option(486));
  const preview = { x: 905, y: 525, width: 324, height: 122 };
  const firstPreviewPose = await page.screenshot({ clip: preview });
  await page.waitForTimeout(165);
  assert.ok(!(await page.screenshot({ clip: preview })).equals(firstPreviewPose), 'The workshop animates the fitted preview');
  await page.screenshot({ clip: menu, path: join(output, 'yard-customized.png') });
  await page.keyboard.press('KeyI', { delay: 95 });
  await page.waitForTimeout(120);
  assert.ok((await page.screenshot({ clip: menu })).equals(beforeMenu), 'I closes the equipment panel');
  await capture('yard-new-equipment');

  await page.keyboard.press('KeyR', { delay: 80 });
  await page.keyboard.press('KeyP', { delay: 80 });
  const airStatus = { x: 27, y: 75, width: 78, height: 20 };
  const inactive = await page.screenshot({ clip: airStatus });
  const airborneAttacks = [];
  for (const [key, hand] of [['KeyU', 'main'], ['KeyK', 'off']]) {
    await page.keyboard.press('Space', { delay: 180 });
    await page.waitForTimeout(110);
    await page.keyboard.press(key, { delay: 85 });
    const active = await page.screenshot({ clip: airStatus });
    assert.ok(!active.equals(inactive), `${key} starts an attack in the air`);
    airborneAttacks.push(active);
    await capture(`yard-air-${hand}-attack`);
    await page.waitForTimeout(1450);
    assert.ok((await page.screenshot({ clip: airStatus })).equals(inactive), 'The air attack clears after landing');
  }
  assert.ok(!airborneAttacks[0].equals(airborneAttacks[1]), 'Both equipped hands attack in the air');
  await page.keyboard.press('KeyP', { delay: 80 });
  await page.keyboard.press('KeyP', { delay: 80 });

  await page.keyboard.press('KeyR');
  await hold(page, ['KeyD'], 720);
  const hitCounter = { x: 24, y: 25, width: 540, height: 30 };
  await checkSwing(page, hitCounter, 'KeyU', 'yard-main-hit', output);
  await checkSwing(page, hitCounter, 'KeyK', 'yard-off-hit', output);
  const beforeCombo = await page.screenshot({ clip: hitCounter });
  await page.keyboard.press('KeyJ', { delay: 60 });
  await page.waitForTimeout(100);
  await page.keyboard.press('KeyJ', { delay: 60 });
  await page.waitForTimeout(230);
  await page.keyboard.press('KeyJ', { delay: 60 });
  await page.waitForTimeout(750);
  const afterCombo = await page.screenshot({ clip: hitCounter, path: join(output, 'yard-combo-hits.png') });
  assert.ok(!afterCombo.equals(beforeCombo), 'The equipped combo scores hits on the practice target');

  await page.keyboard.press('KeyR');
  await page.keyboard.press('KeyT', { delay: 90 });
  await page.keyboard.press('BracketLeft', { delay: 90 });
  await page.waitForTimeout(180);
  const standing = await capture('yard-opponent');
  await page.keyboard.press('KeyF', { delay: 90 });
  await page.waitForTimeout(900);
  const fallen = await capture('yard-knockdown');
  assert.ok(!fallen.equals(standing), 'A knockdown changes the painted opponent');
  await page.keyboard.press('KeyE', { delay: 90 });
  await page.waitForTimeout(940);
  const recovered = await capture('yard-get-up');
  assert.ok(!recovered.equals(fallen), 'The fallen opponent recovers');
  const beforePanel = await page.screenshot();
  await page.keyboard.press('KeyV', { delay: 90 });
  await page.waitForTimeout(120);
  const panel = await page.screenshot({ path: join(output, 'yard-debug.png') });
  assert.ok(!panel.equals(beforePanel), 'The exported game opens its debug controls');
  await page.keyboard.press('KeyV', { delay: 90 });
  await page.keyboard.press('KeyR', { delay: 90 });
  await hold(page, ['KeyW'], 590);
  await hold(page, ['Shift', 'KeyD'], 2860);
  const gate = await capture('yard-east-passage');
  await page.keyboard.press('Enter', { delay: 90 });
  await page.waitForTimeout(260);
  const crypt = await capture('watch-crypt');
  assert.ok(!crypt.equals(gate), 'The east passage opens Watch Crypt with its own arena');
  await page.keyboard.press('Enter', { delay: 90 });
  await page.waitForTimeout(130);
  const returned = await capture('yard-return');
  assert.ok(!returned.equals(crypt), 'The west passage returns to the Training Yard');
  console.log('The Web game responded to stance, jump, both hands on the ground and in the air, the Workshop, recovery, and both passages.');
}

async function hold(page, keys, duration) {
  for (const key of keys) await page.keyboard.down(key);
  await page.waitForTimeout(duration);
  for (const key of keys.toReversed()) await page.keyboard.up(key);
  await page.waitForTimeout(130);
}

async function changeEquipment(page, y, steps, label, proof = { x: 24, y: 24, width: 540, height: 32 }) {
  const previous = await page.screenshot({ clip: proof });
  await page.mouse.click(1117, y);
  for (let step = 0; step < steps; step++) await page.keyboard.press('ArrowDown', { delay: 75 });
  await page.keyboard.press('Enter', { delay: 75 });
  await page.waitForTimeout(120);
  assert.ok(!(await page.screenshot({ clip: proof })).equals(previous), `The equipment panel updates the ${label}`);
}

async function checkSwing(page, hitCounter, key, file, output) {
  const previous = await page.screenshot({ clip: hitCounter });
  await page.keyboard.press(key, { delay: 110 });
  await page.waitForTimeout(730);
  const current = await page.screenshot({ clip: hitCounter, path: join(output, `${file}.png`) });
  assert.ok(!current.equals(previous), `${key} scores a hit with the equipped hand`);
}
