// Films the scenes of the ACE onboarding video from the ACE tutorial demo
// build (the real ACE app with sample data).
//
//   (in ace/) flutter build web --release --no-web-resources-cdn -t tool/tutorial_demo.dart -o <repo>/build/ace_tutorial
//   node capture/ace.mjs                # all scenes
//   node capture/ace.mjs ace_marking    # one or more
//   PREVIEW=1 node capture/ace.mjs ...  # real time, stills per mark
//
// Output: public/tutorial/clips/ace_*.mp4 and .json, like capture/tutorial.mjs.
import { join, resolve } from 'node:path';
import { mkdir, writeFile, rm } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';
import { serve, launch, Director, ROOT, FPS, VIEWPORT, SCALE } from './lib.mjs';

const BUILD = resolve(ROOT, '..', 'build', 'ace_tutorial');
const CLIPS = join(ROOT, 'public', 'tutorial', 'clips');
const FRAMES = join(ROOT, 'capture', 'frames');
const STILLS = join(ROOT, 'capture', 'stills');
const FFMPEG = join(ROOT, 'node_modules', '@remotion', 'compositor-win32-x64-msvc', 'ffmpeg.exe');
const PREVIEW = !!process.env.PREVIEW;

async function focus(d, name, target, pad = 12) {
  const b = typeof target === 'object' && 'w' in target ? target : await d.find(target);
  const box = { x: b.x - pad, y: b.y - pad, w: b.w + pad * 2, h: b.h + pad * 2 };
  d.mark(`focus:${name}`, { box });
  return b;
}
const beat = (d, id) => d.mark(`beat:${id}`);
const area = (x, y, w, h) => ({ x, y, w, h });

const scenes = {
  async ace_landing(d) {
    beat(d, 'ace-what');
    await focus(d, 'hero', area(30, 60, 640, 300));
    await d.wait(2.4);
    await d.moveTo('Start learning', 1.0);
    await d.wait(0.8);
    await d.scroll(620, 1.8);
    await d.wait(2.2);
    await d.scroll(700, 1.6);
    await d.wait(2.4);
  },

  async ace_create(d) {
    beat(d, 'ace-account');
    await focus(d, 'form', area(1130, 120, 270, 360), 0);
    await d.wait(1.0);
    await d.click('Full name', { moveSeconds: 0.9 });
    await d.type('Amara Okafor', { cps: 14 });
    await d.click('Email', { moveSeconds: 0.6 });
    await d.type('amara@example.com', { cps: 18 });
    await d.wait(0.4);
    await d.moveTo('Create account', 0.9);
    await d.wait(2.4);
  },

  async ace_join(d) {
    beat(d, 'ace-join');
    const join = await d.find('Join');
    await focus(d, 'code', area(90, join.y - 75, 540, 115), 0);
    await d.click('School code', { moveSeconds: 0.9 });
    await d.type('DEMO2026', { cps: 8 });
    await d.wait(0.4);
    await d.click('Join', { moveSeconds: 0.7 });
    await d.wait(1.6);
    await focus(d, 'channels', area(80, 630, 560, 250), 0);
    await d.wait(3.0);
  },

  async ace_home(d) {
    beat(d, 'ace-home');
    await focus(d, 'stats', area(85, 540, 300, 110), 0);
    await d.wait(1.8);
    await focus(d, 'continue', area(445, 552, 190, 60), 4);
    await d.moveTo(area(540, 580, 10, 10), 1.0);
    await d.wait(2.4);
    beat(d, 'ace-channel');
    await d.click(/^∫ AS Mathematics/, { moveSeconds: 1.0 });
    await d.wait(1.6);
    await focus(d, 'path', area(805, 640, 550, 230), 0);
    await d.moveTo(area(1310, 750, 10, 10), 1.0);
    await d.wait(2.6);
  },

  async ace_lesson(d) {
    beat(d, 'ace-lesson');
    await focus(d, 'objectives', area(90, 165, 540, 85), 4);
    await d.wait(2.0);
    await d.scroll(260, 1.4);
    await d.wait(2.4);
    beat(d, 'ace-practice');
    await d.scrollTo('Final answer', { y: 700, seconds: 1.6 });
    // Question 2's working box sits just above its Final answer field.
    const fa = await d.find('Final answer');
    await d.click(area(fa.x + 60, fa.y - 150, 400, 40), { moveSeconds: 0.9 });
    await d.type('dy/dx = 6x^2 - 6x', { cps: 16 });
    await d.key('Enter');
    await d.type('at x = 2: 6(4) - 6(2) = 12', { cps: 18 });
    await d.click('Final answer', { moveSeconds: 0.7 });
    await d.type('12', { cps: 6 });
    await d.wait(0.4);
    const submits = (await d.findAll('Submit')).sort((a, b) => b.y - a.y);
    await d.click(submits[0], { moveSeconds: 0.7 });
    await d.wait(1.4);
    await d.scroll(420, 1.4);
    await d.wait(2.6);
    beat(d, 'ace-feedback');
    // Back up to Question 1, where the teacher's marks sit.
    // After submitting, Question 2 shows "Try again": the only Submit left
    // is Question 1's, which sits below the teacher's note.
    await d.scrollTo(/^Submit$/, { y: 640, seconds: 2.0, up: true });
    await d.wait(0.4);
    const q1 = (await d.findAll(/^Submit$/))[0];
    if (q1) await focus(d, 'review', area(195, q1.y - 305, 1050, 100), 0);
    await d.wait(3.4);
  },

  async ace_staff(d) {
    beat(d, 'ace-staff');
    await focus(d, 'kpis', area(570, 30, 860, 120), 0);
    await d.wait(2.0);
    await focus(d, 'activity', area(570, 145, 560, 145), 0);
    await d.wait(1.8);
    await focus(d, 'support', area(795, 225, 640, 145), 0);
    await d.moveTo(area(980, 285, 10, 10), 1.0);
    await d.wait(2.4);
  },

  async ace_marking(d) {
    beat(d, 'ace-marking');
    const first = (await d.findAll(/Amara Okafor.*Differentiation/)).sort((a, b) => a.y - b.y)[0];
    await d.click(first, { moveSeconds: 1.0 });
    await d.wait(1.2);
    // Scroll the answer panel (not the list on the left).
    await d.moveTo(area(1000, 520, 10, 10), 0.7);
    await d.scroll(700, 1.8);
    await d.wait(0.6);
    // Award a mark for each step of the marking guide (the + buttons).
    const plus = (await d.findAll(/^$/, { role: 'button' }))
      .filter((b) => b.w < 40 && b.x > 1300 && b.y > 120)
      .sort((a, b) => a.y - b.y);
    if (plus.length) {
      await focus(d, 'guide', area(715, plus[0].y - 90, 690, plus.at(-1).y - plus[0].y + 150), 0);
    }
    // The method is right but the substitution is not: one mark of two.
    for (const p of plus.slice(0, 1)) {
      await d.click(p, { moveSeconds: 0.7 });
      await d.wait(0.4);
    }
    await d.wait(0.4);
    await d.click(/Comment for the student/, { moveSeconds: 0.7 });
    await d.type('Good differentiation. Check your substitution: 6(4) - 6(2) = 12.', { cps: 26 });
    await d.wait(0.5);
    await d.click('Save marks', { moveSeconds: 0.8 });
    await d.wait(2.4);
  },

  async ace_progress(d) {
    beat(d, 'ace-progress');
    await focus(d, 'grid', area(560, 95, 870, 400), 0);
    await d.wait(2.6);
    // Names in the grid have no labels: Amara is the first row.
    await d.click(area(300, 253, 150, 30), { moveSeconds: 1.0 });
    await d.wait(1.6);
    await focus(d, 'student', area(560, 70, 870, 450), 0);
    await d.wait(3.0);
  },

  async ace_people(d) {
    beat(d, 'ace-people');
    await d.wait(1.4);
    const copy = await d.find('Copy');
    await focus(d, 'code', area(copy.x - 520, copy.y - 60, 620, 130), 0);
    await d.moveTo(copy, 1.0);
    await d.wait(1.6);
    const roles = (await d.findAll(/Change role/)).sort((a, b) => a.y - b.y);
    if (roles.length) {
      await focus(d, 'roles', area(560, roles[roles.length - 1].y - 30, 870, 80), 0);
      await d.click(roles[roles.length - 1], { moveSeconds: 1.0 });
      await d.wait(1.6);
      await d.key('Escape');
    }
    await d.wait(1.6);
  },

  async ace_content(d) {
    beat(d, 'ace-content');
    await focus(d, 'subjects', area(560, 100, 870, 360), 0);
    await d.moveTo(/^AS Mathematics/, 1.0);
    await d.wait(3.0);
  },
};

