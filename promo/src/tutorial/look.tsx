// Visual building blocks for the tutorial videos.
import React from 'react';
import {
  AbsoluteFill,
  Easing,
  Freeze,
  Img,
  OffthreadVideo,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from 'remotion';
import { body, heading } from '../parts';
import { skipFocus, type Role } from './script.ts';

/** Where the current beat sits in the whole video, so motion stays continuous across cuts. */
export const BeatContext = React.createContext({ offset: 0, continued: false });
const useClock = () => {
  const f = useCurrentFrame();
  const { offset, continued } = React.useContext(BeatContext);
  return { f, abs: f + offset, continued };
};

export const W = 1920;
export const H = 1080;
export const PAGE = { w: 1440, h: 900 }; // recorded page, CSS px
export const FRAME = { x: 240, y: 112, bar: 42 }; // browser window; content starts at y
export const ease = Easing.bezier(0.45, 0, 0.2, 1);

export const palette = {
  indigoDeep: '#1E1675',
  indigo: '#3D2FD1',
  violet: '#6E44E6',
  ink: '#1D1E36',
  inkSoft: '#5B5D78',
  sun: '#FFC845',
  coral: '#F2604F',
  mint: '#1FA675',
  sky: '#2F8FEA',
  paper: '#F7F6FF',
};

/** Each role keeps its colour from the app. */
export const roleTheme: Record<Role, { a: string; b: string; accent: string; label: string }> = {
  all: { a: '#2A1F9E', b: '#6E44E6', accent: palette.sun, label: 'Kidversity' },
  ace: { a: '#07152A', b: '#16325C', accent: '#F2A900', label: 'ACE' },
  aceStaff: { a: '#0B1F3A', b: '#1D4FA8', accent: '#F2A900', label: 'ACE' },
  student: { a: '#2E22B8', b: '#7A4FF0', accent: palette.sun, label: 'Students' },
  teacher: { a: '#0B5E45', b: '#169A6C', accent: palette.sun, label: 'Teachers' },
  parent: { a: '#A8322A', b: '#E2614C', accent: palette.sun, label: 'Parents' },
};

// --- Stage -----------------------------------------------------------------------

/** Soft gradient stage with slow drifting shapes. */
export const Stage: React.FC<{ role: Role; children?: React.ReactNode; light?: boolean }> = ({ role, children, light }) => {
  const { abs: f } = useClock();
  const t = roleTheme[role];
  const isAce = role === 'ace' || role === 'aceStaff';
  const drift = (speed: number, amp: number, phase = 0) => Math.sin(f / speed + phase) * amp;
  return (
    <AbsoluteFill
      style={{
        background: light
          ? `radial-gradient(120% 90% at 20% 0%, #FFFFFF 0%, ${palette.paper} 55%, #ECE9FF 100%)`
          : `linear-gradient(135deg, ${t.a} 0%, ${t.b} 100%)`,
        overflow: 'hidden',
      }}
    >
      <div style={{ position: 'absolute', width: 620, height: 620, borderRadius: '50%', right: -200 + drift(90, 18), top: -260 + drift(110, 14, 1), background: light ? '#FFE7A3' : palette.sun, opacity: light ? 0.55 : 0.92 }} />
      <div style={{ position: 'absolute', width: 420, height: 420, borderRadius: '50%', left: -170 + drift(120, 16, 2), bottom: -220 + drift(95, 12), background: light ? '#FFD3CC' : isAce ? '#2F6FED' : palette.coral, opacity: light ? 0.5 : 0.55 }} />
      <div style={{ position: 'absolute', width: 120, height: 120, borderRadius: 28, right: 150 + drift(70, 10, 3), bottom: 120 + drift(80, 14), background: light ? '#BFEBD9' : isAce ? '#0E9F8A' : palette.mint, opacity: 0.85, transform: `rotate(${20 + drift(140, 8)}deg)` }} />
      <div style={{ position: 'absolute', width: 22, height: 22, borderRadius: '50%', left: 180 + drift(60, 8), top: 140 + drift(75, 10), background: '#7CC4FF', opacity: 0.9 }} />
      {children}
    </AbsoluteFill>
  );
};

// --- Browser window -----------------------------------------------------------

export const BrowserWindow: React.FC<{ url: string; children: React.ReactNode; enter?: number }> = ({ url, children, enter = 1 }) => (
  <div
    style={{
      position: 'absolute',
      left: FRAME.x,
      top: FRAME.y - FRAME.bar,
      width: PAGE.w,
      height: PAGE.h + FRAME.bar,
      borderRadius: 18,
      overflow: 'hidden',
      background: '#fff',
      boxShadow: '0 40px 90px rgba(12, 8, 60, 0.35), 0 8px 24px rgba(12, 8, 60, 0.18)',
      transform: `translateY(${(1 - enter) * 40}px) scale(${0.97 + 0.03 * enter})`,
      opacity: enter,
    }}
  >
    <div style={{ height: FRAME.bar, background: '#F1F0F7', display: 'flex', alignItems: 'center', padding: '0 18px', gap: 8, borderBottom: '1px solid #E3E1EE' }}>
      {['#FF6159', '#FFBD2E', '#28C941'].map((c) => (
        <div key={c} style={{ width: 13, height: 13, borderRadius: '50%', background: c }} />
      ))}
      <div style={{ marginLeft: 22, flex: 1, maxWidth: 620, height: 26, borderRadius: 13, background: '#fff', border: '1px solid #E3E1EE', display: 'flex', alignItems: 'center', padding: '0 14px', gap: 8, fontFamily: body, fontSize: 15, color: palette.inkSoft }}>
        <svg width="12" height="14" viewBox="0 0 12 14"><path d="M2 6V4a4 4 0 1 1 8 0v2h1v8H1V6h1zm2 0h4V4a2 2 0 1 0-4 0v2z" fill="#8B8DA6" /></svg>
        {url}
      </div>
    </div>
    <div style={{ position: 'relative', width: PAGE.w, height: PAGE.h, overflow: 'hidden' }}>{children}</div>
  </div>
);

// --- Camera over a recording ---------------------------------------------------

export type Box = { x: number; y: number; w: number; h: number };
export type ClipData = {
  frames: number;
  cursor: [number, number][];
  clicks: { f: number; x: number; y: number }[];
  marks: { f: number; name: string; box?: Box; hold?: number }[];
};

type Cam = { z: number; cx: number; cy: number; spot: number; box: Box | null; label: string | null; labelIn: number };

const HOLD = 105; // frames a focus is held before the camera eases back
const MOVE = 26;

function camAt(focuses: { f: number; box: Box; label: string | null; hold?: number }[], f: number): Cam {
  const full = { z: 1, cx: PAGE.w / 2, cy: PAGE.h / 2 };
  const target = (b: Box) => {
    const z = Math.min(1.6, Math.max(1, Math.min(PAGE.w / (b.w + 120), PAGE.h / (b.h + 120))));
    const hw = PAGE.w / 2 / z;
    const hh = PAGE.h / 2 / z;
    return {
      z,
      cx: Math.min(PAGE.w - hw, Math.max(hw, b.x + b.w / 2)),
      cy: Math.min(PAGE.h - hh, Math.max(hh, b.y + b.h / 2)),
    };
  };
  let prev = full;
  let cam: Cam = { ...full, spot: 0, box: null, label: null, labelIn: 0 };
  for (let i = 0; i < focuses.length; i++) {
    const fo = focuses[i];
    if (f < fo.f) break;
    const next = focuses[i + 1]?.f ?? Infinity;
    const end = Math.min(fo.f + (fo.hold ?? HOLD), next);
    const to = target(fo.box);
    const into = ease(Math.min(1, (f - fo.f) / MOVE));
    const z = prev.z + (to.z - prev.z) * into;
    const cx = prev.cx + (to.cx - prev.cx) * into;
    const cy = prev.cy + (to.cy - prev.cy) * into;
    let spot = Math.min(1, (f - fo.f) / 14);
    let labelIn = Math.min(1, Math.max(0, (f - fo.f - 10) / 14));
    cam = { z, cx, cy, spot, box: fo.box, label: fo.label, labelIn };
    if (f >= end) {
      // Ease back to the full page (or hand over to the next focus).
      const out = next === end ? 0 : ease(Math.min(1, (f - end) / MOVE));
      spot = Math.max(0, 1 - (f - end) / 12);
      labelIn = Math.max(0, 1 - (f - end) / 10);
      cam = {
        z: to.z + (full.z - to.z) * out,
        cx: to.cx + (full.cx - to.cx) * out,
        cy: to.cy + (full.cy - to.cy) * out,
        spot, box: fo.box, label: fo.label, labelIn,
      };
      prev = { z: cam.z, cx: cam.cx, cy: cam.cy };
    } else {
      prev = { z, cx, cy };
    }
  }
  return cam;
}

/**
 * Plays [clip] from clip frame [from] at [rate], holding the last frame when
 * the beat runs longer. The camera eases into each focus mark.
 */
export const CameraClip: React.FC<{
  clip: string;
  data: ClipData;
  from: number;
  until: number;
  rate: number;
  labels: Record<string, string>;
}> = ({ clip, data, from, until, rate, labels }) => {
  const f = useCurrentFrame();
  const clipFrame = Math.min(until - 1, Math.round(from + f * rate));
  const focuses = data.marks
    .filter((m) => m.name.startsWith('focus:') && m.box && m.f >= from && m.f < until && !skipFocus.has(`${clip}:${m.name.slice(6)}`))
    .map((m) => ({ f: m.f, box: m.box!, hold: m.hold, label: labels[`${clip}:${m.name.slice(6)}`] ?? null }));
  const cam = camAt(focuses, clipFrame);
  const toScreen = (x: number, y: number) => ({
    x: (x - cam.cx) * cam.z + PAGE.w / 2,
    y: (y - cam.cy) * cam.z + PAGE.h / 2,
  });
  const [mx, my] = data.cursor[Math.max(0, clipFrame)] ?? [PAGE.w / 2, PAGE.h / 2];
  const cur = toScreen(mx, my);
  const box = cam.box && toScreen(cam.box.x, cam.box.y);
  const bw = cam.box ? cam.box.w * cam.z : 0;
  const bh = cam.box ? cam.box.h * cam.z : 0;
  const ripples = data.clicks.filter((c) => clipFrame >= c.f && clipFrame < c.f + 18);
  // Hold the last recorded frame when the narration runs past the action.
  const videoFrame = Math.min(f, Math.floor((until - 1 - from) / rate));
  return (
    <AbsoluteFill>
      <div
        style={{
          position: 'absolute',
          width: PAGE.w,
          height: PAGE.h,
          transformOrigin: '0 0',
          transform: `translate(${PAGE.w / 2}px, ${PAGE.h / 2}px) scale(${cam.z}) translate(${-cam.cx}px, ${-cam.cy}px)`,
        }}
      >
        <Freeze frame={videoFrame}>
          <OffthreadVideo
            src={staticFile(`tutorial/clips/${clip}.mp4`)}
            startFrom={from}
            playbackRate={rate}
            muted
            style={{ width: PAGE.w, height: PAGE.h }}
          />
        </Freeze>
      </div>
      {box && cam.spot > 0 && (
        <svg width={PAGE.w} height={PAGE.h} style={{ position: 'absolute', inset: 0 }}>
          <defs>
            <mask id="spot">
              <rect width={PAGE.w} height={PAGE.h} fill="white" />
              <rect x={box.x} y={box.y} width={bw} height={bh} rx={16} fill="black" />
            </mask>
          </defs>
          <rect width={PAGE.w} height={PAGE.h} fill="rgba(16, 12, 48, 0.34)" mask="url(#spot)" opacity={cam.spot} />
          <rect x={box.x - 3} y={box.y - 3} width={bw + 6} height={bh + 6} rx={18} fill="none" stroke={palette.sun} strokeWidth={4} opacity={cam.spot} />
        </svg>
      )}
      {box && cam.label && cam.labelIn > 0 && <Callout text={cam.label} box={{ x: box.x, y: box.y, w: bw, h: bh }} t={cam.labelIn} />}
      {ripples.map((c) => {
        const p = toScreen(c.x, c.y);
        const k = (clipFrame - c.f) / 18;
        return (
          <div key={c.f} style={{ position: 'absolute', left: p.x - 30 * (0.4 + k), top: p.y - 30 * (0.4 + k), width: 60 * (0.4 + k), height: 60 * (0.4 + k), borderRadius: '50%', border: `3px solid ${palette.sun}`, opacity: 1 - k }} />
        );
      })}
      <Cursor x={cur.x} y={cur.y} />
    </AbsoluteFill>
  );
};

const Cursor: React.FC<{ x: number; y: number }> = ({ x, y }) => (
  <svg width="34" height="40" viewBox="0 0 34 40" style={{ position: 'absolute', left: x - 4, top: y - 3, filter: 'drop-shadow(0 4px 6px rgba(0,0,0,0.35))' }}>
    <path d="M4 3 L4 31 L11.5 24.5 L16.5 36 L21.5 33.8 L16.6 22.6 L26.5 22.2 Z" fill="#1D1E36" stroke="#fff" strokeWidth="2.6" strokeLinejoin="round" />
  </svg>
);

/** A label beside the spotlighted area, with a short connector. */
const Callout: React.FC<{ text: string; box: Box; t: number }> = ({ text, box, t }) => {
  const above = box.y > 120;
  const cx = Math.min(PAGE.w - 260, Math.max(40, box.x + 12));
  const y = above ? box.y - 64 : Math.min(PAGE.h - 64, box.y + box.h + 18);
  return (
    <div
      style={{
        position: 'absolute',
        left: cx,
        top: y + (1 - t) * (above ? 12 : -12),
        opacity: t,
        display: 'flex',
        alignItems: 'center',
        gap: 10,
        padding: '10px 18px 10px 12px',
        borderRadius: 999,
        background: palette.ink,
        color: '#fff',
        fontFamily: heading,
        fontWeight: 700,
        fontSize: 24,
        boxShadow: '0 12px 30px rgba(10, 8, 40, 0.35)',
        whiteSpace: 'nowrap',
      }}
    >
      <span style={{ width: 26, height: 26, borderRadius: '50%', background: palette.sun, display: 'grid', placeItems: 'center', color: palette.ink, fontSize: 16 }}>✦</span>
      {text}
    </div>
  );
};

// --- Chapter furniture ----------------------------------------------------------

export const ChapterTag: React.FC<{ n: number; title: string; role: Role; total: number }> = ({ n, title, role, total }) => {
  const { f, continued } = useClock();
  const t = continued ? 1 : interpolate(f, [0, 18], [0, 1], { extrapolateRight: 'clamp', easing: ease });
  return (
    <div style={{ position: 'absolute', left: FRAME.x, top: 22, display: 'flex', alignItems: 'center', gap: 14, opacity: t, transform: `translateY(${(1 - t) * -10}px)` }}>
      <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 22, color: palette.ink, background: roleTheme[role].accent, borderRadius: 10, padding: '4px 12px' }}>{String(n).padStart(2, '0')}</div>
      <div style={{ fontFamily: heading, fontWeight: 700, fontSize: 26, color: '#fff', textShadow: '0 2px 10px rgba(0,0,0,0.2)' }}>{title}</div>
      <div style={{ display: 'flex', gap: 6, marginLeft: 16 }}>
        {Array.from({ length: total }, (_, i) => (
          <div key={i} style={{ width: i + 1 === n ? 28 : 8, height: 8, borderRadius: 4, background: i + 1 <= n ? '#fff' : 'rgba(255,255,255,0.35)' }} />
        ))}
      </div>
    </div>
  );
};

