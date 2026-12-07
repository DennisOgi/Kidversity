// Keeps everything around the narration in step:
//   1. public/tutorial/clips/index.json   (all recordings' marks and cursor paths)
//   2. public/tutorial/voice/manifest.json (length of every narration file)
//   3. public/tutorial/voice/lines.json   (every line, for the placeholder voice)
//   4. out/tutorial/<video>.srt           (captions, timed to the audio)
//   5. ../docs/tutorial/RECORDING.md      (your recording script)
// Run it after recording the screens, after changing the script, and after
// dropping in new voice recordings.
import { readdirSync, readFileSync, writeFileSync, existsSync, mkdirSync, openSync, readSync, closeSync } from 'node:fs';
import { join } from 'node:path';
import { videos } from '../src/tutorial/script.ts';
import { buildTimeline, captions, toSrt, FPS } from '../src/tutorial/timeline.ts';

const ROOT = join(import.meta.dirname, '..');
const CLIPS = join(ROOT, 'public', 'tutorial', 'clips');
const VOICE = join(ROOT, 'public', 'tutorial', 'voice');
const OUT = join(ROOT, 'out', 'tutorial');
const DOCS = join(ROOT, '..', 'docs', 'tutorial');
mkdirSync(OUT, { recursive: true });
mkdirSync(VOICE, { recursive: true });

// 1. Recordings
const clips = {};
for (const f of readdirSync(CLIPS).filter((f) => f.endsWith('.json') && f !== 'index.json')) {
  const d = JSON.parse(readFileSync(join(CLIPS, f), 'utf8'));
  clips[f.replace(/\.json$/, '')] = { frames: d.frames, cursor: d.cursor, clicks: d.clicks, marks: d.marks };
}
writeFileSync(join(CLIPS, 'index.json'), JSON.stringify(clips));

// 2. Narration lengths, read from each WAV header
function wavSeconds(path) {
  const fd = openSync(path, 'r');
  const head = Buffer.alloc(4096);
  readSync(fd, head, 0, 4096, 0);
  closeSync(fd);
  let p = 12, byteRate = 0, dataSize = 0;
  while (p < head.length - 8) {
    const id = head.toString('ascii', p, p + 4);
    const size = head.readUInt32LE(p + 4);
    if (id === 'fmt ') byteRate = head.readUInt32LE(p + 16);
    if (id === 'data') { dataSize = size; break; }
    p += 8 + size + (size % 2);
  }
  return byteRate ? dataSize / byteRate : 0;
}
const manifest = {};
const lines = [];
let placeholder = {};
try { placeholder = JSON.parse(readFileSync(join(VOICE, 'placeholder.json'), 'utf8')); } catch {}
for (const v of videos) {
  manifest[v.id] = {};
  for (const ch of v.chapters) for (const b of ch.beats) {
    lines.push({ video: v.id, beat: b.id, text: b.text });
    const wav = join(VOICE, v.id, `${b.id}.wav`);
    if (existsSync(wav)) manifest[v.id][b.id] = Math.round(wavSeconds(wav) * 1000) / 1000;
  }
}
writeFileSync(join(VOICE, 'manifest.json'), JSON.stringify(manifest, null, 1));
writeFileSync(join(VOICE, 'lines.json'), JSON.stringify(lines, null, 1));

// 3. Captions and the recording script
const names = { main: 'kidversity-tutorial', student: 'kidversity-for-students', teacher: 'kidversity-for-teachers', parent: 'kidversity-for-parents', ace: 'ace-getting-started', aceTeacher: 'ace-for-teachers', aceStudent: 'ace-for-students' };
const fmt = (s) => `${Math.floor(s / 60)}:${String(Math.round(s % 60)).padStart(2, '0')}`;
let md = `# Recording script for the tutorial videos

Record each line as its own file and save it with the name shown, in
\`promo/public/tutorial/voice/<video>/\` (WAV, 44.1 or 48 kHz, mono or
stereo). Lines that appear in more than one video can be the same recording:
copy the file into each folder. Then run:

\`\`\`
cd promo
npm run tutorial:sync
npm run tutorial:render
\`\`\`

The videos re-time themselves to your recordings: pictures, captions and
music all follow the length of each line. Speak at a relaxed pace; the
"target" is the length of the placeholder voice, not a limit.

Tips: record in a quiet, soft-furnished room, 15–20 cm from the microphone,
and leave half a second of silence at the start and end of each file. Say
"kidversity dot app" for the address.

`;
for (const v of videos) {
  const { items, total } = buildTimeline(v, clips, manifest);
  writeFileSync(join(OUT, `${names[v.id]}.srt`), toSrt(captions(items)));
  md += `## ${v.title} (${fmt(total / FPS)}) · folder \`voice/${v.id}/\`\n\n| File | Line | Now |\n|---|---|---|\n`;
  for (const it of items) {
    if (it.kind !== 'beat') continue;
    const now = it.estimated ? 'not recorded' : placeholder[`${v.id}/${it.beat.id}`] ? `placeholder ${it.voiceSeconds.toFixed(1)} s` : `recorded ${it.voiceSeconds.toFixed(1)} s`;
    md += `| \`${it.beat.id}.wav\` | ${it.beat.text.replace(/\|/g, '\|')} | ${now} |\n`;
  }
  md += '\n';
  console.log(`${v.title}: ${fmt(total / FPS)}`);
}
mkdirSync(DOCS, { recursive: true });
writeFileSync(join(DOCS, 'RECORDING.md'), md);
