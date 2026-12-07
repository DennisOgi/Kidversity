import React from 'react';
import { Composition } from 'remotion';
import { FPS, PROMO_DURATION, Promo } from './Promo';
import { Tutorial, timelineFor, videoById } from './tutorial/Tutorial';

const tutorials = [
  { id: 'TutorialMain', video: 'main' },
  { id: 'TutorialStudent', video: 'student' },
  { id: 'TutorialTeacher', video: 'teacher' },
  { id: 'TutorialParent', video: 'parent' },
  { id: 'TutorialAce', video: 'ace' },
  { id: 'TutorialAceTeacher', video: 'aceTeacher' },
  { id: 'TutorialAceStudent', video: 'aceStudent' },
];

export const Root: React.FC = () => (
  <>
    <Composition
      id="KidversityPromo"
      component={Promo}
      durationInFrames={PROMO_DURATION}
      fps={FPS}
      width={1920}
      height={1080}
    />
    {tutorials.map((t) => (
      <Composition
        key={t.id}
        id={t.id}
        component={Tutorial}
        defaultProps={{ videoId: t.video }}
        durationInFrames={timelineFor(videoById(t.video)).total}
        fps={30}
        width={1920}
        height={1080}
      />
    ))}
  </>
);
