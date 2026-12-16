const { chromium } = require('playwright');
// Usage: node shoot.js <outdir> [scale]
(async () => {
  const out = process.argv[2] || '..';
  const k = Number(process.argv[3] || 1);
  const shots = [['#hero', 'bullseye-hero.png'], ['#zones', 'bullseye-zones.png'], ['#deadzone', 'bullseye-deadzone.png'], ['#report', 'bullseye-report.png'], ['#plates', 'bullseye-plates.png'], ['#coach', 'bullseye-coach.png']];
  const browser = await chromium.launch();
  const ctx = await browser.newContext({ deviceScaleFactor: k, viewport: { width: 1700, height: 1000 } });
  const page = await ctx.newPage();
  page.on('pageerror', e => console.log('pageerror:', e.message));
  page.on('requestfailed', r => console.log('requestfailed:', r.url()));
  await page.goto('file://' + require('path').join(__dirname, 'mockups.html'));
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(300);
  for (const [sel, name] of shots) { await (await page.$(sel)).screenshot({ path: out + '/' + name }); console.log('shot', name); }
  await browser.close();
})();