export const ChapterCard: React.FC<{ n: number; title: string; promise: string; role: Role; total: number }> = ({ n, title, promise, role, total }) => {
  const f = useCurrentFrame();
  const { fps, durationInFrames } = useVideoConfig();
  const inT = spring({ frame: f, fps, config: { damping: 200 }, durationInFrames: 24 });
  const outT = interpolate(f, [durationInFrames - 14, durationInFrames], [0, 1], { extrapolateLeft: 'clamp' });
  return (
    <Stage role={role}>
      <AbsoluteFill style={{ justifyContent: 'center', padding: '0 260px', opacity: 1 - outT }}>
        <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 30, color: palette.sun, letterSpacing: 4, opacity: inT }}>
          CHAPTER {String(n).padStart(2, '0')} / {String(total).padStart(2, '0')}
        </div>
        <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 132, lineHeight: 1.02, color: '#fff', marginTop: 18, transform: `translateY(${(1 - inT) * 40}px)`, opacity: inT, letterSpacing: -2 }}>
          {title}
        </div>
        <div style={{ fontFamily: body, fontSize: 40, color: 'rgba(255,255,255,0.88)', marginTop: 22, opacity: interpolate(f, [10, 30], [0, 1], { extrapolateRight: 'clamp', extrapolateLeft: 'clamp' }) }}>
          {promise}
        </div>
        <div style={{ height: 8, width: 360, background: 'rgba(255,255,255,0.25)', borderRadius: 4, marginTop: 54, overflow: 'hidden' }}>
          <div style={{ height: 8, width: `${((n - 1 + inT) / total) * 100}%`, background: palette.sun, borderRadius: 4 }} />
        </div>
      </AbsoluteFill>
    </Stage>
  );
};

