// Films every scene of the Kidversity tutorial videos from the tutorial demo
// build (the real app with sample data).
//
//   node capture/tutorial.mjs                 # all scenes, frame-stepped
//   node capture/tutorial.mjs teacher_home    # one or more scenes
//   PREVIEW=1 node capture/tutorial.mjs ...   # real time, stills per beat
//
// Each scene becomes public/tutorial/clips/<scene>.mp4 (2160×1350, 30 fps)
// and <scene>.json: the cursor path, clicks, and named marks. A mark starting
// "beat:" is where a narration line begins; "focus:" marks carry a box (in
// CSS px of the 1440×900 page) for the camera and callouts.
import { join } from 'node:path';
import { mkdir, writeFile, rm, readdir } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';
import { serve, launch, Director, ROOT, FPS, VIEWPORT, SCALE } from './lib.mjs';

const CLIPS = join(ROOT, 'public', 'tutorial', 'clips');
const FRAMES = join(ROOT, 'capture', 'frames');
const STILLS = join(ROOT, 'capture', 'stills');
const FFMPEG = join(ROOT, 'node_modules', '@remotion', 'compositor-win32-x64-msvc', 'ffmpeg.exe');
const UPLOAD = join(ROOT, 'capture', 'files', 'JSS2A mid-term.csv');
const PREVIEW = !!process.env.PREVIEW;

// Text typed on film. Keep in step with tool/tutorial_demo.dart.
const ANNOUNCE_SUBJECT = 'Sports day on 12 December';
const ANNOUNCE_BODY =
  'Sports day is on Friday 12 December. Pupils should wear their house T-shirt and bring a water bottle.';
const SUPPORT_ACTION = 'Times-tables practice for ten minutes each evening';
const PARENT_REPLY = 'Thank you. Tomi will bring his lunch and the signed slip.';

/** Mark a box for the camera/callouts. */
async function focus(d, name, target, pad = 12) {
  const b = typeof target === 'object' && 'w' in target ? target : await d.find(target);
  const box = { x: b.x - pad, y: b.y - pad, w: b.w + pad * 2, h: b.h + pad * 2 };
  d.mark(`focus:${name}`, { box });
  return b;
}
const beat = (d, id) => d.mark(`beat:${id}`);
const area = (x, y, w, h) => ({ x, y, w, h });

