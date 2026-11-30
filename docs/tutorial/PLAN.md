# Kidversity tutorial videos: production plan

Status: **rendered with a placeholder voice**; waiting for the real voiceover.
The exact narration lines live in `promo/src/tutorial/script.ts`, and
[RECORDING.md](RECORDING.md) lists every line with its file name.
[SCRIPTS.md](SCRIPTS.md) is the original draft.

## Rebuilding

All from `promo/`:

| Step | Command | When |
|---|---|---|
| Build the demo app | `flutter build web --release -t tool/tutorial_demo.dart -o build/tutorial_demo` (from the repo root) | After app or sample-data changes |
| Film the screens | `npm run tutorial:record` (or `node capture/tutorial.mjs <scene>`) | After rebuilding the demo |
| Music and sound effects | `npm run tutorial:sound` | Once |
| Placeholder voice | `npm run tutorial:voice` | Only fills lines with no recording |
| Sync timings, captions, recording script | `npm run tutorial:sync` | After any change above, or new voice files |
| Render the MP4s | `npm run tutorial:render` (or `-- main`, `student`, `teacher`, `parent`) | Last |
| Preview and edit | `npm run tutorial:studio` | Any time |

Videos and captions land in `promo/out/tutorial/`. Recordings, voice files,
music and the rendered videos are not committed (they are large and can be
regenerated); the scripts, the clip indexes and the demo app are.

## Deliverables

| # | Video | Length (target) | Aspect |
|---|-------|-----------------|--------|
| 1 | Kidversity: the complete tour (all roles) | ~5½ min | 1920×1080 |
| 2 | Kidversity for students | ~2 min | 1920×1080 |
| 3 | Kidversity for teachers | ~3½ min | 1920×1080 |
| 4 | Kidversity for parents | ~1¾ min | 1920×1080 |

Each video ships as MP4 (H.264, 1080p, 30 fps, AAC) with an `.srt` caption file.
Source lives in `promo/tutorial/` (Remotion project) and the recording script in
`promo/capture/tutorial.mjs`.

## How the footage is made

- **Real app, sample data.** `tool/tutorial_demo.dart` runs the real Kidversity
  router, menus and screens with synthetic data and never contacts Supabase.
  It is built with `flutter build web --release -t tool/tutorial_demo.dart -o build/tutorial_demo`
  and served locally.
- **Sample people** (all invented): Pearls Garden School; class JSS 2A taught
  by Mrs Funmi Adeyemi; pupils Tomi Okafor, Ada Eze, Caleb Lawal, Bella Tijani,
  Aisha Bello, Dami Musa; parent Ngozi Okafor with children Tomi and Kemi.
- **Recording:** Playwright drives Chromium at 1920×1080 with scripted, eased
  mouse moves, real clicks and smooth wheel scrolling. Each workflow is one clip.
- **Not shown:** passwords, real emails, payments and packs (switched off in
  production), the progress-report page (it needs a live server), anything
  only school leaders or platform staff see beyond a brief mention.

## Feature inventory (verified in the app, 30 Nov 2026)

### Getting started (everyone)
- Open kidversity.app in any browser, on a phone or computer. No download;
  on a phone it can be added to the home screen.
- **Create account** (name, email, password) or **Sign in**.
- **Set up your journey** (5 short steps): choose a role (Student, Teacher,
  I run a school, Parent), your name, a profile icon, then role-specific steps.
  - Students can type a **class code** from their teacher and a **family code**
    from their parent (both optional, can be added later under Me).
  - Teachers can type a **school staff code** (optional) and name their first
    class, which gets a **join code** to share with learners.
  - School leaders name the school, get a staff code, and invite teachers.
  - Parents get a **family code** to give their child.
- Each role then lands on its own home.

### Student (menu: Home, Practice, Play, Me)
- **Home:** greeting and next step, level/XP/streak, lessons done, minutes
  learned; **Today** lists work set by the teacher with due dates, then a quick
  review; card to **My school goals**.
- **Mandarin path:** modules of lessons that open one at a time; lesson player
  with audio, examples, activities and a short check.
- **Mental maths:** 20 levels; 12 sums each, 9 right clears a level and opens the next.
- **Labs:** interactive experiments (physics, chemistry, biology, maths and
  more); change one thing and watch what happens; not scored.
