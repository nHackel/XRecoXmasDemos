// Screenshots of the widget gallery for the documentation: every page in the neutral theme,
// the front panel in every theme and in dark mode.
//
//     node screenshots.mjs <url> <output dir>
import { chromium } from 'playwright-core';
import fs from 'node:fs';
import path from 'node:path';

const [url = 'http://127.0.0.1:8080/', out = 'screens'] = process.argv.slice(2);
fs.mkdirSync(out, { recursive: true });
const browser = await chromium.launch({ channel: 'chrome', headless: false });
const page = await (await browser.newContext({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1.5 })).newPage();
const wait = ms => page.waitForTimeout(ms);
const shot = async name => { await page.screenshot({ path: path.join(out, name + '.jpg'), type: 'jpeg', quality: 85 }); console.log(name); };
const go = async name => { await page.locator('.at-nav-item', { hasText: name }).first().click(); await wait(2500); };
// Themes are buttons or, with little room, a drop-down; both are marked with the class "themes".
const theme = async id => {
  const buttons = page.locator('.themes button');
  if (await buttons.count()) await buttons.filter({ hasText: new RegExp('^' + id + '$', 'i') }).first().click();
  else await page.locator('select.themes').selectOption(id);
  await wait(2500);
};
const themeIds = async () => (await page.locator('.themes button').count())
  ? (await page.locator('.themes button').allInnerTexts()).map(t => t.trim().toLowerCase())
  : page.locator('select.themes option').evaluateAll(os => os.map(o => o.value));

await page.goto(url); await page.waitForSelector('.at-nav-item'); await wait(3000);
const pages = (await page.locator('.at-nav-item').allInnerTexts()).map(s => s.trim());
for (const name of pages) {
  await go(name);
  if (name === 'Front panel') await wait(2500);                       // let the live signal settle
  if (name === 'Data') { await page.locator('.at-table tbody tr').nth(2).click(); await wait(2000); }
  await shot('gallery-' + name.toLowerCase().replace(/\s+/g, '-'));
}
await go('Containers');
await page.locator('button', { hasText: 'Start measurement' }).click(); await wait(800);
await shot('containers-modal');
await page.keyboard.press('Escape'); await wait(400);

await go('Front panel'); await wait(2500);
for (const t of await themeIds()) {
  await theme(t); await wait(1500);
  await shot('theme-' + t);
}
await theme('neutral');
await page.locator('.at-mode-toggle').click(); await wait(3500);
await shot('theme-neutral-dark');
await page.locator('.at-mode-toggle').click(); await wait(1000);

// the same app in every layout (the gallery allows ?layout=…)
for (const [layout, path] of [['sidebar', 'data'], ['topnav', 'data'], ['menubar', 'data'], ['single', '']]) {
  await page.goto(new URL(path + '?layout=' + layout, url).href); await wait(4000);
  await shot('layout-' + layout);
}
await browser.close();