const scenes = {
  // --- Getting started --------------------------------------------------------
  async landing(d) {
    beat(d, 'start-browser');
    await focus(d, 'hero', area(130, 160, 600, 360));
    await d.wait(2.2);
    await d.moveTo('Get started free', 1.2);
    await d.wait(0.8);
    await d.scroll(560, 1.8);
    await d.wait(1.6);
    await d.scroll(-560, 1.4);
    await d.wait(0.6);
    beat(d, 'start-account');
    await focus(d, 'signup', await d.find('Create account'));
    await d.click('Create account');
    await d.wait(1.6);
    await focus(d, 'form', area(860, 120, 520, 680), 0);
    await d.wait(3);
  },

  async onboarding(d) {
    beat(d, 'start-role');
    await focus(d, 'roles', area(770, 340, 600, 360), 0);
    await d.wait(0.8);
    for (const role of ["I'm a Student", "I'm a Teacher", 'I run a school', "I'm a Parent"]) {
      await d.moveTo(role, 0.7);
      await d.wait(0.5);
    }
    await d.click("I'm a Student");
    await d.wait(0.6);
    await d.click('Continue');
    await d.wait(0.8);
    await d.click('Your first name', { moveSeconds: 0.7 });
    await d.type('Tomi');
    await d.wait(0.4);
    await d.click('Continue');
    await d.wait(1.0);
    await d.moveTo(area(1080, 600, 10, 10), 0.6);
    await d.wait(0.6);
    await d.click('Continue');
    await d.wait(1.0);
    beat(d, 'start-codes');
    const cls = await d.find(/7KQ2MD/);
    await focus(d, 'codes', area(cls.x - 10, cls.y - 70, cls.w + 20, 250), 0);
    await d.click(/7KQ2MD/, { moveSeconds: 0.8 });
    await d.type('K7Q42M', { cps: 8 });
    await d.wait(0.6);
    await d.click(/FAM-XXXXX/, { moveSeconds: 0.7 });
    await d.type('FAM-8K2QD', { cps: 9 });
    await d.wait(1.6);
    await d.click('Continue');
    await d.wait(1.2);
    await focus(d, 'how', area(770, 120, 600, 560), 0);
    await d.moveTo('Enter Kidversity', 1.0);
    await d.wait(2.0);
  },

  async onboarding_teacher(d) {
    beat(d, 'start-role');
    await focus(d, 'roles', area(770, 340, 600, 360), 0);
    await d.wait(0.6);
    await d.click("I'm a Teacher", { moveSeconds: 1.0 });
    await d.wait(0.5);
    await d.click('Continue');
    await d.wait(0.8);
    await d.click(/Mrs Adeyemi/, { moveSeconds: 0.7 });
    await d.type('Mrs Adeyemi');
    await d.click('Continue');
    await d.wait(0.9);
    await d.click('🦉', { moveSeconds: 0.7 });
    await d.wait(0.4);
    await d.click('Continue');
    await d.wait(1.0);
    const staff = await d.find(/ABCD-2345/);
    await focus(d, 'class', area(staff.x - 10, staff.y - 160, staff.w + 20, 260), 0);
    await d.click(/ABCD-2345/, { moveSeconds: 0.8 });
    await d.type('KQ7M-4TZP', { cps: 9 });
    await d.wait(0.4);
    await d.click('Class name', { moveSeconds: 0.7 });
    await d.key('Control+A');
    await d.type('JSS 2A', { cps: 8 });
    await d.wait(1.4);
    await d.click('Continue');
    await d.wait(1.2);
    await focus(d, 'how', area(770, 120, 600, 560), 0);
    await d.moveTo('Enter Kidversity', 1.0);
    await d.wait(2.0);
  },

  async onboarding_parent(d) {
    beat(d, 'start-role');
    await focus(d, 'roles', area(770, 340, 600, 360), 0);
    await d.wait(0.6);
    await d.click("I'm a Parent", { moveSeconds: 1.0 });
    await d.wait(0.5);
    await d.click('Continue');
    await d.wait(0.8);
    await d.click('Your name', { moveSeconds: 0.7 });
    await d.type('Ngozi Okafor');
    await d.click('Continue');
    await d.wait(0.9);
    await d.click('🌻', { moveSeconds: 0.7 });
    await d.wait(0.4);
    await d.click('Continue');
    await d.wait(1.2);
    await focus(d, 'family', area(770, 300, 600, 300), 0);
    await d.moveTo(area(1000, 470, 10, 10), 1.0);
    await d.wait(3.0);
    await d.click('Continue');
    await d.wait(1.2);
    await d.moveTo('Enter Kidversity', 1.0);
    await d.wait(2.0);
  },

  // --- Student ---------------------------------------------------------------------
  async student_home(d) {
    beat(d, 'student-home');
    await focus(d, 'next', area(276, 94, 702, 253), 0);
    await d.wait(1.6);
    await focus(d, 'stats', area(999, 94, 413, 253), 0);
    await d.moveTo(area(1100, 220, 200, 40), 1.1);
    await d.wait(2.2);
    beat(d, 'student-today');
    await d.moveTo(area(800, 600, 10, 10), 0.6);
    await d.scrollTo('Start', { y: 300, seconds: 1.4 });
    const start = await d.find('Start');
    await focus(d, 'today', area(276, start.y - 110, 1136, 260), 0);
    await d.moveTo(start, 1.0);
    await d.wait(3);
  },

  async student_lesson(d) {
    beat(d, 'student-lesson');
    await d.scrollTo(/Hello!/, { y: 420, seconds: 1.2 });
    await d.wait(0.4);
    await d.click(/Hello!/);
    await d.wait(1.4);
    await focus(d, 'word', area(560, 380, 320, 240), 0);
    await d.click('Listen', { moveSeconds: 0.8 });
    await d.wait(1.4);
    const forward = /^(Next|Next word|Continue|Start today.s words)$/;
    await d.click(forward, { moveSeconds: 0.7 });
    await d.wait(1.6);
    await d.click(forward, { moveSeconds: 0.5 });
    await d.wait(1.8);
    await d.click('Listen', { moveSeconds: 0.6 });
    await d.wait(1.2);
    await d.click(forward, { moveSeconds: 0.6 });
    await d.wait(2.5);
  },

  async student_labs(d) {
    beat(d, 'student-practice');
    await focus(d, 'practice', area(304, 180, 1080, 190), 0);
    await d.wait(1.4);
    await d.click('Labs');
    await d.wait(1.6);
    await focus(d, 'benches', area(304, 280, 1080, 600), 0);
    await d.moveTo('Traveling wave', 0.9);
    await d.wait(0.5);
    await d.click('Simple pendulum');
    await d.wait(4);
  },

  async student_maths(d) {
    beat(d, 'student-maths');
    await d.click('Mental maths');
    await d.wait(1.6);
    await focus(d, 'levels', area(304, 240, 1080, 360), 0);
    await d.wait(1.0);
    await d.click('Times 2–5');
    await d.wait(1.2);
    for (let q = 0; q < 3; q++) {
      const prompt = (await d.findAll(/×.*=\s*\?/))[0];
      const m = prompt?.label.match(/(\d+)\s*×\s*(\d+)/);
      if (!m) break;
      await focus(d, `sum${q}`, area(870, 130, 700, 460), 0);
      await d.wait(0.5);
      await d.click(new RegExp(`^${Number(m[1]) * Number(m[2])}$`), { moveSeconds: 0.7 });
      await d.wait(1.1);
    }
    await d.wait(1.5);
  },

  async rope_hub(d) {
    beat(d, 'student-play');
    await focus(d, 'banner', area(268, 76, 1152, 274), 0);
    await d.wait(1.2);
    await d.moveTo('Quick match', 1.0);
    await d.wait(1.2);
    await focus(d, 'ladder', area(268, 364, 1152, 196), 0);
    await d.moveTo(area(300, 455, 300, 28), 1.0);
    await d.wait(2.4);
  },

  async rope_arena(d) {
    beat(d, 'student-rope');
    await d.wait(12);
  },

  async student_me(d) {
    beat(d, 'student-me');
    await focus(d, 'card', area(304, 187, 493, 243), 0);
    await d.wait(1.8);
    await d.moveTo(area(900, 600, 10, 10), 0.5);
    await d.scrollTo('Link', { y: 520, seconds: 1.2 });
    const link = await d.find('Link');
    await focus(d, 'family', area(304, link.y - 70, 1080, 120), 0);
    await d.moveTo(area(700, link.y, 10, 10), 0.9);
    await d.wait(1.6);
    await d.scroll(460, 1.4);
    await d.wait(2.4);
  },

  async student_goals(d) {
    beat(d, 'student-goals');
    await d.scrollTo('My school goals', { y: 360, seconds: 1.4 });
    await focus(d, 'goalscard', await d.find('My school goals'));
    await d.click('My school goals');
    await d.wait(1.4);
    await d.scroll(330, 1.4);
    await focus(d, 'subjects', area(276, 140, 1136, 540), 0);
    await d.wait(3.2);
  },

  // --- Teacher ---------------------------------------------------------------------
  async teacher_home(d) {
    beat(d, 'teacher-home');
    await focus(d, 'summary', area(276, 94, 1136, 205), 0);
    await d.wait(1.6);
    await focus(d, 'code', await d.find('Copy join code'), 30);
    await d.moveTo(area(1280, 355, 10, 10), 1.0);
    await d.wait(1.2);
    await focus(d, 'tiles', area(276, 411, 1136, 131), 0);
    await d.moveTo('Needs attention', 0.9);
    await d.wait(1.2);
    await d.scroll(300, 1.2);
    const caleb = (await d.findAll('Report'))[0];
    await focus(d, 'attention', area(276, (caleb?.y ?? 360) - 90, 630, 270), 0);
    await d.moveTo('Report', 0.9);
    await d.wait(2.4);
  },

  async teacher_progress(d) {
    beat(d, 'teacher-progress');
    await focus(d, 'pulse', area(268, 160, 1152, 174), 0);
    await d.wait(2.0);
    await d.scroll(240, 1.2);
    await focus(d, 'attention', area(268, 120, 1152, 310), 0);
    await d.wait(1.8);
    await d.scroll(260, 1.2);
    await focus(d, 'hotspots', area(268, 220, 1152, 260), 0);
    await d.wait(2.6);
  },

  async teacher_assign(d) {
    beat(d, 'teacher-assign');
    await focus(d, 'list', area(304, 160, 1080, 210), 0);
    await d.wait(1.0);
    await d.click('New assignment');
    await d.wait(0.9);
    await focus(d, 'dialog', area(435, 255, 570, 390), 0);
    await d.click('Maths', { moveSeconds: 0.8 });
    await d.wait(0.9);
    await focus(d, 'title', await d.find(/Title students see|Maths level 1/), 6);
    await d.moveTo(/Title students see|Maths level 1/, 0.8);
    await d.wait(1.0);
    await d.moveTo(/Set due date/, 0.8);
    await d.wait(0.8);
    await d.moveTo('Set assignment', 0.8);
    await d.wait(2.4);
  },

  async teacher_live(d) {
    beat(d, 'teacher-live');
    await focus(d, 'ready', area(268, 460, 1152, 280), 0);
    await d.moveTo('Mandarin Quick Check', 1.0);
    await d.wait(1.0);
    await d.click('Write your own quiz');
    await d.wait(1.2);
    await d.click('Quiz title', { moveSeconds: 0.8 });
    await d.type('Fractions check');
    await d.wait(0.3);
    await d.scrollTo('Prompt', { y: 330, seconds: 1.0 });
    await d.click('Prompt', { moveSeconds: 0.6 });
    await d.type('What is 1/2 + 1/4?', { cps: 16 });
    await focus(d, 'question', area(268, 260, 1152, 380), 0);
    const choices = await d.findAll('Choice');
    const answers = ['3/4', '2/6', '1/8'];
    for (let i = 0; i < Math.min(3, choices.length); i++) {
      await d.click(choices[i], { moveSeconds: 0.5 });
      await d.type(answers[i], { cps: 12 });
    }
    await d.wait(2.0);
  },

  async teacher_results(d) {
    beat(d, 'teacher-results');
    await focus(d, 'metrics', area(276, 345, 1136, 131), 0);
    await d.wait(1.2);
    await d.scroll(330, 1.3);
    await focus(d, 'table', area(276, 160, 1136, 560), 0);
    await d.wait(1.0);
    const firstOpen = (await d.findAll('Open profile')).sort((a, b) => a.y - b.y)[0];
    await d.moveTo(area(940, (firstOpen?.y ?? 310) + 4, 110, 28), 1.0);
    await d.wait(1.6);
    beat(d, 'teacher-profile');
    const open = (await d.findAll('Open profile')).sort((a, b) => a.y - b.y)[0];
    await d.click(open);
    await d.wait(1.4);
    await d.scroll(400, 1.3);
    // The Mathematics card: the right-hand "Edit target" on the top row.
    const edits = (await d.findAll('Edit target')).sort((a, b) => a.y - b.y || a.x - b.x);
    const maths = edits.filter((e) => Math.abs(e.y - edits[0].y) < 20).sort((a, b) => b.x - a.x)[0];
    await focus(d, 'maths', area((maths?.x ?? 1300) - 620, (maths?.y ?? 180) - 30, 680, 460), 0);
    await d.moveTo(area((maths?.x ?? 1300) - 480, (maths?.y ?? 180) + 230, 10, 10), 1.1);
    await d.wait(3.2);
  },

  async teacher_support(d) {
    beat(d, 'teacher-support');
    await d.scrollTo('Add action', { y: 210, seconds: 1.4 });
    const add = await d.find('Add action');
    await focus(d, 'actions', area(276, add.y - 50, 1136, 300), 0);
    await d.wait(1.4);
    await d.click('Add action');
    await d.wait(0.9);
    await d.type(SUPPORT_ACTION, { cps: 20 });
    await d.wait(0.4);
    await d.click(/Subject \(optional\)/, { moveSeconds: 0.7 });
    await d.wait(0.6);
    await d.click('Mathematics', { moveSeconds: 0.6, last: true });
    await d.wait(0.5);
    await d.click(/Who does it/, { moveSeconds: 0.6 });
    await d.type('Parent at home', { cps: 16 });
    await d.wait(0.5);
    await focus(d, 'share', await d.find(/Share with the pupil/), 10);
    await d.moveTo(/Share with the pupil/, 0.8, { dx: 300 });
    await d.wait(1.2);
    await d.click('Save', { moveSeconds: 0.7 });
    await d.wait(1.4);
    const added = await d.find('Add action');
    await focus(d, 'saved', area(276, added.y - 50, 1136, 230), 0);
    await d.wait(2.6);
  },

  async teacher_upload(d) {
    beat(d, 'teacher-upload');
    await focus(d, 'template', area(296, 345, 1116, 140), 0);
    await d.moveTo(/Download template/, 1.0);
    await d.wait(1.2);
    await d.click(/Name \(optional\)/, { moveSeconds: 0.8 });
    await d.type('Mid-term test');
    await d.wait(0.4);
    const drop = await d.find(/Choose an Excel/);
    const [chooser] = await Promise.all([
      d.page.waitForEvent('filechooser', { timeout: 20000 }),
      d.click(drop),
    ]);
    await chooser.setFiles(UPLOAD);
    await d.wait(1.2);
    await d.scrollTo(/^Save/, { y: 640, seconds: 1.6 });
    await focus(d, 'review', area(276, 120, 1136, 620), 0);
    await d.wait(2.2);
    await d.click(/^Save/, { moveSeconds: 0.9 });
    await d.wait(1.6);
    await focus(d, 'done', area(276, 120, 1136, 400), 0);
    await d.wait(2.6);
  },

  async teacher_messages(d) {
    beat(d, 'teacher-messages');
    await d.click('New message');
    await d.wait(0.9);
    await focus(d, 'compose', area(435, 175, 570, 555), 0);
    await d.click('Subject', { moveSeconds: 0.7 });
    await d.type(ANNOUNCE_SUBJECT, { cps: 18 });
    await d.click('Message', { moveSeconds: 0.6 });
    await d.type(ANNOUNCE_BODY, { cps: 40 });
    await d.wait(0.4);
    await d.click(/Ask parents to acknowledge/, { moveSeconds: 0.7, dx: 250 });
    await d.wait(0.8);
    await d.click('Send', { moveSeconds: 0.7 });
    await d.wait(1.6);
    beat(d, 'teacher-receipts');
    await d.scrollTo(/Science trip on Friday/, { y: 360, seconds: 1.2 });
    await d.click(/Science trip on Friday/);
    await d.wait(1.4);
    await d.scrollTo(/^Not viewed/, { y: 300, seconds: 1.4 });
    await focus(d, 'receipts', area(394, 150, 900, 560), 0);
    await d.wait(1.2);
    await d.click(/^Not acknowledged/, { moveSeconds: 0.8 });
    await d.wait(2.4);
  },

  // --- Parent ----------------------------------------------------------------------
  async parent_family(d) {
    beat(d, 'parent-family');
    await focus(d, 'hero', area(276, 94, 1136, 260), 0);
    await d.wait(1.4);
    await d.click('Kemi Okafor', { moveSeconds: 1.0 });
    await d.wait(1.4);
    await d.click('Tomi Okafor', { moveSeconds: 0.8 });
    await d.wait(1.0);
    await focus(d, 'glance', area(276, 450, 1136, 200), 0);
    await d.wait(1.4);
    await d.scroll(380, 1.3);
    await focus(d, 'where', area(276, 270, 1136, 260), 0);
    await d.wait(2.4);
  },

  async parent_goals(d) {
    beat(d, 'parent-goals');
    await d.scrollTo(/Goals and school results/, { y: 420, seconds: 1.4 });
    await focus(d, 'card', await d.find(/Goals and school results/));
    await d.click(/Goals and school results/);
    await d.wait(1.4);
    await d.scroll(360, 1.3);
    await focus(d, 'subjects', area(276, 120, 1136, 520), 0);
    await d.wait(1.6);
    await d.scrollTo(/Completed and cancelled|Support/, { y: 300, seconds: 1.6 });
    await d.wait(2.2);
  },

  async parent_messages(d) {
    beat(d, 'parent-messages');
    await focus(d, 'inboxcard', await d.find(/Messages from school/), 10);
    await d.click(/Messages from school/);
    await d.wait(1.2);
    await d.click(/Science trip on Friday/);
    await d.wait(1.2);
    await d.scrollTo('Acknowledge', { y: 520, seconds: 1.2 });
    await focus(d, 'ack', await d.find('Acknowledge'), 24);
    await d.click('Acknowledge', { moveSeconds: 0.9 });
    await d.wait(1.8);
    beat(d, 'parent-reply');
    await d.scrollTo('Write a reply', { y: 600, seconds: 1.0 });
    await d.click('Write a reply', { moveSeconds: 0.7 });
    await d.type(PARENT_REPLY, { cps: 22 });
    await d.click('Send', { moveSeconds: 0.7 });
    await d.wait(1.4);
    await focus(d, 'thread', area(394, 380, 900, 420), 0);
    await d.wait(2.4);
  },
};