// --- Story scenes ------------------------------------------------------------------

const Mark: React.FC<{ size: number }> = ({ size }) => (
  <div style={{ width: size, height: size, borderRadius: size * 0.26, background: '#fff', display: 'grid', placeItems: 'center', boxShadow: '0 30px 60px rgba(10,6,60,0.35)' }}>
    <Img src={staticFile('brand/mark-indigo.svg')} style={{ width: size * 0.56, height: size * 0.56 }} />
  </div>
);

export const Intro: React.FC = () => {
  const f = useCurrentFrame();
  const { fps } = useVideoConfig();
  const s = spring({ frame: f, fps, config: { damping: 14, mass: 0.8 } });
  const word = interpolate(f, [12, 32], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp', easing: ease });
  const tag = interpolate(f, [26, 46], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp', easing: ease });
  return (
    <Stage role="all">
      <AbsoluteFill style={{ alignItems: 'center', justifyContent: 'center' }}>
        <div style={{ transform: `scale(${0.6 + 0.4 * s})`, opacity: Math.min(1, s * 1.4) }}>
          <Mark size={190} />
        </div>
        <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 120, color: '#fff', marginTop: 40, letterSpacing: -3, opacity: word, transform: `translateY(${(1 - word) * 24}px)` }}>kidversity</div>
        <div style={{ fontFamily: body, fontSize: 40, color: 'rgba(255,255,255,0.9)', marginTop: 6, opacity: tag }}>Learning that feels like play</div>
      </AbsoluteFill>
    </Stage>
  );
};

