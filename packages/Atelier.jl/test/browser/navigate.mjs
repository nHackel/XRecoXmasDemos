// Clicks through every page of an Atelier app in the sidebar, in every theme, light and dark,
// and fails on JavaScript errors or pages that show "This view failed to load". Pages are
// reached by navigation on purpose: content inserted after the first load takes another
// code path in Bonito than the initial HTML.
//
//     node navigate.mjs http://127.0.0.1:8080/
//
// QUICK=1 visits every page once in the first theme, then switches the shown page through the
// other themes and dark mode once. FIRST_PAGE_ONLY=1 checks only the first page.
import { chromium } from 'playwright-core';

const url = process.argv[2] ?? 'http://127.0.0.1:8080/';
const settle = Number(process.env.SETTLE_MS ?? 2000);
const browser = await chromium.launch({ channel: 'chrome', headless: process.env.HEADED !== '1' });
const page = await (await browser.newContext({ viewport: { width: 1440, height: 900 } })).newPage();
let errors = [];
page.on('console', m => { if (m.type() === 'error' && !/404 \(Not Found\)/.test(m.text())) errors.push(m.text().slice(0, 200)); });
page.on('pageerror', e => errors.push('pageerror: ' + e.message.slice(0, 200)));

await page.goto(url);
await page.waitForSelector('.at-nav-item, .at-tn-item, .at-mb-tab, .at-layout-single');
await page.waitForTimeout(settle);
const NAV = '.at-nav-item, .at-tn-item, .at-mb-tab';
const pages = (await page.locator(NAV).allInnerTexts()).map(s => s.trim());
if (pages.length === 0) pages.push(null);       // single-page layout
if (process.env.FIRST_PAGE_ONLY === '1') pages.splice(1);
const quick = process.env.QUICK === '1';
// Themes are segmented buttons (.themes button) or, in the bar layouts, a drop-down (select.themes).
const themeButtons = page.locator('.themes button');
const themeSelect = page.locator('select.themes');
let themes = [null];
if (await themeButtons.count()) themes = (await themeButtons.allInnerTexts()).map(s => s.trim());
else if (await themeSelect.count()) themes = await themeSelect.locator('option').evaluateAll(os => os.map(o => o.value));
const pickTheme = async t => (await themeButtons.count()) ? themeButtons.filter({ hasText: t }).first().click()
                                                         : themeSelect.selectOption(t);
const hasToggle = (await page.locator('.at-mode-toggle').count()) > 0;

let failures = 0;
async function check(theme, mode, name) {
  await page.waitForTimeout(settle);
  const broken = await page.getByText('This view failed to load').count();
  const ok = errors.length === 0 && broken === 0;
  failures += ok ? 0 : 1;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${(theme ?? '-').padEnd(8)} ${mode.padEnd(5)} ${name ?? '(single page)'}` +
              (ok ? '' : `\n     ${broken ? 'view failed to load; ' : ''}${errors.join('\n     ')}`));
  errors = [];
}
const visit = async name => { errors = []; if (name) await page.locator(NAV).filter({ hasText: name }).first().click(); };

if (quick) {
  for (const name of pages) { await visit(name); await check(themes[0], 'light', name); }
  const last = pages[pages.length - 1];
  for (const theme of themes.slice(1)) { await pickTheme(theme); await check(theme, 'light', last); }
  if (hasToggle) { await page.locator('.at-mode-toggle').click(); await check(themes[themes.length - 1], 'dark', last); }
} else {
  for (const theme of themes) {
    if (theme) { await pickTheme(theme); await page.waitForTimeout(500); }
    for (const mode of hasToggle ? ['light', 'dark'] : ['light']) {
      for (const name of pages) { await visit(name); await check(theme, mode, name); }
      if (hasToggle) { await page.locator('.at-mode-toggle').click(); await page.waitForTimeout(500); }
    }
  }
}
await browser.close();
console.log(failures ? `${failures} failure(s)` : 'all pages fine');
process.exit(failures ? 1 : 0);