const views = {
  ace_landing: '/welcome',
  ace_create: '/sign-in?create=1',
  ace_join: '/join',
  ace_home: '/',
  ace_lesson: '/l/math-as-derivatives',
  ace_staff: '/staff',
  ace_marking: '/staff/marking',
  ace_progress: '/staff/progress',
  ace_people: '/staff/people',
  ace_content: '/staff/content',
};

const pick = process.argv.slice(2);
const todo = pick.length ? pick : Object.keys(scenes);
await mkdir(CLIPS, { recursive: true });
await mkdir(STILLS, { recursive: true });
const port = 4650;
const server = await serve(port, BUILD);
const browser = await launch();
try {
  for (const name of todo) {
    const t0 = Date.now();
    const frameDir = join(FRAMES, name);
    const events = [];
    const d = await Director.open(browser, views[name], {
      port, stepped: !PREVIEW, frameDir: PREVIEW ? null : frameDir, log: events,
    });
    if (PREVIEW) {
      const mark = d.mark.bind(d);
      let n = 0;
      d.mark = (label, extra) => { mark(label, extra); d.shot(join(STILLS, `${name}_${n++}_${label.replace(/[^a-z0-9]+/gi, '-')}.png`)); };
    }
    try {
      await d.wait(0.8);
      await scenes[name](d);
      await d.wait(0.5);
    } finally {
      await d.shot(join(STILLS, `${name}_end.png`));
      await d.close();
    }
    if (!PREVIEW) {
      execFileSync(FFMPEG, ['-v', 'error', '-y', '-framerate', String(FPS), '-i', join(frameDir, 'f%05d.jpg'),
        '-c:v', 'libx264', '-preset', 'slow', '-crf', '15', '-pix_fmt', 'yuv420p', '-movflags', '+faststart',
        join(CLIPS, `${name}.mp4`)]);
      await rm(frameDir, { recursive: true, force: true });
      await writeFile(join(CLIPS, `${name}.json`), JSON.stringify({
        fps: FPS, frames: d.frame, viewport: VIEWPORT, scale: SCALE,
        cursor: events.filter((e) => e.type === 'cursor').map((e) => [e.x, e.y]),
        clicks: events.filter((e) => e.type === 'click').map(({ f, x, y }) => ({ f, x, y })),
        marks: events.filter((e) => e.type === 'mark').map(({ f, name: n, box }) => ({ f, name: n, box })),
      }));
    }
    console.log(`  ${name}: ${(d.frame / FPS).toFixed(1)} s of video in ${((Date.now() - t0) / 1000).toFixed(0)} s`);
  }
} finally {
  await browser.close();
  server.close();
}