const roleCards: { role: Role; title: string; line: string; icon: string }[] = [
  { role: 'student', title: 'Students', line: 'Lessons, labs, maths and games', icon: '🎒' },
  { role: 'teacher', title: 'Teachers', line: 'Set work, track goals, message families', icon: '🧑🏾‍🏫' },
  { role: 'parent', title: 'Parents', line: 'Follow progress, hear from school', icon: '👨🏾‍👩🏾‍👧🏾' },
];

export const Roles: React.FC<{ highlight: Role[] }> = ({ highlight }) => {
  const { f: local, continued } = useClock();
  const f = continued ? local + 60 : local;
  const { fps } = useVideoConfig();
  return (
    <Stage role="all">
      <AbsoluteFill style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 44 }}>
        {roleCards.map((c, i) => {
          const s = spring({ frame: f - i * 6, fps, config: { damping: 200 }, durationInFrames: 26 });
          const on = highlight.includes(c.role);
          const lift = spring({ frame: local - (continued ? 4 : 18) - highlight.indexOf(c.role) * 14, fps, config: { damping: 18 } });
          const t = roleTheme[c.role];
          return (
            <div
              key={c.role}
              style={{
                width: 440,
                height: 520,
                borderRadius: 36,
                background: '#fff',
                padding: 44,
                boxShadow: on ? '0 40px 80px rgba(10,6,60,0.45)' : '0 20px 40px rgba(10,6,60,0.25)',
                transform: `translateY(${(1 - s) * 60 - (on ? lift * 26 : 0)}px) scale(${on ? 1 + lift * 0.04 : 0.96})`,
                opacity: s * (on ? 1 : 0.55),
                display: 'flex',
                flexDirection: 'column',
              }}
            >
              <div style={{ width: 120, height: 120, borderRadius: 30, background: `linear-gradient(135deg, ${t.a}, ${t.b})`, display: 'grid', placeItems: 'center', fontSize: 64 }}>{c.icon}</div>
              <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 56, color: palette.ink, marginTop: 40 }}>{c.title}</div>
              <div style={{ fontFamily: body, fontSize: 32, lineHeight: 1.35, color: palette.inkSoft, marginTop: 14 }}>{c.line}</div>
            </div>
          );
        })}
      </AbsoluteFill>
    </Stage>
  );
};

