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
    if (message.type() === 'error') errors.push(message.text());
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
