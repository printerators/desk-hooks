// Tests of the page in a simulated browser (jsdom) wired to the real WebAssembly model.
// They need the built site: run Scripts/build-site.sh first, then `npm test`. Without it they are skipped.
import test from 'node:test';
import assert from 'node:assert/strict';
import { JSDOM } from 'jsdom';
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const site = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'Site');
const built = fs.existsSync(path.join(site, 'model.wasm'));

test('the page, in a simulated browser', { skip: built ? false : 'build the site first: Scripts/build-site.sh' }, async () => {
  const load = file => import(pathToFileURL(path.join(site, file)).href);
  const THREE = await load('vendor/three-0.170.0/build/three.module.min.js');
  const { fetchModel, fetchResources, ModelSession } = await load('runner.js');
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const until = async (condition, ms = 5000) => { const end = Date.now() + ms; while (!condition() && Date.now() < end) await sleep(20); };

  const server = http.createServer((req, res) => {
    const file = path.join(site, decodeURIComponent(new URL(req.url, 'http://x').pathname));
    if (!file.startsWith(site) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) { res.writeHead(404); res.end(); return; }
    res.writeHead(200, { 'Content-Type': file.endsWith('.wasm') ? 'application/wasm' : 'application/octet-stream' });
    fs.createReadStream(file).pipe(res);
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const base = `http://127.0.0.1:${server.address().port}/`;

  try {
    const html = fs.readFileSync(path.join(site, 'index.html'), 'utf8');
    const pageScript = html.match(/<script type="module">([\s\S]*?)<\/script>/)[1];
    const markup = html.replace(/<script[\s\S]*?<\/script>/g, '');

    // The model builder is replaced by one that runs the real WebAssembly model in this process
    const url = base + 'model.wasm';
    const [bytes, res] = await Promise.all([fetchModel(url), fetchResources(url)]);
    const session = new ModelSession(await WebAssembly.compile(bytes), res);
    const { catalog } = await session.listParameters();
    const model = catalog.models.find(m => m.name === 'hook');
    const requested = [];
    class ModelBuilder {
      async load() { return { catalog }; }
      async export(name, values) { requested.push([name, values]); return session.export(name, values); }
    }
    const modules = { three: THREE, 'builder.js': { ModelBuilder }, 'apps.js': await load('apps.js') };
    const script = pageScript.replace(/^import\s+([\s\S]*?)\s+from\s+"([^"]+)";?[ \t]*$/gm, (all, what, from) => {
      const name = from === 'three' ? 'three' : from.replace(/^.*\//, '').replace(/\?.*$/, '');
      const star = what.match(/^\*\s+as\s+(\w+)$/);
      return star ? `const ${star[1]} = __m[${JSON.stringify(name)}];` : `const ${what} = __m[${JSON.stringify(name)}];`;
    }) + '\nreturn { parseStl, values: () => values };';

    const open = async (storage, hash = '') => {
      const w = new JSDOM(markup, { pretendToBeVisual: true, url: base + hash }).window;
      w.ResizeObserver = class { observe() {} };
      w.HTMLCanvasElement.prototype.getContext = () => null;
      if (storage !== undefined) w.localStorage.setItem('backpack-hook-settings', storage);
      const errors = [];
      w.addEventListener('error', e => errors.push(e.message));
      const api = await new Function('__m', 'window', 'document', 'location', 'URL', 'Blob', 'ResizeObserver', 'localStorage',
        'return (async () => {' + script + '})();')(modules, w, w.document, w.location, URL, w.Blob, w.ResizeObserver, w.localStorage);
      const d = w.document;
      await until(() => !d.getElementById('download').disabled);
      return { w, d, api, errors };
    };
    const sizeOf = data => {
      const g = new THREE.BufferGeometry();
      const view = new DataView(data.buffer, data.byteOffset, data.byteLength), n = view.getUint32(80, true);
      const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity];
      for (let i = 0; i < n; i++) for (let v = 0; v < 3; v++) for (let a = 0; a < 3; a++) {
        const x = view.getFloat32(84 + i * 50 + 12 + v * 12 + a * 4, true);
        lo[a] = Math.min(lo[a], x); hi[a] = Math.max(hi[a], x);
      }
      g.dispose();
      return hi.map((x, a) => +(x - lo[a]).toFixed(2));
    };

    const { w, d, api, errors } = await open();
    const sliders = [...d.querySelectorAll('#params input[type=range]')];

    // --- one slider per setting, with the model's own ranges and defaults ---
    assert.equal(sliders.length, model.parameters.length, 'one slider per parameter');
    model.parameters.forEach((p, i) => {
      const s = sliders[i];
      assert.equal(+s.min, p.minimum, `${p.label} minimum`);
      assert.equal(+s.max, p.maximum, `${p.label} maximum`);
      assert.equal(+s.value, p.default, `${p.label} starts at its default`);
      assert.equal(d.getElementById('n' + i).value, String(p.default), `${p.label} number box`);
    });
    assert.ok(d.getElementById('loading').classList.contains('done'), 'the loading screen goes away');

    // --- the header links the other generators, and marks this one ---
    const appLinks = [...d.querySelectorAll('#apps details.apps a')].map(a => a.href);
    assert.ok(appLinks.includes('https://printerators.github.io/drawer-organizer/'), 'the Generators menu links the drawer organizer');
    assert.equal(d.querySelector('#apps a[aria-current="page"]')?.href, 'https://printerators.github.io/desk-hooks/', 'and marks this app');
    assert.equal(d.querySelector('#apps a.home')?.href, 'https://printerators.github.io/', 'the header reads Printerators /');
    assert.equal(d.querySelector('#apps summary')?.textContent, 'Desk Hooks', 'Desk Hooks');

    // --- the default hook is built for the preview: 83 x 80.5 x 25 mm, from the arms' tips at -40 to the 9 mm lip's
    //     outside at 43, and from the U's 9 mm bottom at -49 to the top arm at 31.5 (worked out in HookTests.swift) ---
    await until(() => requested.length > 0);
    assert.deepEqual(requested[0][1], Object.fromEntries(model.parameters.map(p => [p.key, p.default])), 'built with the defaults');
    const first = await session.export('hook', requested[0][1]);
    assert.deepEqual(sizeOf(first.data), [83, 80.5, 25]);

    // --- moving a slider rebuilds with that value, by the model's key ---
    const label = 'Table thickness', index = model.parameters.findIndex(p => p.label === label), key = model.parameters[index].key;
    requested.length = 0;
    sliders[index].value = '40';
    sliders[index].dispatchEvent(new w.Event('input', { bubbles: true }));
    assert.equal(d.getElementById('n' + index).value, '40', 'the number box follows the slider');
    await until(() => requested.length > 0);
    assert.equal(requested.at(-1)[1][key], 40, 'rebuilt with the new table thickness');
    // 15 more between the arms makes the hook 15 taller
    assert.deepEqual(sizeOf((await session.export('hook', requested.at(-1)[1])).data), [83, 95.5, 25]);

    // --- typing a value out of range is held to the range and to the step ---
    const box = d.getElementById('n' + index);
    box.value = '999'; box.dispatchEvent(new w.Event('change', { bubbles: true }));
    assert.equal(api.values()[label], model.parameters[index].maximum, 'a value above the range is held to the maximum');
    box.value = '30.26'; box.dispatchEvent(new w.Event('change', { bubbles: true }));
    assert.equal(api.values()[label], 30.5, 'and a value between steps snaps to the nearest step of 0.5');

    // --- the download is the STL of what the sliders say ---
    let saved = null;
    const createObjectURL = URL.createObjectURL;
    URL.createObjectURL = blob => { saved = blob; return 'blob:test'; };
    w.HTMLAnchorElement.prototype.click = () => {};
    await d.getElementById('download').onclick();
    URL.createObjectURL = createObjectURL;
    const download = new Uint8Array(await saved.arrayBuffer());
    assert.deepEqual(sizeOf(download), [83, 86, 25], 'the download has the 30.5 mm table gap: 25.5 + 5.5 taller');

    // --- settings are kept, and bad saved values are not trusted ---
    await sleep(400);
    const kept = JSON.parse(w.localStorage.getItem('backpack-hook-settings'));
    assert.equal(kept[label], 30.5, 'settings are saved by label');
    const again = await open(JSON.stringify(kept));
    assert.equal(again.d.getElementById('n' + index).value, '30.5', 'a reloaded page shows the saved settings');
    const hostile = await open(JSON.stringify({ [label]: 'lots', Thickness: 1e9, Width: -5 }));
    const t = model.parameters.findIndex(p => p.label === 'Thickness'), wd = model.parameters.findIndex(p => p.label === 'Width');
    assert.equal(hostile.api.values()[label], model.parameters[index].default, 'a saved value that is not a number falls back to the default');
    assert.equal(hostile.api.values().Thickness, model.parameters[t].maximum, 'one out of range is held to the range');
    assert.equal(hostile.api.values().Width, model.parameters[wd].minimum);
    const broken = await open('{not json');
    assert.equal(broken.api.values()[label], model.parameters[index].default, 'unreadable storage is ignored');

    // --- Share copies a link with the settings; the link opens them, and saves nothing until something changes ---
    let copied = '';
    w.prompt = (message, text) => { copied = text; };
    await d.getElementById('share').onclick();
    const shared = new URL(copied);
    assert.equal(shared.origin + shared.pathname, base, 'a link to this page');
    assert.equal(new URLSearchParams(shared.hash.slice(1)).get(key), '30.5', 'with each setting by the model\'s key');
    const hash = `#${key}=42&${model.parameters[t].key}=far`;
    const linked = await open(JSON.stringify({ [label]: 20, Width: 30 }), hash);
    assert.equal(linked.api.values()[label], 42, 'the link wins over the saved settings');
    assert.equal(linked.api.values().Thickness, model.parameters[t].default, 'a setting in the link that is not a number is the default');
    assert.equal(linked.api.values().Width, model.parameters[wd].default, 'one the link leaves out is the default, not the saved one');
    await sleep(400);
    assert.equal(JSON.parse(linked.w.localStorage.getItem('backpack-hook-settings'))[label], 20, 'the visitor\'s own settings are kept');
    assert.equal(linked.w.location.hash, hash, 'and the link stays in the address bar');
    const linkedBox = linked.d.getElementById('n' + index);
    linkedBox.value = '35'; linkedBox.dispatchEvent(new linked.w.Event('change', { bubbles: true }));
    assert.equal(linked.w.location.hash, '', 'a change takes the link out of the address bar');
    await sleep(400);
    assert.equal(JSON.parse(linked.w.localStorage.getItem('backpack-hook-settings'))[label], 35, 'and from then on the settings are saved');

    // --- reset ---
    d.getElementById('reset').dispatchEvent(new w.MouseEvent('click', { bubbles: true }));
    assert.deepEqual(api.values(), Object.fromEntries(model.parameters.map(p => [p.label, p.default])), 'reset puts every setting back');

    // --- no WebGL here, so the preview says so, and the page threw nothing ---
    await sleep(300);
    assert.match(d.getElementById('pvMsg').textContent, /WebGL/);
    assert.deepEqual([...errors, ...again.errors, ...hostile.errors, ...broken.errors, ...linked.errors], []);
  } finally {
    server.close();
  }
});
