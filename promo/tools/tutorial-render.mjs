// Renders the four tutorial videos to out/tutorial/*.mp4 (1080p, H.264, AAC).
//   npm run tutorial:render            # all four
//   npm run tutorial:render -- main    # one: main | student | teacher | parent
import { execFileSync } from 'node:child_process';
import { join } from 'node:path';
import { cpus } from 'node:os';

const ROOT = join(import.meta.dirname, '..');
const all = {
  main: ['TutorialMain', 'kidversity-tutorial'],
  student: ['TutorialStudent', 'kidversity-for-students'],
  teacher: ['TutorialTeacher', 'kidversity-for-teachers'],
  parent: ['TutorialParent', 'kidversity-for-parents'],
  ace: ['TutorialAce', 'ace-getting-started'],
  aceTeacher: ['TutorialAceTeacher', 'ace-for-teachers'],
  aceStudent: ['TutorialAceStudent', 'ace-for-students'],
};
const pick = process.argv.slice(2);
execFileSync(process.execPath, [join(ROOT, 'tools', 'tutorial-sync.mjs')], { stdio: 'inherit', cwd: ROOT });
for (const key of pick.length ? pick : Object.keys(all)) {
  const [id, file] = all[key];
  console.log(`\nRendering ${file}.mp4`);
  execFileSync(
    process.platform === 'win32' ? 'npx.cmd' : 'npx',
    ['remotion', 'render', 'src/index.ts', id, `out/tutorial/${file}.mp4`,
      '--codec', 'h264', '--crf', '18', '--audio-codec', 'aac', '--audio-bitrate', '192k',
      '--concurrency', process.env.CONCURRENCY ?? '2', '--offthreadvideo-cache-size-in-bytes', String(512 * 1024 * 1024), '--timeout', '120000', '--log', 'warn'],
    { stdio: 'inherit', cwd: ROOT, shell: process.platform === 'win32' },
  );
}