const views = {
  landing: '/', onboarding: '/onboarding',
  onboarding_teacher: '/onboarding', onboarding_parent: '/onboarding',
  student_home: '/student/path', student_lesson: '/student/mandarin',
  student_labs: '/student/practice', student_maths: '/student/practice',
  rope_hub: '/student/play', rope_arena: '/demo/rope',
  student_me: '/student/profile', student_goals: '/student/path',
  teacher_home: '/teacher/home', teacher_progress: '/teacher/progress',
  teacher_assign: '/teacher/assign', teacher_live: '/teacher/live',
  teacher_results: '/teacher/results', teacher_support: '/teacher/pupil/tomi',
  teacher_upload: '/teacher/results/upload', teacher_messages: '/teacher/messages',
  parent_family: '/parent/family', parent_goals: '/parent/family',
  parent_messages: '/parent/family',
};

const pick = process.argv.slice(2);
const todo = pick.length ? pick : Object.keys(scenes);
await mkdir(CLIPS, { recursive: true });
await mkdir(STILLS, { recursive: true });
const port = 4620;
const server = await serve(port);
const browser = await launch();
try {
  for (const name of todo) {
    const t0 = Date.now();
    const frameDir = join(FRAMES, name);
    const events = [];
    const d = await Director.open(browser, views[name], {
      port, stepped: !PREVIEW, frameDir: PREVIEW ? null : frameDir, log: events,
    });
    // In preview, save a still at every beat/focus mark.
    if (PREVIEW) {
      const mark = d.mark.bind(d);
      let n = 0;
      d.mark = (label, extra) => { mark(label, extra); d.shot(join(STILLS, `${name}_${n++}_${label.replace(/[^a-z0-9]+/gi, '-')}.png`)); };
    }
    try {
      await d.wait(0.5);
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
      const cursor = events.filter((e) => e.type === 'cursor').map((e) => [e.x, e.y]);
      await writeFile(join(CLIPS, `${name}.json`), JSON.stringify({
        fps: FPS, frames: d.frame, viewport: VIEWPORT, scale: SCALE, cursor,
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
