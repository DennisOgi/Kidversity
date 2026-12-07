// Shared helpers for filming the Kidversity tutorial demo build.
//
// - serve(): the demo build (build/tutorial_demo) on localhost.
// - standIn(): answers the demo's stand-in Supabase server, so saving,
//   sending and acknowledging complete as they do in the real app.
// - Director: drives one page. Elements are found by their accessible label
//   (Flutter's semantics tree), the mouse moves on eased paths, and with
//   `stepped` the page's animation clock is advanced one video frame at a
//   time so every frame is captured sharp and smooth.
import { createServer } from 'node:http';
import { readFile, writeFile, mkdir, readdir, rm } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { extname, join, resolve } from 'node:path';
import { chromium } from 'playwright';

export const ROOT = resolve(import.meta.dirname, '..');
export const BUILD = resolve(ROOT, '..', 'build', 'tutorial_demo');
export const VIEWPORT = { width: 1440, height: 900 };
export const SCALE = 1.5; // device pixels per CSS pixel in captured frames
export const FPS = 30;

const types = {
  '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png',
  '.jpg': 'image/jpeg', '.svg': 'image/svg+xml', '.otf': 'font/otf',
  '.ttf': 'font/ttf', '.wav': 'audio/wav', '.mp3': 'audio/mpeg',
};

export function serve(port, dir = BUILD) {
  const server = createServer(async (req, res) => {
    const path = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    let file = join(dir, path === '/' ? 'index.html' : path);
    if (!existsSync(file)) file = join(dir, 'index.html');
    try {
      const body = await readFile(file);
      res.writeHead(200, { 'content-type': types[extname(file)] ?? 'application/octet-stream' });
      res.end(body);
    } catch {
      res.writeHead(404).end();
    }
  });
  return new Promise((ok) => server.listen(port, () => ok(server)));
}

/** Replies for the stand-in server, by RPC name. */
const rpcReplies = {
  comm_post: '"m9"',
  comm_mark_viewed: 'null',
  comm_acknowledge: 'null',
  comm_reply: 'null',
  save_support_action: '"sa9"',
  set_support_status: 'null',
  import_class_scores: '{"batch_id":"b2","saved":17}',
  undo_score_batch: '17',
};

export async function standIn(context) {
  await context.route('http://demo.kidversity.test/**', async (route) => {
    const url = new URL(route.request().url());
    const rpc = url.pathname.match(/\/rpc\/([a-z_]+)/)?.[1];
    const body = rpc ? rpcReplies[rpc] ?? 'null' : '[]';
    await route.fulfill({
      status: 200,
      headers: { 'content-type': 'application/json', 'access-control-allow-origin': '*' },
      body,
    });
  });
}

const ease = (t) => (t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2);

export class Director {
  constructor(page, { stepped = false, frameDir = null, log = [] } = {}) {
    this.page = page;
    this.stepped = stepped;
    this.frameDir = frameDir;
    this.frame = 0;
    this.mouse = { x: VIEWPORT.width * 0.62, y: VIEWPORT.height * 0.6 };
    this.events = log; // [{f, type, ...}]
  }

  static async open(browser, view, opts = {}) {
    const context = await browser.newContext({
      viewport: opts.viewport ?? VIEWPORT,
      deviceScaleFactor: opts.scale ?? SCALE,
    });
    await standIn(context);
    await context.addInitScript(() => {
      const realRaf = window.requestAnimationFrame.bind(window);
      const realNow = performance.now.bind(performance);
      const vt = { on: false, now: 0, queue: [] };
      window.__vt = vt;
      window.requestAnimationFrame = (cb) => {
        if (!vt.on) return realRaf(cb);
        vt.queue.push(cb);
        return vt.queue.length;
      };
      performance.now = () => (vt.on ? vt.now : realNow());
      vt.start = () => { vt.now = realNow(); vt.on = true; };
      vt.step = (ms) => {
        vt.now += ms;
        const q = vt.queue;
        vt.queue = [];
        for (const cb of q) { try { cb(vt.now); } catch (e) { console.error(e); } }
        return q.length;
      };
    });
    const page = await context.newPage();
    page.on('pageerror', (e) => console.warn('  page error:', e.message.slice(0, 200)));
    await page.goto(`http://localhost:${opts.port}/?view=${encodeURIComponent(view)}`);
    await page.waitForFunction(() => !document.getElementById('loading') && !document.getElementById('boot'), null, { timeout: 60000 });
    await page.waitForTimeout(2500);
    await page.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
    await page.waitForTimeout(600);
    const d = new Director(page, opts);
    await page.mouse.move(d.mouse.x, d.mouse.y);
    if (d.stepped) {
      d.cdp = await context.newCDPSession(page);
      await page.evaluate(() => window.__vt.start());
      if (d.frameDir) {
        await mkdir(d.frameDir, { recursive: true });
        for (const f of await readdir(d.frameDir)) await rm(join(d.frameDir, f));
      }
    }
    d.context = context;
    return d;
  }

  async close() { await this.context.close(); }

  // --- time -----------------------------------------------------------------

  /** Advance one video frame (stepped) or ~1/30 s of real time. */
  async tick() {
    if (!this.stepped) { await this.page.waitForTimeout(1000 / FPS); this.frame++; return; }
    await this.page.evaluate((ms) => window.__vt.step(ms), 1000 / FPS);
    if (this.frameDir) {
      const { data } = await this.cdp.send('Page.captureScreenshot', { format: 'jpeg', quality: 92 });
      await writeFile(join(this.frameDir, `f${String(this.frame).padStart(5, '0')}.jpg`), Buffer.from(data, 'base64'));
    }
    this.events.push({ f: this.frame, type: 'cursor', x: Math.round(this.mouse.x), y: Math.round(this.mouse.y) });
    this.frame++;
  }

