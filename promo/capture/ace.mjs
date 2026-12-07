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
const b2 = (b) => b.y + b.h; // bottom edge
/** The smallest box around [boxes], grown by [pad]. */
function around(boxes, pad = 14) {
  const xs = boxes.flatMap((b) => [b.x, b.x + b.w]);
  const ys = boxes.flatMap((b) => [b.y, b.y + b.h]);
  const x = Math.min(...xs) - pad;
  const y = Math.min(...ys) - pad;
  return { x, y, w: Math.max(...xs) + pad - x, h: Math.max(...ys) + pad - y };
}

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
    await focus(d, 'form', around([await d.find('Full name'), await d.find('Password'), await d.find('Create account')], 18), 0);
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
    await focus(d, 'code', area(join.x - 980, join.y - 130, 1090, 190), 0);
    await d.click('School code', { moveSeconds: 0.9 });
    await d.type('DEMO2026', { cps: 8 });
    await d.wait(0.4);
    await d.click('Join', { moveSeconds: 0.7 });
    await d.wait(1.6);
    const cards = await d.findAll(/Cambridge International 970/);
    if (cards.length) await focus(d, 'channels', around(cards, 12), 0);
    await d.wait(3.0);
  },

  async ace_home(d) {
    beat(d, 'ace-home');
    await d.wait(1.0);
    // The Continue card at the right of the welcome banner.
    const cont = area(895, 210, 370, 108);
    await focus(d, 'continue', cont, 0);
    await d.moveTo(cont, 1.0);
    await d.wait(2.4);
    beat(d, 'ace-channel');
    await d.click(/^∫ AS Mathematics/, { moveSeconds: 1.0 });
    await d.wait(1.6);
    await focus(d, 'path', area(240, 380, 1025, 440), 0);
    await d.moveTo(area(1180, 590, 10, 10), 1.0);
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
    await d.wait(1.6);
    const code = await d.find('Copy code');
    await focus(d, 'code', area(code.x - 380, code.y - 50, 430, 110), 0);
    await d.moveTo(code, 1.0);
    await d.wait(1.4);
    const need = await d.findAll(/Tunde Bello|Chidi Nwosu|Zainab Yusuf/);
    const right = need.filter((n) => n.x > 900);
    if (right.length) {
      await focus(d, 'support', around(right, 12), 0);
      await d.moveTo(right[0], 1.0);
    }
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
    const fresh = await d.find('New code');
    await focus(d, 'code', area(copy.x - 862, copy.y - 54, fresh.x + fresh.w - copy.x + 872, 134), 0);
    await d.moveTo(copy, 1.0);
    await d.wait(1.6);
    const roles = (await d.findAll(/Change role/)).sort((a, b) => a.y - b.y);
    if (roles.length) {
      const r = roles[roles.length - 1];
      await focus(d, 'roles', area(r.x - 920, r.y - 14, 1080, r.h + 28), 0);
      await d.click(roles[roles.length - 1], { moveSeconds: 1.0 });
      await d.wait(1.6);
      await d.key('Escape');
    }
    await d.wait(1.6);
  },

  async ace_content(d) {
    beat(d, 'ace-content');
    const subjects = await d.findAll(/Open lessons/);
    if (subjects.length) await focus(d, 'subjects', around(subjects, 12), 0);
    await d.moveTo(/^AS Mathematics/, 1.0);
    await d.wait(3.0);
  },

  // --- Setting work (teachers) ---------------------------------------------------

  async ace_assignments(d) {
    beat(d, 'set-what');
    const cards = await d.findAll(/handed in/, { role: 'progressbar' });
    if (cards.length) await focus(d, 'list', around(cards, 10), 0);
    await d.moveTo(cards[0] ?? area(700, 300, 10, 10), 1.2);
    await d.wait(2.0);
    await d.moveTo(cards[1] ?? area(700, 450, 10, 10), 1.0);
    await d.wait(1.6);
    beat(d, 'set-follow');
    const first = cards[0];
    if (first) {
      await focus(d, 'progress', area(first.x + first.w - 360, first.y, 360, first.h), 0);
      await d.moveTo(area(first.x + first.w - 250, first.y + 40, 10, 10), 1.0);
    }
    await d.wait(2.4);
    await d.moveTo(area(first.x + 330, first.y + 100, 10, 10), 0.9);
    await d.wait(1.6);
    beat(d, 'set-detail');
    await d.click(first, { moveSeconds: 0.8 });
    await d.wait(1.4);
    const qs = await d.findAll(/^Q\d · /);
    if (qs.length) await focus(d, 'grid', around(qs, 16), 0);
    await d.moveTo(qs.find((q) => /to mark/.test(q.label)) ?? area(900, 650, 10, 10), 1.2);
    await d.wait(2.6);
    beat(d, 'set-release');
    const rel = await d.find('Release results');
    await focus(d, 'release', rel, 14);
    await d.click(rel, { moveSeconds: 1.0 });
    await d.wait(1.6);
    const ok = (await d.findAll(/^Release results$/)).sort((a, b) => b.y - a.y)[0];
    if (ok) await d.click(ok, { moveSeconds: 0.8 });
    await d.wait(2.4);
  },

  async ace_builder(d) {
    beat(d, 'set-builder');
    await d.wait(1.2);
    const tops = (await d.findAll(/^(Covered by this class )?1\.\d /, { role: 'checkbox' })).sort((x, y) => x.y - y.y);
    if (tops.length) await focus(d, 'scope', around(tops, 10), 0);
    const covered = tops.filter((t) => t.label.startsWith('Covered'));
    await d.moveTo(covered[0] ?? tops[0], 1.0);
    await d.wait(1.0);
    await d.moveTo(covered.at(-1) ?? tops[0], 1.0);
    await d.wait(1.6);
    beat(d, 'set-subtopics');
    // Open topic 1.1 with its chevron, then untick its first subtopic.
    const t = covered[0] ?? tops[0];
    await d.click(area(t.x + t.w + 8, t.y + t.h / 2 - 12, 24, 24), { moveSeconds: 0.8 });
    await d.wait(1.2);
    const next = (await d.findAll(/^(Covered by this class )?1\.2 /, { role: 'checkbox' }))[0];
    const subs = (await d.findAll(/(?:)/, { role: 'checkbox' }))
      .filter((c) => c.y > t.y + t.h - 2 && (!next || c.y < next.y) && c.x > t.x)
      .sort((x, y) => x.y - y.y);
    if (subs.length) {
      await focus(d, 'subtopics', around(subs, 10), 0);
      await d.wait(1.0);
      await d.click(subs[0], { moveSeconds: 0.8 });
    }
    await d.wait(1.0);
    // Point at a question's tags: subtopic, paper, and whether it was set.
    const rows0 = (await d.findAll(/^Add to quiz/, { role: 'group' })).sort((x, y) => x.y - y.y);
    if (rows0[0]) await d.moveTo(area(rows0[0].x + 200, rows0[0].y + rows0[0].h - 40, 10, 10), 1.0);
    await d.wait(1.6);
    beat(d, 'set-pick');
    for (let i = 0; i < 4; i++) {
      const rows = (await d.findAll(/^Add to quiz.*Not yet assigned/, { role: 'group' }))
        .filter((r) => r.y > 300 && r.y < 800)
        .sort((x, y) => x.y - y.y);
      const r = rows[i] ?? rows[0];
      if (!r) break;
      await d.click(area(r.x + 22, r.y + 22, 20, 20), { moveSeconds: 0.6 });
      await d.wait(0.4);
    }
    await focus(d, 'quiz', area(1056, 95, 380, 560), 0);
    await d.click('Quiz title', { moveSeconds: 0.9 });
    await d.type('Quadratics and functions check', { cps: 16 });
    await d.wait(1.0);
    beat(d, 'set-assign');
    await d.click(/^Assign$/, { moveSeconds: 0.9 });
    await d.wait(1.4);
    const lim = await d.find(/Time limit/);
    await focus(d, 'assign', area(430, lim.y - 76, 600, 900 - (lim.y - 76) - 22), 0);
    await d.click(lim, { moveSeconds: 0.9 });
    await d.wait(0.8);
    await d.click(/^30 min$/, { moveSeconds: 0.7 });
    await d.wait(1.0);
    await d.moveTo(/Allow calculator/, 0.9);
    await d.wait(1.2);
    await d.moveTo(/^Assign to/, 0.9);
    await d.wait(1.0);
    await d.click(/^Assign to/, { moveSeconds: 0.3 });
    await d.wait(2.4);
  },

  // --- Tasks and practice (students) ---------------------------------------------

  async ace_tasks(d) {
    beat(d, 'task-home');
    await d.wait(0.6);
    await d.scrollTo(/Kinematics: suvat practice/, { y: 380, seconds: 1.4 });
    const rows = await d.findAll(/(To do|Results ready|Upcoming|Handed in).*(Start|See results|Continue|Opens)?/, { role: 'button' });
    const tasks = rows.filter((r) => r.w > 600 && r.h < 140);
    if (tasks.length) await focus(d, 'tasks', around(tasks, 10), 0);
    await d.moveTo(tasks[0] ?? area(700, 420, 10, 10), 1.0);
    await d.wait(3.0);
    beat(d, 'task-intro');
    const kin = await d.find(/^Kinematics: suvat practice/);
    await d.click(area(kin.x + kin.w - 80, kin.y + kin.h / 2 - 10, 40, 20), { moveSeconds: 0.9 });
    await d.wait(1.4);
    await focus(d, 'rules', area(178, 228, 1084, 340), 0);
    await d.wait(3.2);
    await d.click(/^Start the \d+ min timer$/, { moveSeconds: 1.0 });
    await d.wait(1.4);
    beat(d, 'task-answer');
    const b = (await d.findAll(/^B\b/)).sort((x, y) => x.y - y.y)[0];
    if (b) await d.click(b, { moveSeconds: 0.9 });
    await d.wait(1.0);
    await d.click(/^Next$/, { moveSeconds: 0.9 });
    await d.wait(1.0);
    await d.click(/One step per line/, { moveSeconds: 0.8 });
    await d.type('a = (19 - 4) / 6 = 2.5 m s^-2', { cps: 18 });
    await d.key('Enter');
    await d.type('s = (4 + 19)/2 × 6', { cps: 16 });
    await d.wait(0.6);
    beat(d, 'task-calc');
    await d.click(/^Calculator$/, { moveSeconds: 0.9 });
    await d.wait(1.0);
    await focus(d, 'calc', area(1080, 335, 350, 490), 0);
    // (4 + 19) ÷ 2 × 6, the distance.
    for (const k of ['(', '4', '+', '1', '9', ')', '÷', '2', '×', '6', '=']) {
      const key = (await d.findAll((l) => l === k)).find((n) => n.x > 1080);
      if (key) await d.click(key, { moveSeconds: 0.3, settle: 0.12 });
    }
    await d.wait(1.6);
    await d.click(/Hide calculator|Close calculator/, { moveSeconds: 0.7 });
    await d.click(area(900, 300, 10, 10), { moveSeconds: 0.7, settle: 0.2 });
    await d.key('Control+End');
    await d.key('Enter');
    await d.type('s = 69 m', { cps: 12 });
    await d.wait(0.6);
    beat(d, 'task-handin');
    await d.click(/^Next$/, { moveSeconds: 0.8 });
    await d.wait(0.8);
    const c = (await d.findAll(/^C\b/)).sort((x, y) => x.y - y.y)[0];
    if (c) await d.click(c, { moveSeconds: 0.8 });
    await d.wait(0.8);
    const hands = (await d.findAll(/^Hand in$/)).sort((x, y) => b2(y) - b2(x));
    await d.click(hands[0] ?? /^Hand in$/, { moveSeconds: 0.9 });
    await d.wait(1.0);
    const confirm = (await d.findAll(/^Hand in$/)).sort((x, y) => b2(y) - b2(x))[0];
    if (confirm) await d.click(confirm, { moveSeconds: 0.7 });
    await d.wait(1.8);
    await focus(d, 'result', area(170, 70, 1100, 260), 0);
    await d.wait(2.6);
  },

  async ace_lesson_mc(d) {
    beat(d, 'task-practice');
    await d.scrollTo(/Check answer/, { y: 720, seconds: 1.8 });
    await d.wait(0.6);
    const pick = async (letter) =>
      (await d.findAll(new RegExp(`^${letter}\\b`))).sort((x, y) => y.y - x.y)[0];
    const b = await pick('B');
    if (b) await d.click(b, { moveSeconds: 0.9 });
    await d.click(/^Check answer$/, { moveSeconds: 0.8 });
    await d.wait(0.8);
    await d.scroll(240, 1.2);
    const again = await d.find(/^Try again$/);
    await focus(d, 'feedback', area(180, again.y - 330, 1080, 380), 0);
    await d.wait(2.6);
    await d.click(again, { moveSeconds: 0.9 });
    await d.wait(0.6);
    const dd = await pick('D');
    if (dd) await d.click(dd, { moveSeconds: 0.9 });
    await d.click(/^Check answer$/, { moveSeconds: 0.8 });
    await d.wait(2.4);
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
  ace_assignments: '/staff/assignments',
  ace_builder: '/staff/quizzes/new?class=k1',
  ace_tasks: '/',
  ace_lesson_mc: '/l/math-as-derivatives',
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
      d.mark = async (label, extra) => {
        mark(label, extra);
        const b = extra?.box;
        // Outline the camera box on the still, so placement can be checked.
        if (b) await d.page.evaluate((b) => { const o = document.createElement('div'); o.id = '__box'; Object.assign(o.style, { position: 'fixed', left: b.x + 'px', top: b.y + 'px', width: b.w + 'px', height: b.h + 'px', outline: '4px solid #f2a900', zIndex: 99999, pointerEvents: 'none' }); document.body.appendChild(o); }, b);
        await d.shot(join(STILLS, `${name}_${n++}_${label.replace(/[^a-z0-9]+/gi, '-')}.png`));
        if (b) await d.page.evaluate(() => document.getElementById('__box')?.remove());
      };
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
