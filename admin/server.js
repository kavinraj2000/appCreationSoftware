// White-label admin. Runs on your own computer, needs only Node.js and Flutter.
// Start: node admin/server.js   (or double-click start-admin.bat)
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const { spawn } = require('child_process');

const PORT = Number(process.env.ADMIN_PORT) || 8787;
const ROOT = path.resolve(__dirname, '..');
const CONFIG_DIR = path.join(ROOT, 'assets', 'config');
const DATA_DIR = path.join(__dirname, 'data'); // package IDs, icons
const RELEASE_DIR = path.join(ROOT, 'releases');
const REGISTRY = path.join(ROOT, 'lib', 'features', 'feature_registry.dart');
const RES_DIR = path.join(ROOT, 'android', 'app', 'src', 'main', 'res');
const ICONS = { mdpi: 48, hdpi: 72, xhdpi: 96, xxhdpi: 144, xxxhdpi: 192 };
const WIN = process.platform === 'win32';

class UserError extends Error {}
const need = (ok, message) => { if (!ok) throw new UserError(message); };

// ---------- files ----------
const readJson = (f, fallback) =>
  fs.existsSync(f) ? JSON.parse(fs.readFileSync(f, 'utf8')) : fallback;
function writeFile(f, content) {
  fs.mkdirSync(path.dirname(f), { recursive: true });
  fs.writeFileSync(f + '.tmp', content);
  fs.renameSync(f + '.tmp', f);
}
const writeJson = (f, v) => writeFile(f, JSON.stringify(v, null, 2) + '\n');
const checkId = (id) => {
  need(/^[a-z][a-z0-9_]{1,30}$/.test(id || ''),
    'Brand ID: use 2 to 31 small letters, numbers or _ and start with a letter.');
  return id;
};
const configFile = (id) => path.join(CONFIG_DIR, `${checkId(id)}.json`);
const buildFile = (id) => path.join(DATA_DIR, checkId(id), 'build.json');
const iconFile = (id, size) => path.join(DATA_DIR, checkId(id), `icon-${size}.png`);