  async wait(seconds) {
    const n = Math.round(seconds * FPS);
    for (let i = 0; i < n; i++) await this.tick();
  }

  mark(name, extra = {}) { this.events.push({ f: this.frame, type: 'mark', name, ...extra }); }

  // --- finding things ----------------------------------------------------------

  /** Boxes of semantics nodes whose label matches [text] (string = contains, RegExp = test). */
  async findAll(text, { role } = {}) {
    const nodes = await this.page.evaluate(() =>
      [...document.querySelectorAll('flt-semantics, input, textarea')].map((e) => {
        const r = e.getBoundingClientRect();
        const own = e.getAttribute('aria-label') || e.getAttribute('placeholder') || [...e.childNodes].filter((n) => n.nodeType === 3).map((n) => n.textContent).join(' ');
        return {
          label: (own || '').replace(/\s+/g, ' ').trim(),
          role: e.getAttribute('role') || '',
          x: r.x, y: r.y, w: r.width, h: r.height,
          leaf: e.querySelector('flt-semantics') == null,
        };
      }),
    );
    const match = (l) => (typeof text === 'function' ? text(l) : text instanceof RegExp ? text.test(l) : l.includes(text));
    return nodes
      .filter((n) => n.w > 0 && n.h > 0 && n.w * n.h < 0.4 * VIEWPORT.width * VIEWPORT.height && match(n.label) && (!role || n.role === role))
      .sort((a, b) => a.w * a.h - b.w * b.h); // smallest (most specific) first
  }

  async find(text, opts = {}) {
    for (let i = 0; i < 40; i++) {
      const all = await this.findAll(text, opts);
      const visible = all.filter((n) => n.y + n.h > 0 && n.y < VIEWPORT.height);
      const hit = (opts.last ? visible.at(-1) : visible[0]) ?? (opts.allowOffscreen ? all[0] : null);
      if (hit) return hit;
      await this.tick();
    }
    throw new Error(`Not found: ${text}`);
  }

  // --- acting ------------------------------------------------------------------

  async moveTo(target, seconds = 0.9, { dx = 0, dy = 0, last = false } = {}) {
    const box = typeof target === 'object' && 'x' in target && 'w' in target ? target : await this.find(target, { last });
    const to = { x: box.x + box.w / 2 + dx, y: box.y + box.h / 2 + dy };
    const from = { ...this.mouse };
    const n = Math.max(1, Math.round(seconds * FPS));
    // A gentle arc, like a real hand.
    const bend = Math.min(60, Math.hypot(to.x - from.x, to.y - from.y) * 0.12);
    for (let i = 1; i <= n; i++) {
      const t = ease(i / n);
      const arc = Math.sin(Math.PI * t) * bend;
      this.mouse = { x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t - arc };
      await this.page.mouse.move(this.mouse.x, this.mouse.y);
      await this.tick();
    }
    return box;
  }

  async click(target, { moveSeconds = 0.9, settle = 0.5, dx = 0, dy = 0, last = false } = {}) {
    const box = await this.moveTo(target, moveSeconds, { dx, dy, last });
    await this.wait(0.15);
    this.events.push({ f: this.frame, type: 'click', x: Math.round(this.mouse.x), y: Math.round(this.mouse.y) });
    await this.page.mouse.down();
    await this.tick();
    await this.page.mouse.up();
    await this.wait(settle);
    return box;
  }

  async type(text, { cps = 14 } = {}) {
    const per = Math.max(1, Math.round(FPS / cps));
    for (const ch of text) {
      await this.page.keyboard.type(ch);
      for (let i = 0; i < per; i++) await this.tick();
    }
  }

  async key(name) { await this.page.keyboard.press(name); await this.tick(); }

  /** Smooth wheel scroll by [dy] CSS px over [seconds], at the current mouse position. */
  async scroll(dy, seconds = 1.2) {
    const n = Math.max(2, Math.round(seconds * FPS));
    let done = 0;
    for (let i = 1; i <= n; i++) {
      const want = dy * ease(i / n);
      const step = Math.round(want - done);
      if (step !== 0) { await this.page.mouse.wheel(0, step); done += step; }
      await this.tick();
    }
  }

  /** Scroll until [target] sits near [y] (CSS px from the top). */
  async scrollTo(target, { y = 220, seconds = 1.2, up = false } = {}) {
    // Flutter only builds what is near the screen, so look a page at a time.
    let box = null;
    for (let i = 0; i < 12 && !box; i++) {
      box = (await this.findAll(target))[0] ?? null;
      if (!box) await this.scroll(up ? -500 : 500, 0.5);
    }
    if (!box) throw new Error(`Not found while scrolling: ${target}`);
    await this.scroll(box.y - y, seconds);
    // Flutter does not always apply the whole wheel distance: correct.
    for (let i = 0; i < 4; i++) {
      const now = (await this.findAll(target))[0];
      if (!now || Math.abs(now.y - y) < 40) break;
      await this.scroll(now.y - y, 0.4);
    }
  }

  async shot(path) { await this.page.screenshot({ path }); }
}

export async function launch() {
  return chromium.launch({
    channel: 'chrome',
    args: ['--enable-gpu', '--ignore-gpu-blocklist', '--use-angle=d3d11'],
  });
}
