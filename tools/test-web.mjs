// Run against the assembled files or the public Pages URL in a fresh browser profile.
import {chromium} from '../dist/web-tools/node_modules/playwright-core/index.mjs';
import {createServer} from 'node:http';
import {createReadStream, statSync} from 'node:fs';
import {extname} from 'node:path';
import assert from 'node:assert/strict';

const types = {'.wasm':'application/wasm','.js':'text/javascript','.html':'text/html','.txt':'text/plain'};
const server = createServer((req, res) => {
  const name = new URL(req.url,'http://localhost').pathname.replace(/^\/pokemon-arena\//,'') || 'index.html';
  if (!/^[\w.-]+$/.test(name) || name.startsWith('.')) return res.writeHead(404).end();
  const file = 'dist/web/' + name;
  const stat = statSync(file,{throwIfNoEntry:false});
  if (!stat?.isFile()) return res.writeHead(404).end();
  res.writeHead(200, {'Content-Type':types[extname(name)] || 'application/octet-stream','Content-Length':stat.size});
  createReadStream(file).pipe(res);
});
const live = process.argv[2];
if (!live) await new Promise(resolve => server.listen(0,'127.0.0.1',resolve));
let browser;
try {
  browser = await chromium.launch({channel:'chrome',headless:true,args:['--enable-unsafe-swiftshader','--use-angle=swiftshader']});
  const page = await browser.newPage({viewport:{width:1280,height:960}});
  const failures = [];
  page.on('pageerror', e => failures.push(e.message));
  page.on('console', msg => {
    if (/SCRIPT ERROR|ERROR:|RuntimeError|Aborted\(/.test(msg.text())) failures.push(msg.text().slice(0,350));
    if (failures.length < 5 && msg.type() !== 'warning') console.log(msg.text().slice(0,350));
  });
  page.on('response', r => {if (r.status()>=400 && !r.url().endsWith('favicon.ico')) failures.push(r.url());});
  await page.goto(live || 'http://127.0.0.1:' + server.address().port + '/pokemon-arena/');
  await page.click('#about');
  assert.match(await page.innerText('dialog'),/CC BY-NC/);
  await page.click('dialog button');
  await page.screenshot({path:'dist/landing.png'});
  await page.click('#play');
  try {
    await page.waitForSelector('#game:not([hidden])',{timeout:150000});
  } catch(e) {
    console.error(await page.innerText('#status'),failures.slice(0,5));
    throw e;
  }
  await page.waitForTimeout(1700);
  await page.screenshot({path:'dist/title.png'});
  const click = async (x,y) => {
    await page.locator('canvas').click({position:{x,y}});
    await page.waitForTimeout(1100);
  };
  await click(640,730);
  await page.screenshot({path:'dist/modes.png'});
  await click(230,670);
  await page.screenshot({path:'dist/slots.png'});
  await click(490,320);
  await page.screenshot({path:'dist/creator.png'});
  await click(860,775);
  await page.waitForFunction(async () => {
    const databases = await indexedDB.databases();
    for (const {name} of databases) {
      if (!name?.includes('userfs')) continue;
      const saved = await new Promise(resolve => {
        const request = indexedDB.open(name);
        request.onerror = () => resolve(false);
        request.onsuccess = () => {
          const db = request.result;
          if (!db.objectStoreNames.contains('FILE_DATA')) { db.close(); resolve(false); return; }
          const keys = db.transaction('FILE_DATA').objectStore('FILE_DATA').getAllKeys();
          keys.onsuccess = () => resolve(keys.result.some(k => String(k).endsWith('/adventure-v1.json')));
          keys.onerror = () => resolve(false);
          db.close();
        };
      });
      if (saved) return true;
    }
    return false;
  }, null, {timeout:45000, polling:750});
  await page.screenshot({path:'dist/bedroom.png'});
  await page.click('#info');
  await page.click('dialog button');
  assert.deepEqual(failures.slice(0,5),[]);
  console.log('Browser boot and controls passed');
} finally {
  await browser?.close();
  server.close();
}