// ---------- brands ----------
/** Reads the feature list from the Flutter code, so new features show up here. */
function featureList() {
  const src = fs.readFileSync(REGISTRY, 'utf8');
  return [...src.matchAll(/AppFeature\(\s*'([a-z0-9_]+)',\s*'([^']+)'/g)]
    .map((m) => ({ key: m[1], title: m[2] }));
}

function loadBrand(id) {
  need(fs.existsSync(configFile(id)), `Brand "${id}" does not exist.`);
  return {
    id,
    config: readJson(configFile(id)),
    build: {
      app_id: `com.example.${id}`, version: '1.0.0', build_number: 1, config_url: '',
      ...readJson(buildFile(id), {}),
    },
    hasIcon: fs.existsSync(iconFile(id, 192)),
  };
}
const brandIds = () => fs.readdirSync(CONFIG_DIR)
  .filter((f) => /^[a-z][a-z0-9_]*\.json$/.test(f)).map((f) => f.slice(0, -5)).sort();

const text = (v, max = 300) => String(v ?? '').trim().slice(0, max);
function webUrl(v, label) {
  const s = text(v, 1000);
  if (!s) return '';
  let u;
  try { u = new URL(s); } catch { throw new UserError(`${label} is not a valid web address.`); }
  need(['https:', 'http:'].includes(u.protocol), `${label} must start with https://`);
  return s;
}
function whole(v, label) {
  const n = Number(v);
  need(Number.isInteger(n) && n >= 1 && n <= 2000000000, `${label} must be a whole number, 1 or more.`);
  return n;
}
const color = (v, label) => {
  need(/^#[0-9a-fA-F]{6}$/.test(v || ''), `${label} must look like #1A2B3C.`);
  return v.toUpperCase();
};

const pick = (v, allowed, fallback) => (allowed.includes(v) ? v : fallback);
const between = (v, lo, hi, label) => {
  const n = Number(v);
  need(Number.isFinite(n) && n >= lo && n <= hi, `${label} must be ${lo} to ${hi}.`);
  return n;
};

function cleanBanner(d) {
  const a = d.action || {};
  const type = ['feature', 'category', 'url'].includes(a.type) ? a.type : '';
  const value = type === 'url' ? webUrl(a.value, 'Banner link') : text(a.value);
  return {
    title: text(d.title), subtitle: text(d.subtitle), image: webUrl(d.image, 'Banner image'),
    action: type && value ? { type, value, ...(a.title ? { title: text(a.title) } : {}) } : {},
  };
}

function cleanSection(s) {
  const d = s.data || {};
  switch (s.type) {
    case 'banner': return { type: 'banner', data: cleanBanner(d) };
    case 'carousel': return { type: 'carousel', data: {
      slides: (d.slides || []).slice(0, 12).map(cleanBanner),
      autoplay: d.autoplay !== false,
      interval: between(d.interval ?? 4, 2, 30, 'Seconds per slide'),
      height: between(d.height ?? 180, 100, 400, 'Banner height'),
      dots: d.dots !== false,
    } };
    case 'text': return { type: 'text', data: { title: text(d.title), body: text(d.body, 3000) } };
    case 'categories': return { type: 'categories', data: { title: text(d.title) } };
    case 'products': return { type: 'products', data: {
      title: text(d.title), category: text(d.category), limit: Math.min(whole(d.limit, 'Number of products'), 50),
      style: pick(d.style, ['row', 'grid'], 'row'),
    } };
    default: return s; // a block type you added yourself: keep it unchanged
  }
}

// ---------- API detection ----------
// Our field names, and the names other APIs commonly use for them (best first).
const MODELS = {
  products: { path: 'products', fields: {
    id: ['id', '_id', 'product_id', 'productid', 'sku', 'uuid', 'slug'],
    title: ['title', 'name', 'product_name', 'productname', 'heading', 'product_title'],
    image: ['image', 'image_url', 'imageurl', 'img', 'thumbnail', 'thumb', 'picture', 'photo', 'images', 'main_image'],
    price: ['price', 'sale_price', 'selling_price', 'offer_price', 'current_price', 'discount_price', 'final_price', 'special_price'],
    mrp: ['mrp', 'original_price', 'list_price', 'regular_price', 'old_price', 'compare_at_price', 'strike_price', 'max_price'],
    store: ['store', 'merchant', 'shop', 'seller', 'vendor', 'retailer', 'brand', 'source'],
    category: ['category', 'category_id', 'category_slug', 'cat', 'categories'],
    url: ['url', 'link', 'deeplink', 'deep_link', 'affiliate_link', 'product_url', 'buy_url', 'redirect_url'],
  } },
  categories: { path: 'categories', fields: {
    id: ['id', '_id', 'slug', 'category_id', 'key'],
    name: ['name', 'title', 'category_name', 'label'],
    image: ['image', 'image_url', 'imageurl', 'icon', 'thumbnail', 'img'],
  } },
  coupons: { path: 'coupons', fields: {
    title: ['title', 'name', 'description', 'offer', 'heading'],
    code: ['code', 'coupon_code', 'promo_code', 'couponcode', 'voucher'],
    store: ['store', 'merchant', 'shop', 'vendor', 'retailer', 'brand'],
    url: ['url', 'link', 'deeplink', 'affiliate_link', 'redirect_url'],
  } },
};
const FIELD_PATH = /^[\w.\-]{0,80}$/;

/** Same rule as the app: first list in the answer, or the list at [listPath]. */
function digPath(v, p) {
  for (const part of String(p || '').split('.').filter(Boolean)) v = v == null ? undefined : v[part];
  return v;
}
function findRows(body, listPath) {
  if (listPath) { const v = digPath(body, listPath); return { rows: Array.isArray(v) ? v : null, listPath }; }
  const search = (v, path, depth) => {
    if (Array.isArray(v)) return { rows: v, listPath: path };
    if (!v || typeof v !== 'object' || depth < 1) return null;
    const keys = ['data', 'items', 'results', 'products', ...Object.keys(v)];
    for (const k of keys) { const x = v[k]; if (Array.isArray(x)) return { rows: x, listPath: [path, k].filter(Boolean).join('.') }; }
    for (const k of keys) {
      if (v[k] && typeof v[k] === 'object') { const f = search(v[k], [path, k].filter(Boolean).join('.'), depth - 1); if (f) return f; }
    }
    return null;
  };
  return search(body, '', 3) || { rows: null, listPath: '' };
}
/** All paths of an item: price, pricing.sale, images.0 */
function flatten(o, prefix = '', depth = 0, out = {}) {
  for (const [k, v] of Object.entries(o || {})) {
    const p = prefix ? `${prefix}.${k}` : k;
    if (Array.isArray(v)) { if (v.length && typeof v[0] !== 'object') out[p] = v[0]; else if (v[0] && depth < 2) flatten(v[0], p + '.0', depth + 1, out); }
    else if (v && typeof v === 'object') { if (depth < 2) flatten(v, p, depth + 1, out); }
    else out[p] = v;
  }
  return out;
}
const norm = (k) => k.toLowerCase().replace(/[^a-z0-9]/g, '');
function guess(paths, names) {
  const keys = Object.keys(paths);
  const last = (p) => norm(p.split('.').pop());
  for (const n of names) { // exact name first, top level before nested
    const hit = keys.filter((p) => last(p) === norm(n)).sort((a, b) => a.split('.').length - b.split('.').length)[0];
    if (hit) return hit;
  }
  return '';
}
// Second chance for odd names: any path containing one of these words.
const HINTS = { mrp: ['mrp', 'original', 'regular', 'strike', 'compare', 'list', 'old', 'max'],
  price: ['sale', 'selling', 'offer', 'final', 'current', 'special', 'discount', 'price', 'amount'],
  image: ['image', 'img', 'photo', 'picture', 'thumb', 'icon'], url: ['url', 'link'],
  title: ['title', 'name'], store: ['store', 'shop', 'seller', 'merchant', 'vendor'] };
function guessLoose(paths, field, taken) {
  const hints = HINTS[field] || [];
  for (const hint of hints) {
    const hit = Object.keys(paths).find((p) => !taken.has(p) && norm(p).includes(hint));
    if (hit) return hit;
  }
  return '';
}
const isNumber = (v) => v !== '' && v !== null && !Number.isNaN(Number(String(v).replace(/,/g, '')));

async function getJson(url) {
  const res = await fetch(url, { headers: { Accept: 'application/json' }, signal: AbortSignal.timeout(10000) });
  need(res.ok, `The API answered ${res.status} for ${url}`);
  try { return await res.json(); } catch { throw new UserError(`The API did not send JSON for ${url}`); }
}

/** Calls the API, finds the rows, and works out the field mapping. */
async function detectApi(input) {
  const base = webUrl(input.api_base, 'API address');
  need(base, 'Enter the Product API address first.');
  const old = input.api_map || {};
  const params = { page: 'page', limit: 'limit', category: 'category', q: 'q', ...(old.params || {}) };
  const map = { params }, report = {};
  for (const [model, def] of Object.entries(MODELS)) {
    const prev = old[model] || {};
    const path = text(prev.path, 100) || def.path;
    need(/^[\w\-./]*$/.test(path), 'Endpoint path can use letters, numbers, / . _ -');
    const u = new URL(base);
    u.pathname = `${u.pathname.replace(/\/+$/, '')}/${path.replace(/^\/+/, '')}`;
    u.searchParams.set('client', input.client || '');
    u.searchParams.set(params.page, '1'); u.searchParams.set(params.limit, '5');
    try {
      const body = await getJson(u.href);
      const { rows, listPath } = findRows(body, text(prev.list, 80));
      need(rows, 'no list of items found in the answer');
      need(rows.length, 'the list is empty, so fields cannot be detected');
      const sample = rows[0] && typeof rows[0] === 'object' ? rows[0] : {};
      const paths = flatten(sample);
      const fields = {};
      for (const [field, names] of Object.entries(def.fields)) fields[field] = guess(paths, names);
      // A price column must hold numbers.
      for (const f of ['price', 'mrp']) if (fields[f] && !isNumber(paths[fields[f]])) fields[f] = '';
      const numeric = Object.fromEntries(Object.entries(paths).filter(([, v]) => isNumber(v)));
      for (const f of ['mrp', 'price', 'image', 'url', 'title', 'store']) {
        if (!def.fields[f] || fields[f]) continue;
        const pool = f === 'mrp' || f === 'price' ? numeric : paths;
        fields[f] = guessLoose(pool, f, new Set(Object.values(fields)));
      }
      map[model] = { path, list: listPath, fields };
      report[model] = { ok: true, rows: rows.length, paths: Object.keys(paths), sample: paths };
    } catch (e) {
      map[model] = { path, list: text(prev.list, 80), fields: prev.fields || {} };
      report[model] = { ok: false, error: e instanceof UserError ? e.message : `could not connect (${e.cause?.code || e.message})` };
    }
  }
  return { api_map: map, report };
}

function cleanApiMap(m) {
  m = m || {};
  const out = { params: {} };
  for (const k of ['page', 'limit', 'category', 'q']) {
    const v = text(m.params?.[k], 30) || k;
    need(/^[\w\-\[\]]+$/.test(v), `Query name "${v}" can use letters, numbers, _ and - only.`);
    out.params[k] = v;
  }
  for (const [model, def] of Object.entries(MODELS)) {
    const x = m[model] || {};
    const path = text(x.path, 100) || def.path, list = text(x.list, 80);
    need(/^[\w\-./]*$/.test(path), `${model} endpoint can use letters, numbers, / . _ - only.`);
    need(FIELD_PATH.test(list), `${model} list location can use letters, numbers, . _ - only.`);
    const fields = {};
    for (const f of Object.keys(def.fields)) {
      const v = text(x.fields?.[f], 80);
      need(FIELD_PATH.test(v), `${model} "${f}" field name can use letters, numbers, . _ - only.`);
      if (v) fields[f] = v;
    }
    out[model] = { path, list, fields };
  }
  return out;
}

function saveBrand(id, input) {
  const old = loadBrand(id);
  const c = input.config || {}, b = input.build || {}, t = c.theme || {}, cat = c.catalog || {};
  const name = text(c.app_name, 30);
  // These characters are safe in the Android manifest.
  need(/^[\p{L}\p{N}][\p{L}\p{M}\p{N} .+-]*$/u.test(name),
    'App name: use letters, numbers, spaces, dot, plus or dash.');
  const keys = featureList().map((f) => f.key);
  const features = {};
  for (const k of keys) if (k !== 'home') features[k] = c.features?.[k] === true;
  const nav = [...new Set(c.nav || [])].filter((k) => k === 'home' || features[k]);
  if (!nav.includes('home')) nav.unshift('home');
  const radius = Number(t.radius);
  need(radius >= 0 && radius <= 40, 'Corner radius must be 0 to 40.');

  const config = {
    ...old.config,
    client: id,
    app_name: name,
    logo_url: webUrl(c.logo_url, 'Logo URL'),
    api_base: webUrl(c.api_base, 'API address'),
    currency: text(c.currency, 5) || '₹',
    min_build: whole(c.min_build, 'Minimum build'),
    update_url: webUrl(c.update_url, 'Update link'),
    disclosure: text(c.disclosure),
    theme: {
      mode: ['light', 'dark', 'system'].includes(t.mode) ? t.mode : 'system',
      primary: color(t.primary, 'Main color'),
      secondary: color(t.secondary, 'Second color'),
      radius,
      font: pick(t.font, ['default', 'serif', 'mono', 'condensed', 'casual'], 'default'),
      font_scale: between(t.font_scale ?? 1, 0.8, 1.4, 'Text size'),
      button_style: pick(t.button_style, ['filled', 'tonal', 'outlined', 'elevated'], 'filled'),
      button_shape: pick(t.button_shape, ['rounded', 'pill', 'square'], 'rounded'),
      button_size: pick(t.button_size, ['small', 'medium', 'large'], 'medium'),
    },
    catalog: {
      layout: pick(cat.layout, ['grid', 'list'], 'grid'),
      columns: Math.round(between(cat.columns ?? 2, 1, 4, 'Columns')),
      pagination: pick(cat.pagination, ['scroll', 'button', 'pages'], 'scroll'),
      page_size: Math.round(between(cat.page_size ?? 20, 4, 50, 'Products per page')),
    },
    api_map: cleanApiMap(c.api_map),
    features, nav,
    home: (c.home || []).map(cleanSection),
  };
  const build = {
    app_id: text(b.app_id, 150),
    version: text(b.version, 20),
    build_number: whole(b.build_number, 'Build number'),
    config_url: webUrl(b.config_url, 'Config API'),
  };
  need(/^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$/i.test(build.app_id),
    'Package ID must look like com.company.app');
  need(/^\d+\.\d+\.\d+$/.test(build.version), 'Version must look like 1.0.0');
  for (const other of brandIds()) {
    need(other === id || loadBrand(other).build.app_id !== build.app_id,
      `"${other}" already uses this package ID. Each app needs its own.`);
  }
  writeJson(configFile(id), config);
  writeJson(buildFile(id), build);
  return loadBrand(id);
}

function createBrand(id, name) {
  need(!fs.existsSync(configFile(id)), `Brand "${id}" already exists.`);
  const base = readJson(configFile(brandIds()[0]));
  const input = {
    config: { ...base, app_name: name, logo_url: '', api_base: '', update_url: '', min_build: 1 },
    build: { app_id: `com.example.${id}`, version: '1.0.0', build_number: 1, config_url: '' },
  };
  writeJson(configFile(id), { ...base, client: id });
  try { return saveBrand(id, input); }
  catch (e) { fs.rmSync(configFile(id), { force: true }); throw e; }
}

function saveIcon(id, files) {
  loadBrand(id);
  const ready = Object.values(ICONS).map((size) => {
    const png = Buffer.from(String(files?.[size] || ''), 'base64');
    need(png.length > 24 && png.subarray(1, 4).toString() === 'PNG' &&
      png.readUInt32BE(16) === size && png.readUInt32BE(20) === size, 'The icon could not be read.');
    return [iconFile(id, size), png];
  });
  for (const [f, png] of ready) writeFile(f, png);
}

// ---------- running Flutter ----------
let job = null; // one Run or Build at a time
const busy = () => job && job.status === 'running';

function log(chunk) {
  job.log += chunk;
  if (job.log.length > 400000) {
    const cut = job.log.length - 300000;
    job.log = job.log.slice(cut);
    job.dropped += cut;
  }
}

function start(args) {
  // Only fixed words, numbers and a checked device ID ever get here.
  const bad = args.find((a) => !/^[\w.,:=\/-]+$/.test(a));
  need(!bad, `Unexpected value: ${bad}`);
  return spawn(['flutter', ...args].join(' '), { cwd: ROOT, shell: true, detached: !WIN, windowsHide: true });
}

function flutter(args) {
  return new Promise((resolve, reject) => {
    if (job.stopping) return reject(new UserError('Stopped.'));
    log(`\n> flutter ${args.join(' ')}\n`);
    const p = start(args);
    job.child = p;
    p.stdout.setEncoding('utf8').on('data', log);
    p.stderr.setEncoding('utf8').on('data', log);
    p.stdin.on('error', () => {});
    p.on('error', reject);
    p.on('close', (code) => {
      job.child = null;
      if (job.stopping) return reject(new UserError('Stopped.'));
      if (code === 0) return resolve();
      if (code === 127 || code === 9009 || /'flutter' is not recognized/.test(job.log)) {
        return reject(new UserError('Flutter was not found. Add flutter\\bin to your PATH, then restart this admin.'));
      }
      reject(new UserError(`Flutter stopped with an error (code ${code}). See the log.`));
    });
  });
}

function devices() {
  return new Promise((resolve, reject) => {
    const p = start(['devices', '--machine']);
    let out = '', err = '';
    p.stdout.setEncoding('utf8').on('data', (d) => { out += d; });
    p.stderr.setEncoding('utf8').on('data', (d) => { err += d; });
    p.on('error', reject);
    p.on('close', () => {
      try {
        const list = JSON.parse(out.slice(out.indexOf('['), out.lastIndexOf(']') + 1));
        // Windows desktop and iOS are not set up in this project.
        resolve(list.filter((d) => /^(android|web)/.test(d.targetPlatform))
          .map((d) => ({ id: d.id, name: d.name, web: d.targetPlatform.startsWith('web') })));
      } catch {
        reject(new UserError(/not recognized|not found/.test(err)
          ? 'Flutter was not found. Add flutter\\bin to your PATH, then restart this admin.'
          : 'Could not read the device list. Run "flutter doctor" in a terminal.'));
      }
    });
  });
}

function edit(file, rules) {
  let s = fs.readFileSync(file, 'utf8');
  for (const [find, replace, what] of rules) {
    need(find.test(s), `Could not find ${what} in ${path.relative(ROOT, file)}.`);
    s = s.replace(find, replace);
  }
  writeFile(file, s);
}

/** Puts this brand's package ID, name and icon into the android folder. */
async function prepareAndroid(brand) {
  if (!fs.existsSync(path.join(ROOT, 'android', 'app'))) {
    job.step = 'Creating the android folder';
    await flutter(['create', '--platforms=android', '--org', 'com.example', '.']);
  }
  job.step = 'Applying the brand';
  const app = path.join(ROOT, 'android', 'app');
  const gradle = ['build.gradle.kts', 'build.gradle'].map((f) => path.join(app, f)).find(fs.existsSync);
  need(gradle, 'android/app/build.gradle(.kts) is missing.');
  edit(gradle, [[/^([ \t]*)applicationId\b.*$/m, (_, sp) => `${sp}applicationId = "${brand.build.app_id}"`, 'applicationId']]);

  const manifest = path.join(app, 'src', 'main', 'AndroidManifest.xml');
  edit(manifest, [[/(<application\b[^>]*?android:label=)"[^"]*"/, (_, a) => `${a}"${brand.config.app_name}"`, 'android:label']]);
  if (!fs.readFileSync(manifest, 'utf8').includes('android.permission.INTERNET')) {
    edit(manifest, [[/^([ \t]*)<application\b/m,
      (m) => `    <uses-permission android:name="android.permission.INTERNET"/>\n${m}`, '<application']]);
  }

  // Keep Flutter's own icon, so a brand without an icon never gets another brand's.
  for (const [dpi, size] of Object.entries(ICONS)) {
    const target = path.join(RES_DIR, `mipmap-${dpi}`, 'ic_launcher.png');
    const original = path.join(DATA_DIR, '_default_icon', `icon-${size}.png`);
    if (!fs.existsSync(original) && fs.existsSync(target)) writeFile(original, fs.readFileSync(target));
    const icon = [iconFile(brand.id, size), original].find(fs.existsSync);
    if (icon) writeFile(target, fs.readFileSync(icon));
  }
  log(`\nBrand applied: ${brand.config.app_name} (${brand.build.app_id})\n`);
}

function writeDefines(brand) {
  const { config, build } = brand;
  writeJson(path.join(DATA_DIR, 'defines.json'), {
    CLIENT_ID: brand.id,
    CONFIG_URL: build.config_url,
    BUILD_NUMBER: String(build.build_number),
    DEMO: String(!config.api_base && !build.config_url), // sample products
  });
  return '--dart-define-from-file=admin/data/defines.json';
}

function begin(type, brand, work) {
  need(!busy(), 'Something is already running. Stop it first.');
  need(brand.build.build_number >= brand.config.min_build,
    'Build number is lower than "Minimum build", so the app would only show "Please update".');
  job = { n: (job?.n || 0) + 1, type, client: brand.id, step: 'Starting', status: 'running', log: '', dropped: 0, child: null, file: null, message: '' };
  const mine = job;
  work().then(() => { mine.status = 'done'; })
    .catch((e) => {
      mine.status = mine.stopping ? 'stopped' : 'failed';
      mine.message = e.message;
      if (!(e instanceof UserError)) console.error(e);
    });
}

function run(brand, deviceId, isWeb) {
  need(/^[\w.:-]+$/.test(deviceId || ''), 'Choose a device first.');
  begin('run', brand, async () => {
    if (isWeb) {
      if (!fs.existsSync(path.join(ROOT, 'web'))) {
        job.step = 'Creating the web folder';
        await flutter(['create', '--platforms=web', '.']);
      }
    } else await prepareAndroid(brand);
    const defines = writeDefines(brand);
    job.step = 'App is starting or running';
    await flutter(['run', '-d', deviceId, defines]);
  });
}

const OUTPUTS = {
  apk: { args: ['apk', '--release'], file: 'flutter-apk/app-release.apk', ext: 'apk' },
  debug: { args: ['apk', '--debug'], file: 'flutter-apk/app-debug.apk', ext: 'apk' },
  aab: { args: ['appbundle', '--release'], file: 'bundle/release/app-release.aab', ext: 'aab' },
};
function build(brand, format) {
  const out = OUTPUTS[format];
  need(out, 'Choose what to build.');
  begin('build', brand, async () => {
    await prepareAndroid(brand);
    const { version, build_number: number } = brand.build;
    const result = path.join(ROOT, 'build', 'app', 'outputs', ...out.file.split('/'));
    fs.rmSync(result, { force: true }); // never hand over an older brand's file
    const defines = writeDefines(brand);
    job.step = 'Building (the first build can take several minutes)';
    await flutter(['build', ...out.args, `--build-name=${version}`, `--build-number=${number}`, defines]);
    need(fs.existsSync(result), 'Flutter finished but the output file was not found.');
    const name = `${brand.id}-${version}-b${number}${format === 'debug' ? '-debug' : ''}.${out.ext}`;
    fs.mkdirSync(RELEASE_DIR, { recursive: true });
    fs.copyFileSync(result, path.join(RELEASE_DIR, name));
    job.file = name;
    const saved = loadBrand(brand.id).build;
    if (saved.build_number === number) {
      writeJson(buildFile(brand.id), { ...saved, build_number: number + 1 }); // ready for next time
    }
  });
}

function killTree(p) {
  if (WIN) spawn('taskkill', ['/pid', String(p.pid), '/T', '/F'], { windowsHide: true });
  else { try { process.kill(-p.pid, 'SIGTERM'); } catch { /* already closed */ } }
}
function stop() {
  if (!busy()) return;
  job.stopping = true;
  const p = job.child;
  if (!p) return;
  if (job.type === 'run') {
    p.stdin.write('q'); // Flutter's own quit key
    setTimeout(() => { if (p.exitCode === null) killTree(p); }, 5000).unref();
  } else killTree(p);
}

const releases = () => !fs.existsSync(RELEASE_DIR) ? [] : fs.readdirSync(RELEASE_DIR)
  .filter((f) => /\.(apk|aab)$/.test(f))
  .map((name) => { const s = fs.statSync(path.join(RELEASE_DIR, name)); return { name, size: s.size, time: s.mtimeMs }; })
  .sort((a, b) => b.time - a.time);

// ---------- web server ----------
function body(req) {
  return new Promise((resolve, reject) => {
    const parts = []; let size = 0;
    req.on('data', (d) => {
      size += d.length;
      if (size > 5e6) { reject(new UserError('Too much data.')); req.destroy(); } else parts.push(d);
    });
    req.on('end', () => {
      try { resolve(JSON.parse(Buffer.concat(parts).toString('utf8') || '{}')); }
      catch { reject(new UserError('Bad request.')); }
    });
    req.on('error', reject);
  });
}
function sendFile(res, file, type, download) {
  if (!fs.existsSync(file)) { res.writeHead(404).end('Not found'); return; }
  res.writeHead(200, { 'Content-Type': type, 'Content-Length': fs.statSync(file).size, 'Cache-Control': 'no-store',
    ...(download ? { 'Content-Disposition': `attachment; filename="${path.basename(file)}"` } : {}) });
  fs.createReadStream(file).pipe(res);
}

async function handle(req, res) {
  const url = new URL(req.url, 'http://localhost');
  const [, area, what, id] = url.pathname.split('/');
  const json = (v) => { res.writeHead(200, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' }); res.end(JSON.stringify(v)); };

  if (req.method === 'GET') {
    if (url.pathname === '/') return sendFile(res, path.join(__dirname, 'index.html'), 'text/html; charset=utf-8');
    if (area === 'icon') return sendFile(res, iconFile(what, 192), 'image/png');
    if (area === 'release') {
      const hit = releases().find((r) => r.name === decodeURIComponent(what || ''));
      need(hit, 'File not found.');
      return sendFile(res, path.join(RELEASE_DIR, hit.name), 'application/octet-stream', true);
    }
    if (area === 'api' && what === 'state') return json({ features: featureList(), brands: brandIds().map(loadBrand), releases: releases() });
    if (area === 'api' && what === 'devices') return json(await devices());
    if (area === 'api' && what === 'job') {
      if (!job) return json(null);
      const from = Math.max(0, (Number(url.searchParams.get('from')) || 0) - job.dropped);
      const { n, type, client, step, status, message, file } = job;
      return json({ n, type, client, step, status, message, file, log: job.log.slice(from), next: job.dropped + job.log.length });
    }
  }
  if (req.method === 'POST' && area === 'api') {
    const data = await body(req);
    if (what === 'brand') {
      const saved = saveBrand(id, data);
      // The app is open with this brand: restart it so the change is visible.
      const live = busy() && job.type === 'run' && job.client === id && job.child;
      if (live) job.child.stdin.write('R');
      return json({ brand: saved, live: Boolean(live) });
    }
    if (what === 'detect') return json(await detectApi({ ...data, client: id }));
    if (what === 'new') return json(createBrand(checkId(data.id), data.name));
    if (what === 'icon') { saveIcon(id, data); return json({}); }
    if (what === 'run') { run(loadBrand(id), data.device, data.web === true); return json({}); }
    if (what === 'build') { build(loadBrand(id), data.format); return json({}); }
    if (what === 'stop') { stop(); return json({}); }
  }
  res.writeHead(404).end('Not found');
}

const server = http.createServer((req, res) => {
  // This page can start programs, so accept only this computer and this page.
  const hostOk = [`localhost:${PORT}`, `127.0.0.1:${PORT}`].includes(req.headers.host);
  if (!hostOk || (req.method === 'POST' && req.headers['x-admin'] !== '1')) {
    res.writeHead(403).end('Forbidden');
    return;
  }
  handle(req, res).catch((e) => {
    if (!(e instanceof UserError)) console.error(e);
    if (res.headersSent) return res.destroy();
    res.writeHead(e instanceof UserError ? 400 : 500, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ error: e.message }));
  });
});
server.on('error', (e) => {
  console.error(e.code === 'EADDRINUSE'
    ? `Port ${PORT} is busy. The admin may already be open: http://localhost:${PORT}` : e.message);
  process.exit(1);
});
server.listen(PORT, '127.0.0.1', () => {
  console.log(`\n  Admin is ready: http://localhost:${PORT}\n  Keep this window open. Press Ctrl+C to close.\n`);
});
process.on('SIGINT', () => {
  if (job?.child) killTree(job.child);
  setTimeout(() => process.exit(0), 300);
});