export const Agenda: React.FC<{ items: string[] }> = ({ items }) => {
  const f = useCurrentFrame();
  return (
    <Stage role="all">
      <AbsoluteFill style={{ justifyContent: 'center', padding: '0 300px' }}>
        <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 34, color: palette.sun, letterSpacing: 4 }}>IN THIS VIDEO</div>
        {items.map((item, i) => {
          const t = interpolate(f, [8 + i * 9, 26 + i * 9], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp', easing: ease });
          return (
            <div key={item} style={{ display: 'flex', alignItems: 'center', gap: 30, marginTop: 30, opacity: t, transform: `translateX(${(1 - t) * 40}px)` }}>
              <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 30, color: palette.ink, background: '#fff', borderRadius: 14, width: 64, height: 64, display: 'grid', placeItems: 'center' }}>{String(i + 2).padStart(2, '0')}</div>
              <div style={{ fontFamily: heading, fontWeight: 700, fontSize: 58, color: '#fff' }}>{item}</div>
            </div>
          );
        })}
      </AbsoluteFill>
    </Stage>
  );
};

/** Three homes side by side: the first frame of each role's home recording. */
export const Montage: React.FC = () => {
  const f = useCurrentFrame();
  const { fps } = useVideoConfig();
  const shots: { clip: string; role: Role; label: string }[] = [
    { clip: 'student_home', role: 'student', label: 'Student home' },
    { clip: 'teacher_home', role: 'teacher', label: 'Teacher home' },
    { clip: 'parent_family', role: 'parent', label: 'Parent home' },
  ];
  return (
    <Stage role="all">
      <AbsoluteFill style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 36 }}>
        {shots.map((s, i) => {
          const t = spring({ frame: f - i * 8, fps, config: { damping: 200 }, durationInFrames: 30 });
          const drift = Math.sin((f + i * 30) / 50) * 6;
          return (
            <div key={s.clip} style={{ transform: `translateY(${(1 - t) * 80 + drift}px) rotate(${(i - 1) * 2}deg)`, opacity: t }}>
              <div style={{ width: 560, height: 350, borderRadius: 18, overflow: 'hidden', boxShadow: '0 30px 70px rgba(10,6,60,0.45)', border: '6px solid #fff' }}>
                <Freeze frame={0}>
                  <OffthreadVideo src={staticFile(`tutorial/clips/${s.clip}.mp4`)} startFrom={40} muted style={{ width: 560, height: 350 }} />
                </Freeze>
              </div>
              <div style={{ textAlign: 'center', marginTop: 22, fontFamily: heading, fontWeight: 800, fontSize: 36, color: '#fff' }}>
                <span style={{ background: roleTheme[s.role].b, padding: '6px 18px', borderRadius: 999 }}>{s.label}</span>
              </div>
            </div>
          );
        })}
      </AbsoluteFill>
    </Stage>
  );
};

