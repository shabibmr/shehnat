// Run with Playwright installed: node MockUI/v4/tests/responsive-admin.spec.cjs
// Serve the repository root separately (python3 -m http.server 8765).
// Only synthetic demo accounts are used; no financial action is submitted.
const { chromium } = require('playwright');
const assert = require('node:assert/strict');

const base = process.env.MOCKUI_URL || 'http://127.0.0.1:8765/MockUI/v4/index.html';
const viewports = [[320,568], [390,844], [768,1024], [1024,768], [1440,900], [1920,1080]];
const screens = [
  ['queue','queue'], ['queue-list','queue-list'], ['review/chen','review'],
  ['queue-listing/review','queue-listing'], ['revise/terms','revise'],
  ['overdue','overdue'], ['staff-listings','staff-listings'], ['staff-money','staff-money'],
  ['team','team'], ['shareholders','shareholders'], ['users','users'],
  ['settings','settings'], ['audit','audit'], ['ledger','ledger'],
  ['ops/parallel','ops'], ['approvals','approvals'], ['settlement/parallel','settlement'], ['you','you']
];

async function run() {
  const browser = await chromium.launch();
  try {
    const page = await browser.newPage({ reducedMotion: 'reduce' });
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto(base + '#/sign-in');
    await page.getByRole('button', { name: 'Demo accounts' }).click();
    await page.getByRole('button', { name: 'Hadi Karim Owner' }).click();
    await page.locator('.staff-queue').waitFor();
    let checks = 0;
    for (const [width,height] of viewports) {
      await page.setViewportSize({width,height});
      for (const [route,id] of screens) {
        await page.evaluate(hash => { location.hash = '#/' + hash; }, route);
        await page.locator('.shell[data-staff-screen="' + id + '"]').waitFor();
        const result = await page.evaluate(() => {
          const stage = document.querySelector('.stage');
          const nav = document.querySelector('.mode');
          const bar = document.querySelector('.actionbar');
          const bounds = stage.getBoundingClientRect();
          const overflowing = [...stage.querySelectorAll('input, select, textarea, button, .row, .board-col')].filter(el => {
            const rect = el.getBoundingClientRect();
            return rect.width && (rect.right > bounds.right + 2 || rect.left < bounds.left - 2);
          }).map(el => el.className || el.tagName);
          return { overflow: stage.scrollWidth - stage.clientWidth, overflowing,
            body: document.documentElement.scrollWidth - innerWidth,
            nav: !nav.hidden, action: !bar.hidden,
            direction: getComputedStyle(nav).flexDirection,
            queueColumns: document.querySelector('.staff-queue') ? getComputedStyle(document.querySelector('.staff-queue')).gridTemplateColumns : null };
        });
        const label = width + '×' + height + ' ' + route;
        assert.ok(result.overflow <= 2 && result.body <= 2, label + ': horizontal overflow');
        assert.deepEqual(result.overflowing, [], label + ': clipped controls or rows');
        assert.ok(!(result.nav && result.action), label + ': both navigation bars shown');
        if (result.nav) assert.equal(result.direction, width >= 1024 ? 'column' : 'row', label);
        if (id === 'queue' && width >= 1024) assert.equal(result.queueColumns.split(' ').length, 2, label);
        checks++;
      }
      await page.evaluate(() => { location.hash = '#/staff-money'; });
      await page.getByRole('button', { name: 'Treasury top-up' }).click();
      const sheet = page.locator('#sheet');
      await sheet.waitFor({state:'visible'});
      assert.ok(await sheet.evaluate(el => {
        const r = el.getBoundingClientRect();
        return r.left >= 0 && r.right <= innerWidth && el.scrollWidth <= el.clientWidth + 2;
      }), width + ': sheet overflows');
      await page.keyboard.press('Escape');
      await sheet.waitFor({state:'hidden'});
    }
    await page.evaluate(() => { location.hash = '#/you'; });
    await page.getByRole('button', {name:'Sign out'}).click();
    await page.locator('.sign-in').waitFor();
    assert.equal(await page.locator('body.staff-layout').count(),0);
    await page.getByRole('button',{name:'Demo accounts'}).click();
    await page.getByRole('button',{name:'Aisha Rahman Investor'}).click();
    await page.waitForFunction(() => location.hash === '#/home');
    assert.equal(await page.locator('.shell.staff-layout, .shell.staff-rail').count(),0);
    assert.deepEqual(errors,[]);
    console.log(checks + ' Admin route/viewport cases plus dialog and Investor isolation checks passed.');
  } finally { await browser.close(); }
}
run().catch(error => { console.error(error); process.exitCode = 1; });
