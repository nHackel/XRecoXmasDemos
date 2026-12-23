// Drives leak.jl: one browser session, batches of page switches, a "done"/"go" handshake through
// files in the given directory between batches.
import { chromium } from 'playwright-core';
import fs from 'node:fs';
import path from 'node:path';
const [url, ...rest] = process.argv.slice(2);
const dir = rest.pop();
const b = await chromium.launch({ channel: 'chrome', headless: true });
const p = await (await b.newContext()).newPage();
await p.goto(url); await p.waitForTimeout(4000);
for (const [i, n] of rest.map(Number).entries()) {
  for (let j = 0; j < n; j++) {
    await p.locator('.at-nav-item', { hasText: 'Light' }).click(); await p.waitForTimeout(300);
    await p.locator('.at-nav-item', { hasText: 'Heavy' }).click(); await p.waitForTimeout(700);
  }
  fs.writeFileSync(path.join(dir, `batch-${i}.done`), '');
  while (!fs.existsSync(path.join(dir, `batch-${i}.go`))) await p.waitForTimeout(200);
}
// End on the light page, so the test can check that the hidden heavy page is idle.
await p.locator('.at-nav-item', { hasText: 'Light' }).click();
fs.writeFileSync(path.join(dir, 'light.done'), '');
while (!fs.existsSync(path.join(dir, 'light.go'))) await p.waitForTimeout(200);
await b.close();