// --- How it fits together ------------------------------------------------------------

const nodes = {
  teacher: { x: 960, y: 250, title: 'Teacher', icon: '🧑🏾‍🏫', role: 'teacher' as Role },
  student: { x: 520, y: 790, title: 'Student', icon: '🎒', role: 'student' as Role },
  parent: { x: 1400, y: 790, title: 'Parent', icon: '👨🏾‍👩🏾‍👧🏾', role: 'parent' as Role },
};
type NodeKey = keyof typeof nodes;
const links: { from: NodeKey; to: NodeKey; label: string; step: number; curve: number }[] = [
  { from: 'student', to: 'teacher', label: 'Class code', step: 1, curve: -60 },
  { from: 'parent', to: 'student', label: 'Family code', step: 1, curve: 0 },
  { from: 'teacher', to: 'student', label: 'Work & quizzes', step: 2, curve: -60 },
  { from: 'student', to: 'teacher', label: 'Progress', step: 2, curve: 60 },
  { from: 'teacher', to: 'student', label: 'Targets & scores', step: 3, curve: 150 },
  { from: 'teacher', to: 'parent', label: 'Targets & scores', step: 3, curve: -60 },
  { from: 'teacher', to: 'parent', label: 'Messages', step: 4, curve: 60 },
  { from: 'parent', to: 'teacher', label: 'Acknowledged · Replies', step: 4, curve: 150 },
];

