// Writes the tutorial's music bed and two soft sound effects as WAV files.
// Everything is synthesised here, so there is nothing to license.
import { writeFileSync, mkdirSync } from 'node:fs';
import { join } from 'node:path';

const OUT = join(import.meta.dirname, '..', 'public', 'tutorial');
const RATE = 44100;

function wav(path, left, right = left) {
  const n = left.length;
  const buf = Buffer.alloc(44 + n * 4);
  buf.write('RIFF', 0); buf.writeUInt32LE(36 + n * 4, 4); buf.write('WAVE', 8);
  buf.write('fmt ', 12); buf.writeUInt32LE(16, 16); buf.writeUInt16LE(1, 20); buf.writeUInt16LE(2, 22);
  buf.writeUInt32LE(RATE, 24); buf.writeUInt32LE(RATE * 4, 28); buf.writeUInt16LE(4, 32); buf.writeUInt16LE(16, 34);
  buf.write('data', 36); buf.writeUInt32LE(n * 4, 40);
  for (let i = 0; i < n; i++) {
    buf.writeInt16LE(Math.max(-32767, Math.min(32767, Math.round(left[i] * 32767))), 44 + i * 4);
    buf.writeInt16LE(Math.max(-32767, Math.min(32767, Math.round(right[i] * 32767))), 46 + i * 4);
  }
  writeFileSync(path, buf);
}

const midi = (m) => 440 * 2 ** ((m - 69) / 12);

// --- Music: warm pads and a gentle plucked arpeggio, 84 bpm, 4-chord loop ----
{
  const bpm = 84;
  const beat = 60 / bpm;
  const bar = beat * 4;
  // I – vi – IV – V in D major, voiced softly.
  const chords = [
    [50, 57, 62, 66, 69],
    [47, 54, 59, 62, 66],
    [43, 50, 55, 59, 62],
    [45, 52, 57, 61, 64],
  ];
  const loopBars = 8;
  const seconds = bar * loopBars;
  const n = Math.round(seconds * RATE);
  const L = new Float32Array(n);
  const R = new Float32Array(n);
  // Pads: detuned sines with slow swell per bar.
  for (let b = 0; b < loopBars; b++) {
    const chord = chords[b % 4];
    const s0 = Math.round(b * bar * RATE);
    const len = Math.round(bar * RATE * 1.15);
    for (const [k, note] of chord.entries()) {
      const f = midi(note);
      const pan = 0.5 + (k - 2) * 0.12;
      for (let i = 0; i < len && s0 + i < n; i++) {
        const t = i / RATE;
        const env = Math.min(1, t / 1.2) * Math.min(1, (len / RATE - t) / 1.0);
        const v = (Math.sin(2 * Math.PI * f * t) + 0.6 * Math.sin(2 * Math.PI * f * 1.003 * t) + 0.25 * Math.sin(2 * Math.PI * f * 2 * t)) * env * 0.028;
        L[s0 + i] += v * (1 - pan) * 2;
        R[s0 + i] += v * pan * 2;
      }
    }
    // Plucks: eighth-note arpeggio up the chord, softly.
    const arp = [chord[2] + 12, chord[3] + 12, chord[4] + 12, chord[3] + 12];
    for (let e = 0; e < 8; e++) {
      const note = arp[e % 4];
      const f = midi(note);
      const st = Math.round((b * bar + e * beat / 2) * RATE);
      const len = Math.round(1.2 * RATE);
      const pan = e % 2 ? 0.62 : 0.38;
      for (let i = 0; i < len && st + i < n; i++) {
        const t = i / RATE;
        const env = Math.exp(-t * 4.2) * Math.min(1, t / 0.004);
        const v = (Math.sin(2 * Math.PI * f * t) + 0.3 * Math.sin(2 * Math.PI * f * 3 * t) * Math.exp(-t * 9)) * env * 0.05;
        L[st + i] += v * (1 - pan) * 2;
        R[st + i] += v * pan * 2;
      }
    }
    // Soft low pulse on beats 1 and 3.
    for (const bt of [0, 2]) {
      const f = midi(chord[0] - 12);
      const st = Math.round((b * bar + bt * beat) * RATE);
      for (let i = 0; i < RATE && st + i < n; i++) {
        const t = i / RATE;
        const v = Math.sin(2 * Math.PI * f * t) * Math.exp(-t * 3) * 0.06;
        L[st + i] += v; R[st + i] += v;
      }
    }
  }
  // Simple stereo echo for space.
  const d = Math.round(beat * 0.75 * RATE);
  for (let i = d; i < n; i++) { L[i] += R[i - d] * 0.22; R[i] += L[i - d] * 0.22; }
  // Make the loop seamless: crossfade the tail into the head.
  const x = Math.round(1.0 * RATE);
  for (let i = 0; i < x; i++) { const a = i / x; L[i] = L[i] * a + L[n - x + i] * (1 - a); R[i] = R[i] * a + R[n - x + i] * (1 - a); }
  let peak = 0;
  for (let i = 0; i < n; i++) peak = Math.max(peak, Math.abs(L[i]), Math.abs(R[i]));
  for (let i = 0; i < n; i++) { L[i] *= 0.7 / peak; R[i] *= 0.7 / peak; }
  mkdirSync(join(OUT, 'music'), { recursive: true });
  wav(join(OUT, 'music', 'bed.wav'), L.slice(0, n - x), R.slice(0, n - x));
}

// --- Swish: filtered noise sweep -------------------------------------------------
{
  const n = Math.round(0.9 * RATE);
  const L = new Float32Array(n);
  let lp = 0;
  for (let i = 0; i < n; i++) {
    const t = i / n;
    const cutoff = 0.02 + 0.25 * Math.sin(Math.PI * t);
    lp += cutoff * ((Math.random() * 2 - 1) - lp);
    L[i] = lp * Math.sin(Math.PI * t) ** 2 * 0.9;
  }
  mkdirSync(join(OUT, 'sfx'), { recursive: true });
  wav(join(OUT, 'sfx', 'swish.wav'), L);
}

// --- Click: short soft tick ---------------------------------------------------------
{
  const n = Math.round(0.08 * RATE);
  const L = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    L[i] = (Math.sin(2 * Math.PI * 2100 * t) * 0.5 + Math.sin(2 * Math.PI * 900 * t) * 0.5) * Math.exp(-t * 90) * 0.6;
  }
  wav(join(OUT, 'sfx', 'click.wav'), L);
}
console.log('Music and sound effects written.');
