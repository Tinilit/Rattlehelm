// Two isolated browser sessions. Read guest state sent back from the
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

try {
  const host = await tab();
  await host.goto(site.href);
  await connect(host, '#host');
  await host.click('#copy');
  const link = new URL(await host.evaluate(() => navigator.clipboard.readText()));
  assert.equal(link.origin, site.origin);
  assert.match(link.hash, /^#join=[a-f0-9]{32}$/);
  console.log('Created a room and copied its invite.');
  const guest = await tab();
  await guest.goto(link.href);
  await connect(guest, '#join');
  await guest.waitForFunction(() => document.querySelector('#game').videoWidth &&
    document.querySelector('#vitals').textContent.includes('90 MP'));
  assert.match(await guest.locator('#players').innerText(), /P2 · 2\/4/);
  console.log('P2 received the game stream and stats.');
  await guest.mouse.click(450, 440, { button: 'right' });
  await guest.waitForFunction(() => document.querySelector('#vitals').textContent.includes('60 MP'));
  console.log('Guest cast Renewal and the host charged 30 mana.');
  await guest.click('#leave');
  await host.waitForFunction(() => document.querySelector('#players').textContent.includes('1/4'));
  assert.deepEqual([...new Set(errors)].slice(0, 3), []);
  console.log('Guest disconnected and the host regained the slot.');
} finally {
  await browser.close();
}