export const Diagram: React.FC<{ step: number }> = ({ step }) => {
  const f = useCurrentFrame();
  const { fps } = useVideoConfig();
  const pathFor = (l: (typeof links)[number]) => {
    const a = nodes[l.from];
    const b = nodes[l.to];
    const mx = (a.x + b.x) / 2;
    const my = (a.y + b.y) / 2;
    const dx = b.x - a.x;
    const dy = b.y - a.y;
    const len = Math.hypot(dx, dy);
    const nx = (-dy / len) * l.curve;
    const ny = (dx / len) * l.curve;
    return { d: `M ${a.x} ${a.y} Q ${mx + nx} ${my + ny} ${b.x} ${b.y}`, lx: mx + nx * 0.55, ly: my + ny * 0.55, a, b, c: { x: mx + nx, y: my + ny } };
  };
  return (
    <Stage role="all" light>
      <svg width={W} height={H} style={{ position: 'absolute', inset: 0 }}>
        {links.map((l, i) => {
          if (l.step > step) return null;
          const p = pathFor(l);
          const fresh = l.step === step;
          const t = fresh ? interpolate(f, [6 + (i % 2) * 14, 36 + (i % 2) * 14], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp', easing: ease }) : 1;
          const col = roleTheme[nodes[l.from].role].b;
          // A token travelling along the link.
          const u = ((f / 50 + i * 0.37) % 1);
          const q = (s: number) => ({
            x: (1 - s) ** 2 * p.a.x + 2 * (1 - s) * s * p.c.x + s ** 2 * p.b.x,
            y: (1 - s) ** 2 * p.a.y + 2 * (1 - s) * s * p.c.y + s ** 2 * p.b.y,
          });
          const tok = q(u);
          return (
            <g key={i} opacity={fresh ? 1 : 0.5}>
              <path d={p.d} fill="none" stroke={col} strokeWidth={6} strokeLinecap="round" pathLength={1} strokeDasharray={1} strokeDashoffset={1 - t} />
              {t > 0.95 && <circle cx={tok.x} cy={tok.y} r={9} fill={col} />}
            </g>
          );
        })}
      </svg>
      {links.map((l, i) => {
        if (l.step > step) return null;
        const p = pathFor(l);
        const fresh = l.step === step;
        const t = fresh ? interpolate(f, [24 + (i % 2) * 14, 40 + (i % 2) * 14], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp' }) : 1;
        return (
          <div key={`l${i}`} style={{ position: 'absolute', left: p.lx, top: p.ly, transform: 'translate(-50%, -50%)', opacity: fresh ? t : 0, fontFamily: heading, fontWeight: 700, fontSize: 26, color: palette.ink, background: '#fff', padding: '8px 18px', borderRadius: 999, boxShadow: '0 8px 20px rgba(20,16,80,0.15)', whiteSpace: 'nowrap' }}>
            {l.label}
          </div>
        );
      })}
      {(Object.keys(nodes) as NodeKey[]).map((k, i) => {
        const n = nodes[k];
        const s = spring({ frame: f - (step === 1 ? i * 6 : -30), fps, config: { damping: 16 } });
        const t = roleTheme[n.role];
        return (
          <div key={k} style={{ position: 'absolute', left: n.x, top: n.y, transform: `translate(-50%, -50%) scale(${s})`, display: 'flex', flexDirection: 'column', alignItems: 'center' }}>
            <div style={{ width: 170, height: 170, borderRadius: '50%', background: `linear-gradient(135deg, ${t.a}, ${t.b})`, display: 'grid', placeItems: 'center', fontSize: 84, boxShadow: '0 24px 50px rgba(20,16,80,0.3)', border: '8px solid #fff' }}>{n.icon}</div>
            <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 38, color: palette.ink, marginTop: 12, background: '#fff', padding: '4px 20px', borderRadius: 999, boxShadow: '0 8px 20px rgba(20,16,80,0.12)' }}>{n.title}</div>
          </div>
        );
      })}
    </Stage>
  );
};

export const Outro: React.FC<{ step: number }> = ({ step }) => {
  const { f, continued } = useClock();
  const { fps } = useVideoConfig();
  const s = continued ? 1 : spring({ frame: f, fps, config: { damping: 200 }, durationInFrames: 30 });
  const lines = ['Learning that feels like play', 'A clear view for teachers', 'Parents kept in the loop'];
  return (
    <Stage role="all">
      <AbsoluteFill style={{ alignItems: 'center', justifyContent: 'center' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 34, transform: `scale(${0.9 + 0.1 * s})`, opacity: s }}>
          <Mark size={130} />
          <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 104, color: '#fff', letterSpacing: -3 }}>kidversity</div>
        </div>
        {step === 1 ? (
          <div style={{ display: 'flex', gap: 22, marginTop: 60 }}>
            {lines.map((l, i) => {
              const t = interpolate(f, [14 + i * 10, 32 + i * 10], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp', easing: ease });
              return (
                <div key={l} style={{ fontFamily: heading, fontWeight: 700, fontSize: 34, color: '#fff', background: 'rgba(255,255,255,0.14)', border: '2px solid rgba(255,255,255,0.3)', padding: '16px 28px', borderRadius: 999, opacity: t, transform: `translateY(${(1 - t) * 20}px)` }}>{l}</div>
              );
            })}
          </div>
        ) : (
          <div style={{ marginTop: 56, opacity: interpolate(f, [10, 28], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp' }), textAlign: 'center' }}>
            <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 64, color: palette.ink, background: palette.sun, padding: '18px 48px', borderRadius: 999, display: 'inline-block' }}>kidversity.app</div>
            <div style={{ fontFamily: body, fontSize: 34, color: 'rgba(255,255,255,0.9)', marginTop: 30 }}>Create your account · Ask your teacher for your class code</div>
          </div>
        )}
      </AbsoluteFill>
    </Stage>
  );
};

