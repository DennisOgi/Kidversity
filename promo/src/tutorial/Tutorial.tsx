// One tutorial video, assembled from its timeline.
import React from 'react';
import { AbsoluteFill, Audio, Sequence, interpolate, staticFile, useCurrentFrame } from 'remotion';
import clipIndex from '../../public/tutorial/clips/index.json';
import voice from '../../public/tutorial/voice/manifest.json';
import { buildTimeline, type BeatItem, type ClipIndex, type VoiceManifest } from './timeline.ts';
import { callouts, clipUrls, videos, type Video } from './script.ts';
import {
  AceIntro,
  AceOutro,
  Agenda,
  BrowserWindow,
  CameraClip,
  ChapterCard,
  ChapterTag,
  Diagram,
  Intro,
  Montage,
  Outro,
  Roles,
  BeatContext,
  Stage,
  type ClipData,
} from './look.tsx';

const clips = clipIndex as unknown as Record<string, ClipData>;

export const timelineFor = (video: Video) =>
  buildTimeline(video, clips as unknown as ClipIndex, voice as VoiceManifest);

export const videoById = (id: string) => videos.find((v) => v.id === id)!;

/** Clip beats in a row share one browser window, so it doesn't re-enter. */
const ClipBeat: React.FC<{ item: BeatItem; total: number; enter: boolean }> = ({ item, total, enter }) => {
  const f = useCurrentFrame();
  const c = item.clip!;
  const appear = enter ? interpolate(f, [0, 16], [0, 1], { extrapolateRight: 'clamp' }) : 1;
  return (
    <Stage role={item.chapter.role}>
      <ChapterTag n={item.n} title={item.chapter.title} role={item.chapter.role} total={total} />
      <BrowserWindow url={clipUrls[c.name] ?? 'kidversity.app'} enter={appear}>
        <CameraClip clip={c.name} data={clips[c.name]} from={c.from} until={c.until} rate={c.rate} labels={callouts} />
      </BrowserWindow>
    </Stage>
  );
};

const BeatVisual: React.FC<{ item: BeatItem; total: number; enter: boolean }> = ({ item, total, enter }) => {
  const v = item.beat.visual;
  switch (v.kind) {
    case 'clip':
      return item.clip ? <ClipBeat item={item} total={total} enter={enter} /> : <Stage role={item.chapter.role} />;
    case 'intro':
      return <Intro />;
    case 'roles':
      return <Roles highlight={v.highlight} />;
    case 'agenda':
      return <Agenda items={v.items} />;
    case 'montage':
      return <Montage />;
    case 'diagram':
      return <Diagram step={v.step} />;
    case 'outro':
      return <Outro step={v.step} />;
    case 'aceIntro':
      return <AceIntro sub={v.sub} />;
    case 'aceOutro':
      return <AceOutro />;
  }
};

export const Tutorial: React.FC<{ videoId: string }> = ({ videoId }) => {
  const video = videoById(videoId);
  const { items, total } = timelineFor(video);
  const chapters = video.chapters.length;
  const cards = items.filter((i) => i.kind === 'card');
  return (
    <AbsoluteFill style={{ background: '#1E1675' }}>
      {items.map((it, i) => {
        if (it.kind === 'card') {
          return (
            <Sequence key={i} from={it.start} durationInFrames={it.dur} name={`Chapter ${it.n}`}>
              <BeatContext.Provider value={{ offset: it.start, continued: false }}>
              <ChapterCard n={it.n} title={it.chapter.title} promise={it.chapter.promise} role={it.chapter.role} total={chapters} />
              </BeatContext.Provider>
            </Sequence>
          );
        }
        const prev = items[i - 1];
        const continued = !!prev && prev.kind === 'beat' && prev.beat.visual.kind === it.beat.visual.kind;
        const enter = !(prev && prev.kind === 'beat' && prev.beat.visual.kind === 'clip');
        return (
          <Sequence key={i} from={it.start} durationInFrames={it.dur} name={it.beat.id}>
            <BeatContext.Provider value={{ offset: it.start, continued }}>
              <BeatVisual item={it} total={chapters} enter={enter} />
            </BeatContext.Provider>
          </Sequence>
        );
      })}
      {/* Narration */}
      {items.map((it, i) =>
        it.kind === 'beat' && !it.estimated ? (
          <Sequence key={`v${i}`} from={it.voiceStart} durationInFrames={Math.ceil(it.voiceSeconds * 30) + 6}>
            <Audio src={staticFile(`tutorial/voice/${videoId}/${it.beat.id}.wav`)} volume={0.82} />
          </Sequence>
        ) : null,
      )}
      {/* Soft swish on each chapter card, clicks under the cursor */}
      {cards.map((c, i) => (
        <Sequence key={`s${i}`} from={c.start} durationInFrames={40}>
          <Audio src={staticFile('tutorial/sfx/swish.wav')} volume={0.35} />
        </Sequence>
      ))}
      {items.flatMap((it, i) => {
        if (it.kind !== 'beat' || !it.clip) return [];
        const c = it.clip;
        return clips[c.name].clicks
          .filter((k) => k.f >= c.from && k.f < c.until)
          .map((k) => (
            <Sequence key={`c${i}-${k.f}`} from={it.start + Math.round((k.f - c.from) / c.rate)} durationInFrames={10}>
              <Audio src={staticFile('tutorial/sfx/click.wav')} volume={0.22} />
            </Sequence>
          ));
      })}
      {/* Music bed: louder on chapter cards, low under the voice, fades at the ends */}
      <Audio
        src={staticFile('tutorial/music/bed.wav')}
        loop
        volume={(f) => {
          const onCard = cards.some((c) => f >= c.start - 6 && f < c.start + c.dur);
          const base = onCard ? 0.32 : 0.11;
          const fadeIn = Math.min(1, f / 45);
          const fadeOut = Math.min(1, (total - f) / 75);
          return base * fadeIn * Math.max(0, fadeOut);
        }}
      />
    </AbsoluteFill>
  );
};