- **Practice:** short review rounds and Mandarin word review.
- **Play – Rope Pull:** team tug-of-war game; quick match with a classmate,
  join a friend with a four-letter code, challenge classmates; weekly ladder.
- **Me:** school and class, level/XP/streak, Mandarin progress, link to a parent
  with the family code, the weekly class board.
- **My school goals:** the teacher's target in each subject, latest official
  score, start-of-term baseline, growth, and any support shared with the family.
- **Live quiz:** when the teacher starts one, a banner appears; tap to join.

### Teacher (menu: Home, Class, Progress, Results, Assign, Live, Messages)
- **Home:** today's summary, class join code, learners, who learned this week,
  open assignments, **Needs attention** with reasons, assignment progress.
- **Class:** manage the class and share the join code (school view for admins).
- **Progress:** learning movement in Kidversity lessons: path complete, average
  score, lessons this week, who needs attention and why, words the class keeps missing.
- **Results:** whole class, each pupil's latest official score against their
  target in every subject; **Needs support** flags; support-plan counts;
  **Open profile** per pupil.
- **Pupil profile:** set a target per subject, add scores (baseline, test,
  exam), see growth; **support actions** (who does what by when, done with an
  outcome, optionally shared with the family); **Message guardian**.
- **Upload scores:** download a template for the class, fill it in Excel or
  Google Sheets, upload .xlsx/.csv, review every row (problems highlighted),
  save all at once; undo an upload.
- **Assign:** set a Mandarin lesson or a maths level with a due date; see who finished.
- **Live:** write your own timed quiz or start a ready-made check; students
  get a banner; watch answers come in. Rope Pull class board for the big screen.
- **Messages (Communication Book):** whole-class announcements or a private
  update to one pupil's family; optionally ask for acknowledgement; see who has
  viewed and who has acknowledged; read and answer replies.

### Parent (menu: Family, Messages)
- **Family:** greeting, how many children learned today, **Messages from
  school** card, switch between children, streak/time/lessons/XP, where each
  child is in each subject, the family code to link another child.
- **Goals and school results:** the child's targets, official scores, growth
  and the support the school has shared.
- **Messages:** inbox of announcements and private updates; opening one marks
  it viewed; **Acknowledge** when the teacher asks; reply privately to the teacher.

### How the roles connect (only what the app does)
- Class code: learner joins the teacher's class → teacher sees them everywhere.
- Family code: parent shares it, child enters it → parent sees that child.
- Teacher sets work → appears in the learner's Today list → teacher sees who finished.
- Teacher starts a live quiz → learners in the class get a banner.
- Teacher sets targets and records scores → learner (My school goals) and
  parent (Goals and school results) see the same picture.
- Support actions marked "shared with family" → visible to learner and parent;
  staff-only ones are not.
- Teacher messages → linked parents; viewed/acknowledged flows back to the
  teacher; parent replies go only to the teacher.

## Visual language

- Colours from the app: indigo `#3D2FD1`→violet gradient, sun yellow
  `#FFC845`, coral, mint/jade; each role keeps its app colour (student indigo,
  teacher green, parent coral).
- Type: Plus Jakarta Sans (titles), DM Sans (body), as in the app.
- The real app sits in a clean browser frame on a soft gradient stage with
  slow parallax shapes. The camera eases into the part being explained
  (1.0→1.6× zoom), a soft spotlight dims the rest, and a short label with a
  thin connector line names the element.
- Chapter cards: role colour wash, chapter number, title, one-line promise,
  progress dots for the seven chapters.
- Chapter 6 is a fully animated diagram (no screen recording).
- Lower-third captions are burned in only for chapter titles; full subtitles
  ship as `.srt` so they can be switched on or off.

## Audio

- Narration: one warm, clear voice (see "Voice" below), mixed at −16 LUFS.
- Music: original soft ambient bed composed for these videos (no licensing
  issues), ducked under the voice.
- UI sounds: soft clicks/whooshes, very low in the mix.

## Voice (decision needed)

1. **Kokoro** (open-source, free, runs on this computer, natural-sounding
   voices). Needs a one-time ~330 MB model download from its official release. *Recommended.*
2. **A human voice:** the scripts and timings are ready for recording; the
   video is retimed to the recording.
3. **A paid service** (e.g. ElevenLabs) if you have an account and key.
