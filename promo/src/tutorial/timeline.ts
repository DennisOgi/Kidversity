// Turns a video's script into a timeline: when each chapter card and beat
// starts, how long it lasts, which stretch of which recording it plays, and
// when its narration starts. Shared by the Remotion composition and by
// tools/tutorial-sync.mjs (which writes the captions from the same timings).
import type { Beat, Chapter, Video } from './script.ts';

export const FPS = 30;
export const CARD = 78; // chapter card, frames
const LEAD = 0.35; // seconds of picture before the voice starts
const TAIL = 0.6; // seconds after it ends
const MAX_RATE = 1.5; // fastest a recording may be sped up to fit its line

export type ClipIndex = Record<
  string,
  { frames: number; marks: { f: number; name: string }[] }
>;
export type VoiceManifest = Record<string, Record<string, number>>;

export type CardItem = { kind: 'card'; chapter: Chapter; n: number; start: number; dur: number };
export type BeatItem = {
  kind: 'beat';
  beat: Beat;
  chapter: Chapter;
  n: number;
  start: number;
  dur: number;
  voiceStart: number; // frame, absolute
  voiceSeconds: number;
  estimated: boolean; // no audio file yet: length estimated from the words
  clip?: { name: string; from: number; until: number; rate: number };
};
export type Item = CardItem | BeatItem;

/** Rough spoken length, for lines not recorded yet (~2.6 words a second). */
export const estimateSeconds = (text: string) => text.split(/\s+/).length / 2.6 + 0.3;

export function buildTimeline(video: Video, clips: ClipIndex, voice: VoiceManifest) {
  const items: Item[] = [];
  let t = 0;
  video.chapters.forEach((chapter, ci) => {
    const n = ci + 1;
    if (ci > 0) {
      items.push({ kind: 'card', chapter, n, start: t, dur: CARD });
      t += CARD;
    }
    for (const beat of chapter.beats) {
      const recorded = voice[video.id]?.[beat.id];
      const voiceSeconds = recorded ?? estimateSeconds(beat.text);
      let need = Math.round((voiceSeconds + LEAD + TAIL) * FPS);
      let clip: BeatItem['clip'];
      if (beat.visual.kind === 'clip') {
        const v = beat.visual;
        const data = clips[v.clip];
        if (data) {
          const beats = data.marks.filter((m) => m.name.startsWith('beat:')).sort((a, b) => a.f - b.f);
          const i = beats.findIndex((m) => m.name === `beat:${v.mark}`);
          const from = i >= 0 ? beats[i].f : 0;
          const until = i >= 0 && beats[i + 1] ? beats[i + 1].f : data.frames;
          const seg = until - from;
          const rate = Math.min(MAX_RATE, Math.max(1, seg / need));
          need = Math.max(need, Math.ceil(seg / rate));
          clip = { name: v.clip, from, until, rate };
        }
      }
      const last = ci === video.chapters.length - 1 && beat === chapter.beats[chapter.beats.length - 1];
      const dur = need + (last ? 2 * FPS : 0);
      items.push({
        kind: 'beat', beat, chapter, n, start: t, dur,
        voiceStart: t + Math.round(LEAD * FPS), voiceSeconds, estimated: recorded == null, clip,
      });
      t += dur;
    }
  });
  return { items, total: t };
}

/** Caption cues: each beat's line split into short readable pieces. */
export function captions(items: Item[]) {
  const cues: { start: number; end: number; text: string }[] = [];
  for (const it of items) {
    if (it.kind !== 'beat') continue;
    const pieces = splitLine(it.beat.text.replace(/kidversity dot app/gi, 'kidversity.app'));
    const total = pieces.reduce((n, p) => n + p.length, 0);
    let s = it.voiceStart / FPS;
    for (const p of pieces) {
      const d = (p.length / total) * it.voiceSeconds;
      cues.push({ start: s, end: s + d, text: p });
      s += d;
    }
  }
  return cues;
}

function splitLine(text: string, max = 84): string[] {
  const sentences = text.match(/[^.!?]+[.!?]+["']?|[^.!?]+$/g)?.map((s) => s.trim()) ?? [text];
  const out: string[] = [];
  for (const s of sentences) {
    if (s.length <= max) { out.push(s); continue; }
    // Break long sentences at a comma or colon near the middle, else at a space.
    let rest = s;
    while (rest.length > max) {
      const window = rest.slice(0, max);
      const cut = Math.max(window.lastIndexOf(', '), window.lastIndexOf(': '));
      const at = cut > max * 0.35 ? cut + 1 : window.lastIndexOf(' ');
      out.push(rest.slice(0, at).trim());
      rest = rest.slice(at).trim();
    }
    if (rest) out.push(rest);
  }
  return out;
}

export function toSrt(cues: { start: number; end: number; text: string }[]) {
  const ts = (s: number) => {
    const ms = Math.round(s * 1000);
    const h = Math.floor(ms / 3600000);
    const m = Math.floor((ms % 3600000) / 60000);
    const sec = Math.floor((ms % 60000) / 1000);
    const r = ms % 1000;
    return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}:${String(sec).padStart(2, '0')},${String(r).padStart(3, '0')}`;
  };
  // Wrap each cue onto at most two lines of ~42 characters.
  const wrap = (t: string) => {
    if (t.length <= 44) return t;
    const mid = t.length / 2;
    let best = -1;
    for (let i = 0; i < t.length; i++) if (t[i] === ' ' && (best < 0 || Math.abs(i - mid) < Math.abs(best - mid))) best = i;
    return best < 0 ? t : `${t.slice(0, best)}\n${t.slice(best + 1)}`;
  };
  return cues.map((c, i) => `${i + 1}\n${ts(c.start)} --> ${ts(c.end)}\n${wrap(c.text)}\n`).join('\n');
}
