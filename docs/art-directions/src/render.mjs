// Renders the three art direction concepts to PNG with headless Chromium.
//   npm i three@0.170   (anywhere), then
//   THREE_DIR=/path/to/node_modules/three node render.mjs [outDir] [scale] [style...]
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const here = path.dirname(fileURLToPath(import.meta.url));
const threeDir = process.env.THREE_DIR;
const outDir = process.argv[2] || path.join(here, '..');
const scale = Number(process.argv[3] || 2);
const styles = process.argv.slice(4).length ? process.argv.slice(4) : ['ink', 'prism', 'paint'];
const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript' };

const server = http.createServer((req, res) => {
  const url = decodeURIComponent(req.url.split('?')[0]);
  const file = url.startsWith('/three/')
    ? path.join(threeDir, url.slice('/three/'.length))
    : path.join(here, url === '/' ? 'index.html' : url);
  fs.readFile(file, (err, data) => {
    if (err) { res.writeHead(404); res.end(); return; }
    res.writeHead(200, { 'Content-Type': types[path.extname(file)] || 'application/octet-stream' });
    res.end(data);
  });
});
await new Promise((ok) => server.listen(0, ok));
const port = server.address().port;

const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
for (const style of styles) {
  const page = await browser.newPage({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: scale });
  page.on('console', (m) => console.log(`[${style}]`, m.text()));
  page.on('pageerror', (e) => console.log(`[${style}] ERROR`, e.message));
  await page.goto(`http://localhost:${port}/?style=${style}`);
  await page.waitForFunction(() => window.__done === true, null, { timeout: 300000 });
  const out = path.join(outDir, `${style}.png`);
  await page.screenshot({ path: out });
  console.log('wrote', out);
  await page.close();
}
await browser.close();
server.close();
