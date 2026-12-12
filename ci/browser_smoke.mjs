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
  const initial = await capture('yard-start');
  await page.keyboard.down('KeyD');
  await page.waitForTimeout(640);
  await page.keyboard.up('KeyD');
  await page.waitForTimeout(220);
  const walked = await capture('yard-walk');
  assert.ok(!walked.equals(initial), 'Walking changes the rendered Training Yard');

  await page.keyboard.down('KeyJ');
  let swing = walked;
  for (let sample = 0; sample < 8 && swing.equals(walked); sample++) {
    await page.waitForTimeout(42);
    swing = await capture('yard-attack');
  }
  await page.keyboard.up('KeyJ');
  assert.ok(!swing.equals(walked), 'An attack changes the painted guard');
  await page.waitForTimeout(450);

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
  console.log('Training Yard responded to real browser keyboard input for movement, attack, knockdown, get-up and its debug panel.');
}