// --- ACE ---------------------------------------------------------------------------

const aceAmber = '#F2A900';

/** ACE's mark: the amber tile with the navy arrow. */
const AceMark: React.FC<{ size: number }> = ({ size }) => (
  <div style={{ width: size, height: size, borderRadius: size * 0.24, background: aceAmber, display: 'grid', placeItems: 'center', boxShadow: '0 30px 60px rgba(0,0,0,0.35)' }}>
    <svg width={size * 0.56} height={size * 0.56} viewBox="0 0 24 24" fill="none" stroke="#0B1F3A" strokeWidth={2.6} strokeLinecap="round" strokeLinejoin="round">
      <path d="M7 17L17 7" />
      <path d="M8 7h9v9" />
    </svg>
  </div>
);

const AceTagline: React.FC<{ t: number; size: number }> = ({ t, size }) => (
  <div style={{ fontFamily: heading, fontWeight: 800, fontSize: size, color: '#fff', letterSpacing: -1, lineHeight: 1.05, opacity: t, transform: `translateY(${(1 - t) * 20}px)` }}>
    Advance. Conquer. <span style={{ color: aceAmber }}>Excel.</span>
  </div>
);

export const AceIntro: React.FC<{ sub?: string }> = ({ sub }) => {
  const f = useCurrentFrame();
  const { fps } = useVideoConfig();
  const s = spring({ frame: f, fps, config: { damping: 14, mass: 0.8 } });
  const word = interpolate(f, [10, 30], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp', easing: ease });
  const tag = interpolate(f, [24, 46], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp', easing: ease });
  return (
    <Stage role="ace">
      <AbsoluteFill style={{ alignItems: 'center', justifyContent: 'center' }}>
        <div style={{ transform: `scale(${0.6 + 0.4 * s})`, opacity: Math.min(1, s * 1.4) }}>
          <AceMark size={180} />
        </div>
        <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 132, color: '#fff', marginTop: 36, letterSpacing: 6, opacity: word }}>ACE</div>
        <AceTagline t={tag} size={54} />
        <div style={{ fontFamily: body, fontSize: 30, color: 'rgba(255,255,255,0.75)', marginTop: 22, opacity: tag }}>
          Cambridge International AS & A Level · Mathematics and Physics
        </div>
        {sub && (
          <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 40, color: '#0B1F3A', background: aceAmber, padding: '12px 36px', borderRadius: 999, marginTop: 40, opacity: tag }}>
            {sub}
          </div>
        )}
      </AbsoluteFill>
    </Stage>
  );
};

export const AceOutro: React.FC = () => {
  const f = useCurrentFrame();
  const { fps } = useVideoConfig();
  const s = spring({ frame: f, fps, config: { damping: 200 }, durationInFrames: 30 });
  const t = interpolate(f, [12, 32], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp', easing: ease });
  return (
    <Stage role="ace">
      <AbsoluteFill style={{ alignItems: 'center', justifyContent: 'center' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 30, transform: `scale(${0.9 + 0.1 * s})`, opacity: s }}>
          <AceMark size={120} />
          <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 110, color: '#fff', letterSpacing: 6 }}>ACE</div>
        </div>
        <div style={{ marginTop: 26 }}>
          <AceTagline t={t} size={48} />
        </div>
        <div style={{ marginTop: 48, opacity: t, textAlign: 'center' }}>
          <div style={{ fontFamily: heading, fontWeight: 800, fontSize: 58, color: '#0B1F3A', background: aceAmber, padding: '16px 44px', borderRadius: 999, display: 'inline-block' }}>kidversity.app/ace</div>
          <div style={{ fontFamily: body, fontSize: 32, color: 'rgba(255,255,255,0.88)', marginTop: 28 }}>Create your account · Enter your school code</div>
        </div>
      </AbsoluteFill>
    </Stage>
  );
};
